#!/bin/bash
#
# make_intermediate.sh – creates or renews the intermediate for the client
# certificates of phones and PCs for the MQTT broker (checked by Mosquitto).
#
# Usage: ./make_intermediate.sh <port> <root key file>
#
#   <root key file> : root.<dname>.key, e.g. on a USB stick. The root
#                     certificate root.<dname>.pem must be in the CA directory.
#
# Renewing: if ca.intermediate.<dname>.pem exists, it is signed again
# with a new end date.
# Name and key stay the same, so all certificates signed with it remain valid
# and no device needs a new one. The previous file is kept with the date in
# its name.
#
# Creating: without ca.intermediate.<dname>.pem and .key both are created.
# make_ca.sh does this for a new CA. If the key of the intermediate has fallen
# into the wrong hands, move both files away and run this script: every
# certificate signed with the old key is then refused.
#
set -euo pipefail
CALL_DIR="$PWD"
cd "$(dirname "$0")"
source ./common.sh

if [[ $# -ne 2 ]]; then
  echo "Error: usage: ./make_intermediate.sh <port> <root key file>" >&2
  exit 1
fi
ROOT_FILE="$2"
PORT="$1"
# A relative path refers to the directory the user has called the script from.
[[ "$ROOT_FILE" == /* ]] || ROOT_FILE="${CALL_DIR}/${ROOT_FILE}"

DNAME=$(resolve_dname "$PORT")
derive_ca_paths
require_file "$ROOT_FILE"
require_file "$ROOT_PEM"

if [[ -f "$CA_KEY" && ! -f "$CA_PEM" ]]; then
  echo "Error: ${CA_KEY} exists, but its certificate ${CA_PEM} is missing." >&2
  exit 1
fi

ask_root_pass
exec </dev/null   # no input from here on, openssl must not ask on the console
if ! ROOT_PUB=$(openssl pkey -in "$ROOT_FILE" -passin env:ROOT_PASS -pubout 2>/dev/null); then
  echo "Error: cannot read ${ROOT_FILE} – wrong password or not a key." >&2
  exit 1
fi
if [[ "$ROOT_PUB" != "$(openssl x509 -in "$ROOT_PEM" -noout -pubkey)" ]]; then
  echo "Error: ${ROOT_FILE} is not the key of ${ROOT_PEM}." >&2
  exit 1
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/ext.cnf" <<EOF
[ v3_intermediate ]
basicConstraints = critical, CA:TRUE, pathlen:0
keyUsage = critical, keyCertSign, cRLSign
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid
EOF

# Signs with the root. openssl also writes harmless notes to stderr (it looks
# for the issuer of the previous certificate), so they are shown only on failure.
sign() {
  if ! openssl x509 "$@" -sha256 -CA "$ROOT_PEM" -CAkey "$ROOT_FILE" -passin env:ROOT_PASS \
      -set_serial "0x$(openssl rand -hex 16)" -days "$DURATION" \
      -extfile "$TMP/ext.cnf" -extensions v3_intermediate -out "$TMP/new.pem" 2>"$TMP/log"; then
    cat "$TMP/log" >&2
    exit 1
  fi
}

if [[ -f "$CA_PEM" ]]; then
  # The first certificate in the file is the intermediate.
  if [[ "$(openssl x509 -in "$CA_PEM" -noout -issuer -nameopt RFC2253)" != "issuer=$(openssl x509 -in "$ROOT_PEM" -noout -subject -nameopt RFC2253 | cut -d= -f2-)" ]]; then
    echo "Error: ${CA_PEM} was not issued by ${ROOT_PEM}." >&2
    exit 1
  fi
  sign -in "$CA_PEM" -clrext
  RENEWED=1
else
  (umask 077; openssl ecparam -name "$EC_CURVE" -genkey -noout -out "$TMP/new.key")
  # Not just <dname>: make_client.sh uses that name, and a certificate with the
  # name of its issuer is taken for a self-signed one.
  openssl req -new -utf8 -sha256 -key "$TMP/new.key" -out "$TMP/new.csr" -subj "$(subject_for "${DNAME} CA")"
  sign -req -in "$TMP/new.csr"
  RENEWED=0
fi

openssl verify -CAfile "$ROOT_PEM" "$TMP/new.pem" >/dev/null
cat "$ROOT_PEM" >> "$TMP/new.pem"

if [[ "$RENEWED" == 1 ]]; then
  OLD="${CA_PEM}.$(date +%Y%m%d-%H%M%S)"
  cp -p "$CA_PEM" "$OLD"
  echo "Previous certificate: ${OLD}"
else
  cp "$TMP/new.key" "$CA_KEY"
  chmod 600 "$CA_KEY"
fi
# Written into the existing file: links to it and its owner stay as they are.
cat "$TMP/new.pem" > "$CA_PEM"
chmod 644 "$CA_PEM"

echo "Done. Intermediate: ${CA_PEM}"
openssl x509 -in "$CA_PEM" -noout -subject -issuer -enddate -nameopt multiline,-esc_msb,utf8 | grep -E 'commonName|notAfter|issuer|subject'

if [[ "$RENEWED" == 1 ]]; then
  echo
  echo "The new certificate is used after: systemctl restart plp-admin, then systemctl restart mosquitto"
fi
