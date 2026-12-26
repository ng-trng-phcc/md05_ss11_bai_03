# Báo cáo tự động gia hạn certificate

## Lifetime scenario

Bài giảng dùng kịch bản truyền thống 90 ngày. Let's Encrypt FAQ hiện vẫn mô tả
default 90-day certificate, nhưng profiles hiện tại có profile 45 ngày và
short-lived khoảng 6 ngày. Không hard-code scheduler theo một lifetime vĩnh viễn.

## Cơ chế `certbot renew`

```bash
sudo certbot renew
```

Lệnh duyệt các renewal lineages được Certbot quản lý và chỉ thử renew khi đến hạn
theo policy hiện tại. Certbot User Guide hiện nêu từ version 4.0: thường ready khi
còn dưới 1/3 lifetime, hoặc 1/2 với lifetime <=10 ngày; bản cũ dùng ngưỡng 30 ngày.

Vì vậy, `renew` có thể chạy thường xuyên mà đa số lần không phát hành certificate
mới. Không schedule:

```bash
sudo certbot renew --force-renewal
```

`--force-renewal` không phù hợp scheduled production task vì gây issuance lặp và
có thể chạm rate limits.

## Systemd timer (preferred)

Trước khi enable, inspect installation thật:

```bash
systemctl list-timers --all | grep certbot
systemctl status certbot.timer
systemctl cat certbot.timer
systemctl cat certbot.service
```

Nếu packaged timer tồn tại nhưng chưa bật:

```bash
sudo systemctl enable --now certbot.timer
systemctl list-timers --all certbot.timer
sudo journalctl -u certbot.service
```

Ubuntu Noble package file list thực tế có `certbot.service`, `certbot.timer` và
`/etc/cron.d/certbot`; Snap hoặc release khác có thể khác, nên không mù quáng enable
apt timer. Systemd timer có thể randomize delay để phân tán ACME requests.

## Cron alternative

Root's personal crontab (`sudo crontab -e`, không username field):

```cron
17 3,15 * * * /usr/bin/certbot renew --quiet
```

File `/etc/cron.d/letsencrypt-renew` cần thêm user:

```cron
17 3,15 * * * root /usr/bin/certbot renew --quiet
```

Binary path phải khớp installation thật. Chọn một scheduler; không bật cron và
packaged systemd timer trùng lặp. `--quiet` giảm noise nhưng vẫn trả error.

## Deploy hook reload Nginx

File [deploy-hook-reload-nginx.sh](../certbot/deploy-hook-reload-nginx.sh) dự kiến
cài tại:

```text
/etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh
```

```bash
#!/usr/bin/env bash
set -euo pipefail
nginx -t
systemctl reload nginx
```

Deploy hook chạy sau renewal thành công. `nginx -t` trước reload; reload để Nginx
đọc certificate mới mà không full restart. `--nginx` plugin có thể đã reload,
tránh hook trùng.

## Dry-run

```bash
sudo certbot renew --dry-run
```

Dry-run dùng staging, kiểm tra challenge/connectivity/renewal config và không thay
production certificate. Cần authorized domain và Certbot-managed lineage. Không
fabricate output thành công.

```text
Renewal command configuration: VERIFIED
Renewal scheduling reference: VERIFIED
Actual Let's Encrypt renewal dry-run: NOT EXECUTED
```

Certificate OpenSSL của lab không phải Certbot lineage, nên không dùng làm evidence
cho Let's Encrypt dry-run.
