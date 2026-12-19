# Pip architecture and file map

The detailed reference that used to live in `AGENTS.md` (moved here so `AGENTS.md` stays short enough for every AI
tool to read in full). Read it before changing architecture, voice, pointing, the design system or the panel.

## Current state

**Status (M1):** Pip calls `https://api.anthropic.com/v1/messages` directly (streaming) with the user's own key from the Keychain (`App/Security/KeychainStore.swift`, service `io.github.hoatinh-le.pip.apikey`), via `PipCore.AnthropicClient`. Settings window: `App/Settings/` (Providers & Keys, Voice, Debug › Simulate error, About). Speech-to-text: Apple Speech (`VoiceTranscriptionProvider = apple`). Voice output is a pluggable `SpeechEngine` layer in `App/Voice/` (M1.7): `.system` (AVSpeechSynthesizer) ships now; `.kokoro` (on-device, via FluidAudio) is declared but reports itself unavailable until part 2. `SpeechOutput` coordinates engine choice and falls back to `.system` if the selected engine is unavailable or throws, so error lines are always audible. Errors: `PipCore.PipError` → red bubble + spoken line. The AssemblyAI/OpenAI/ElevenLabs clients are unused leftovers until M2.

**PipCore** (`Packages/PipCore`, pure Swift, tested on macOS + Linux with `swift test --package-path Packages/PipCore`): PointTagParser, KeyMask, KeyState, PipError, AnthropicAPI/AnthropicClient, SSEParser, PromptBuilder, SpeechEngineKind/SpeechRateMapping/VoiceRanking (Voice). Prompts are Markdown files in `Packages/PipCore/Sources/PipCore/Resources/prompts/` (see `prompts/README.md`).

**Design system (HeyClicky look, step 1):** the spec is `docs/ui-spec.md`. Pip's tokens and small components live in `App/DesignSystem+Pip.swift` (colours such as `DS.Colors.notch`, `card`, `pillWhite`, island colours; `DS.Colors.buddy` = the user's cursor colour; `PipType`, `PipRadius`, `PipLayout`; `PrimaryPillButtonStyle`, `SecondaryPillButtonStyle`, `KeycapChip`, `CloseCircleButton`, `StatusDot`, `SectionLabel`, `SpeedPills`, `ReplyCard`). The buddy colour is stored as hex under `BuddyPalette.storageKey` (PipCore `BuddyPalette`). The panel (`CompanionPanelView`) is 440 pt, black, Home/Settings tabs. `PipTests/PanelSnapshotTests` renders it to `$PIP_SNAPSHOT_DIR/ui-panel.png` for review (run with `TEST_RUNNER_PIP_SNAPSHOT_DIR=/tmp`).

**Voice (Settings › Voice):** `App/Voice/`: `SpeechOutput` speaks with the engine chosen in `VoiceSettings` and falls back to `SystemSpeechEngine` on any failure. `KokoroSpeechEngine` runs Kokoro-82M on-device via FluidAudio 0.18.7 (`KokoroAneManager`, legacy runtime, macOS 14+); `KokoroModelInstaller` downloads the models only when the user clicks Download, into `~/Library/Application Support/Pip/Models` (~145 MB), loads and warms them up (the first synthesis after loading is ~3 s, later ones ~0.2 s), and makes Kokoro the default unless the user picked an engine. PipCore: `SpeechEngineKind` (+ ElevenLabs "coming soon"), `SpeechEngineDefaults`, `KokoroVoiceCatalog`, `SpeechChunker` (first sentence alone), `MonotonicProgress`. `PipTests/KokoroEngineTests` is an opt-in end-to-end test with the real model (`TEST_RUNNER_PIP_KOKORO_E2E=1`).

## Architecture

