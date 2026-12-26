# Module 05 / Session 11 / Bài 03 — Nginx HTTPS & Certbot

Hai deliverable độc lập:

- **A — Production reference:** Ubuntu VPS được ủy quyền, domain minh họa
  `api.my-ecommerce.com`; command/config Certbot và Let's Encrypt.
- **B — Lab đã chạy thật:** `api.my-ecommerce.test`, educational CA riêng, Nginx
  **1.30.9**, rootless Docker, không public service/DNS hoặc global trust.

**Let's Encrypt issuance và Certbot renewal dry-run thật: NOT EXECUTED.** Domain
minh họa không được coi là đã có ownership. Lab chứng minh TLS/redirect thực tế,
không được mô tả thành chứng chỉ công cộng.

## 1. Mục tiêu, HTTPS và nguồn kế thừa

HTTPS là HTTP trên TLS, bảo vệ confidentiality/integrity in transit. Client kiểm
tra CA chain, SAN hostname và validity period. Certificate gắn public key với
server identity; private key phải giữ kín. Nginx terminate TLS rồi forward HTTP
nội bộ; distributed production có thể cần TLS/mTLS ở upstream.

HTTPS loại cảnh báo do dùng plaintext khi cấu hình đúng, không bảo đảm website
đáng tin hoặc SEO cao. Browser hiện đại có thể không dùng padlock xanh truyền thống.

Bài 01 (basic proxy) hoàn tất tại `8f46631aee36ec7c104bb2fa52094df14e241aae`;
Bài 02 (path routing) hoàn tất tại `0e890761a3bdb9a4b7d873a1f5657f78330c1971`.
Frontend React và backend giáo dục được lấy bằng `git archive` **commit bài 02**,
không copy working tree đang sửa. Chỉ đổi identity cho bài 03. Backend là fixture
API Gateway, không có auth/service discovery/database của production gateway.
Chi tiết [provenance/preflight](docs/evidence/preflight.md).

## 2. Ubuntu Certbot (reference, NOT EXECUTED trên openSUSE)

```bash
sudo apt update
# Nếu Nginx chưa được cài:
sudo apt install -y nginx
sudo apt install -y \
  certbot \
  python3-certbot-nginx
certbot --version
sudo certbot plugins
nginx -v
```

`certbot` là ACME client; `python3-certbot-nginx` cung cấp Nginx plugin. Package
availability/scheduler phụ thuộc Ubuntu release và installation method. EFF cũng
có Snap instructions; dùng như alternative, không trộn apt/Snap installations.

Production cần domain được ủy quyền, DNS A/AAAA đúng, Nginx site hoạt động và public
reachability. **HTTP-01 bắt buộc public TCP 80**; phục vụ HTTPS dùng TCP 443. VM
local-only sau NAT không tự đủ điều kiện. DNS-01 dùng TXT `_acme-challenge` khi có
DNS control hợp lệ. Không sửa DNS/firewall tự động.

Initial site: [http-only.conf](nginx/production/http-only.conf). Install tại
`/etc/nginx/sites-available/api.my-ecommerce.com`, enable symlink vào
`sites-enabled`, `sudo nginx -t`, rồi `sudo systemctl reload nginx`. Không overwrite
site hiện có; xem [prerequisites và lệnh an toàn](docs/certificate-prerequisites.md).

## 3. Certificate issuance

```bash
sudo certbot --nginx \
  -d api.my-ecommerce.com \
  --redirect
```

`--nginx` chọn authentication + installation plugin; `-d` chọn domain;
`--redirect` yêu cầu HTTP→HTTPS. Sau validation, Certbot lấy/cài certificate và có
thể chỉnh selected Nginx site. [Script issuance](certbot/issue-certificate.sh) chặn
thực thi nếu thiếu explicit domain authorization và confirmation.

Alternative certificate-only:

```bash
sudo certbot certonly --nginx -d api.my-ecommerce.com
sudo certbot certificates
```

`certonly` không tự cài final HTTPS vhost. `cert.pem` là leaf, `chain.pem` là
intermediates, `fullchain.pem` là leaf + intermediate chain, `privkey.pem` là private
key. Lineage dưới `/etc/letsencrypt/live/<certificate-name>/` có thể mang suffix;
kiểm tra actual name trước khi dùng paths.

## 4. Manual production HTTPS Nginx

