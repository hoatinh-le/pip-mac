#!/usr/bin/env bash
# Runs the pointing eval (M3.6) on the captured cases and prints a markdown table.
#
#   scripts/run_eval.sh local qwen3-vl:8b-instruct          # free, on this Mac (Ollama)
#   scripts/run_eval.sh anthropic claude-sonnet-4-6         # uses your key; costs money
#   scripts/run_eval.sh local qwen3-vl:8b-instruct --modes marks --limit 10
#
# Other commands: pointing-eval list / show --id CASE (see docs/eval.md).
set -euo pipefail
cd "$(dirname "$0")/.."
provider="${1:?provider: local or anthropic}"
model="${2:?model id}"
shift 2
swift build -c release --package-path Tools/PointingEval >/dev/null
exec Tools/PointingEval/.build/release/pointing-eval run --cases "${PIP_EVAL_DIR:-evals/pointing/local}" --provider "$provider" --model "$model" "$@"
