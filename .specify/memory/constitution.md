# Pip Constitution

The principles every Spec Kit spec, plan and task list for Pip must respect. Detail lives in `AGENTS.md` and
`docs/architecture.md`.

## Core Principles

### I. Private by design (NON-NEGOTIABLE)
No telemetry, analytics, crash reporting or any network call other than the AI provider the user chose
(`scripts/check-no-telemetry.sh` enforces it). No proxy server: the user's own keys live in the macOS Keychain and
Pip calls providers directly. Keys are never read, printed, logged or committed.

### II. Native and calm
A menu bar-only macOS app (`LSUIElement`): SwiftUI first, AppKit only where SwiftUI cannot (non-activating `NSPanel`
overlays that never steal focus). All UI state on `@MainActor`, async/await throughout. Design tokens from `DS`.

### III. Testable core
Pure logic goes in `Packages/PipCore` (no AppKit) so it builds and tests on macOS and Linux. New logic comes with
PipCore or PipTests unit tests; the hooks compile after every edit and run the unit tests at the end of a turn.

### IV. Clarity over cleverness
Long, specific names; same names when passing values on; comments explain why. Clear is better than clever.

### V. Exactly the scope asked
No features, refactors or "improvements" beyond the request. Leave the known Swift 6 concurrency and deprecated
`onChange` warnings alone.

## Constraints

macOS 14.2+ (ScreenCaptureKit, in one file only), Xcode 26, Swift 6 toolchain. Ad-hoc signing by default; personal
signing only in the git-ignored `Config/Local.xcconfig`.

## Workflow

Big features: `/speckit-specify` → `/speckit-clarify` → `/speckit-plan` → `/speckit-tasks` → approval →
`/speckit-implement`. One step = one branch = one PR into `main`, CI green before merge, Conventional Commits signed
off with `git commit -s`.

## Governance

This constitution sits above feature specs. Changing it needs the owner's approval and a version bump.

**Version**: 1.0.0 | **Ratified**: 2026-12-19 | **Last Amended**: 2026-12-19
