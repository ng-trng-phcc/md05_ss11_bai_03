#!/usr/bin/env bash
# Deliverable A — reference issuance procedure for an AUTHORIZED Ubuntu VPS.
# Fails safely by default: never issues ACME requests for the illustrative
# example domain api.my-ecommerce.com without explicit domain authorization.
set -euo pipefail

DOMAIN="${1:-api.my-ecommerce.com}"

echo "Mandatory coursework command (for an authorized Ubuntu VPS only):"
echo "  sudo certbot --nginx -d api.my-ecommerce.com --redirect"
echo
echo "Optional non-interactive reference (replace YOUR_AUTHORIZED_EMAIL):"
echo "  sudo certbot --nginx -d api.my-ecommerce.com --redirect \\"
echo "    --email YOUR_AUTHORIZED_EMAIL --agree-tos --non-interactive"
echo

if [[ "${CERTBOT_ISSUE_CONFIRM:-}" != "AUTHORIZED_DOMAIN_VERIFIED" ]]; then
  echo "REFUSED: no explicit execution confirmation supplied." >&2
  echo "Set CERTBOT_ISSUE_CONFIRM=AUTHORIZED_DOMAIN_VERIFIED and" >&2
  echo "CERTBOT_AUTHORIZED_DOMAIN to a domain you own and control." >&2
  echo "No ACME request was sent." >&2
  exit 1
fi

if [[ "${CERTBOT_AUTHORIZED_DOMAIN:-}" != "$DOMAIN" ]]; then
  echo "REFUSED: domain '$DOMAIN' does not match CERTBOT_AUTHORIZED_DOMAIN." >&2
  exit 1
fi

# --nginx selects the Nginx authenticator + installer plugin,
# -d specifies the authorized domain, --redirect requests HTTP-to-HTTPS
# redirection. Certbot may modify the selected Nginx configuration.
sudo certbot --nginx -d "$DOMAIN" --redirect "${@:2}"
