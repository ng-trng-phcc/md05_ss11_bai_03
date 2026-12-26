# Preflight và provenance — quan sát ngày 26/12/2026

## Workstation

- openSUSE Tumbleweed `20261120`, Hyprland; không cài Certbot bằng Ubuntu apt.
- Git 2.56.1; GitHub CLI 2.105.0; active GitHub login `ng-trng-phcc`.
- Docker CLI/Engine 29.9.2-ce, Compose 5.8.0; default context ban đầu thử
  `/var/run/docker.sock` không có daemon. Chỉ đặt `DOCKER_HOST` cho process/session:
  `unix:///run/user/1000/docker.sock`; `docker info` xác nhận `name=rootless`.
- OpenSSL 3.5.3, curl 8.23.0 (OpenSSL), Python 3.13.18.
- RAM 15 GiB, khoảng 6.1 GiB available lúc preflight; disk `/home` còn 325 GiB.
- Port 80/443, 18083/18443 trống trước startup. Host port 8080 do workload khác
  dùng; backend lab 8080 nằm trong network namespace riêng, không xung đột.
- Existing workloads quan sát: Prometheus/Grafana SS15, MSSQL `mam-flash-mssql`,
  Elasticsearch/Kibana SS17 (stopped). Không thao tác start/stop/reconfigure chúng.
- `virsh -c qemu:///system list --all`: `rikkei-staging` shut off. Không start,
  modify hoặc phụ thuộc VM này; không có authorized public ACME environment được
  xác lập từ nó.
- Nhiều process OpenCode/node/browser và workspace coursework tồn tại. Không đọc
  nội dung agent windows, shared authentication hay môi trường secret.
- Destination repo `md05_ss11_bai_03` chưa tồn tại tại preflight.

## Previous assignments (read-only inspection)

| Assignment | Local committed HEAD | Remote main | Working tree / release |
|---|---|---|---|
| SS11 Exercise 01 | `8f46631aee36ec7c104bb2fa52094df14e241aae` | cùng SHA | clean; release `ss11-bai-01` đã có |
| SS11 Exercise 02 | `0e890761a3bdb9a4b7d873a1f5657f78330c1971` | cùng SHA | clean; release `ss11-bai-02` đã có |

Đã đọc actual Compose, Nginx config, frontend/backend source, README và kết quả
verify trước. Exercise 02 là stable completed snapshot, không cần fallback.

```bash
git -C ../md05_ss11_bai_02 archive \
  0e890761a3bdb9a4b7d873a1f5657f78330c1971 frontend backend | tar -x -C .
```

Chỉ đổi assignment-specific identity trong fixture và tiêu đề frontend. Không sửa
previous repo, không copy `.git`, evidence cũ hoặc actively modified working tree.
Source frontend ban đầu từ Exercise 01; backend là educational gateway fixture
của Exercise 02 (không phải production gateway).

## Isolation

Project `rikkei-ss11-bai03`, network `rikkei-ss11-bai03_default`, containers
`rikkei-ss11-bai03-{nginx,frontend,backend}`, ports loopback 18083/18443. No Docker
socket mount, no privileged mode, no public tunnel, no direct upstream publishing.
Không sửa global Git/DNS/firewall/trust/VM/auth. CA key không mount vào Nginx.
