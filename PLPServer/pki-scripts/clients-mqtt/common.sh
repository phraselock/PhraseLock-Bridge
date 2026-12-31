#!/bin/bash
#
# common.sh – shared functions for the PKI scripts of this directory.
#
# Sourced by make_ca.sh / make_intermediate.sh / make_server.sh /
# make_client.sh. Not meant to be executed on its own.
# clients-api and clients-mqtt have the same file: change both.
#
set -euo pipefail

PKI_CONFIG="${PKI_CONFIG:-./pki.conf.txt}"

if [[ ! -f "$PKI_CONFIG" ]]; then
  echo "Error: central config '$PKI_CONFIG' not found." >&2
  exit 1
fi

# Reads a value from the [ metadata ] section of $PKI_CONFIG, empty if it is missing.
cfg_optional() {
  { grep "^[[:space:]]*$1[[:space:]]*=" "$PKI_CONFIG" || true; } | head -n1 | cut -d'=' -f2- \
    | tr -d '\r' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'
}

# The same for a value that is required.
# Aborts with an error if the key is missing or empty.
cfg() {
  local key="$1"
  local val
  val=$(cfg_optional "$key")
  if [[ -z "$val" ]]; then
    echo "Error: parameter '${key}' missing in ${PKI_CONFIG}" >&2
    exit 1
  fi
  echo "$val"
}

# Returns true (exit code 0) if $PKI_CONFIG defines the key.
cfg_has() {
  local key="$1"
  grep -q "^[[:space:]]*${key}[[:space:]]*=" "$PKI_CONFIG"
}

require_file() {
  local f="$1"
  if [[ ! -f "$f" ]]; then
    echo "Error: required file missing: $f" >&2
    exit 1
  fi
}

# Removes all temporary working files for a CN (key/CSR/cert/...).
# Activated via "trap 'cleanup_tmp \"\$CN\"' EXIT" in the wrapper scripts,
# so it also runs on failure and cleans up partial results.
cleanup_tmp() {
  local pattern="$1"
  rm -f "${pattern}.key" "${pattern}.csr" "${pattern}.crt" "${pattern}.p12" "${pattern}.pem" "${pattern}.pkcs8.key" 2>/dev/null || true
}

# Returns "IP:<dname>" for IPv4 addresses, otherwise "DNS:<dname>" – used
# as the subjectAltName for server certificates.
san_for() {
  local name="$1"
  if [[ "$name" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "IP:${name}"
  else
    echo "DNS:${name}"
  fi
}

# Determines the dname for this run.
#
# Two variants, depending on pki.conf.txt:
#   - "dname"      set directly: fixed value (e.g. the server IP for
#                   nginx). The optional port argument is ignored.
#   - "dname_base" set instead (no "dname"): for setups with multiple
#                   instances on different ports (e.g. several Mosquitto
#                   tenants). Here the port MUST be passed as the first
#                   argument to the caller (make_ca.sh/make_server.sh/
#                   make_client.sh); the result is "<dname_base>_<port>".
resolve_dname() {
  local port="${1:-}"
  if cfg_has dname_base; then
    if [[ -z "$port" ]]; then
      echo "Error: pki.conf.txt uses dname_base – port must be passed as the first argument." >&2
      exit 1
    fi
    echo "$(cfg dname_base)_${port}"
  else
    cfg dname
  fi
}

# Derives the CA file paths from the global $DNAME. Must be called after
# DNAME has been set (via resolve_dname).
#
#   root.<dname>.pem             the root
#   root.<dname>.key             its key, protected by a password. Only needed to
#                                renew the intermediate, so it does not have to
#                                stay here
#   ca.intermediate.<dname>.pem  the intermediate, followed by its root
#   ca.intermediate.<dname>.key  its key, signs the certificates
#
# Older servers have a single CA without a root, ca.<dname>.pem and .key. Its
# files are used as long as there is no intermediate, see ca_to_root.sh.
derive_ca_paths() {
  CANAME="ca.intermediate.${DNAME}"
  if [[ ! -e "${CA_DIR}/${CANAME}.pem" && -e "${CA_DIR}/ca.${DNAME}.pem" ]]; then
    CANAME="ca.${DNAME}"
  fi
  CA_KEY="${CA_DIR}/${CANAME}.key"
  CA_PEM="${CA_DIR}/${CANAME}.pem"
  ROOT_KEY="${CA_DIR}/root.${DNAME}.key"
  ROOT_PEM="${CA_DIR}/root.${DNAME}.pem"
}

# One component of a subject for "openssl req -utf8 -subj", nothing if the value
# is empty. The characters \ / + have a meaning for openssl.
subject_part() {
  [[ -z "$2" ]] || printf '/%s=%s' "$1" "$(printf '%s' "$2" | sed 's|[\\/+]|\\&|g')"
}

# Subject of a certificate with the given CN, the rest from pki.conf.txt.
subject_for() {
  subject_part C  "$SUBJ_C"
  subject_part ST "$SUBJ_ST"
  subject_part L  "$SUBJ_L"
  subject_part OU "$SUBJ_OU"
  subject_part O  "$SUBJ_O"
  subject_part CN "$1"
  subject_part emailAddress "$SUBJ_EMAIL"
}

# Asks for the password of the root key and exports it as ROOT_PASS, unless
# the caller (install.sh) has already set it. With "new" it is asked twice.
ask_root_pass() {
  local again
  if [[ -z "${ROOT_PASS:-}" ]]; then
    read -rsp "Password of the root key: " ROOT_PASS; echo >&2
    if [[ "${1:-}" == "new" ]]; then
      read -rsp "Repeat the password: " again; echo >&2
      [[ "$ROOT_PASS" == "$again" ]] || { echo "Error: the passwords do not match." >&2; exit 1; }
    fi
  fi
  [[ -n "$ROOT_PASS" ]] || { echo "Error: the password must not be empty." >&2; exit 1; }
  export ROOT_PASS
}

# ---------------------------------------------------------------------------
# Central parameters needed by all wrapper scripts (independent of
# dname/dname_base and therefore independent of the port)
# ---------------------------------------------------------------------------
EC_CURVE=$(cfg ec_curve)
DURATION=$(cfg duration)
DURATION_ROOT=$(cfg duration_root)
CA_DIR=$(cfg ca_dir)

SUBJ_O=$(cfg subj_o)
SUBJ_C=$(cfg_optional subj_c)
SUBJ_ST=$(cfg_optional subj_st)
SUBJ_L=$(cfg_optional subj_l)
SUBJ_OU=$(cfg_optional subj_ou)
SUBJ_EMAIL=$(cfg_optional subj_email)
