# Nghiên cứu tài liệu chính thức — 26/12/2026

| Nguồn đã tham khảo | Kết luận áp dụng |
|---|---|
| [Certbot instructions](https://certbot.eff.org/instructions), [Linux Snap + Nginx](https://certbot.eff.org/instructions?ws=nginx&os=snap) | EFF mô tả Snap như alternative hiện hành; bài giữ apt theo yêu cầu, không trộn installations. |
| [Certbot User Guide](https://eff-certbot.readthedocs.io/en/stable/using.html) | `--nginx` là authenticator + installer; `certonly` không install final vhost; `renew` chỉ renew khi phù hợp; deploy hook chạy sau renewal thành công. |
| [Let's Encrypt challenges](https://letsencrypt.org/docs/challenge-types/) | HTTP-01 bắt buộc public TCP 80; DNS-01 dùng TXT `_acme-challenge`, cần DNS control, hỗ trợ wildcard. HTTP-01 redirect chỉ HTTP/HTTPS, port 80/443. |
| [Let's Encrypt FAQ](https://letsencrypt.org/docs/faq/) | DV certificate, private key tạo tại client. FAQ vẫn mô tả default 90 ngày và short-lived khoảng 6 ngày. HTTPS không bảo đảm website đáng tin. |
| [Let's Encrypt home](https://letsencrypt.org/), [profiles](https://letsencrypt.org/docs/profiles/) | Cần chứng minh domain control. Tài liệu profiles hiện có classic 90 ngày, tlsserver 45 ngày, shortlived khoảng 6 ngày; không coi lifetime cố định vĩnh viễn. |
| [Nginx HTTPS servers](https://nginx.org/en/docs/http/configuring_https_servers.html) | `listen 443 ssl`, certificate, private key; chain phải có leaf trước intermediate; private key giữ kín. |
| [Nginx SSL module](https://nginx.org/en/docs/http/ngx_http_ssl_module.html) | `ssl_certificate`, `ssl_certificate_key`, `ssl_protocols TLSv1.2 TLSv1.3`. Không chép các ví dụ cipher cũ thiếu an toàn. |
| [Nginx rewrite module](https://nginx.org/en/docs/http/ngx_http_rewrite_module.html) | `return 301 URL` trả redirect; dùng `$request_uri` bảo toàn path/query. |
| [Nginx proxy module](https://nginx.org/en/docs/http/ngx_http_proxy_module.html) | `proxy_pass` không URI giữ `/api/`; `proxy_set_header`; `$proxy_add_x_forwarded_for` append `$remote_addr`. |
| [OpenSSL docs](https://docs.openssl.org/), [s_client](https://docs.openssl.org/3.5/man1/openssl-s_client/), [x509](https://docs.openssl.org/3.5/man1/openssl-x509/) | Inspect metadata, SAN, dates, fingerprint; live verification dùng `-verify_hostname`, `-verify_return_error`, `-CAfile`. |
| [Ubuntu Noble certbot](https://packages.ubuntu.com/noble/certbot), [file list](https://packages.ubuntu.com/noble/all/certbot/filelist) | Package `certbot 2.9.0-1` ở universe; file list có `/usr/bin/certbot`, `certbot.service`, `certbot.timer`, `/etc/cron.d/certbot`. Cần kiểm tra release/method thật. |

## Ubuntu package availability

Tham chiếu Ubuntu 24.04 LTS (Noble), không giả định mọi release giống nhau. Metadata
`certbot` và file list đã đọc trực tiếp. Trang riêng
`https://packages.ubuntu.com/noble/python3-certbot-nginx` gặp timeout khi research;
package/plugin được đối chiếu trực tiếp qua
[Ubuntu package search](https://packages.ubuntu.com/search?keywords=python3-certbot-nginx&searchon=names&suite=noble&section=all):
exact hit `python3-certbot-nginx`, Noble 24.04 LTS, universe, version `2.9.0-1`,
architecture `all`, mô tả “Nginx plugin for Certbot”.
Hai package được yêu cầu bởi coursework là `certbot` và `python3-certbot-nginx`.
Trên VPS được ủy quyền, kiểm tra `apt-cache policy certbot python3-certbot-nginx`
trước cài nếu cần; universe/repositories phải khả dụng. Không cài Ubuntu apt package
lên workstation openSUSE.

## Certificate và TLS

HTTPS = HTTP trên TLS; TLS bảo vệ confidentiality/integrity dữ liệu in transit.
Certificate liên kết public key với danh tính được CA xác thực. Client phải kiểm
tra chain, SAN hostname và validity, không chỉ xem có port 443. SAN của lab là
`DNS:api.my-ecommerce.test`. Private key không được truyền cho client hoặc publish.

Production dùng `fullchain.pem` (leaf + intermediate) thay vì leaf đơn lẻ. Lab ký
leaf trực tiếp bởi educational root CA riêng: client trust qua `--cacert`, không
cần gửi root CA từ server, không cài global trust. Đây không phải Let's Encrypt.

## Lifetime và renewal policy

Kịch bản giảng dạy là 90 ngày, nhưng profiles và policies có thể thay đổi.
Certbot stable guide mô tả từ version 4.0: ready khi còn dưới 1/3 lifetime, hoặc
1/2 với certificate lifetime <=10 ngày; version cũ dùng ngưỡng cố định 30 ngày.
Ubuntu Noble package 2.9.0 không được gán nhầm policy của bản mới. Hãy để installed
Certbot quyết định, không hard-code lịch cấp mới mỗi 90 ngày.

Ưu tiên scheduler package-managed. Timer chạy service để gọi `certbot renew`;
randomization phân tán traffic. Cron là alternative, không thêm scheduler trùng.
Không schedule `--force-renewal`; deploy hook validate Nginx rồi reload sau renewal
thành công. `renew --dry-run` dùng staging, cần lineage/challenge thật, không thay
certificate production; deploy hooks không chạy mặc định trong dry-run trừ khi
yêu cầu riêng. Không thực hiện ACME trong lab này.

## Redirect và headers

Canonical domain cố định tránh redirect theo Host không tin cậy. `$request_uri`
giữ path/query. HTTP 301 là permanent redirect; client có thể cache, và với một số
method (đặc biệt POST) có thể đổi thành GET. 308 là lựa chọn bảo toàn method khi
cần, nhưng bài này yêu cầu 301. Không gửi secret ban đầu qua HTTP chỉ vì có redirect.

Nginx terminate TLS nên `$scheme=https` trên HTTPS vhost. Backend nhận
`X-Forwarded-Proto=https` nhưng immediate TCP transport tới backend vẫn HTTP.
Ứng dụng chỉ nên tin forwarded headers từ trusted proxies; XFF phía client có thể
giả mạo. Rootless forwarding thường thể hiện bridge gateway thay vì IP client gốc.