- **App Type**: Menu bar-only (`LSUIElement=true`), no dock icon or main window
- **Framework**: SwiftUI (macOS native) with AppKit bridging for menu bar panel and cursor overlay
- **Pattern**: MVVM with `@StateObject` / `@Published` state management
- **AI Chat**: Claude (Sonnet 4.6 default, Opus 4.6 optional) with SSE streaming (direct BYOK calls arrive in M1.3)
- **Speech-to-Text**: AssemblyAI real-time streaming (`u3-rt-pro` model) via websocket, with OpenAI and Apple Speech as alternatives (Apple Speech becomes the default in M1.6)
- **Text-to-Speech**: Pluggable `SpeechEngine` layer (`App/Voice/`): `.system` (AVSpeechSynthesizer) now, `.kokoro` (on-device, via FluidAudio) in part 2. The old ElevenLabs client is an unused leftover until M2.
- **Screen Capture**: ScreenCaptureKit (macOS 14.2+), multi-monitor support
- **Voice Input**: Push-to-talk via `AVAudioEngine` + pluggable transcription-provider layer. System-wide keyboard shortcut via listen-only CGEvent tap.
- **Element Pointing**: Claude embeds `[POINT:x,y:label:screenN]` tags in responses. The overlay parses these, maps coordinates to the correct monitor, and animates the blue cursor along a bezier arc to the target.
- **Concurrency**: `@MainActor` isolation, async/await throughout
- **Analytics**: none, by design. Never add analytics, crash reporting or any other network call that is not the user-chosen AI provider.

### Key Architecture Decisions

**Menu Bar Panel Pattern**: The companion panel uses `NSStatusItem` for the menu bar icon and a custom borderless `NSPanel` for the floating control panel. This gives full control over appearance (dark, rounded corners, custom shadow) and avoids the standard macOS menu/popover chrome. The panel is non-activating so it doesn't steal focus. A global event monitor auto-dismisses it on outside clicks.

**Cursor Overlay**: A full-screen transparent `NSPanel` hosts the blue cursor companion. It's non-activating, joins all Spaces, and never steals focus. The cursor position, response text, waveform, and pointing animations all render in this overlay via SwiftUI through `NSHostingView`.

**Global Push-To-Talk Shortcut**: Background push-to-talk uses a listen-only `CGEvent` tap instead of an AppKit global monitor so modifier-based shortcuts like `ctrl + option` are detected more reliably while the app is running in the background.

**Shared URLSession for AssemblyAI**: A single long-lived `URLSession` is shared across all AssemblyAI streaming sessions (owned by the provider, not the session). Creating and invalidating a URLSession per session corrupts the OS connection pool and causes "Socket is not connected" errors after a few rapid reconnections.

**Transient Cursor Mode**: When "Show Pip" is off, pressing the hotkey fades in the cursor overlay for the duration of the interaction (recording → response → TTS → optional pointing), then fades it out automatically after 1 second of inactivity.

## Key Files

