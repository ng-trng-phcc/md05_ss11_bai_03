#!/usr/bin/env bash
# Actual HTTP/TLS assertions against the isolated rikkei-ss11-bai03 laboratory.
# Every PASS line is derived from a real command result; no hardcoded PASS.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
LAB_HOST="api.my-ecommerce.test"
HTTP_PORT="${HTTP_HOST_PORT:-18083}"
HTTPS_PORT="${HTTPS_HOST_PORT:-18443}"
CA_CERT="${ROOT_DIR}/certificates/lab/ca.crt"
PROJECT="rikkei-ss11-bai03"
export DOCKER_HOST="${DOCKER_HOST:-unix:///run/user/$(id -u)/docker.sock}"
export NO_PROXY="*" no_proxy="*"

FAILURES=0
report() {
  printf '%-34s %s\n' "$1:" "$2"
  if [[ "$2" != "PASS" ]]; then
    FAILURES=$((FAILURES + 1))
  fi
  return 0
}

# Bounded readiness wait for HTTP and HTTPS listeners.
ready=0
for _ in $(seq 1 25); do
  if curl -sS -o /dev/null --max-time 2 \
    --resolve "${LAB_HOST}:${HTTP_PORT}:127.0.0.1" \
    "http://${LAB_HOST}:${HTTP_PORT}/" 2>/dev/null &&
    curl -sS --cacert "$CA_CERT" -o /dev/null --max-time 2 \
    --resolve "${LAB_HOST}:${HTTPS_PORT}:127.0.0.1" \
    "https://${LAB_HOST}:${HTTPS_PORT}/" 2>/dev/null; then
    ready=1
    break
  fi
  sleep 1
done
[[ "$ready" -eq 1 ]] && report "Bounded service readiness" "PASS" || report "Bounded service readiness" "FAIL"

# 1. Laboratory certificate existence
if [[ -f "$CA_CERT" && -f "${ROOT_DIR}/certificates/lab/ca.key" &&
      -f "${ROOT_DIR}/certificates/lab/server.crt" &&
      -f "${ROOT_DIR}/certificates/lab/server.key" ]]; then
  report "Lab certificate files" "PASS"
else
  report "Lab certificate files" "FAIL"
fi

# 2. Nginx configuration validity inside the isolated container
NGINX_TEST="$(docker compose -p "$PROJECT" exec -T nginx nginx -t 2>&1 || true)"
if grep -q "test is successful" <<< "$NGINX_TEST"; then
  report "Nginx configuration" "PASS"
else
  report "Nginx configuration" "FAIL"
fi

# 3. HTTP listener availability
HTTP_CODE="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 5 \
  --resolve "${LAB_HOST}:${HTTP_PORT}:127.0.0.1" \
  "http://${LAB_HOST}:${HTTP_PORT}/" 2>/dev/null || true)"
[[ -n "$HTTP_CODE" && "$HTTP_CODE" != "000" ]] && report "HTTP listener" "PASS" || report "HTTP listener" "FAIL"

# 4. HTTPS listener availability (validated TLS handshake)
HTTPS_CODE="$(curl -sS --cacert "$CA_CERT" -o /dev/null -w '%{http_code}' --max-time 5 \
  --resolve "${LAB_HOST}:${HTTPS_PORT}:127.0.0.1" \
  "https://${LAB_HOST}:${HTTPS_PORT}/" 2>/dev/null || true)"
[[ -n "$HTTPS_CODE" && "$HTTPS_CODE" != "000" ]] && report "HTTPS listener" "PASS" || report "HTTPS listener" "FAIL"

# 5-7. HTTP-to-HTTPS redirect, path and query preservation
REDIRECT_HEADERS="$(curl -sS -i --max-time 5 \
  --resolve "${LAB_HOST}:${HTTP_PORT}:127.0.0.1" \
  "http://${LAB_HOST}:${HTTP_PORT}/api/health?source=test" 2>/dev/null || true)"
STATUS_LINE="$(sed -n '1p' <<< "$REDIRECT_HEADERS")"
LOCATION="$(awk 'tolower($1)=="location:" {print $2}' <<< "$REDIRECT_HEADERS" | tr -d '\r')"
EXPECTED_LOCATION="https://${LAB_HOST}:${HTTPS_PORT}/api/health?source=test"

if grep -qE '^HTTP/1\.1 301 ' <<< "$STATUS_LINE"; then
  report "HTTP-to-HTTPS redirect" "PASS"
else
  report "HTTP-to-HTTPS redirect" "FAIL"
fi
if [[ "$LOCATION" == "https://${LAB_HOST}:${HTTPS_PORT}/"* ]]; then
  report "Redirect target HTTPS + host" "PASS"
else
  report "Redirect target HTTPS + host" "FAIL"
fi

