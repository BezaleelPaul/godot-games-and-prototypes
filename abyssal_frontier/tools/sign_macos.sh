#!/usr/bin/env bash
# Ad-hoc sign a macOS .app bundle on Linux/macOS with rcodesign.
# Usage: tools/sign_macos.sh "build/macos/stage/Abyssal Frontier.app"
set -euo pipefail

APP="${1:?usage: $0 <path/to/App.app>}"
RCODESIGN="${RCODESIGN:-rcodesign}"

if ! command -v "$RCODESIGN" >/dev/null 2>&1; then
  echo "rcodesign not found. Install it from https://github.com/indygreg/apple-platform-rs" >&2
  echo "or set RCODESIGN=/path/to/rcodesign" >&2
  exit 1
fi

if [ ! -d "$APP" ]; then
  echo "app bundle not found: $APP" >&2
  exit 1
fi

"$RCODESIGN" sign "$APP"
"$RCODESIGN" print-signature-info "$APP/Contents/MacOS/$(basename "$APP" .app)" 2>&1 | head -40 || true

cat <<'EOF'

Ad-hoc signature written. This is enough for local testing on Apple Silicon,
but the app is NOT notarized. Gatekeeper instructions are in MACOS_TESTING.md.
EOF
