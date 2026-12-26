#!/usr/bin/env bash
# Intended installation path for manual Nginx certificate deployments:
#   /etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh
# Deploy hooks run only after a successful renewal. Do not install this hook
# on the openSUSE workstation or any unrelated operational server; the Nginx
# installer plugin may already perform deployment/reload on an Ubuntu VPS.
set -euo pipefail

nginx -t
systemctl reload nginx
