//
//  SpeechRecognitionSettings.swift
//  Pip
//
//  Speech-to-text choice (M2.4) and the Whisper model on this Mac:
//  download on request (or on first use), load, remove. Models live in
//  ~/Library/Application Support/Pip/WhisperModels.
//

import Combine
import Foundation
import PipCore
import WhisperKit

@MainActor
final class SpeechRecognitionSettings: ObservableObject {
    static let shared = SpeechRecognitionSettings()

    enum ModelState: Equatable {
        case notInstalled
        case downloading(MonotonicProgress)
        case loading
        case ready
        case failed(String)
    }

    private static let engineKey = "speechRecognition.engine"
    private static let modelKey = "speechRecognition.whisperModel"

    @Published var engine: SpeechRecognitionEngine {
        didSet { userDefaults.set(engine.rawValue, forKey: Self.engineKey) }
    }
    @Published var whisperModel: WhisperModelChoice {
        didSet {
            userDefaults.set(whisperModel.rawValue, forKey: Self.modelKey)
            if oldValue != whisperModel { loadedKit = nil; refreshState() }
        }
    }
    @Published private(set) var modelState: ModelState = .notInstalled

    private let userDefaults: UserDefaults
    private var installTask: Task<Void, Never>?
    private var loadedKit: WhisperKit?
    private var loadingTask: Task<WhisperKit, Error>?

    static var modelsBaseDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Pip/WhisperModels", isDirectory: true)
    }

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.engine = userDefaults.string(forKey: Self.engineKey).flatMap(SpeechRecognitionEngine.init(rawValue:)) ?? .onThisMac
        self.whisperModel = userDefaults.string(forKey: Self.modelKey).flatMap(WhisperModelChoice.init(rawValue:)) ?? .base
        refreshState()
    }

    /// Where WhisperKit puts a variant under our base directory.
    private func modelFolder(for model: WhisperModelChoice) -> URL {
        Self.modelsBaseDirectory
            .appendingPathComponent("models/argmaxinc/whisperkit-coreml/openai_whisper-\(model.whisperKitVariant)", isDirectory: true)
    }

    private func installedMarker(for model: WhisperModelChoice) -> URL {
        modelFolder(for: model).appendingPathComponent(".pip-installed")
    }

    var isModelInstalled: Bool {
        FileManager.default.fileExists(atPath: installedMarker(for: whisperModel).path)
    }

    /// True when the next push-to-talk can use Whisper.
    var usesWhisperNow: Bool { engine == .onThisMac && isModelInstalled }

    private func refreshState() {
        guard installTask == nil else { return }
        modelState = isModelInstalled ? .ready : .notInstalled
    }

    // MARK: - Install / cancel / remove

    func installSelectedModel() {
        guard installTask == nil else { return }
        let model = whisperModel
        modelState = .downloading(MonotonicProgress())
        installTask = Task { [weak self] in
            do {
                try FileManager.default.createDirectory(at: Self.modelsBaseDirectory, withIntermediateDirectories: true)
                let folder = try await WhisperKit.download(variant: model.whisperKitVariant, downloadBase: Self.modelsBaseDirectory) { progress in
                    let fraction = progress.fractionCompleted
                    Task { @MainActor in self?.noteProgress(fraction) }
                }
                try Task.checkCancellation()
                await MainActor.run { self?.modelState = .loading }
                _ = try await self?.loadKit(folder: folder)
                try Data().write(to: folder.appendingPathComponent(".pip-installed"))
                await MainActor.run { self?.modelState = .ready }
            } catch is CancellationError {
                await MainActor.run { self?.modelState = .notInstalled }
            } catch {
                await MainActor.run { self?.modelState = .failed("Download failed. Check your internet and try again.") }
            }
            await MainActor.run { self?.installTask = nil }
        }
    }

    func cancelInstall() { installTask?.cancel() }

    func removeSelectedModel() {
        installTask?.cancel()
        installTask = nil
        loadedKit = nil
        loadingTask = nil
        try? FileManager.default.removeItem(at: modelFolder(for: whisperModel))
        modelState = .notInstalled
    }

    private func noteProgress(_ fraction: Double) {
        guard case .downloading(var progress) = modelState else { return }
        progress.update(fraction)
        modelState = .downloading(progress)
    }

    // MARK: - The loaded model

    func loadedKitLoadingIfNeeded() async throws -> WhisperKit {
        if let loadedKit { return loadedKit }
        return try await loadKit(folder: modelFolder(for: whisperModel))
    }

    private func loadKit(folder: URL) async throws -> WhisperKit {
        if let loadingTask { return try await loadingTask.value }
        let task = Task { () throws -> WhisperKit in
            try await WhisperKit(WhisperKitConfig(
                modelFolder: folder.path, verbose: false, logLevel: .none, prewarm: true, load: true, download: false))
        }
        loadingTask = task
        defer { loadingTask = nil }
        let kit = try await task.value
        loadedKit = kit
        return kit
    }

    /// Transcribes an audio file (tests and debugging).
    func transcribeFile(at url: URL) async throws -> String {
        let kit = try await loadedKitLoadingIfNeeded()
        let samples = try AudioProcessor.loadAudioAsFloatArray(fromPath: url.path)
        let results = try await kit.transcribe(audioArray: samples)
        return TranscriptCleanup.spokenText(results.map(\.text).joined(separator: " "))
    }

    /// Loads the installed model in the background at launch (~10 s the
    /// first time while Core ML compiles), so the first question is fast.
    func warmUpIfInstalled() {
        guard usesWhisperNow, loadedKit == nil else { return }
        Task { _ = try? await loadedKitLoadingIfNeeded() }
    }
}
