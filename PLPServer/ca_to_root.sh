#!/bin/bash
#
# ca_to_root.sh – turns the existing CA of an area into its root and creates
# an intermediate below it.
#
# Usage:
#   ./ca_to_root.sh /opt/phraselock/pki-scripts/clients-api
#   ./ca_to_root.sh /opt/phraselock/pki-scripts/clients-mqtt 8883
#
# It is not in pki-scripts, because a new server never needs it. The directory
# must contain the current scripts, with make_intermediate.sh.
#
# For servers that were installed with a single CA per area. Nothing has to be
# set up again: the root has the name and the key of the CA, so all certificates
# signed before stay valid.
#
# The certificate of the CA itself is signed again, once and with the same key.
# The old one says that no other CA may be below it (pathlen:0).
#
# Afterwards there is ca.intermediate.<dname>.pem and .key instead of
# ca.<dname>.pem and .key, so links to them have to be changed. The key of the CA
# is only left as root.<dname>.key, protected by the password that is asked for
# (or taken from the environment variable ROOT_PASS). The previous certificate
# is kept with the date in its name.
#
set -euo pipefail

if [[ $# -lt 1 || ! -f "$1/make_intermediate.sh" ]]; then
  echo "Error: usage: ca_to_root.sh <directory> [<port>]" >&2
  exit 1
fi
cd "$1"
shift
source ./common.sh

DNAME=$(resolve_dname "${1:-}")
derive_ca_paths
require_file "$CA_KEY"
require_file "$CA_PEM"

for f in "$ROOT_KEY" "$ROOT_PEM"; do
  if [[ -e "$f" ]]; then
    echo "Error: there is a root already: $f" >&2
    exit 1
  fi
done
name_of() { openssl x509 -in "$CA_PEM" -noout "-$1" -nameopt RFC2253 | cut -d= -f2-; }
if [[ "$(name_of subject)" != "$(name_of issuer)" ]]; then
  echo "Error: ${CA_PEM} was signed by another CA, it cannot become the root." >&2
  exit 1
fi
CA_PUB=$(openssl x509 -in "$CA_PEM" -noout -pubkey)
if [[ "$(openssl pkey -in "$CA_KEY" -passin pass: -pubout 2>/dev/null)" != "$CA_PUB" ]]; then
  echo "Error: ${CA_KEY} is not the key of ${CA_PEM}, or it has a password." >&2
  exit 1
fi

SINGLE_NAME="$CANAME"
SINGLE_KEY="$CA_KEY"
SINGLE_PEM="$CA_PEM"

ask_root_pass new
exec </dev/null   # no input from here on, openssl must not ask on the console

# In the CA directory, so that putting the files back is only a rename.
SAVED=$(mktemp -d "${CA_DIR}/.saved.XXXXXX")
DONE=0
finish() {
  if [[ "$DONE" == 0 ]]; then
    rm -f "$ROOT_KEY" "$ROOT_PEM"
    if [[ "$CA_KEY" != "$SINGLE_KEY" ]]; then rm -f "$CA_KEY" "$CA_PEM"; fi
    if [[ -e "$SAVED/ca.key" ]]; then mv -f "$SAVED/ca.key" "$SINGLE_KEY"; fi
    if [[ -e "$SAVED/ca.pem" ]]; then mv -f "$SAVED/ca.pem" "$SINGLE_PEM"; fi
    echo "Failed, the CA is unchanged." >&2
  fi
  rm -rf "$SAVED"
}
trap finish EXIT

cat > "$SAVED/ext.cnf" <<EOF
[ v3_root ]
basicConstraints = critical, CA:TRUE, pathlen:1
keyUsage = critical, keyCertSign, cRLSign
subjectKeyIdentifier = hash
EOF
if ! openssl x509 -in "$CA_PEM" -signkey "$CA_KEY" -clrext -sha256 -days "$DURATION_ROOT" \
    -set_serial "0x$(openssl rand -hex 16)" -extfile "$SAVED/ext.cnf" -extensions v3_root \
    -out "$ROOT_PEM" 2>"$SAVED/log"; then
  cat "$SAVED/log" >&2
  exit 1
fi
chmod 644 "$ROOT_PEM"
(umask 077; openssl pkey -in "$CA_KEY" -aes256 -passout env:ROOT_PASS -out "$ROOT_KEY")

# The unprotected key is removed at the end, so the new file must be usable.
if [[ "$(openssl pkey -in "$ROOT_KEY" -passin env:ROOT_PASS -pubout)" != "$CA_PUB" ]]; then
  echo "Error: ${ROOT_KEY} cannot be read back." >&2
  exit 1
fi

mv "$SINGLE_KEY" "$SAVED/ca.key"
mv "$SINGLE_PEM" "$SAVED/ca.pem"
derive_ca_paths   # from here on the names of the intermediate
./make_intermediate.sh ${1:+"$1"} "$(cd "$CA_DIR" && pwd)/root.${DNAME}.key" >"$SAVED/out"

# The new key gets the owner and the rights of the previous one.
cp -p "$SAVED/ca.key" "$SAVED/new.key"
cat "$CA_KEY" > "$SAVED/new.key"
mv -f "$SAVED/new.key" "$CA_KEY"
OLD="${SINGLE_PEM}.$(date +%Y%m%d-%H%M%S)"
mv "$SAVED/ca.pem" "$OLD"
DONE=1

echo "Done."
echo "  Root:         ${ROOT_PEM} (name and key of the previous CA)"
echo "  Intermediate: ${CA_PEM}"
echo "  Previous certificate: ${OLD}"
echo
echo "The root key is only needed again to renew the intermediate. Copy it to a"
echo "safe place, for example a USB stick, and then delete it here:"
echo "  $(cd "$CA_DIR" && pwd)/root.${DNAME}.key"
echo "Without the key or its password the intermediate cannot be renewed."
echo
echo "Also delete other copies of the previous key, they have no password."
if [[ -e "${CA_DIR}/${SINGLE_NAME}.pkcs8.key" ]]; then
  echo "  $(cd "$CA_DIR" && pwd)/${SINGLE_NAME}.pkcs8.key"
fi
