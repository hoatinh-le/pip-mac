# Pip - Claude Code

@AGENTS.md

## Claude Code extras

- Hooks in `.claude/settings.json` run `scripts/agent-check.sh`: a fast compile check after each Edit/Write/MultiEdit, and the unit tests when you stop after changing code. When a hook reports errors, fix them before moving on; do not work around the hook.
- Prefer the XcodeBuildMCP (`MobileBuildMCP`) tools for building, testing and reading Xcode errors when they are available in the session.
- Spec Kit skills: `/speckit-specify`, `/speckit-plan`, `/speckit-tasks`, `/speckit-implement` (see AGENTS.md).
- Read `docs/architecture.md` before architecture, voice, pointing or panel work; it is not imported, to keep context small.