# Following the real redirect must finish at HTTP 200 after exactly one hop.
FOLLOW="$(curl -fsS -L --max-redirs 2 --max-time 10 --cacert "$CA_CERT" \
  --resolve "${LAB_HOST}:${HTTP_PORT}:127.0.0.1" \
  --resolve "${LAB_HOST}:${HTTPS_PORT}:127.0.0.1" \
  -o /dev/null -w '%{http_code} %{num_redirects}' \
  "http://${LAB_HOST}:${HTTP_PORT}/api/health?source=test" 2>/dev/null || true)"
[[ "$FOLLOW" == '200 1' ]] && report "Redirect without loop" "PASS" || report "Redirect without loop" "FAIL"

if openssl verify -CAfile "$CA_CERT" -purpose sslserver \
  -verify_hostname "$LAB_HOST" "${ROOT_DIR}/certificates/lab/server.crt" >/dev/null 2>&1; then
  report "Certificate validity and purpose" "PASS"
else
  report "Certificate validity and purpose" "FAIL"
fi
if [[ "$LOCATION" == "$EXPECTED_LOCATION" ]]; then
  report "Redirect path and query" "PASS"
else
  report "Redirect path and query" "FAIL"
fi

# 8. Certificate chain validation via curl --cacert (no -k / --insecure)
CHAIN_OUT="$(curl -sS --cacert "$CA_CERT" -o /dev/null -w '%{http_code}' --max-time 5 \
  --resolve "${LAB_HOST}:${HTTPS_PORT}:127.0.0.1" \
  "https://${LAB_HOST}:${HTTPS_PORT}/frontend-health" 2>&1 || true)"
[[ "$CHAIN_OUT" == "200" ]] && report "TLS certificate chain" "PASS" || report "TLS certificate chain" "FAIL"

# 9. Certificate hostname validation via openssl s_client
S_CLIENT_OUT="$(timeout 10 openssl s_client -connect "127.0.0.1:${HTTPS_PORT}" \
  -servername "$LAB_HOST" -verify_hostname "$LAB_HOST" \
  -verify_return_error -CAfile "$CA_CERT" </dev/null 2>&1 || true)"
if grep -q "Verify return code: 0 (ok)" <<< "$S_CLIENT_OUT" &&
   grep -q "Verification: OK" <<< "$S_CLIENT_OUT"; then
  report "TLS hostname verification" "PASS"
else
  report "TLS hostname verification" "FAIL"
fi

# 10. HTTPS frontend access
FRONTEND_HEADERS="$(curl -sS --cacert "$CA_CERT" -D - -o /dev/null --max-time 5 \
  --resolve "${LAB_HOST}:${HTTPS_PORT}:127.0.0.1" \
  "https://${LAB_HOST}:${HTTPS_PORT}/" 2>/dev/null || true)"
if grep -qi '^HTTP/1.1 200 ' <<< "$FRONTEND_HEADERS" &&
   grep -qi '^X-Upstream-App: rikkei-ss11-bai03-frontend' <<< "$FRONTEND_HEADERS"; then
  report "HTTPS frontend access" "PASS"
else
  report "HTTPS frontend access" "FAIL"
fi

# 11. HTTPS API Gateway (educational fixture) access
BACKEND_JSON="$(curl -sS --cacert "$CA_CERT" --max-time 5 \
  --resolve "${LAB_HOST}:${HTTPS_PORT}:127.0.0.1" \
  "https://${LAB_HOST}:${HTTPS_PORT}/api/health" 2>/dev/null || true)"
if grep -q '"service": "api-gateway"' <<< "$BACKEND_JSON" &&
   grep -q '"upstream": "rikkei-ss11-bai03-backend"' <<< "$BACKEND_JSON"; then
  report "HTTPS API Gateway access" "PASS"
else
  report "HTTPS API Gateway access" "FAIL"
fi

# 12. X-Forwarded-Proto: https observed by the backend
REQ_INFO="$(curl -sS --cacert "$CA_CERT" --max-time 5 \
  --resolve "${LAB_HOST}:${HTTPS_PORT}:127.0.0.1" \
  "https://${LAB_HOST}:${HTTPS_PORT}/api/request-info" 2>/dev/null || true)"
if python3 -c 'import json,sys; d=json.load(sys.stdin); h=d["headers"]; assert h["host"] == "api.my-ecommerce.test"; assert h["x-real-ip"]; assert h["x-forwarded-for"].split(",")[-1].strip() == h["x-real-ip"]; assert h["x-forwarded-proto"] == "https"; assert d["peerAddress"] == "127.0.0.1"' <<< "$REQ_INFO"; then
  report "Forwarded HTTPS protocol" "PASS"
else
  report "Forwarded HTTPS protocol" "FAIL"
fi

echo
printf 'Certificate issuer: %s\n' "$(openssl x509 -in "${ROOT_DIR}/certificates/lab/server.crt" -noout -issuer)"
echo "Let's Encrypt issuance: NOT EXECUTED"
echo "Certbot renewal dry-run: NOT EXECUTED"
echo
if [[ "$FAILURES" -eq 0 ]]; then
  echo "Overall laboratory verification: PASS"
  exit 0
else
  echo "Overall laboratory verification: FAIL (${FAILURES} failed assertion(s))"
  exit 1
fi
