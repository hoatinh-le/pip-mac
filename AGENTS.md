# Pip - Agent Instructions

<!-- The single rules file for every AI coding tool (Codex, OpenCode, Cursor, Copilot, Gemini CLI...). Claude Code
     reads it through CLAUDE.md (`@AGENTS.md`). Keep it short; detail goes in docs/architecture.md. -->

## What Pip is

An open-source, bring-your-own-key (BYOK) fork of [farzaa/clicky](https://github.com/farzaa/clicky): a macOS menu bar
companion app (no dock icon, no main window). Push-to-talk (ctrl+option) records your voice, Pip transcribes it and
sends the transcript plus a screenshot to the AI provider you chose, then answers in text (SSE streaming) and voice. A
blue cursor overlay can fly to and point at the UI elements the answer mentions, on any monitor.

**Before changing architecture, voice, pointing, the panel or the design system, read `docs/architecture.md`** (current
state, architecture decisions, key-file table). UI spec: `docs/ui-spec.md`. Pointing eval: `docs/eval.md`.

## Pip rules (never break)

- **No telemetry** of any kind: no analytics, crash reporting or any network call that is not the user-chosen AI provider. `scripts/check-no-telemetry.sh` enforces it in CI.
- **No proxy server.** The user's own API keys live in the macOS Keychain (`App/Security/KeychainStore.swift`); the app calls providers directly.
- **Never read, print, log or commit API keys.** `Config/Local.xcconfig` is personal and git-ignored.
- Screen capture (ScreenCaptureKit) lives in one file: `scripts/check-screencapturekit.sh` enforces it.

## Where things live

- `App/` the app (was `leanring-buddy/` upstream): `Voice/`, `Speech/`, `Providers/`, `Pointing/`, `Overlay/`, `Settings/`, `UI/`, `Security/`, `Screen/`
- `Packages/PipCore/` pure Swift logic (no AppKit), tested on macOS and Linux; prompts are Markdown in `Sources/PipCore/Resources/prompts/`
- `PipTests/`, `PipUITests/` Xcode test targets; `Tools/PointingEval/` the pointing eval CLI
- `Config/Shared.xcconfig` build settings (ad-hoc signing by default); `scripts/` checks, signing and eval scripts

## Commands

```bash
swift build --package-path Packages/PipCore        # ~1 s incremental
swift test  --package-path Packages/PipCore        # PipCore unit tests
xcodebuild -project Pip.xcodeproj -scheme Pip -configuration Debug -destination platform=macOS build   # ~7 s incremental
xcodebuild -project Pip.xcodeproj -scheme Pip -destination platform=macOS -only-testing:PipTests test  # app unit tests
swift build --package-path Tools/PointingEval
scripts/check-no-telemetry.sh && scripts/check-screencapturekit.sh
scripts/agent-check.sh fast FILE...   # what the hooks run after an edit
scripts/agent-check.sh full           # what the hooks run at the end of a turn
```

Or open `Pip.xcodeproj`, scheme Pip, Cmd+R. Known non-blocking warnings: Swift 6 concurrency warnings and the
deprecated `onChange` in `OverlayWindow.swift`. Do NOT try to fix them. Local builds should be signed with the stable
"Pip Local Signing" certificate (`scripts/setup-local-signing.sh`) so macOS keeps permissions across rebuilds.

## Automatic checks (hooks)

`scripts/agent-check.sh fast` compiles only what an edit touched: a `Packages/PipCore` file runs `swift build` on
PipCore, an `App/` file runs an incremental `xcodebuild build` (derived data in `build/agent-dd`), plus the two
policy scripts. `full` runs the PipCore tests and the `PipTests` unit tests. Exit 2 + errors on stderr = fix them.

- **Claude Code** (`.claude/settings.json`): fast check after every Edit/Write/MultiEdit; full check at the end of a turn that changed code.
- **OpenCode** (`.opencode/plugins/agent-check/`): fast check after edits, errors appended to the tool result.
- **Any other tool**: run `scripts/agent-check.sh fast <changed files>` after changes and `scripts/agent-check.sh full` before saying you are done.
- **git pre-commit** (`.githooks/pre-commit`): fast check on staged files. Turn on once per clone: `git config core.hooksPath .githooks`.

## Building with an agent: XcodeBuildMCP

XcodeBuildMCP (now published as `mobilebuildmcp`) gives agents real Xcode tools: list schemes, build, run tests and
read structured errors instead of guessing from raw logs. It is registered for Claude Code (user scope) and OpenCode
(`~/.config/opencode/opencode.json`) with its own Sentry telemetry switched off (`MOBILEBUILDMCP_SENTRY_DISABLED=true`);
`.mobilebuildmcp/config.yaml` turns on the macOS + Swift package tools and defaults to `Pip.xcodeproj` / scheme Pip.
Use it for builds and tests when available; the shell commands above work everywhere. Optional for humans in VS Code/Cursor: the Sweetpad
extension (build, run and test Xcode projects from the editor).

## Big features: write the spec first (GitHub Spec Kit)

For anything bigger than a small fix: `/speckit-specify` → `/speckit-clarify` → `/speckit-plan` → `/speckit-tasks`,
get the plan approved, then `/speckit-implement`. Specs go in `specs/<feature>/`; principles are in
`.specify/memory/constitution.md`. OpenCode uses `/speckit.*` commands, Codex the `$speckit-*` skills.

## Code style

**Naming: clarity over concision.** Someone with zero context should understand a name on its own.
- Long, specific names; no single-character names. `originalQuestionLastAnsweredDate`, not `originalAnswered`.
- Pass arguments under the same name as the original variable: `currentCardData`, not `card` or `cardData`.
- Clear is better than clever: more lines are fine if they read better. Comment the *why* when a name cannot say it.

**Swift/SwiftUI**
- SwiftUI for all UI unless only AppKit can do it (e.g. `NSPanel`), bridged with `NSHostingView`.
- All UI state updates on `@MainActor`; async/await for all asynchronous work.
- Every button shows a pointer cursor on hover; think through hover behaviour for every interactive element.
- MVVM with `@StateObject` / `@Published`. Design tokens come from `DS` / `App/DesignSystem+Pip.swift`, never ad-hoc colours.

## Do NOT

- Add features, refactor, or make "improvements" beyond what was asked.
- Add docstrings, comments or type annotations to code you did not change.
- Fix the known non-blocking warnings (Swift 6 concurrency, deprecated onChange).
- Add telemetry, analytics, crash reporters, a proxy or hard-coded accounts.
- Read, print, log or commit API keys or `Local.xcconfig`.

## Git workflow

- One step = one branch = one PR into `main`; CI (`.github/workflows/ci.yml`) must be green before merge.
- Branch names: `feature/...`, `feat/...`, `fix/...`, `chore/...`, `ui/...`.
- Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`, `ci:`, `refactor:`), signed off with `git commit -s`.
- Never force-push `main`. Stage files by name.

## Keeping docs current

When a change affects what this file or `docs/architecture.md` says (new or deleted files, architecture, build
commands, a new convention), update them in the same PR. Not for minor edits or bug fixes.
