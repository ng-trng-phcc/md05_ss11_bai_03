# Báo cáo cấu hình HTTPS — Module 05 / Session 11 / Exercise 03

## Deliverables

- **A — Production reference:** Ubuntu VPS được ủy quyền, `api.my-ecommerce.com`,
  Certbot + Let's Encrypt. Chỉ cung cấp command/configuration; không chạy ACME.
- **B — Executable lab:** `api.my-ecommerce.test`, local educational CA, Nginx
  cô lập trong `rikkei-ss11-bai03`.

## HTTPS và TLS

HTTPS là HTTP transported over TLS. TLS bảo vệ confidentiality và integrity in
transit. Certificate liên kết public key với server identity; client kiểm tra chain,
hostname trong SAN và validity period. Private key chỉ tồn tại phía server và phải
giữ confidential.

TLS termination tại Nginx cho phép upstream dùng HTTP nội bộ trong lab. Đây là
quyết định phù hợp cho shared localhost namespace, không phải mặc định an toàn cho
mọi hệ thống production phân tán. HTTPS cũng không tự động bảo đảm website đáng
tin hoặc ranking SEO cao; browser hiện đại có thể không còn hiển thị padlock xanh.

## Provenance

- Exercise 01: `8f46631aee36ec7c104bb2fa52094df14e241aae`.
- Exercise 02: `0e890761a3bdb9a4b7d873a1f5657f78330c1971`.

Source frontend/backend được archive từ commit đã hoàn tất của Exercise 02; không
copy working tree đang sửa. Frontend/backend được đổi namespace/name cho bài 03.
Backend là educational fixture, không phải production API Gateway; endpoint chẩn
đoán `/api/health`, `/api/request-info` tồn tại để verify routing/headers.

## Ubuntu Certbot

```bash
sudo apt update
sudo apt install -y nginx
sudo apt install -y \
  certbot \
  python3-certbot-nginx

certbot --version
sudo certbot plugins
nginx -v
```

`certbot` là ACME client; `python3-certbot-nginx` là integration plugin. Certbot
official instructions có thể mô tả Snap alternative tùy OS/method; không trộn hai
installation methods trên cùng host. Đây là Ubuntu reference, không chạy trên
openSUSE workstation.

## Issuance

Lệnh bắt buộc:

```bash
sudo certbot --nginx \
  -d api.my-ecommerce.com \
  --redirect
```

`--nginx` chọn Nginx authentication/installer, `-d` chọn hostname, `--redirect`
request HTTP→HTTPS. Certbot có thể modify config sau domain validation thành công.

Non-interactive reference:

```bash
sudo certbot --nginx \
  -d api.my-ecommerce.com \
  --redirect \
  --email YOUR_AUTHORIZED_EMAIL \
  --agree-tos \
  --non-interactive
```

`YOUR_AUTHORIZED_EMAIL` là placeholder.

Manual/cert-only alternative:

```bash
sudo certbot certonly --nginx -d api.my-ecommerce.com
sudo certbot certificates
```

Typical lineage:

```text
/etc/letsencrypt/live/api.my-ecommerce.com/
├── cert.pem       # leaf certificate
├── chain.pem      # intermediate chain
├── fullchain.pem  # leaf + intermediate chain
└── privkey.pem    # private key, never publish
```

Real lineage name may have suffix; verify with `certbot certificates`.

## Manual production Nginx HTTPS

See [nginx/production/https.conf](../nginx/production/https.conf). Key properties:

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
}
```

`ssl_certificate` là public PEM/chain được gửi cho client; `fullchain.pem` đặt
leaf trước intermediate. `ssl_certificate_key` là secret private key. Redirect
dùng canonical configured hostname, không tin Host tùy ý. `$request_uri` giữ path
và query. Production `nginx -t` chỉ PASS sau khi certificate files thật sự tồn tại.

Các locations giữ kiến trúc cũ:

- `/api/` → `http://127.0.0.1:8080`
- `/` → `http://127.0.0.1:3000`
- `Host`, `X-Real-IP`, `X-Forwarded-For`, `X-Forwarded-Proto $scheme`

## Laboratory architecture

```text
Local HTTP client
        |
        | 127.0.0.1:18083 -> Nginx :80
        v
HTTP 301 -> https://api.my-ecommerce.test:18443$request_uri
        |
        | 127.0.0.1:18443 -> Nginx :443 (TLS termination)
        v
   /api/ -> 127.0.0.1:8080 backend fixture
   /     -> 127.0.0.1:3000 frontend fixture
```

Nginx internal listeners vẫn là 80/443. Host mappings `18083` và `18443` chỉ thuộc
lab; production chuẩn dùng 80/443 nên không cần `:443` trong redirect. Frontend và
backend không publish trực tiếp. Compose `network_mode: service:nginx` mô phỏng
localhost upstream của previous SS11 exercises.

## TLS certificate lab

`./scripts/generate-lab-certificates.sh` tạo CA riêng và server EC key/cert:

- SAN: `DNS:api.my-ecommerce.test`
- EKU: `serverAuth`
- validity ngắn cho giáo dục
- private key mode 0600
- certificate directory nằm trong `.gitignore`
- CA key không mount vào Nginx, không cài global trust

Client trust explicit bằng `curl --cacert certificates/lab/ca.crt`; không dùng
`-k`/`--insecure`. Issuer là local educational CA, **không phải Let's Encrypt**.

## Kết quả runtime đã đo

- Compose config validation: OK.
- Nginx `1.30.9`, internal listeners 80, 443, 3000, 8080.
- HTTP `/api/health?source=test`: `301` với Location đúng HTTPS host/port/path/query.
- TLS 1.3 handshake: `Verification: OK`, `Verify return code: 0 (ok)`, SAN match.
- Frontend HTTPS: `200`, `X-Upstream-App: rikkei-ss11-bai03-frontend`.
- Backend HTTPS: JSON service `api-gateway`, upstream bài 03.
- `/api/request-info`: `X-Forwarded-Proto=https` cùng Host, X-Real-IP, XFF.

## Scope limitation

Real Let's Encrypt issuance và ACME renewal dry-run đều **NOT EXECUTED**. Lab chỉ
chứng minh Nginx/TLS/redirect/reverse proxy thực tế bằng local trust.
