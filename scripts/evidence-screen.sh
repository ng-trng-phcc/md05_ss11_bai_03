#!/usr/bin/env bash
# Run only assignment-specific commands in a dedicated Kitty evidence window.
# Documentation views are explicitly marked; runtime views execute real requests.
set -euo pipefail
cd "$(dirname "$0")/.."
export DOCKER_HOST="${DOCKER_HOST:-unix:///run/user/$(id -u)/docker.sock}"
export NO_PROXY='*' no_proxy='*'
printf 'RIKKEI DEVOPS | MODULE 05 / SESSION 11 / EXERCISE 03\n'
printf 'Evidence %s | %s\n\n' "$1" "$(date -u '+%Y-%m-%d %H:%M:%S UTC')"
run() { printf '$ '; printf '%q ' "$@"; printf '\n'; "$@"; }
case "$1" in
  01)
    echo 'UBUNTU INSTALLATION REFERENCE — NOT EXECUTED ON OPENSUSE'
    run nl -ba certbot/install-ubuntu.sh
    echo 'Source: certbot/install-ubuntu.sh (guard rejects non-Ubuntu systems).'
    ;;
  02)
    echo 'ISSUANCE PROCEDURE REFERENCE — NO ACME REQUEST SENT'
    run bash certbot/issue-certificate.sh || [[ "$?" -eq 1 ]]
    echo 'Source: certbot/issue-certificate.sh (execution guard refused the request).'
    ;;
  03)
    echo 'PRODUCTION CONFIGURATION REFERENCE — NOT DEPLOYED'
    run sed -n '9,27p' nginx/production/https.conf
    echo 'Certificate files must already exist before production nginx -t.'
    ;;
  04)
    echo 'ACTUAL ISOLATED LAB NGINX CONFIGURATION / LISTENERS'
    run sed -n '7,20p' nginx/lab/default.conf
    run docker compose -p rikkei-ss11-bai03 exec -T nginx nginx -v
    run docker compose -p rikkei-ss11-bai03 exec -T nginx nginx -t
    run docker compose -p rikkei-ss11-bai03 exec -T nginx netstat -tlnp
    ;;
  05)
    echo 'ACTUAL HTTP REQUEST — REDIRECT PRESERVES PATH + QUERY'
    run curl --noproxy '*' -sS -i --resolve api.my-ecommerce.test:18083:127.0.0.1 \
      'http://api.my-ecommerce.test:18083/api/health?source=test'
    ;;
  06)
    echo 'ACTUAL TLS HANDSHAKE — CHAIN + HOSTNAME VALIDATION'
    echo '$ openssl s_client -connect 127.0.0.1:18443 -servername api.my-ecommerce.test'
    echo '  -verify_hostname api.my-ecommerce.test -verify_return_error'
    echo '  -CAfile certificates/lab/ca.crt </dev/null (metadata only below)'
    timeout 10 openssl s_client -connect 127.0.0.1:18443 \
      -servername api.my-ecommerce.test -verify_hostname api.my-ecommerce.test \
      -verify_return_error -CAfile certificates/lab/ca.crt </dev/null 2>&1 |
      grep -E 'subject=|issuer=|Verification:|Verified peername:|New,|Protocol:|Verify return code:'
    run openssl verify -CAfile certificates/lab/ca.crt -purpose sslserver \
      -verify_hostname api.my-ecommerce.test certificates/lab/server.crt
    echo 'Local educational CA; NOT a publicly trusted Lets Encrypt certificate.'
    ;;
  07)
    echo 'ACTUAL CERTIFICATE METADATA — NO PRIVATE KEY CONTENT'
    run openssl x509 -in certificates/lab/server.crt -noout \
      -subject -issuer -dates -serial -ext subjectAltName
    run openssl x509 -in certificates/lab/server.crt -noout -fingerprint -sha256
    ;;
  08)
    echo 'ACTUAL VERIFIED HTTPS FRONTEND — CA EXPLICITLY TRUSTED'
    run curl --noproxy '*' -sS -i --cacert certificates/lab/ca.crt \
      --resolve api.my-ecommerce.test:18443:127.0.0.1 https://api.my-ecommerce.test:18443/
    ;;
  09)
    echo 'ACTUAL HTTPS API GATEWAY FIXTURE RESPONSE + HEADERS'
    run curl --noproxy '*' -sS -i --cacert certificates/lab/ca.crt \
      --resolve api.my-ecommerce.test:18443:127.0.0.1 \
      'https://api.my-ecommerce.test:18443/api/health?source=evidence'
    ;;
  10)
    echo 'SCHEDULING DOCUMENTATION — NOT ACTIVATED ON WORKSTATION'
    run sed -n '6,33p' certbot/renewal-systemd.md
    echo 'Choose packaged timer OR cron; do not add duplicate scheduling.'
    ;;
  11)
    echo 'RENEWAL DRY-RUN PROCEDURE — NOT EXECUTED'
    run sed -n '/## Dry-run/,$p' docs/certificate-renewal-report.md
    ;;
  12)
    echo 'ACTUAL AUTOMATED LABORATORY ASSERTIONS'
    run ./scripts/verify-https.sh
    ;;
  *) echo 'Expected evidence number 01..12' >&2; exit 2 ;;
esac
