# Kết quả kiểm chứng

Ngày chạy lab: 26/12/2026. Các dòng PASS dưới đây lấy từ command output/assertion
thực tế; script không hard-code PASS.

| Verification | Expected | Actual | Status |
|---|---|---|---|
| Ubuntu Certbot installation procedure | Correct commands | apt `certbot`, `python3-certbot-nginx`, optional nginx, verification commands present; not run on openSUSE | PASS |
| Certbot issuance procedure | Correct command | `sudo certbot --nginx -d api.my-ecommerce.com --redirect` present with safe execution guard | PASS |
| Production certificate paths | Correct | `/etc/letsencrypt/live/api.my-ecommerce.com/fullchain.pem` + `privkey.pem` | PASS |
| Laboratory Nginx configuration | Valid | Nginx 1.30.9: syntax ok, test successful | PASS |
| HTTP redirect | 301 | `/api/health?source=test` returned `HTTP/1.1 301 Moved Permanently` | PASS |
| Redirect path preservation | Preserved | `/api/health` present in Location | PASS |
| Redirect query preservation | Preserved | `?source=test` present in Location | PASS |
| TLS chain validation | Successful | curl `--cacert` returned HTTP 200 and OpenSSL verify 0 | PASS |
| TLS hostname validation | Successful | SAN matched `api.my-ecommerce.test`; s_client verify return code 0 | PASS |
| HTTPS frontend | Operational | 200 + `X-Upstream-App: rikkei-ss11-bai03-frontend` | PASS |
| HTTPS API Gateway | Operational | JSON service `api-gateway`, upstream `rikkei-ss11-bai03-backend` | PASS |
| Renewal configuration | Documented | systemd inspection, cron, `renew`, deploy hook, dry-run reference | PASS |
| Real Let's Encrypt issuance | Outside mandatory scope | No ACME request; domain ownership not established | NOT EXECUTED |
| Real Certbot renewal dry-run | Outside mandatory scope | No Certbot lineage in lab | NOT EXECUTED |

## Automated verifier output

```text
Bounded service readiness:         PASS
Lab certificate files:             PASS
Nginx configuration:               PASS
HTTP listener:                     PASS
HTTPS listener:                    PASS
HTTP-to-HTTPS redirect:            PASS
Redirect target HTTPS + host:      PASS
Redirect without loop:             PASS
Certificate validity and purpose:  PASS
Redirect path and query:           PASS
TLS certificate chain:             PASS
TLS hostname verification:         PASS
HTTPS frontend access:             PASS
HTTPS API Gateway access:          PASS
Forwarded HTTPS protocol:          PASS

Certificate issuer: issuer=C=VN, O=Rikkei DevOps Lab (Educational), CN=Rikkei SS11 Bai03 Local Educational CA
Let's Encrypt issuance: NOT EXECUTED
Certbot renewal dry-run: NOT EXECUTED

Overall laboratory verification: PASS
```

## Negative checks

Không dùng `curl -k`/`--insecure`. Bỏ `--cacert` gây trust failure; dùng hostname
khác SAN gây hostname failure. Output sanitizer và command form xem
`docs/evidence/negative-tls.txt`.

## Evidence và hạ tầng sau kiểm chứng

- 12 screenshot PNG 2560×1440 được chụp thật bằng `grim -T` từ Kitty window riêng
  bài 03; ảnh đã được mở để kiểm tra nội dung/readability và đối chiếu OCR.
- SHA-256 của mọi ảnh có trong `homework/session_11/exercise_03/screenshots.sha256`;
  `sha256sum -c` kiểm tra thành công cả 12 file.
- Metadata certificate thật nằm tại `docs/evidence/certificate-metadata.txt`.
- Trust-negative và hostname-negative curl checks đều exit 60 đúng kỳ vọng;
  matching CA + hostname thành công. Không có verification bypass.
- Output verifier cuối được lưu tại `docs/evidence/lab-verification.txt`.
- Đã chạy `docker compose -p rikkei-ss11-bai03 down --remove-orphans`; không còn
  assignment containers, assignment network, listener 18083/18443. Output cleanup
  thật tại `docs/evidence/cleanup.txt`.
- Trong thời gian chạy có agent bài khác thay đổi trạng thái SS15/SS17 riêng của họ.
  Bài 03 chỉ thao tác project có prefix `rikkei-ss11-bai03`, không sửa workload khác.
- Public repository/Release acceptance có verifier tái lập
  `python3 scripts/verify-publication.py`: anonymous reads, exact author/message,
  main/tag SHA, source paths, rendered README, screenshot links, 26 asset sizes và
  SHA-256. Kết quả sau publish được lưu trong Release notes; không đánh đồng
  production reference với runtime execution.
