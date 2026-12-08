#!/bin/bash
# Makes the certificate every release is signed with, once: macOS then knows the game from one version to the next, and what a
# player allowed (the keychain, for the limits) stays allowed after an update. No Apple account is needed.
#
# The key goes to two places and nowhere else: your login keychain, which is the copy to keep, and the secrets of the GitHub
# repository, for release.yml. Never make another one while the game has players: each would be asked again.
set -euo pipefail

NAME="HeroTokenBar"
REPOSITORY="KillianHzr/HeroTokenBar"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$NAME" "$KEYCHAIN" >/dev/null 2>&1; then echo "The certificate is already in your login keychain: nothing to do."; exit 0; fi
if gh secret list --repo "$REPOSITORY" | grep -q '^SIGNING_CERTIFICATE'; then echo "GitHub already has a certificate that is not in this keychain. Another one would not match: stopping." >&2; exit 1; fi

umask 077
FOLDER="$(mktemp -d)"
trap 'rm -rf "$FOLDER"' EXIT
cat > "$FOLDER/request" <<REQUEST
[req]
distinguished_name = name
x509_extensions = use
prompt = no
[name]
CN = $NAME
[use]
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
basicConstraints = critical, CA:false
REQUEST
# The Mac's own openssl: security cannot read what newer ones write.
/usr/bin/openssl rand -hex 24 | tr -d '\n' > "$FOLDER/password"
/usr/bin/openssl req -x509 -newkey rsa:3072 -nodes -keyout "$FOLDER/key" -out "$FOLDER/certificate" -days 7300 -config "$FOLDER/request" 2>/dev/null
/usr/bin/openssl pkcs12 -export -inkey "$FOLDER/key" -in "$FOLDER/certificate" -name "$NAME" -out "$FOLDER/both.p12" -passout "file:$FOLDER/password"

security import "$FOLDER/both.p12" -k "$KEYCHAIN" -P "$(cat "$FOLDER/password")" -T /usr/bin/codesign >/dev/null
base64 -i "$FOLDER/both.p12" | gh secret set SIGNING_CERTIFICATE --repo "$REPOSITORY"
gh secret set SIGNING_PASSWORD --repo "$REPOSITORY" < "$FOLDER/password"
echo "Done: \"$NAME\" is in your login keychain and in the secrets of $REPOSITORY."
