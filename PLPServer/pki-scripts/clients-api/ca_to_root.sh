#!/bin/bash
#
# ca_to_root.sh – turns the existing CA for the client certificates of
# PC, Mac and browser for the API (checked by nginx)
# into the root and creates an intermediate below it.
#
# Usage: ./ca_to_root.sh
#
# What it does is in ../ca_to_root.sh, the settings are in pki.conf.txt.
#
set -euo pipefail
cd "$(dirname "$0")"
exec ../ca_to_root.sh "$@"
