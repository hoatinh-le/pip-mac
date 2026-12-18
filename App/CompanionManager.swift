//
//  CompanionManager.swift
//  Pip
//
//  Central state manager for the companion voice mode. Owns the push-to-talk
//  pipeline (dictation manager + global shortcut monitor + overlay) and
//  exposes observable voice state for the panel UI.
//

import AVFoundation
import Combine
import Foundation
import PipCore
import SwiftUI

enum CompanionVoiceState {
    case idle
    case listening
    case processing
    case responding
}

@MainActor
final class CompanionManager: ObservableObject {
    @Published private(set) var voiceState: CompanionVoiceState = .idle
    @Published private(set) var lastTranscript: String?
    @Published private(set) var currentAudioPowerLevel: CGFloat = 0
    @Published private(set) var hasAccessibilityPermission = false
    @Published private(set) var hasScreenRecordingPermission = false
    @Published private(set) var hasMicrophonePermission = false
    @Published private(set) var hasScreenContentPermission = false

    /// Screen location (global AppKit coords) of a detected UI element the
    /// buddy should fly to and point at. Parsed from Claude's response;
    /// observed by BlueCursorView to trigger the flight animation.
    @Published var detectedElementScreenLocation: CGPoint?
    /// The display frame (global AppKit coords) of the screen the detected
    /// element is on, so BlueCursorView knows which screen overlay should animate.
    @Published var detectedElementDisplayFrame: CGRect?
    /// Custom speech bubble text for the pointing animation. When set,
    /// BlueCursorView uses this instead of a random pointer phrase.
    @Published var detectedElementBubbleText: String?

    // MARK: - Onboarding Prompt Bubble

    /// Text streamed character-by-character on the cursor after the onboarding video ends.
    @Published var onboardingPromptText: String = ""
    @Published var onboardingPromptOpacity: Double = 0.0
    @Published var showOnboardingPrompt: Bool = false

    let buddyDictationManager = BuddyDictationManager()
    let globalPushToTalkShortcutMonitor = GlobalPushToTalkShortcutMonitor()
    let overlayWindowManager = OverlayWindowManager()
    // Response text is now displayed inline on the cursor overlay via
    // streamingResponseText, so no separate response overlay manager is needed.

    /// Speaks replies with the engine chosen in Settings > Voice, falling
    /// back to the system voice if that engine is unavailable or fails.
    private let speechOutput = SpeechOutput.shared

    /// The user's own Anthropic key (Keychain) and chosen model (BYOK, M1.3).
    private let providerSettings = ProviderSettings.shared

    /// True while the bubble next to the cursor shows an error (red, #E5484D).
    @Published private(set) var isCursorBubbleError: Bool = false
    private var cursorBubbleHideTask: Task<Void, Never>?

    /// Conversation history so Claude remembers prior exchanges within a session.
    /// Each entry is the user's transcript and Claude's response.
    /// Screen frames start on key-down (M2.2), so they are ready with the transcript.
    private let keyDownCapture = KeyDownCapture(source: OnDemandScreenSource())
    /// Bumped each time Pip takes a screenshot; the buddy plays its capture
    /// glint (scale 1.0 → 1.15 → 1.0, 120 ms) when this changes.
    @Published private(set) var captureFlashCount = 0
    /// True from the first audio of an answer until it has been spoken; the
    /// buddy shows its speaking pulse (glow 8 → 12 pt, 1.2 s loop).
    @Published private(set) var isSpeaking = false
    private var speakingWatchTask: Task<Void, Never>?

    /// A target the buddy will fly to (M3.3), already in AppKit global coordinates.
    struct BuddyTarget: Sendable {
        let location: CGPoint
        let displayFrame: CGRect
        let label: String?
        /// The control it snapped to (M3.4), AppKit global; nil when not snapped.
        var snappedFrame: CGRect? = nil
        /// The real accessibility element, kept for a later "press it" (M9).
        var snappedElement: AXElementReference? = nil
    }
    /// The control the buddy snapped to; the overlay outlines it for 0.6 s.
    @Published private(set) var snappedElementFrame: CGRect?
    /// Releases each [POINT] when its sentence starts playing.
    private var pointScheduler = PointScheduler<BuddyTarget>()
    private var pointPumpTask: Task<Void, Never>?
    private var isAnswerStreamFinished = false

