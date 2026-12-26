#!/usr/bin/env bash
# Generate an ISOLATED, educational local CA + server certificate for
# api.my-ecommerce.test. This is NOT a Let's Encrypt certificate and must never
# be installed into the system trust store or published in Git.
set -euo pipefail
umask 077

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CERT_DIR="${ROOT_DIR}/certificates/lab"
LAB_HOST="api.my-ecommerce.test"
CA_DAYS="${CA_DAYS:-365}"
SERVER_DAYS="${SERVER_DAYS:-30}"

mkdir -p "$CERT_DIR"
chmod 700 "$CERT_DIR"

# --- Local educational CA ---------------------------------------------------
if [[ ! -f "${CERT_DIR}/ca.key" || ! -f "${CERT_DIR}/ca.crt" ]]; then
  openssl ecparam -name prime256v1 -genkey -noout -out "${CERT_DIR}/ca.key"
  chmod 600 "${CERT_DIR}/ca.key"
  openssl req -x509 -new -key "${CERT_DIR}/ca.key" \
    -sha256 -days "$CA_DAYS" \
    -subj "/C=VN/O=Rikkei DevOps Lab (Educational)/CN=Rikkei SS11 Bai03 Local Educational CA" \
    -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -out "${CERT_DIR}/ca.crt"
  chmod 644 "${CERT_DIR}/ca.crt"
fi

# --- Server key and CSR -----------------------------------------------------
SERVER_KEY="${CERT_DIR}/server.key"
SERVER_CRT="${CERT_DIR}/server.crt"

if [[ "${1:-}" == "--replace" ]]; then
  # Optional deterministic certificate-reload demonstration: generate a fresh
  # server certificate signed by the SAME educational CA, preserving the SAN.
  echo "Generating replacement server certificate (local reload demonstration only)..."
elif [[ -f "$SERVER_KEY" && -f "$SERVER_CRT" ]]; then
  echo "Existing laboratory certificate found; leaving it unchanged."
  echo "Use --replace to generate a replacement signed by the same local CA."
  exit 0
fi

openssl ecparam -name prime256v1 -genkey -noout -out "$SERVER_KEY"
chmod 600 "$SERVER_KEY"

EXT_FILE="$(mktemp)"
trap 'rm -f "$EXT_FILE" "${CERT_DIR}/server.csr" "${CERT_DIR}/server.ext"' EXIT
cat > "$EXT_FILE" <<EOF
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=serverAuth
subjectAltName=DNS:${LAB_HOST}
EOF
cp "$EXT_FILE" "${CERT_DIR}/server.ext"

openssl req -new -key "$SERVER_KEY" \
  -subj "/C=VN/O=Rikkei DevOps Lab (Educational)/CN=${LAB_HOST}" \
  -out "${CERT_DIR}/server.csr"

openssl x509 -req -in "${CERT_DIR}/server.csr" \
  -CA "${CERT_DIR}/ca.crt" -CAkey "${CERT_DIR}/ca.key" \
  -set_serial "0x$(openssl rand -hex 16)" \
  -days "$SERVER_DAYS" -sha256 \
  -extfile "$EXT_FILE" \
  -out "$SERVER_CRT"
chmod 644 "$SERVER_CRT"

echo "Generated local educational TLS material in ${CERT_DIR}"
echo "Issuer: Rikkei SS11 Bai03 Local Educational CA (NOT Let's Encrypt)"
echo "SAN: DNS:${LAB_HOST}"
