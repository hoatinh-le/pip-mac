#!/usr/bin/env bash
# Pip's agent check. One script for every tool: Claude Code hooks, the OpenCode
# plugin, the git pre-commit hook, or a person in a terminal.
#
#   scripts/agent-check.sh fast [file ...]   compile what those files touch + policy checks
#                                            (PipCore ~1-7 s, App ~7-15 s incremental)
#   scripts/agent-check.sh full              PipCore tests + PipTests unit tests + policy checks
#   scripts/agent-check.sh --hook fast|stop  called by a hook: reads the hook's JSON on stdin
#
# Exit 0 = all good. Exit 2 = a check failed; the errors are on stderr. Exit code 2
# is what Claude Code hooks need to show the errors to the agent.

set -uo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo_root" || exit 1

# Own derived data (git-ignored build/), so the hook never fights Xcode's for a lock.
derived_data_path="build/agent-dd"
mac_destination="platform=macOS,arch=$(uname -m)"
# Set by the fast check when code changed, cleared by a passing full check, so the
# end-of-turn hook does not re-run the tests after a turn that changed nothing.
dirty_marker="$(git rev-parse --git-path agent-check.dirty 2>/dev/null || echo .agent-check.dirty)"
lock_directory="$(git rev-parse --git-path agent-check.lock 2>/dev/null || echo .agent-check.lock)"

failures=""

# Keep the useful part of a long build log: the error lines, or the tail.
summarise_log() {
  local important_lines
  important_lines="$(grep -E 'error:|: error|failed|FAILED|Fatal|fatalError|Assertion|XCTAssert|Issue recorded|✘' | grep -v -E '^\s*$| passed' | head -n 40)"
  printf '%s\n' "$important_lines"
}

run_step() {
  local step_name="$1"
  shift
  local step_output
  if ! step_output="$("$@" 2>&1)"; then
    local short_output
    short_output="$(printf '%s\n' "$step_output" | summarise_log)"
    [ -n "$short_output" ] || short_output="$(printf '%s\n' "$step_output" | tail -n 40)"
    failures="${failures}
=== ${step_name} failed ===
${short_output}
"
  fi
}

xcodebuild_pip() {
  xcodebuild -project Pip.xcodeproj -scheme Pip -configuration Debug -destination "$mac_destination" \
    -derivedDataPath "$derived_data_path" -skipPackageUpdates "$@"
}

acquire_lock() {
  local waited_seconds=0
  until mkdir "$lock_directory" 2>/dev/null; do
    sleep 1
    waited_seconds=$((waited_seconds + 1))
    # A lock older than 15 minutes belongs to a check that was killed.
    if [ "$waited_seconds" -ge 900 ]; then rm -rf "$lock_directory"; fi
  done
  trap 'rm -rf "$lock_directory"' EXIT
}

finish() {
  if [ -n "$failures" ]; then
    printf 'agent-check (%s) found problems. Fix them before moving on:\n%s\n' "$1" "$failures" >&2
    exit 2
  fi
  exit 0
}

policy_checks() {
  run_step "no-telemetry check" scripts/check-no-telemetry.sh
  run_step "screen capture lives in one file" scripts/check-screencapturekit.sh
}

fast_check() {
  local build_core=0 build_core_tests=0 build_app=0 build_tests=0 build_eval=0
  local changed_file
  for changed_file in "$@"; do
    changed_file="${changed_file#"$repo_root"/}"
    case "$changed_file" in
      Packages/PipCore/Tests/*) build_core=1; build_core_tests=1 ;;
      Packages/PipCore/*.swift | Packages/PipCore/*/*) build_core=1 ;;
      Tools/PointingEval/*) build_eval=1 ;;
      PipTests/*.swift | PipUITests/*.swift) build_tests=1 ;;
      App/*.swift | App/*.plist | App/*.entitlements | *.xcconfig | *.pbxproj) build_app=1 ;;
    esac
  done
  if [ $# -eq 0 ]; then build_core=1; build_app=1; fi
  if [ $((build_core + build_app + build_tests + build_eval)) -eq 0 ]; then
    exit 0 # only docs, images or other non-code files changed
  fi
  : >"$dirty_marker"
  acquire_lock

  policy_checks
  if [ "$build_core_tests" = 1 ]; then
    run_step "PipCore build with tests (swift build --build-tests)" swift build --build-tests --package-path Packages/PipCore
  elif [ "$build_core" = 1 ]; then
    run_step "PipCore build (swift build)" swift build --package-path Packages/PipCore
  fi
  [ "$build_eval" = 1 ] && run_step "PointingEval build" swift build --package-path Tools/PointingEval
  if [ "$build_tests" = 1 ]; then
    run_step "Pip + test targets build (xcodebuild build-for-testing)" xcodebuild_pip -quiet build-for-testing
  elif [ "$build_app" = 1 ]; then
    run_step "Pip build (xcodebuild build)" xcodebuild_pip -quiet build
  fi
  finish fast
}

full_check() {
  acquire_lock
  policy_checks
  run_step "PipCore tests (swift test)" swift test --package-path Packages/PipCore
  run_step "Pip unit tests (xcodebuild test -only-testing:PipTests)" xcodebuild_pip test -only-testing:PipTests
  if [ -z "$failures" ]; then
    rm -f "$dirty_marker"
  fi
  finish full
}

hook_mode() {
  local hook_input
  hook_input="$(cat)"
  case "$1" in
    fast)
      local changed_files
      changed_files="$(printf '%s' "$hook_input" | /usr/bin/python3 -c '
import json, re, sys
try:
    tool_input = json.load(sys.stdin).get("tool_input") or {}
except Exception:
    tool_input = {}
files = []
if isinstance(tool_input, dict):
    for key in ("file_path", "path", "filePath"):
        if isinstance(tool_input.get(key), str):
            files.append(tool_input[key])
    patch = " ".join(str(tool_input.get(key, "")) for key in ("patch", "input", "command"))
    files += re.findall(r"\*\*\* (?:Add|Update|Delete) File: (.+)", patch)
print("\n".join(file.strip() for file in files))
')"
      if [ -z "$changed_files" ]; then
        exit 0
      fi
      local saved_ifs="$IFS"
      IFS=$'\n'
      # shellcheck disable=SC2086
      set -- $changed_files
      IFS="$saved_ifs"
      fast_check "$@"
      ;;
    stop)
      [ -f "$dirty_marker" ] || exit 0
      # stop_hook_active = the agent already got one chance to fix a failure this
      # turn. Report again, but with exit 1 (shown to the person, does not block),
      # so a failure the agent cannot fix never traps it in a loop.
      if printf '%s' "$hook_input" | grep -q '"stop_hook_active" *: *true'; then
        (full_check) || exit 1
        exit 0
      fi
      full_check
      ;;
  esac
}

case "${1:-}" in
  fast) shift; fast_check "$@" ;;
  full) shift; full_check "$@" ;;
  --hook) hook_mode "${2:-}" ;;
  *)
    echo "usage: scripts/agent-check.sh fast [file ...] | full | --hook fast|stop" >&2
    exit 1
    ;;
esac
