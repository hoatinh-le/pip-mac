//
//  KokoroModelInstaller.swift
//  Pip
//
//  Downloads and loads the Kokoro-82M Core ML models (via FluidAudio) on
//  request from Settings › Voice. Nothing downloads at launch. Models live in
//  ~/Library/Application Support/Pip/Models (not FluidAudio's ~/.cache
//  default), so "Remove" in Settings deletes everything Pip fetched.
//

import Combine
import FluidAudio
import Foundation
import PipCore

@MainActor
final class KokoroModelInstaller: ObservableObject {
    static let shared = KokoroModelInstaller()

    enum State: Equatable {
        case notInstalled
        case downloading(MonotonicProgress)
        case loading
        case ready
        case failed(String)
    }

    /// Shown on the Download button. Measured: the English Kokoro models,
    /// G2P assets and the default voice come to about 145 MB on disk.
    static let approximateDownloadSizeText = "≈145 MB"

    @Published private(set) var state: State

    /// True when the models are on disk (they may still need loading this launch).
    var isInstalled: Bool {
        switch state {
        case .ready, .loading: return true
        default: return FileManager.default.fileExists(atPath: Self.installedMarkerURL.path)
        }
    }

    private var installTask: Task<Void, Never>?
    private var loadedManager: KokoroAneManager?
    private var loadingTask: Task<KokoroAneManager, Error>?

    static var modelsDirectory: URL {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return applicationSupport.appendingPathComponent("Pip/Models", isDirectory: true)
    }

    /// Written after a complete download + successful load, so a half-finished
    /// download is never mistaken for an installed engine.
    private static var installedMarkerURL: URL {
        modelsDirectory.appendingPathComponent(".pip-kokoro-installed")
    }

    init() {
        state = FileManager.default.fileExists(atPath: Self.installedMarkerURL.path) ? .ready : .notInstalled
    }

    // MARK: - Install / cancel / remove

    func install() {
        guard installTask == nil else { return }
        state = .downloading(MonotonicProgress())
        installTask = Task { [weak self] in
            do {
                try FileManager.default.createDirectory(at: Self.modelsDirectory, withIntermediateDirectories: true)
                try await KokoroAneResourceDownloader.ensureModels(variant: .english, directory: Self.modelsDirectory) { downloadProgress in
                    let fraction = downloadProgress.fractionCompleted
                    Task { @MainActor in self?.noteDownloadProgress(fraction) }
                }
                try Task.checkCancellation()
                await MainActor.run { self?.state = .loading }
                _ = try await self?.loadedManagerLoadingIfNeeded()
                try Data().write(to: Self.installedMarkerURL)
                await MainActor.run {
                    self?.state = .ready
                    VoiceSettings.shared.applyKokoroInstalledDefault()
                }
            } catch is CancellationError {
                await MainActor.run { self?.state = .notInstalled }
            } catch {
                await MainActor.run { self?.state = .failed(Self.userFacingMessage(for: error)) }
            }
            await MainActor.run { self?.installTask = nil }
        }
    }

    func cancelInstall() {
        installTask?.cancel()
    }

    func remove() {
        installTask?.cancel()
        installTask = nil
        loadingTask?.cancel()
        loadingTask = nil
        loadedManager = nil
        try? FileManager.default.removeItem(at: Self.modelsDirectory)
        state = .notInstalled
        VoiceSettings.shared.kokoroWasRemoved()
    }

    private func noteDownloadProgress(_ fraction: Double) {
        guard case .downloading(var progress) = state else { return }
        progress.update(fraction)
        state = .downloading(progress)
    }

    // MARK: - The loaded model

    /// The loaded Kokoro manager, loading it the first time (about a second
    /// from disk). Throws when the models are not installed.
    func loadedManagerLoadingIfNeeded() async throws -> KokoroAneManager {
        if let loadedManager { return loadedManager }
        if let loadingTask { return try await loadingTask.value }
        let task = Task { () throws -> KokoroAneManager in
            let manager = KokoroAneManager(variant: .english, directory: Self.modelsDirectory)
            try await manager.initialize()
            // The first synthesis after loading is slow (~3 s, Core ML
            // specialises the graphs); later ones take ~0.2 s. Pay it here,
            // in the background, instead of on the user's first answer.
            _ = try? await manager.synthesize(text: "Hi.")
            return manager
        }
        loadingTask = task
        do {
            let manager = try await task.value
            loadedManager = manager
            loadingTask = nil
            return manager
        } catch {
            loadingTask = nil
            throw error
        }
    }

    /// Loads the model in the background at launch when it is installed, so the
    /// first answer does not pay the load time.
    func warmUpIfInstalled() {
        guard isInstalled, loadedManager == nil else { return }
        Task { _ = try? await loadedManagerLoadingIfNeeded() }
    }

    private static func userFacingMessage(for error: Error) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost: return "No internet. Try again when you're online."
            case .timedOut: return "The download took too long. Try again."
            default: break
            }
        }
        return "Download failed. Try again."
    }
}
