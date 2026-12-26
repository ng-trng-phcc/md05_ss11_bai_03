# Điều kiện cấp certificate production

`api.my-ecommerce.com` chỉ là domain ví dụ. Không giả định ownership; không có DNS
change, firewall change, tunnel, ACME issuance hay renewal request cho domain này.

Một Ubuntu VPS được ủy quyền cần:

1. Domain được phép quản trị và cấp certificate.
2. Public DNS A/AAAA đúng, kể cả IPv6 nếu có công bố AAAA.
3. Nginx virtual host đúng `server_name`, configuration hợp lệ.
4. Validation endpoint reachable với challenge đã chọn.
5. Network/firewall/security group phù hợp; installation Certbot được hỗ trợ.

HTTP-01 yêu cầu public TCP **80** tại
`http://<domain>/.well-known/acme-challenge/<token>`. Một VM local-only sau NAT
không tự đáp ứng điều kiện này. Normal HTTPS delivery dùng TCP **443**.
Không thay host port 80 bằng laboratory port 18083 để thực hiện public HTTP-01.

DNS-01 là alternative khi có quyền DNS phù hợp: TXT tại `_acme-challenge.<domain>`,
có thể tự động hóa bằng DNS API scoped credentials; hỗ trợ wildcard và không cần
public web server cho challenge. Không ghi DNS API secret vào repo/web root.

## Diagnostics tham chiếu (NOT EXECUTED cho domain ví dụ)

```bash
dig +short A api.my-ecommerce.com
dig +short AAAA api.my-ecommerce.com
sudo nginx -t
```

Đây chỉ là ví dụ read-only dành cho admin được ủy quyền, không phải authorization
để điều tra deployment bên thứ ba. Không tự sửa DNS/firewall/NAT.

## Initial HTTP site trên authorized Ubuntu VPS (NOT EXECUTED)

Kiểm tra đích chưa tồn tại; nếu đã có site, backup/review trước, không overwrite
site khác hoặc xóa default vhost một cách không cần thiết.

```bash
sudo test ! -e /etc/nginx/sites-available/api.my-ecommerce.com
sudo test ! -e /etc/nginx/sites-enabled/api.my-ecommerce.com
# Chỉ tiếp tục nếu hai kiểm tra trên đều thành công và site đã được review:
sudo install -m 0644 nginx/production/http-only.conf \
  /etc/nginx/sites-available/api.my-ecommerce.com
sudo ln -s \
  /etc/nginx/sites-available/api.my-ecommerce.com \
  /etc/nginx/sites-enabled/api.my-ecommerce.com
sudo nginx -t
sudo systemctl reload nginx
```

Sau khi certificate đã có, dùng manual `https.conf` thay riêng site này sau backup,
validate rồi reload. Production config không thể `nginx -t` thành công khi
`fullchain.pem`/`privkey.pem` chưa tồn tại. Kiểm tra actual lineage bằng
`sudo certbot certificates`; suffix lineage có thể khác domain.

Laboratory dùng `.test`, `curl --resolve` và `--cacert`; không `/etc/hosts`, global
CA trust, browser trust bypass hoặc public DNS. Certificate lab không phải
Certbot-managed lineage và không đủ điều kiện cho `certbot renew --dry-run`.
