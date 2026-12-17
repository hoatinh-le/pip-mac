#!/usr/bin/env bash
# Maintainer-only, one time (step M0.10): create the self-signed "Pip CI Signing"
# certificate and store it as GitHub Actions secrets for release.yml:
#   SELF_SIGNED_P12           base64 of the .p12 (certificate + private key)
#   SELF_SIGNED_P12_PASSWORD  random password of that .p12
# Nothing is written to the repo or printed; the files live in a temp folder
# that is deleted at the end. Needs: gh logged in with repo access.
# Re-running replaces the certificate, which changes the code identity of
# future releases (users would re-grant permissions once), so don't.
set -euo pipefail
REPO="${1:-hoatinh-le/pip-mac}"
NAME="Pip CI Signing"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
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
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
  -config "$WORK/cert.cnf" -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
  -name "$NAME" -out "$WORK/ci.p12" -passout "pass:$P12_PASSWORD"
base64 -i "$WORK/ci.p12" | gh secret set SELF_SIGNED_P12 --repo "$REPO"
printf '%s' "$P12_PASSWORD" | gh secret set SELF_SIGNED_P12_PASSWORD --repo "$REPO"
echo "SHA-256 fingerprint of '$NAME' (public, safe to share):"
/usr/bin/openssl x509 -in "$WORK/cert.pem" -noout -fingerprint -sha256
