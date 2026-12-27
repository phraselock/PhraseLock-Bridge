#!/bin/bash
#
# make_intermediate.sh – renews the intermediate for the client certificates of
# PC, Mac and browser for the API (checked by nginx).
#
# Usage: ./make_intermediate.sh <root key file>
#
# What it does is in ../make_intermediate.sh, the settings are in pki.conf.txt.
#
set -euo pipefail
export CALL_DIR="$PWD"
cd "$(dirname "$0")"
../make_intermediate.sh "$@"
echo
echo "The new certificate is used after: systemctl reload nginx"
