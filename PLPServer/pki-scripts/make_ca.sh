#!/bin/bash
#
# make_ca.sh – creates the CA of an area: a root and an intermediate below it.
#
# Called through clients-api/make_ca.sh and clients-mqtt/make_ca.sh:
#   clients-api/make_ca.sh
#   clients-mqtt/make_ca.sh <port>    (e.g. 8883, each port has its own CA)
#
# The root signs only the intermediate, the intermediate signs all
# certificates of the area. Every area has a root of its own: with a common
# one, Mosquitto would also accept the certificates of the API.
#
# The password for the root key is asked for, or taken from the environment
# variable ROOT_PASS. Names, subject and validity come from pki.conf.txt.
#
# Run this only once per area: it refuses to run if a CA with the same name
# exists, because a new one invalidates all certificates signed before.
#
set -euo pipefail
SHARED_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SHARED_DIR/common.sh"

DNAME=$(resolve_dname "${1:-}")
derive_ca_paths

for f in "$CA_KEY" "$CA_PEM" "$ROOT_KEY" "$ROOT_PEM"; do
  if [[ -e "$f" ]]; then
    echo "Error: CA already exists: $f" >&2
    echo "       Only delete it deliberately before creating a new CA." >&2
    exit 1
  fi
done

ask_root_pass new
exec </dev/null   # no input from here on, openssl must not ask on the console
mkdir -p "$CA_DIR"

# A failure must not leave half a CA behind, the next run would refuse it.
trap 'rm -f "$CA_KEY" "$CA_PEM" "$ROOT_KEY" "$ROOT_PEM"' EXIT

ROOT_EXT=$(cat <<EOF
[ req ]
distinguished_name = dn
[ dn ]
[ v3_root ]
basicConstraints = critical, CA:TRUE, pathlen:1
keyUsage = critical, keyCertSign, cRLSign
subjectKeyIdentifier = hash
EOF
)

# The key is encrypted from the start, it is never on the disk unprotected.
openssl genpkey -algorithm EC -pkeyopt "ec_paramgen_curve:${EC_CURVE}" \
    -aes256 -pass env:ROOT_PASS -out "$ROOT_KEY" 2>/dev/null
chmod 600 "$ROOT_KEY"

openssl req -new -x509 -sha256 -key "$ROOT_KEY" -passin env:ROOT_PASS \
    -out "$ROOT_PEM" -days "$DURATION_ROOT" -subj "$(subject_for "${DNAME} Root CA")" \
    -extensions v3_root -config <(echo "$ROOT_EXT")
chmod 644 "$ROOT_PEM"

"$SHARED_DIR/make_intermediate.sh" ${1:+"$1"} "$ROOT_KEY"
trap - EXIT

echo
echo "The root key is only needed again to renew the intermediate. Copy it to a"
echo "safe place, for example a USB stick, and then delete it here:"
echo "  $(cd "$CA_DIR" && pwd)/root.${DNAME}.key"
echo "Without the key or its password the intermediate cannot be renewed."
