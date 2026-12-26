# Automatic certificate renewal — systemd timer (preferred)

Certbot installations on Ubuntu commonly include a packaged systemd timer that
runs `certbot renew` periodically. Inspect the actual installation before
creating any additional scheduler:

```bash
systemctl list-timers --all | grep certbot
systemctl status certbot.timer
systemctl cat certbot.timer
systemctl cat certbot.service
```

If the packaged timer exists but is not enabled, the reference command is:

```bash
sudo systemctl enable --now certbot.timer
```

Verify activation:

```bash
systemctl list-timers --all certbot.timer
```

Inspect renewal execution and logs:

```bash
sudo journalctl -u certbot.service
```

## Why `certbot renew` (never scheduled `--force-renewal`)

`sudo certbot renew` checks all Certbot-managed lineages and attempts renewal
only when a certificate is due according to Certbot's current renewal policy.
Since Certbot 4.0.0 a certificate is considered due when less than one third
of its lifetime remains (1/2 for certificates of 10 days or less); older
versions used a fixed 30-day threshold. Therefore `certbot renew` does not
issue a new certificate on every run and is safe to schedule frequently.

Do **not** schedule `sudo certbot renew --force-renewal`: it ignores expiry
and forces issuance on every run, risking Let's Encrypt rate limits.

Randomized scheduling (the `RandomizedDelaySec` typically present in packaged
timers) spreads ACME requests across time; Let's Encrypt explicitly recommends
randomized renewal times.

## Installation-method caveat

Timer unit names and bundled renewal scheduling vary by OS and installation
method. For a Snap-based Certbot installation, use the Snap-managed renewal
mechanism rather than blindly enabling an apt timer. Do not enable cron and a
redundant systemd timer simultaneously.

## Deployment

A successfully renewed certificate must be loaded by the running Nginx process.
For manual installations, place `deploy-hook-reload-nginx.sh` under
`/etc/letsencrypt/renewal-hooks/deploy/` (see that file). The `--nginx` plugin
may already handle deployment/reload, so avoid duplicating hooks.

## Validation procedure (requires a real Certbot-managed lineage)

```bash
sudo certbot renew --dry-run
```

The dry run uses the staging environment and does not replace production
certificates. It requires an authorized domain, working ACME challenge reachability
and an existing valid renewal lineage.

**Status in this coursework laboratory:** renewal command configuration and
scheduling references VERIFIED; actual Let's Encrypt renewal dry-run NOT EXECUTED
(the isolated laboratory uses a locally generated educational CA certificate,
which is not a Certbot-managed lineage).