    private var conversationHistory: [(userTranscript: String, assistantResponse: String)] = []

    /// The currently running AI response task, if any. Cancelled when the user
    /// speaks again so a new response can begin immediately.
    private var currentResponseTask: Task<Void, Never>?

    private var shortcutTransitionCancellable: AnyCancellable?
    private var voiceStateCancellable: AnyCancellable?
    private var audioPowerCancellable: AnyCancellable?
    private var accessibilityCheckTimer: Timer?
    private var pendingKeyboardShortcutStartTask: Task<Void, Never>?
    /// Scheduled hide for transient cursor mode — cancelled if the user
    /// speaks again before the delay elapses.
    private var transientHideTask: Task<Void, Never>?

    /// True when all three required permissions (accessibility, screen recording,
    /// microphone) are granted. Used by the panel to show a single "all good" state.
    var allPermissionsGranted: Bool {
        hasAccessibilityPermission && hasScreenRecordingPermission && hasMicrophonePermission && hasScreenContentPermission
    }

    /// Whether the blue cursor overlay is currently visible on screen.
    /// Used by the panel to show accurate status text ("Active" vs "Ready").
    @Published private(set) var isOverlayVisible: Bool = false

    /// User preference for whether the Clicky cursor should be shown.
    /// When toggled off, the overlay is hidden and push-to-talk is disabled.
    /// Persisted to UserDefaults so the choice survives app restarts.
    @Published var isClickyCursorEnabled: Bool = UserDefaults.standard.object(forKey: "isClickyCursorEnabled") == nil
        ? true
        : UserDefaults.standard.bool(forKey: "isClickyCursorEnabled")

    func setClickyCursorEnabled(_ enabled: Bool) {
        isClickyCursorEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "isClickyCursorEnabled")
        transientHideTask?.cancel()
        transientHideTask = nil