[Full configuration](nginx/production/https.conf):

```nginx
server {
    listen 80;
    server_name api.my-ecommerce.com;
    return 301 https://api.my-ecommerce.com$request_uri;
}

server {
    listen 443 ssl;
    server_name api.my-ecommerce.com;
    ssl_certificate /etc/letsencrypt/live/api.my-ecommerce.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/api.my-ecommerce.com/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;

    location /api/ {
        proxy_pass http://127.0.0.1:8080;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

`ssl_certificate` gửi PEM certificate/chain công khai (leaf trước intermediate).
`ssl_certificate_key` trỏ tới secret key, **không publish**. Canonical hostname cố
định tránh redirect theo Host không tin cậy; `$request_uri` giữ path/query. 301 là
permanent redirect, có thể được cache; không gửi secret ban đầu qua HTTP.

**Production `nginx -t` chưa được chạy:** certificate files chưa tồn tại. Không
nhầm syntax/runtime validation lab với validation production.

## 5. Kiến trúc laboratory và tái lập

```text
Local client --HTTP 127.0.0.1:18083--> Nginx :80
                                         |
                          301 HTTPS :18443 (giữ path/query)
                                         |
               127.0.0.1:18443 --> Nginx :443 [TLS termination]
                                      /              \
                         /api/ -> :8080            / -> :3000
                         API fixture               React frontend
                       (shared loopback network namespace)
```

Compose project `rikkei-ss11-bai03`, riêng container/network/certificates. Chỉ
Nginx publish loopback; frontend/backend không publish port. **18083/18443 là host
mappings**, Nginx internal vẫn 80/443. Redirect lab thêm `:18443` để client theo đúng
mapping; production chuẩn không cần explicit `:443`.

```bash
export DOCKER_HOST=unix:///run/user/$(id -u)/docker.sock # rootless engine ở host này
cp .env.example .env
./scripts/generate-lab-certificates.sh
docker compose -p rikkei-ss11-bai03 config -q
docker compose -p rikkei-ss11-bai03 up -d --build
docker compose -p rikkei-ss11-bai03 exec -T nginx nginx -t
./scripts/verify-https.sh
```

Muốn đổi HTTPS host port: export giá trị, render
`HTTPS_HOST_PORT=19443 envsubst '${HTTPS_HOST_PORT}' < nginx/lab/default.conf.template > nginx/lab/default.conf`,
đồng bộ `.env` và environment khi chạy verifier. Chọn cổng trống trước startup.
Certificates ngắn hạn; nếu đã hết hạn, dừng lab và xóa **riêng generated lab material**
hoặc dùng `--replace` cho server khi CA vẫn còn hiệu lực, rồi khởi động lại. Mọi key
được tạo mới tại máy người tái lập; không clone key từ repository.

## 6. Kết quả HTTP/TLS/HTTPS thực tế

```bash
curl --noproxy '*' -i \
  --resolve api.my-ecommerce.test:18083:127.0.0.1 \
  'http://api.my-ecommerce.test:18083/api/health?source=test'
```

Observed: `HTTP/1.1 301 Moved Permanently`,
`Location: https://api.my-ecommerce.test:18443/api/health?source=test`.
Follow redirect chỉ một hop tới 200, không loop.

```bash
curl --noproxy '*' -v --cacert certificates/lab/ca.crt \
  --resolve api.my-ecommerce.test:18443:127.0.0.1 \
  https://api.my-ecommerce.test:18443/
curl --noproxy '*' -v --cacert certificates/lab/ca.crt \
  --resolve api.my-ecommerce.test:18443:127.0.0.1 \
  https://api.my-ecommerce.test:18443/api/health
openssl s_client -connect 127.0.0.1:18443 \
  -servername api.my-ecommerce.test -verify_hostname api.my-ecommerce.test \
  -verify_return_error -CAfile certificates/lab/ca.crt </dev/null
```

Observed: TLS 1.3, chain/hostname verification OK, frontend/API đều 200, upstream
identity đúng bài 03. Backend diagnostic nhận `X-Forwarded-Proto=https` cùng Host,
X-Real-IP/XFF; immediate TCP connection upstream vẫn HTTP loopback.

Issuer: **Rikkei SS11 Bai03 Local Educational CA**, không phải Let's Encrypt.
Không `curl -k`, không thay trust store hay `/etc/hosts`.

