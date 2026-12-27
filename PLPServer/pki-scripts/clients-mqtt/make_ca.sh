#!/bin/bash
#
# make_ca.sh – creates root and intermediate for the client certificates of
# phones and PCs for the MQTT broker (checked by Mosquitto).
#
# Usage: ./make_ca.sh <port>
#
# What it does is in ../make_ca.sh, the settings are in pki.conf.txt.
#
set -euo pipefail
cd "$(dirname "$0")"
exec ../make_ca.sh "$@"
