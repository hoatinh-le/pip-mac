#!/usr/bin/env bash
# One-time setup (step M0.5): create the self-signed code-signing certificate
# "Pip Local Signing" in your login keychain and point local builds at it.
#
# Why: macOS remembers permissions (Screen Recording, Accessibility, Microphone)
# by the app's code signature. Ad-hoc builds get a new identity on every build,
# so permissions break. A stable certificate keeps them across rebuilds.
#
# Run it yourself in Terminal (macOS will ask for your Mac password once, to
# trust the certificate for code signing):
#     cd ~/Developer/pip-mac && scripts/setup-local-signing.sh
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="Pip Local Signing"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-identity -v -p codesigning | grep -q "\"$NAME\""; then
  echo "✅ '$NAME' already exists and is trusted for code signing."
else
  WORK=$(mktemp -d)
  trap 'rm -rf "$WORK"' EXIT
  # Random password only for moving the key into the keychain; never shown.
  P12_PASSWORD=$(/usr/bin/openssl rand -hex 24)

  cat > "$WORK/cert.cnf" <<EOF
[ req ]
distinguished_name = dn
x509_extensions = ext
prompt = no
[ dn ]
CN = $NAME
[ ext ]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF

  # /usr/bin/openssl (LibreSSL) writes a .p12 that the macOS keychain can import.
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "$WORK/cert.cnf" -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2>/dev/null
  /usr/bin/openssl pkcs12 -export -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
    -name "$NAME" -out "$WORK/pip.p12" -passout "pass:$P12_PASSWORD"

  echo "→ Importing '$NAME' into your login keychain…"
  security import "$WORK/pip.p12" -k "$KEYCHAIN" -P "$P12_PASSWORD" -T /usr/bin/codesign

  echo "→ Trusting it for code signing. macOS now asks for your Mac password."
  security add-trusted-cert -r trustRoot -p codeSign -k "$KEYCHAIN" "$WORK/cert.pem"
fi

# Local builds use it (this file is git-ignored).
if [ ! -f Config/Local.xcconfig ]; then
  printf '// Personal build settings (git-ignored).\nCODE_SIGN_IDENTITY = %s\n' "$NAME" > Config/Local.xcconfig
  echo "→ Wrote Config/Local.xcconfig"
fi

echo
security find-identity -v -p codesigning | grep "$NAME" && echo "✅ Done: '$NAME' is ready."
