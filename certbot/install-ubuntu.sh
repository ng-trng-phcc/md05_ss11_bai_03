#!/usr/bin/env bash
# Ubuntu VPS reference procedure (Deliverable A) — NOT executed on the
# openSUSE Tumbleweed workstation. Run only on an authorized Ubuntu VPS
# where Nginx is intended to serve an owned, DNS-configured domain.
#
# The assignment explicitly requests the apt-based Certbot packages:
set -euo pipefail

if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  if [[ "${ID:-}" != "ubuntu" ]]; then
    echo "REFUSED: this installation reference targets Ubuntu (detected: ${PRETTY_NAME:-unknown})." >&2
    echo "Do not run Ubuntu apt commands on another distribution." >&2
    exit 1
  fi
fi

sudo apt update

# If Nginx is not already installed on the intended Ubuntu VPS:
sudo apt install -y nginx

sudo apt install -y \
  certbot \
  python3-certbot-nginx

# Verification:
certbot --version
sudo certbot plugins
nginx -v

# Notes:
#   certbot                 -> ACME client that manages Let's Encrypt certificates.
#   python3-certbot-nginx   -> Nginx authenticator/installer plugin; can assist with
#                              domain validation and HTTPS virtual host configuration.
#   Package availability and bundled renewal scheduling vary by Ubuntu release
#   and installation method. Official certbot.eff.org instructions also describe
#   a Snap installation; treat that as an alternative, never mix multiple Certbot
#   installations on the same host.