        if enabled {
            overlayWindowManager.hasShownOverlayBefore = true
            overlayWindowManager.showOverlay(onScreens: NSScreen.screens, companionManager: self)
            isOverlayVisible = true
        } else {
            overlayWindowManager.hideOverlay()
            isOverlayVisible = false
        }
    }

    /// Whether the user has completed onboarding at least once. Persisted
    /// to UserDefaults so the Start button only appears on first launch.
    var hasCompletedOnboarding: Bool {
        get { UserDefaults.standard.bool(forKey: "hasCompletedOnboarding") }
        set { UserDefaults.standard.set(newValue, forKey: "hasCompletedOnboarding") }
    }

    func start() {
        refreshAllPermissions()
        print("🔑 Pip start — accessibility: \(hasAccessibilityPermission), screen: \(hasScreenRecordingPermission), mic: \(hasMicrophonePermission), screenContent: \(hasScreenContentPermission), onboarded: \(hasCompletedOnboarding)")
        startPermissionPolling()
        bindVoiceStateObservation()
        bindAudioPowerLevel()
        bindShortcutTransitions()
        // Open the TLS connection to api.anthropic.com early (no key is sent).
        AnthropicClient.warmUpConnection()
        SpeechRecognitionSettings.shared.warmUpIfInstalled()
        // Load the on-device voice in the background so the first answer starts fast.
        KokoroModelInstaller.shared.warmUpIfInstalled()
        LatencyHUDController.shared.restoreIfNeeded()

        // If the user already completed onboarding AND all permissions are
        // still granted, show the cursor overlay immediately. If permissions
        // were revoked (e.g. signing change), don't show the cursor — the
        // panel will show the permissions UI instead.
        if hasCompletedOnboarding && allPermissionsGranted && isClickyCursorEnabled {
            overlayWindowManager.hasShownOverlayBefore = true
            overlayWindowManager.showOverlay(onScreens: NSScreen.screens, companionManager: self)
            isOverlayVisible = true
        }
    }

    /// Called by BlueCursorView after the buddy finishes its pointing
    /// animation and returns to cursor-following mode.
    /// Triggers the onboarding sequence — dismisses the panel and restarts
    /// the overlay so the welcome animation and intro video play.
    func triggerOnboarding() {
        // Post notification so the panel manager can dismiss the panel
        NotificationCenter.default.post(name: .clickyDismissPanel, object: nil)

        // Mark onboarding as completed so the Start button won't appear
        // again on future launches — the cursor will auto-show instead
        hasCompletedOnboarding = true

        // Show the overlay for the first time — isFirstAppearance triggers
        // the welcome animation and onboarding video
        overlayWindowManager.showOverlay(onScreens: NSScreen.screens, companionManager: self)
        isOverlayVisible = true
    }

    func clearDetectedElementLocation() {
        detectedElementScreenLocation = nil
        detectedElementDisplayFrame = nil
        detectedElementBubbleText = nil
        snappedElementFrame = nil
    }

    func stop() {
        globalPushToTalkShortcutMonitor.stop()
        buddyDictationManager.cancelCurrentDictation()
        overlayWindowManager.hideOverlay()
        transientHideTask?.cancel()

        currentResponseTask?.cancel()
        currentResponseTask = nil
        shortcutTransitionCancellable?.cancel()
        voiceStateCancellable?.cancel()
        audioPowerCancellable?.cancel()
        accessibilityCheckTimer?.invalidate()
        accessibilityCheckTimer = nil
    }

    func refreshAllPermissions() {
        let previouslyHadAccessibility = hasAccessibilityPermission
        let previouslyHadScreenRecording = hasScreenRecordingPermission
        let previouslyHadMicrophone = hasMicrophonePermission

        let currentlyHasAccessibility = WindowPositionManager.hasAccessibilityPermission()
        hasAccessibilityPermission = currentlyHasAccessibility

        if currentlyHasAccessibility {
            globalPushToTalkShortcutMonitor.start()
        } else {
            globalPushToTalkShortcutMonitor.stop()
        }

        hasScreenRecordingPermission = WindowPositionManager.hasScreenRecordingPermission()

        let micAuthStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        hasMicrophonePermission = micAuthStatus == .authorized

        // Debug: log permission state on changes
        if previouslyHadAccessibility != hasAccessibilityPermission
            || previouslyHadScreenRecording != hasScreenRecordingPermission
            || previouslyHadMicrophone != hasMicrophonePermission {
            print("🔑 Permissions — accessibility: \(hasAccessibilityPermission), screen: \(hasScreenRecordingPermission), mic: \(hasMicrophonePermission), screenContent: \(hasScreenContentPermission)")
        }

        // Screen content permission is persisted — once the user has approved the
        // SCShareableContent picker, we don't need to re-check it.
        if !hasScreenContentPermission {
            hasScreenContentPermission = UserDefaults.standard.bool(forKey: "hasScreenContentPermission")
        }
    }

    /// Triggers the macOS screen content picker by performing a dummy
    /// screenshot capture. Once the user approves, we persist the grant
    /// so they're never asked again during onboarding.
    @Published private(set) var isRequestingScreenContent = false

    func requestScreenContentPermission() {
        guard !isRequestingScreenContent else { return }
        isRequestingScreenContent = true
        Task {
            do {
                // A 0x0 or empty capture means the user denied the prompt.
                let didCapture = try await OnDemandScreenSource.probeScreenContentAccess()
                await MainActor.run {
                    isRequestingScreenContent = false
                    guard didCapture else { return }
                    hasScreenContentPermission = true
                    UserDefaults.standard.set(true, forKey: "hasScreenContentPermission")

                    // If onboarding was already completed, show the cursor overlay now
                    if hasCompletedOnboarding && allPermissionsGranted && !isOverlayVisible && isClickyCursorEnabled {
                        overlayWindowManager.hasShownOverlayBefore = true
                        overlayWindowManager.showOverlay(onScreens: NSScreen.screens, companionManager: self)
                        isOverlayVisible = true
                    }
                }
            } catch {
                print("⚠️ Screen content permission request failed: \(error)")
                await MainActor.run { isRequestingScreenContent = false }
            }
        }
    }

    // MARK: - Private

    /// Triggers the system microphone prompt if the user has never been asked.
    /// Once granted/denied the status sticks and polling picks it up.
    private func promptForMicrophoneIfNotDetermined() {
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined else { return }
        AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
            Task { @MainActor [weak self] in
                self?.hasMicrophonePermission = granted
            }
        }
    }

    /// Polls all permissions frequently so the UI updates live after the
    /// user grants them in System Settings. Screen Recording is the exception —
    /// macOS requires an app restart for that one to take effect.
    private func startPermissionPolling() {
        accessibilityCheckTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshAllPermissions()
            }
        }
    }

    private func bindAudioPowerLevel() {
        audioPowerCancellable = buddyDictationManager.$currentAudioPowerLevel
            .receive(on: DispatchQueue.main)
            .sink { [weak self] powerLevel in
                self?.currentAudioPowerLevel = powerLevel
            }
    }

    private func bindVoiceStateObservation() {
        voiceStateCancellable = buddyDictationManager.$isRecordingFromKeyboardShortcut
            .combineLatest(
                buddyDictationManager.$isFinalizingTranscript,
                buddyDictationManager.$isPreparingToRecord
            )
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isRecording, isFinalizing, isPreparing in
                guard let self else { return }
                // Don't override .responding — the AI response pipeline
                // manages that state directly until streaming finishes.
                guard self.voiceState != .responding else { return }

                if isFinalizing {
                    self.voiceState = .processing
                } else if isRecording {
                    self.voiceState = .listening
                } else if isPreparing {
                    self.voiceState = .processing
                } else {
                    self.voiceState = .idle
                    // If the user pressed and released the hotkey without
                    // saying anything, no response task runs — schedule the
                    // transient hide here so the overlay doesn't get stuck.
                    // Only do this when no response is in flight, otherwise
                    // the brief idle gap between recording and processing
                    // would prematurely hide the overlay.
                    if self.currentResponseTask == nil {
                        self.scheduleTransientHideIfNeeded()
                    }
                }
            }
    }

    private func bindShortcutTransitions() {
        shortcutTransitionCancellable = globalPushToTalkShortcutMonitor
            .shortcutTransitionPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] transition in
                self?.handleShortcutTransition(transition)
            }
    }

    private func handleShortcutTransition(_ transition: BuddyPushToTalkShortcut.ShortcutTransition) {
        switch transition {
        case .pressed:
            guard !buddyDictationManager.isDictationInProgress else { return }

            // Cancel any pending transient hide so the overlay stays visible
            transientHideTask?.cancel()
            transientHideTask = nil

            // If the cursor is hidden, bring it back transiently for this interaction
            if !isClickyCursorEnabled && !isOverlayVisible {
                overlayWindowManager.hasShownOverlayBefore = true
                overlayWindowManager.showOverlay(onScreens: NSScreen.screens, companionManager: self)
                isOverlayVisible = true
            }

            // Dismiss the menu bar panel so it doesn't cover the screen
            NotificationCenter.default.post(name: .clickyDismissPanel, object: nil)

            // Cancel any in-progress response and TTS from a previous utterance
            currentResponseTask?.cancel()
            speechOutput.stopPlayback()
            cancelPointPump()
            clearDetectedElementLocation()

            // Warm up the connection while the user is still talking, so the
            // request starts faster on key-up.
            let localProviderSettings = LocalProviderSettings.shared
            if localProviderSettings.useLocalProvider {
                // Load the local model while the user is still talking.
                localProviderSettings.makeClient().warmUp(modelID: localProviderSettings.selectedModelID)
            } else {
                AnthropicClient.warmUpConnection()
            }

            // BYOK: without a key there is nothing to ask, so say so instead of
            // recording (M1.4). Checked before the prompt dismissal below, which
            // would otherwise hide this bubble again.
            // On-Mac speech recognition is the default; the first time, fetch
            // the Whisper model (Apple Speech covers this one question).
            let speechRecognition = SpeechRecognitionSettings.shared
            if speechRecognition.engine == .onThisMac && !speechRecognition.isModelInstalled {
                switch speechRecognition.modelState {
                case .notInstalled, .failed: speechRecognition.installSelectedModel()
                default: break
                }
                showCursorBubble("downloading my ears… one sec", isError: false)
            }

            if !ProviderRegistry.shared.canAnswer {
                let hint = LocalProviderSettings.shared.useLocalProvider ? PipError.localModelMissing : PipError.missingKey
                showCursorBubble(hint.userFacingLine, isError: false)
                return
            }

            // Dismiss the onboarding prompt if it's showing
            if showOnboardingPrompt {
                withAnimation(.easeOut(duration: 0.3)) {
                    onboardingPromptOpacity = 0.0
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    self.showOnboardingPrompt = false
                    self.onboardingPromptText = ""
                }
            }
    


            // Look at the screen now, while the user talks (M2.2).
            let keyDownCapture = keyDownCapture
            Task { await keyDownCapture.keyDown() }
            captureFlashCount += 1

            pendingKeyboardShortcutStartTask?.cancel()
            pendingKeyboardShortcutStartTask = Task {
                await buddyDictationManager.startPushToTalkFromKeyboardShortcut(
                    currentDraftText: "",
                    updateDraftText: { _ in
                        // Partial transcripts are hidden (waveform-only UI)
                    },
                    submitDraftText: { [weak self] finalTranscript in
                        self?.lastTranscript = finalTranscript
                        print("🗣️ Companion received transcript: \(finalTranscript)")
                        self?.sendTranscriptToClaudeWithScreenshot(transcript: finalTranscript)
                    }
                )
            }
        case .released:
            // Cancel the pending start task in case the user released the shortcut
            // before the async startPushToTalk had a chance to begin recording.
            // Without this, a quick press-and-release drops the release event and
            // leaves the waveform overlay stuck on screen indefinitely.
            pendingKeyboardShortcutStartTask?.cancel()
            pendingKeyboardShortcutStartTask = nil
            LatencyRecorder.shared.markKeyUp()
            buddyDictationManager.stopPushToTalkFromKeyboardShortcut()
        case .none:
            break
        }
    }

    // MARK: - AI Response Pipeline

    /// Captures a screenshot, sends it along with the transcript to Claude
    /// (directly, with the user's own key), and speaks the response with the
    /// system voice. The cursor shows the spinner until speech starts.
    /// Claude's response may include a [POINT:x,y:label] tag which triggers
    /// the buddy to fly to that element on screen.
    private func sendTranscriptToClaudeWithScreenshot(transcript: String) {
        cancelPointPump()
        currentResponseTask?.cancel()
        speechOutput.stopPlayback()

        LatencyRecorder.shared.markTranscriptReady()
        currentResponseTask = Task {
            // Stay in processing (spinner) state — no streaming text displayed
            voiceState = .processing

            do {
                // Capture all connected screens so the AI has full context
                // Usually the frames taken on key-down; re-captured if the key
                // was held for more than 10 s.
                let screenCaptures = try await keyDownCapture.framesForQuestion()

                guard !Task.isCancelled else { return }

                // Build image labels with the actual screenshot pixel dimensions
                // so Claude's coordinate space matches the image it sees. We
                // scale from screenshot pixels to display points ourselves.
                let labeledImages = screenCaptures.map { capture in
                    let dimensionInfo = " (image dimensions: \(capture.screenshotWidthInPixels)x\(capture.screenshotHeightInPixels) pixels)"
                    return (data: capture.imageData, label: capture.label + dimensionInfo)
                }

                // The provider + model chosen in Settings (Anthropic with the
                // user's key, or a local server), via one interface (M2.1).
                let activeChat = try ProviderRegistry.shared.activeChat()

                // Pointing precision (M3.5): local models get numbered marks on
                // the cursor screen; Claude gets snapping. See PointingSettings.
                let precision = PointingSettings.shared.precision.resolved(for: activeChat.provider.kind)
                var promptImages = labeledImages
                var setOfMarks: SetOfMarks?
                var markElements: [AXUIElement] = []
                if precision == .marks, !screenCaptures.isEmpty {
                    let markedIndex = screenCaptures.firstIndex(where: \.isCursorScreen) ?? 0
                    let inspection = AXInspector.inspectFrontmostApp()
                    let marks = SetOfMarksBuilder.build(
                        candidates: inspection.candidates, display: screenCaptures[markedIndex].capturedDisplay, screenNumber: markedIndex + 1)
                    if !marks.marks.isEmpty, let markedImage = MarkRenderer.draw(marks, on: screenCaptures[markedIndex].imageData) {
                        setOfMarks = marks
                        markElements = inspection.elements
                        promptImages[markedIndex] = (data: markedImage, label: promptImages[markedIndex].label + " (with numbered marks)")
                        print("🔢 Set-of-marks: \(marks.marks.count) marks on screen \(markedIndex + 1)")
                    }
                }
                let finalMarks = setOfMarks
                let finalMarkElements = markElements
                let questionText = finalMarks.map { transcript + "\n\nmarks on screen \($0.screenNumber):\n" + $0.textList } ?? transcript
                LatencyRecorder.shared.markRequestStarted(provider: ProviderRegistry.shared.activeDescription)
                // Speak each sentence as soon as it has streamed in (M2.5).
                let speechOutput = self.speechOutput
                // Points fly as their sentence is spoken (M3.3).
                let displays = screenCaptures.map(\.capturedDisplay)
                let displayFrames = screenCaptures.map(\.displayFrame)
                let coordinateConvention = activeChat.coordinateConvention
                startPointPump()
                speechOutput.beginAnswer(
                    onFirstAudio: { [weak self] in
                        guard let self else { return }
                        if self.voiceState == .processing { self.voiceState = .responding }
                        self.startSpeakingPulse()
                    },
                    onSentenceStarted: { [weak self] sentenceIndex in
                        self?.pointScheduler.sentenceStarted(sentenceIndex)
                    },
                    onPoint: { [weak self] tag, sentenceIndex in
                        guard let self else { return }
                        // [POINT:#17]: the marked element's exact frame (M3.5).
                        if case .mark(let number) = tag.target {
                            guard let finalMarks, let mark = finalMarks.mark(number: number) else { return }
                            let frame = mark.candidate.frame
                            print("🎯 Mark #\(number) for sentence \(sentenceIndex) → \"\(mark.candidate.label)\"")
                            self.pointScheduler.add(BuddyTarget(
                                location: CGPoint(x: frame.x + frame.width / 2, y: frame.y + frame.height / 2),
                                displayFrame: displayFrames[finalMarks.screenNumber - 1], label: tag.label ?? mark.candidate.label,
                                snappedFrame: CGRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height),
                                snappedElement: AXElementReference(element: finalMarkElements[mark.candidate.elementIndex])),
                                sentenceIndex: sentenceIndex)
                            return
                        }
                        guard case .coordinate(let x, let y) = tag.target else { return }
                        // A screen number that was not captured falls back to the cursor screen.
                        guard let mapped = CoordinateMapper.map(x: x, y: y, convention: coordinateConvention, screenNumber: tag.screenNumber, displays: displays)
                            ?? CoordinateMapper.map(x: x, y: y, convention: coordinateConvention, screenNumber: nil, displays: displays) else { return }
                        print("🎯 Point for sentence \(sentenceIndex): (\(Int(x)), \(Int(y))) → \"\(tag.label ?? "element")\"")
                        var target = BuddyTarget(location: CGPoint(x: mapped.x, y: mapped.y), displayFrame: displayFrames[mapped.displayIndex], label: tag.label)
                        // Land on the real control, not 20 pt beside it (M3.4). Raw skips this.
                        let inspection = precision == .raw
                            ? AXInspector.Inspection(candidates: [], elements: [])
                            : AXInspector.inspect(aroundAppKitPoint: target.location)
                        if let snap = Snapper.snap(x: mapped.x, y: mapped.y, modelLabel: tag.label, candidates: inspection.candidates) {
                            let frame = snap.candidate.frame
                            target = BuddyTarget(
                                location: CGPoint(x: snap.x, y: snap.y), displayFrame: target.displayFrame, label: tag.label,
                                snappedFrame: CGRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height),
                                snappedElement: AXElementReference(element: inspection.elements[snap.candidate.elementIndex]))
                            print("🧲 Snapped to \"\(snap.candidate.label)\" (\(snap.candidate.role), score \(String(format: "%.2f", snap.score)))")
                        }
                        self.pointScheduler.add(target, sentenceIndex: sentenceIndex)
                    }
                )
                let fullResponseText = try await activeChat.provider.streamReply(
                    VisionChatRequest(
                        model: activeChat.modelID,
                        // Editable prompt file: Packages/PipCore/Sources/PipCore/Resources/prompts/voice-system.md
                        systemPrompt: try PromptBuilder.voiceSystemPrompt(screenCount: screenCaptures.count, markedScreen: finalMarks?.screenNumber),
                        history: conversationHistory.map { entry in
                            ConversationTurn(userText: entry.userTranscript, assistantText: entry.assistantResponse)
                        },
                        images: promptImages.map { image in
                            LabeledImage(data: image.data, label: image.label)
                        },
                        userText: questionText
                    ),
                    onTextChunk: { textSoFar in
                        // No streaming text display; the spinner stays until speech starts.
                        await LatencyRecorder.shared.markFirstToken()
                        await speechOutput.answerTextDidUpdate(textSoFar)
                    }
                )

                guard !Task.isCancelled else { return }

                // Say what is left; the points were scheduled while streaming.
                speechOutput.finishAnswer(fullResponseText)
                isAnswerStreamFinished = true
                let spokenText = speechOutput.answerSpokenText

                // Save this exchange to conversation history (with the point tag
                // stripped so it doesn't confuse future context)
                conversationHistory.append((
                    userTranscript: transcript,
                    assistantResponse: spokenText
                ))

                // Keep only the last 10 exchanges to avoid unbounded context growth
                if conversationHistory.count > 10 {
                    conversationHistory.removeFirst(conversationHistory.count - 10)
                }

                print("🧠 Conversation history: \(conversationHistory.count) exchanges")


                // Play the response via TTS. Keep the spinner (processing state)
                // until the audio actually starts playing, then switch to responding.
            } catch is CancellationError {
                // User spoke again — response was interrupted
                LatencyRecorder.shared.markTurnAbandoned()
                cancelPointPump()
            } catch {
                LatencyRecorder.shared.markTurnAbandoned()
                cancelPointPump()
                // Drop the half-spoken answer; the error line is said instead.
                speechOutput.stopPlayback()
                // PipError never contains the key, so it is safe to log.
                let pipError = PipError.from(error)
                print("⚠️ Companion response error: \(pipError)")
                if pipError == .keyRejected {
                    providerSettings.noteAnthropicKeyRejected()
                }
                presentError(pipError)
            }

            if !Task.isCancelled {
                voiceState = .idle
                scheduleTransientHideIfNeeded()
            }
        }
    }

    /// Flies the buddy to each scheduled point at the right moment (M3.3).
    /// When speech has ended, any points still waiting are shown in order.
    private func startPointPump() {
        pointPumpTask?.cancel()
        pointScheduler = PointScheduler<BuddyTarget>()
        isAnswerStreamFinished = false
        pointPumpTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                if self.isAnswerStreamFinished && !self.speechOutput.isPlaying {
                    self.pointScheduler.releaseAll()
                }
                if let target = self.pointScheduler.nextPoint(now: Date()) {
                    self.flyBuddy(to: target)
                }
                if self.isAnswerStreamFinished && !self.speechOutput.isPlaying && !self.pointScheduler.hasPendingPoints {
                    return
                }
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
        }
    }

    private func cancelPointPump() {
        pointPumpTask?.cancel()
        pointPumpTask = nil
        pointScheduler = PointScheduler<BuddyTarget>()
    }

    private func flyBuddy(to target: BuddyTarget) {
        // The spinner hides the triangle; make sure it is visible to fly.
        if voiceState == .processing { voiceState = .idle }
        detectedElementBubbleText = target.label
        snappedElementFrame = target.snappedFrame
        detectedElementDisplayFrame = target.displayFrame
        detectedElementScreenLocation = target.location
    }

    /// isSpeaking stays true while the answer is audible (M2.5).
    private func startSpeakingPulse() {
        isSpeaking = true
        speakingWatchTask?.cancel()
        speakingWatchTask = Task { [weak self] in
            while let self, !Task.isCancelled, self.speechOutput.isPlaying {
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
            guard !Task.isCancelled else { return }
            self?.isSpeaking = false
        }
    }

    /// If the cursor is in transient mode (user toggled "Show Pip" off),
    /// waits for TTS playback and any pointing animation to finish, then
    /// fades out the overlay after a 1-second pause. Cancelled automatically
    /// if the user starts another push-to-talk interaction.
    private func scheduleTransientHideIfNeeded() {
        guard !isClickyCursorEnabled && isOverlayVisible else { return }

        transientHideTask?.cancel()
        transientHideTask = Task {
            // Wait for TTS audio to finish playing
            while speechOutput.isPlaying {
                try? await Task.sleep(nanoseconds: 200_000_000)
                guard !Task.isCancelled else { return }
            }

            // Wait for pointing animation to finish (location is cleared
            // when the buddy flies back to the cursor)
            while detectedElementScreenLocation != nil {
                try? await Task.sleep(nanoseconds: 200_000_000)
                guard !Task.isCancelled else { return }
            }

            // Pause 1s after everything finishes, then fade out
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            overlayWindowManager.fadeOutAndHideOverlay()
            isOverlayVisible = false
        }
    }

    // MARK: - Errors and the cursor bubble

    /// Tells the user what went wrong (M1.5): the line appears in a bubble next
    /// to the cursor (red for real errors) and is spoken with the system voice.
    func presentError(_ pipError: PipError) {
        showCursorBubble(pipError.userFacingLine, isError: pipError.isShownAsError)
        speechOutput.speakText(pipError.userFacingLine)
    }

    /// Shows a short message in the bubble next to the cursor, then fades it out.
    func showCursorBubble(_ text: String, isError: Bool, visibleForSeconds: Double = 4) {
        showOverlayTransientlyIfNeeded()
        cursorBubbleHideTask?.cancel()
        isCursorBubbleError = isError
        onboardingPromptText = text
        showOnboardingPrompt = true
        withAnimation(.easeIn(duration: 0.2)) {
            onboardingPromptOpacity = 1.0
        }

        cursorBubbleHideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(visibleForSeconds))
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) {
                self.onboardingPromptOpacity = 0.0
            }
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            self.showOnboardingPrompt = false
            self.onboardingPromptText = ""
            self.isCursorBubbleError = false
            self.scheduleTransientHideIfNeeded()
        }
    }

    /// Makes the cursor overlay visible for a moment if it is hidden.
    private func showOverlayTransientlyIfNeeded() {
        guard !isOverlayVisible else { return }
        overlayWindowManager.hasShownOverlayBefore = true
        overlayWindowManager.showOverlay(onScreens: NSScreen.screens, companionManager: self)
        isOverlayVisible = true
    }

    // MARK: - Point Tag Parsing

    /// Result of parsing a [POINT:...] tag from Claude's response.
    struct PointingParseResult {
        /// The response text with the [POINT:...] tag removed — this is what gets spoken.
        let spokenText: String
        /// The parsed pixel coordinate, or nil if Claude said "none" or no tag was found.
        let coordinate: CGPoint?
        /// Short label describing the element (e.g. "run button"), or "none".
        let elementLabel: String?
        /// Which screen the coordinate refers to (1-based), or nil to default to cursor screen.
        let screenNumber: Int?
    }

    /// Parses a [POINT:x,y:label:screenN] or [POINT:none] tag from the end of Claude's response.
    /// The parsing itself lives in PipCore (PointTagParser) so it is unit-tested on macOS and Linux.
    static func parsePointingCoordinates(from responseText: String) -> PointingParseResult {
        let parseResult = PointTagParser.parse(responseText)
        return PointingParseResult(
            spokenText: parseResult.spokenText,
            coordinate: parseResult.coordinate.map { CGPoint(x: $0.x, y: $0.y) },
            elementLabel: parseResult.elementLabel,
            screenNumber: parseResult.screenNumber
        )
    }

    // MARK: - Onboarding Prompt

    /// Streams "press control + option and introduce yourself" into the bubble
    /// next to the cursor. Called by BlueCursorView after the welcome animation.
    func startOnboardingPromptStream() {
        let message = "press control + option and introduce yourself"
        onboardingPromptText = ""
        showOnboardingPrompt = true
        onboardingPromptOpacity = 0.0

        withAnimation(.easeIn(duration: 0.4)) {
            onboardingPromptOpacity = 1.0
        }

        var currentIndex = 0
        Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { timer in
            guard currentIndex < message.count else {
                timer.invalidate()
                // Auto-dismiss after 10 seconds
                DispatchQueue.main.asyncAfter(deadline: .now() + 10.0) {
                    guard self.showOnboardingPrompt else { return }
                    withAnimation(.easeOut(duration: 0.3)) {
                        self.onboardingPromptOpacity = 0.0
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        self.showOnboardingPrompt = false
                        self.onboardingPromptText = ""
                    }
                }
                return
            }
            let index = message.index(message.startIndex, offsetBy: currentIndex)
            self.onboardingPromptText.append(message[index])
            currentIndex += 1
        }
    }


}
