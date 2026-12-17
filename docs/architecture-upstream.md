# Upstream Clicky architecture (as forked)

*Snapshot of [farzaa/clicky](https://github.com/farzaa/clicky) at commit `e71105c` (the commit Pip was forked from), written in step M0.6 before any Pip changes. Later milestones change this; see `AGENTS.md` for the current state.*

## Build check (M0.6)

The unchanged upstream project builds on the maintainer's Mac (MacBook Pro M3 Pro, macOS 26.6.2, Xcode 26.5, Swift 6.3.2):

```bash
xcodebuild -project leanring-buddy.xcodeproj -scheme leanring-buddy -configuration Debug \
  -destination 'platform=macOS' CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM= build
# ** BUILD SUCCEEDED **
```

- No errors. Swift Package Manager resolved Sparkle 2.9.0, posthog-ios 3.47.0 and plcrashreporter 1.12.2 (a PostHog dependency).
- About 18 warnings, all known and non-blocking: Swift 6 concurrency warnings (main-actor isolation in Sendable closures, mostly in the onboarding video/music code), one `await` with no async operation, and "Copy Bundle Resources contains Info.plist".
- The upstream team ID (`2UDAY4J48G`) and bundle ID (`com.yourcompany.leanring-buddy`) are placeholders/personal; they are overridden on the command line above.
- Running it needs no keys but chat, voice and transcription fail, because every API call goes through a Cloudflare Worker URL placeholder (`your-worker-name.your-subdomain.workers.dev`) that does not exist.

## The main flow

```
hold ⌃⌥ (GlobalPushToTalkShortcutMonitor, CGEvent tap)
  → dictation starts (BuddyDictationManager, AVAudioEngine mic capture)
  → audio streamed to a transcription provider (AssemblyAI websocket via a Worker token; OpenAI or Apple Speech as alternatives)
release ⌃⌥
  → final transcript
  → screenshots of every display (CompanionScreenCaptureUtility, ScreenCaptureKit)
  → Claude vision request with transcript + screenshots + history (ClaudeAPI → Worker /chat → api.anthropic.com, SSE streaming)
  → reply text parsed for [POINT:x,y:label:screenN] tags (CompanionManager)
  → spoken with ElevenLabs (ElevenLabsTTSClient → Worker /tts)
  → blue triangle cursor flies along a bezier arc to the point (OverlayWindow) and shows a bubble
```

The app is a menu-bar-only app (`LSUIElement = true`, no Dock icon). SwiftUI views are hosted in AppKit `NSPanel`s.

## Files (one paragraph each)

**`leanring_buddyApp.swift`** — App entry point. `CompanionAppDelegate` configures PostHog analytics, registers the app as a login item with `SMAppService` (forced on every launch), creates the `MenuBarPanelManager` and starts the `CompanionManager`. A Sparkle updater is set up but its start call is commented out.

**`CompanionManager.swift`** — The central state machine (`@MainActor ObservableObject`). It owns the dictation manager, shortcut monitor and overlay manager; tracks voice state (idle / listening / processing / responding), the three macOS permissions, the conversation history and the selected Claude model; runs the whole push-to-talk → screenshot → Claude → TTS → pointing pipeline; and also holds the onboarding experience (email gate posted to FormSpark and PostHog, a Mux-hosted intro video, background music `ff.mp3`, a scripted demo). The Worker base URL is hard-coded here.

**`MenuBarPanelManager.swift`** — Creates the `NSStatusItem` (the menu-bar triangle) and the custom borderless, non-activating `NSPanel` that drops down below it, positions it, and closes it on outside clicks.

**`CompanionPanelView.swift`** — SwiftUI content of that panel: header, status, push-to-talk hint, the PERMISSIONS list with grant buttons, the model picker (Sonnet / Opus), the email gate, Farza's "DM me" feedback link, "Watch Onboarding Again" and Quit. Uses the `DS` design tokens.

**`OverlayWindow.swift`** — One full-screen transparent `NSPanel` per display that hosts the blue triangle (`BlueCursorView`). It follows the mouse, shows the waveform while listening and a spinner while thinking, animates the flight to a pointed element (bezier arc, multi-monitor coordinate mapping), plays the welcome animation and embeds the onboarding video player (`OnboardingVideoPlayerView` / `AVPlayerNSView`).

**`CompanionResponseOverlay.swift`** — SwiftUI views for the response text bubble and the waveform drawn next to the cursor.

**`CompanionScreenCaptureUtility.swift`** — Captures every connected display with ScreenCaptureKit and returns JPEG data plus labels and frames, so Claude knows which screen is which and coordinates can be mapped back.

**`BuddyDictationManager.swift`** — The push-to-talk voice pipeline: microphone permission, `AVAudioEngine` capture, starting/finishing a transcription session with the configured provider, contextual "keyterms" for better recognition (including the leftover word "makesomething"), and live audio levels for the waveform.

**`BuddyTranscriptionProvider.swift`** — The protocol for speech-to-text backends and the factory that picks one from the `VoiceTranscriptionProvider` key in `Info.plist` (`assemblyai`, `openai` or `apple`).

**`AssemblyAIStreamingTranscriptionProvider.swift`** — Streaming speech-to-text: gets a short-lived token from the Worker `/transcribe-token` route, opens the AssemblyAI v3 websocket, streams PCM16 audio and assembles turn transcripts. Shares one `URLSession` across sessions to avoid socket errors.

**`OpenAIAudioTranscriptionProvider.swift`** — Upload-based speech-to-text: records the clip, uploads it as WAV to OpenAI on release, and returns the transcript.

**`AppleSpeechTranscriptionProvider.swift`** — Local speech-to-text using Apple's Speech framework. No network or key needed; this is what Pip uses first (M1.6).

**`BuddyAudioConversionSupport.swift`** — Converts microphone buffers to 16-bit mono PCM and builds WAV payloads.

**`GlobalPushToTalkShortcutMonitor.swift`** — The system-wide ⌃⌥ detector, a listen-only `CGEvent` tap (needs Accessibility permission). Publishes press/release events.

**`ClaudeAPI.swift`** — Claude vision client: builds the Messages request with images and history, streams the SSE reply, warms up TLS early. Talks to the Worker `/chat` route, not to Anthropic directly.

**`OpenAIAPI.swift`** — An OpenAI GPT vision client (not used by the main flow).

**`ElevenLabsTTSClient.swift`** — Sends reply text to the Worker `/tts` route and plays the returned MP3 with `AVAudioPlayer`; exposes `isPlaying` so the cursor knows when to fade out.

**`ElementLocationDetector.swift`** — Helpers for locating UI elements in screenshots for pointing (a computer-use style detector).

**`DesignSystem.swift`** — Design tokens (`DS.Colors`, corner radii, button styles) shared by all views.

**`ClickyAnalytics.swift`** — PostHog wrapper: app opened, onboarding, permissions, push-to-talk, messages (including transcript length), responses, pointing and errors.

**`WindowPositionManager.swift`** — Window placement plus the Accessibility and Screen Recording permission checks and prompts.

**`AppBundleConfiguration.swift`** — Reads string values from the app's `Info.plist`.

**`Info.plist` / `leanring-buddy.entitlements`** — Menu-bar-only app, Sparkle feed URL of the upstream "makesomething" app, usage descriptions; entitlements: no sandbox, network client, microphone, **camera** (unused), and the ScreenCaptureKit picker exception.

**`worker/`** — The Cloudflare Worker proxy (TypeScript) with three routes: `/chat` → Anthropic, `/tts` → ElevenLabs, `/transcribe-token` → AssemblyAI. It holds the API keys as Worker secrets so they never ship in the app. Pip removes it (M0.8): with BYOK, the user's own key is stored in the Keychain and the app calls providers directly (M1).

**Other files** — `appcast.xml` (Sparkle feed of the old app), `scripts/release.sh` (upstream's DMG + notarisation script for a different app), `dmg-background.png`, `clicky-demo.gif`, sounds `ff.mp3` / `eshop.mp3` / `enter.mp3`, images `steve.jpg`, `codex-add-project.png`, and the unit/UI test targets (template stubs).
