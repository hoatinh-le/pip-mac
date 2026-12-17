#!/usr/bin/env bash
# Fails if the source tree mentions known telemetry/analytics SDKs, the old
# upstream services, or hard-wired proxies. Run from anywhere: it checks the
# repo it lives in. CI runs it on every pull request.
set -euo pipefail
cd "$(dirname "$0")/.."

forbidden='posthog|formspark|submit-form\.com|mux\.com|workers\.dev|clicky-proxy|plcrashreporter|sentry|firebase|crashlytics|mixpanel|amplitude|segment\.io|telemetrydeck|appcenter|bugsnag|datadog'

# Look at tracked source, project and config files. Docs (*.md) may name these
# services when explaining that Pip does NOT use them, so they are skipped.
matches=$(git ls-files -z -- ':!:*.md' ':!:scripts/check-no-telemetry.sh' ':!:*.png' ':!:*.gif' ':!:*.jpg' \
  | xargs -0 grep -n -i -E "$forbidden" 2>/dev/null || true)

if [ -n "$matches" ]; then
  echo "❌ Telemetry / third-party tracking references found:"
  echo "$matches"
  exit 1
fi
echo "✅ No telemetry references found."
