//
//  SpeechOutput.swift
//  Pip
//
//  Coordinates speech output for CompanionManager and the Settings > Voice
//  preview button: speaks with the engine selected in VoiceSettings (Kokoro
//  once it is downloaded) and falls back to the system voice when that
//  engine is unavailable or throws, so replies and error lines are always
//  audible.
//

import Foundation
import PipCore

@MainActor
final class SpeechOutput {
    static let shared = SpeechOutput()

    private let systemEngine = SystemSpeechEngine()
    private let kokoroEngine = KokoroSpeechEngine()
    private let kokoroInstaller = KokoroModelInstaller.shared
    /// The engine that spoke last, so isPlaying/stop follow what is audible.
    private var activeEngine: SpeechEngine?
    private var speakTask: Task<Void, Never>?
    /// True from speakText until the engine has started (Kokoro may first
    /// load its model), so callers waiting on isPlaying don't stop early.
    private var isStartingToSpeak = false

    var isPlaying: Bool { isStartingToSpeak || isAnswerOpen || (activeEngine?.isPlaying ?? false) }

    // MARK: - Speaking an answer while it streams in (M2.5, M3.3)

    private var tagParser = TagStreamParser()
    private var sentenceCollector = SpokenSentenceCollector()
    private var consumedAnswerText = ""
    private var nextSentenceIndex = 0
    /// Sentences waiting for the engine, spoken strictly in order.
    private var answerQueue: [(index: Int, text: String)] = []
    private var answerTask: Task<Void, Never>?
    private var isAnswerOpen = false
    private var isAnswerComplete = false
    private var answerEngine: SpeechEngine?
    private var onFirstAudio: (() -> Void)?
    private var onSentenceStarted: ((Int) -> Void)?
    private var onPoint: ((PointTag, Int) -> Void)?

    /// What was said in this answer, tags removed (for the conversation history).
    var answerSpokenText: String { sentenceCollector.spokenText }

    /// A new answer starts: stops anything playing.
    /// - onFirstAudio: once, when the first words are about to be heard.
    /// - onSentenceStarted: sentence N (0-based) starts playing.
    /// - onPoint: a [POINT] tag, with the sentence it belongs to.
    func beginAnswer(
        onFirstAudio: @escaping () -> Void,
        onSentenceStarted: @escaping (Int) -> Void = { _ in },
        onPoint: @escaping (PointTag, Int) -> Void = { _, _ in }
    ) {
        stopPlayback()
        tagParser = TagStreamParser()
        sentenceCollector = SpokenSentenceCollector()
        consumedAnswerText = ""
        nextSentenceIndex = 0
        answerQueue = []
        isAnswerOpen = true
        isAnswerComplete = false
        self.onFirstAudio = onFirstAudio
        self.onSentenceStarted = onSentenceStarted
        self.onPoint = onPoint
        let settings = VoiceSettings.shared
        let engineKind = SpeechEngineDefaults.effectiveEngine(
            selected: settings.selectedEngine, kokoroInstalled: kokoroInstaller.isInstalled)
        let engine = engine(for: engineKind)
        engine.selectedVoiceIdentifier = settings.voiceIdentifier(for: engineKind)
        engine.speechRate = settings.speechRate
        answerEngine = engine
        activeEngine = engine
    }

    /// The answer text so far (with tags): speaks every newly completed sentence.
    func answerTextDidUpdate(_ textSoFar: String) {
        guard isAnswerOpen, !isAnswerComplete else { return }
        consume(upTo: textSoFar)
    }

    /// The whole answer is in (with tags): speaks what is left.
    func finishAnswer(_ fullResponseText: String) {
        guard isAnswerOpen, !isAnswerComplete else { return }
        consume(upTo: fullResponseText)
        handle(tagParser.finish())
        isAnswerComplete = true
        drainAnswerQueue()
    }

    private func consume(upTo text: String) {
        // Streams only grow; anything else (unexpected) is ignored.
        guard text.count > consumedAnswerText.count, text.hasPrefix(consumedAnswerText) else { return }
        let delta = String(text.dropFirst(consumedAnswerText.count))
        consumedAnswerText = text
        handle(tagParser.consume(delta))
    }

