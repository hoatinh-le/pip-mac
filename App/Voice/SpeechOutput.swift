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

    // MARK: - Speaking an answer while it streams in (M2.5)

    private var sentenceSplitter = SentenceSplitter()
    /// Sentences waiting for the engine, spoken strictly in order.
    private var answerQueue: [String] = []
    private var answerTask: Task<Void, Never>?
    private var isAnswerOpen = false
    private var isAnswerComplete = false
    private var answerEngine: SpeechEngine?
    private var onFirstAudio: (() -> Void)?

    /// A new answer starts: stops anything playing. onFirstAudio runs once,
    /// when the answer's first words are about to be heard.
    func beginAnswer(onFirstAudio: @escaping () -> Void) {
        stopPlayback()
        sentenceSplitter = SentenceSplitter()
        answerQueue = []
        isAnswerOpen = true
        isAnswerComplete = false
        self.onFirstAudio = onFirstAudio
        let settings = VoiceSettings.shared
        let engineKind = SpeechEngineDefaults.effectiveEngine(
            selected: settings.selectedEngine, kokoroInstalled: kokoroInstaller.isInstalled)
        let engine = engine(for: engineKind)
        engine.selectedVoiceIdentifier = settings.voiceIdentifier(for: engineKind)
        engine.speechRate = settings.speechRate
        answerEngine = engine
        activeEngine = engine
    }

    /// The answer text so far: speaks every newly completed sentence.
    func answerTextDidUpdate(_ textSoFar: String) {
        guard isAnswerOpen, !isAnswerComplete else { return }
        let sentences = sentenceSplitter.newSentences(in: textSoFar)
        guard !sentences.isEmpty else { return }
        answerQueue += sentences
        drainAnswerQueue()
    }

    /// The whole answer is in (finalSpokenText has the [POINT] tag removed):
    /// speaks what is left.
    func finishAnswer(_ finalSpokenText: String) {
        guard isAnswerOpen, !isAnswerComplete else { return }
        isAnswerComplete = true
        let remainder = sentenceSplitter.remainder(of: finalSpokenText)
        if !remainder.isEmpty { answerQueue.append(remainder) }
        drainAnswerQueue()
    }

    private func drainAnswerQueue() {
        guard answerTask == nil else { return }
        answerTask = Task { [weak self] in
            while let self, !Task.isCancelled, !self.answerQueue.isEmpty {
                let sentence = self.answerQueue.removeFirst()
                await self.enqueueAnswerSentence(sentence)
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

    private func enqueueAnswerSentence(_ sentence: String) async {
        guard let engine = answerEngine else { return }
        do {
            try await engine.enqueue(sentence)
        } catch {
            guard !Task.isCancelled, engine !== systemEngine else { return }
            // Kokoro failed (e.g. model missing): the system voice says the rest.
            kokoroEngine.stop()
            let settings = VoiceSettings.shared
            systemEngine.selectedVoiceIdentifier = settings.voiceIdentifier(for: .system)
            systemEngine.speechRate = settings.speechRate
            answerEngine = systemEngine
            activeEngine = systemEngine
            try? await systemEngine.enqueue(sentence)
        }
        if let onFirstAudio, !Task.isCancelled {
            self.onFirstAudio = nil
            LatencyRecorder.shared.markFirstAudio()
            onFirstAudio()
        }
    }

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
