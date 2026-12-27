#!/bin/bash
#
# make_intermediate.sh – renews the intermediate for the client certificates of
# phones and PCs for the MQTT broker (checked by Mosquitto).
#
# Usage: ./make_intermediate.sh <port> <root key file>
#
# What it does is in ../make_intermediate.sh, the settings are in pki.conf.txt.
#
set -euo pipefail
export CALL_DIR="$PWD"
cd "$(dirname "$0")"
../make_intermediate.sh "$@"
echo
echo "The new certificate is used after: systemctl restart mosquitto"
