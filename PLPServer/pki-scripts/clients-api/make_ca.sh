#!/bin/bash
#
# make_ca.sh – creates root and intermediate for the client certificates of
# PC, Mac and browser for the API (checked by nginx).
#
# Usage: ./make_ca.sh
#
# What it does is in ../make_ca.sh, the settings are in pki.conf.txt.
#
set -euo pipefail
cd "$(dirname "$0")"
exec ../make_ca.sh "$@"
