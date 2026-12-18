#!/usr/bin/env bash
# Captures one pointing-eval case (M3.6): asks for the question and the
# element's name, counts down while you switch to the app and hover the
# element, then saves a screenshot plus the accessibility snapshot.
#
#   scripts/capture_eval_case.sh            # interactive
#   scripts/capture_eval_case.sh --delay 8  # longer countdown
#
# Cases go to evals/pointing/local/ (not committed: they are pictures of
# your screen). Set PIP_EVAL_DIR to use another folder.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release --package-path Tools/PointingEval >/dev/null
exec Tools/PointingEval/.build/release/pointing-eval capture --cases "${PIP_EVAL_DIR:-evals/pointing/local}" "$@"