    private func handle(_ events: [TagStreamEvent]) {
        let output = sentenceCollector.collect(events)
        for point in output.points { onPoint?(point.tag, point.sentenceIndex) }
        for sentence in output.sentences {
            answerQueue.append((nextSentenceIndex, sentence))
            nextSentenceIndex += 1
        }
        if !output.sentences.isEmpty { drainAnswerQueue() }
    }

    private func drainAnswerQueue() {
        guard answerTask == nil else { return }
        answerTask = Task { [weak self] in
            while let self, !Task.isCancelled, !self.answerQueue.isEmpty {
                let item = self.answerQueue.removeFirst()
                await self.enqueueAnswerSentence(item.text, index: item.index)
            }
            guard let self, !Task.isCancelled else { return }
            self.answerTask = nil
            if self.isAnswerComplete && self.answerQueue.isEmpty {
                self.isAnswerOpen = false
            } else if !self.answerQueue.isEmpty {
                self.drainAnswerQueue()
            }
        }
    }

    private func enqueueAnswerSentence(_ sentence: String, index: Int) async {
        guard let engine = answerEngine else { return }
        let onStart: @MainActor () -> Void = { [weak self] in self?.onSentenceStarted?(index) }
        do {
            try await engine.enqueue(sentence, onStart: onStart)
        } catch {
            guard !Task.isCancelled, engine !== systemEngine else { return }
            // Kokoro failed (e.g. model missing): the system voice says the rest.
            kokoroEngine.stop()
            let settings = VoiceSettings.shared
            systemEngine.selectedVoiceIdentifier = settings.voiceIdentifier(for: .system)
            systemEngine.speechRate = settings.speechRate
            answerEngine = systemEngine
            activeEngine = systemEngine
            try? await systemEngine.enqueue(sentence, onStart: onStart)
        }
        if let onFirstAudio, !Task.isCancelled {
            self.onFirstAudio = nil
            LatencyRecorder.shared.markFirstAudio()
            onFirstAudio()
        }
    }

    /// Speaks a whole text at once (previews, error lines).
    func speakText(_ text: String) {
        speakTask?.cancel()
        isStartingToSpeak = true
        speakTask = Task {
            await speak(text)
            if !Task.isCancelled { isStartingToSpeak = false }
        }
    }

    func stopPlayback() {
        speakTask?.cancel()
        speakTask = nil
        answerTask?.cancel()
        answerTask = nil
        answerQueue = []
        isAnswerOpen = false
        onFirstAudio = nil
        onSentenceStarted = nil
        onPoint = nil
        isStartingToSpeak = false
        systemEngine.stop()
        kokoroEngine.stop()
        activeEngine = nil
    }

    private func speak(_ text: String) async {
        let settings = VoiceSettings.shared
        let engineKind = SpeechEngineDefaults.effectiveEngine(
            selected: settings.selectedEngine, kokoroInstalled: kokoroInstaller.isInstalled)
        let engine = engine(for: engineKind)
        // Only one engine may be audible at a time.
        if engine !== systemEngine { systemEngine.stop() }
        if engine !== kokoroEngine { kokoroEngine.stop() }

        engine.selectedVoiceIdentifier = settings.voiceIdentifier(for: engineKind)
        engine.speechRate = settings.speechRate
        activeEngine = engine

        do {
            try await engine.speak(text)
            LatencyRecorder.shared.markFirstAudio()
        } catch {
            guard engine !== systemEngine, !Task.isCancelled else { return }
            kokoroEngine.stop()
            systemEngine.selectedVoiceIdentifier = settings.voiceIdentifier(for: .system)
            systemEngine.speechRate = settings.speechRate
            activeEngine = systemEngine
            try? await systemEngine.speak(text)
            LatencyRecorder.shared.markFirstAudio()
        }
    }

    private func engine(for kind: SpeechEngineKind) -> SpeechEngine {
        switch kind {
        case .kokoro: return kokoroEngine
        case .system, .elevenLabs: return systemEngine
        }
    }
}