## 7. Câu hỏi bẫy: automatic certificate renewal

**Dùng systemd timer có sẵn của Certbot hoặc cron phù hợp để định kỳ chạy
`certbot renew`. Kiểm tra bằng `certbot renew --dry-run` khi có authorized,
correctly configured Certbot-managed lineage.** Không dùng forced renewal lặp lại.

```bash
systemctl list-timers --all | grep certbot
systemctl status certbot.timer
systemctl cat certbot.timer
systemctl cat certbot.service
# Chỉ nếu packaged timer tồn tại nhưng chưa enable:
sudo systemctl enable --now certbot.timer
systemctl list-timers --all certbot.timer
sudo journalctl -u certbot.service
```

Cron alternative trong root crontab (`sudo crontab -e`):

```cron
17 3,15 * * * /usr/bin/certbot renew --quiet
```

Trong `/etc/cron.d/`, thêm field username `root` trước executable. Chạy hai lần/ngày,
Certbot chỉ renew khi phù hợp; binary path cần khớp installation. Không enable cron
và systemd timer trùng lặp; Snap có thể có scheduler/unit names khác.

Lifetime 90 ngày là teaching scenario, không fixed forever; profiles/policies có
thể ngắn hơn. Dùng policy của installed Certbot thay vì tự force issuance.

```bash
sudo certbot renew --dry-run
```

Dry-run dùng staging, không thay production cert; **NOT EXECUTED trong lab** vì cert
OpenSSL không phải Certbot lineage. Configuration/scheduling reference được verify,
không báo một ACME result giả.

Manual Nginx install có thể dùng deploy hook tại
`/etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
nginx -t
systemctl reload nginx
```

Chỉ reload sau renewal thành công; plugin Nginx có thể đã làm việc này, không thêm
hook trùng. [Systemd reference](certbot/renewal-systemd.md),
[cron example](certbot/renewal-cron.example), [deploy hook](certbot/deploy-hook-reload-nginx.sh).

## 8. Evidence thật

Ảnh 01–03, 10–11 là **documentation**, không phải proof đã install/issue/enable
production. Ảnh 04–09, 12 là command output runtime thật trong lab.

![01 Ubuntu installation reference](homework/session_11/exercise_03/01_certbot_ubuntu_installation_commands.png)
![02 Issuance reference](homework/session_11/exercise_03/02_certbot_certificate_issuance_command.png)
![03 Production configuration](homework/session_11/exercise_03/03_nginx_https_configuration.png)
![04 Nginx validation](homework/session_11/exercise_03/04_nginx_lab_configuration_valid.png)
![05 Redirect](homework/session_11/exercise_03/05_http_to_https_redirect.png)
![06 TLS verification](homework/session_11/exercise_03/06_tls_certificate_verification.png)
![07 Certificate metadata](homework/session_11/exercise_03/07_tls_certificate_details.png)
![08 HTTPS frontend](homework/session_11/exercise_03/08_https_frontend_access.png)
![09 HTTPS API Gateway](homework/session_11/exercise_03/09_https_api_gateway_access.png)
![10 Renewal scheduling reference](homework/session_11/exercise_03/10_certbot_automatic_renewal_configuration.png)
![11 Dry-run procedure, not execution](homework/session_11/exercise_03/11_certbot_renewal_dry_run_procedure.png)
![12 Automated laboratory verification](homework/session_11/exercise_03/12_https_verification_passed.png)

Hash ảnh: [screenshots.sha256](homework/session_11/exercise_03/screenshots.sha256).

## 9. Báo cáo và cleanup

- [Official research](docs/research-notes.md)
- [Certificate prerequisites](docs/certificate-prerequisites.md)
- [HTTPS configuration report](docs/https-configuration-report.md)
- [Renewal report](docs/certificate-renewal-report.md)
- [Verification observations](docs/verification-results.md)
- [Executed vs reference commands](homework/session_11/exercise_03/linux_commands.txt)
- [Sensitive information audit](docs/evidence/security-audit.md)

```bash
docker compose -p rikkei-ss11-bai03 down --remove-orphans
```

Chỉ cleanup tài nguyên bài 03; không global Docker prune, không sửa service/DNS/
firewall/VM của bài khác. Generated lab keys giữ local với restrictive permissions,
toàn bộ `certificates/` bị loại khỏi Git và Release.
