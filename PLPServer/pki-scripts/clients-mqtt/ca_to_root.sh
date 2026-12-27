#!/bin/bash
#
# ca_to_root.sh – turns the existing CA for the client certificates of
# phones and PCs for the MQTT broker (checked by Mosquitto)
# into the root and creates an intermediate below it.
#
# Usage: ./ca_to_root.sh <port>
#
# What it does is in ../ca_to_root.sh, the settings are in pki.conf.txt.
#
set -euo pipefail
cd "$(dirname "$0")"
exec ../ca_to_root.sh "$@"
