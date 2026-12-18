#!/usr/bin/env bash
# Only App/Screen/OnDemandScreenSource.swift may import ScreenCaptureKit
# (M2.2): every screen capture goes through one reviewed place. CI runs this.
set -euo pipefail
cd "$(dirname "$0")/.."

allowed="App/Screen/OnDemandScreenSource.swift"
offenders=$(git ls-files -z -- '*.swift' | xargs -0 grep -l -E '^[[:space:]]*(@preconcurrency[[:space:]]+)?import[[:space:]]+ScreenCaptureKit' 2>/dev/null | grep -v -x "$allowed" || true)

if [ -n "$offenders" ]; then
  echo "❌ Only $allowed may import ScreenCaptureKit. Found in:"
  echo "$offenders"
  exit 1
fi
echo "✅ ScreenCaptureKit is only imported by $allowed."