| File | Lines | Purpose |
|------|-------|---------|
| `PipApp.swift` | ~89 | Menu bar app entry point. Uses `@NSApplicationDelegateAdaptor` with `CompanionAppDelegate` which creates `MenuBarPanelManager` and starts `CompanionManager`. No main window — the app lives entirely in the status bar. |
| `CompanionManager.swift` | ~1026 | Central state machine. Owns dictation, shortcut monitoring, screen capture, Claude API, ElevenLabs TTS, overlay management and the short first-run welcome. Tracks voice state (idle/listening/processing/responding), conversation history, model selection, and cursor visibility. Coordinates the full push-to-talk → screenshot → Claude → TTS → pointing pipeline. |
| `MenuBarPanelManager.swift` | ~243 | NSStatusItem + custom NSPanel lifecycle. Creates the menu bar icon, manages the floating companion panel (show/hide/position), installs click-outside-to-dismiss monitor. |
| `CompanionPanelView.swift` | ~761 | SwiftUI panel content for the menu bar dropdown. Shows companion status, push-to-talk instructions, model picker (Sonnet/Opus), permissions UI, and quit button. Dark aesthetic using `DS` design system. |
| `OverlayWindow.swift` | ~881 | Full-screen transparent overlay hosting the blue cursor, response text, waveform, and spinner. Handles cursor animation, element pointing with bezier arcs, multi-monitor coordinate mapping, and fade-out transitions. |
| `CompanionResponseOverlay.swift` | ~217 | SwiftUI view for the response text bubble and waveform displayed next to the cursor in the overlay. |
| `CompanionScreenCaptureUtility.swift` | ~132 | Multi-monitor screenshot capture using ScreenCaptureKit. Returns labeled image data for each connected display. |
| `BuddyDictationManager.swift` | ~866 | Push-to-talk voice pipeline. Handles microphone capture via `AVAudioEngine`, provider-aware permission checks, keyboard/button dictation sessions, transcript finalization, shortcut parsing, contextual keyterms, and live audio-level reporting for waveform feedback. |
| `BuddyTranscriptionProvider.swift` | ~100 | Protocol surface and provider factory for voice transcription backends. Resolves provider based on `VoiceTranscriptionProvider` in Info.plist — AssemblyAI, OpenAI, or Apple Speech. |
| `AssemblyAIStreamingTranscriptionProvider.swift` | ~478 | Streaming transcription provider. Fetches temp tokens (endpoint removed in M0.8, see TODO), opens an AssemblyAI v3 websocket, streams PCM16 audio, tracks turn-based transcripts, and delivers finalized text on key-up. Shares a single URLSession across all sessions. |
| `OpenAIAudioTranscriptionProvider.swift` | ~317 | Upload-based transcription provider. Buffers push-to-talk audio locally, uploads as WAV on release, returns finalized transcript. |
| `AppleSpeechTranscriptionProvider.swift` | ~147 | Local fallback transcription provider backed by Apple's Speech framework. |
| `BuddyAudioConversionSupport.swift` | ~108 | Audio conversion helpers. Converts live mic buffers to PCM16 mono audio and builds WAV payloads for upload-based providers. |
| `GlobalPushToTalkShortcutMonitor.swift` | ~132 | System-wide push-to-talk monitor. Owns the listen-only `CGEvent` tap and publishes press/release transitions. |
| `ClaudeAPI.swift` | ~291 | Claude vision API client with streaming (SSE) and non-streaming modes. TLS warmup optimization, image MIME detection, conversation history support. |
| `OpenAIAPI.swift` | ~142 | OpenAI GPT vision API client. |
| `ElevenLabsTTSClient.swift` | ~81 | ElevenLabs TTS client. Sends text to a TTS endpoint (placeholder until M2), plays back audio via `AVAudioPlayer`. Exposes `isPlaying` for transient cursor scheduling. |
| `ElementLocationDetector.swift` | ~335 | Detects UI element locations in screenshots for cursor pointing. |
| `DesignSystem.swift` | ~880 | Design system tokens — colors, corner radii, shared styles. All UI references `DS.Colors`, `DS.CornerRadius`, etc. |
| `WindowPositionManager.swift` | ~262 | Window placement logic, Screen Recording permission flow, and accessibility permission helpers. |
| `AppBundleConfiguration.swift` | ~28 | Runtime configuration reader for keys stored in the app bundle Info.plist. |
| `Voice/SpeechEngine.swift` | ~25 | `@MainActor` protocol for a pluggable speech-output backend: `speak(_:) async throws` (returns once playback has started), `stop()`, `isPlaying`, plus the voice identifier and speed to use. |
| `Voice/SystemSpeechEngine.swift` | ~110 | The `.system` `SpeechEngine`: speaks with `AVSpeechSynthesizer` using the voice/speed from `VoiceSettings`, or the best installed English voice when none is chosen. Also exposes `installedEnglishVoices()` for the Settings > Voice picker. Replaces the old `SystemSpeechTTSClient.swift`. |
| `Voice/VoiceSettings.swift` | ~55 | `@MainActor` `ObservableObject` (`.shared`), persisted in UserDefaults: selected `SpeechEngineKind`, selected voice identifier per engine, and speech rate (0.5x-2.0x, default 1.0x). |
| `Voice/SpeechOutput.swift` | ~50 | Coordinator used by `CompanionManager` and the Settings > Voice preview button in place of the old `SystemSpeechTTSClient`. Picks the engine selected in `VoiceSettings` and falls back to `.system` if that engine is unavailable or throws. |

**Permissions (TCC) and signing:** ad-hoc builds get a new code identity every time, so macOS may ask for Screen Recording / Accessibility again or keep a stale grant. Local builds should be signed with the stable self-signed "Pip Local Signing" certificate via the git-ignored `Local.xcconfig` (M0.5/M0.9) so permissions survive rebuilds.

## Self-Update Instructions

<!-- AI agents: follow these instructions to keep this file (and `AGENTS.md` for rules, commands and conventions) accurate. -->

When you make changes to this project that affect the information in this file, update this file to reflect those changes. Specifically:

1. **New files**: Add new source files to the "Key Files" table with their purpose and approximate line count
2. **Deleted files**: Remove entries for files that no longer exist
3. **Architecture changes**: Update the architecture section if you introduce new patterns, frameworks, or significant structural changes
4. **Build changes**: Update build commands if the build process changes
5. **New conventions**: If the user establishes a new coding convention during a session, add it to the appropriate conventions section
6. **Line count drift**: If a file's line count changes significantly (>50 lines), update the approximate count in the Key Files table

Do NOT update this file for minor edits, bug fixes, or changes that don't affect the documented architecture or conventions.
