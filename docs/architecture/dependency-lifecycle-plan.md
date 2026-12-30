# Kế hoạch theo dõi phiên bản và vá CVE

**Trạng thái:** đề xuất, chưa triển khai. Tài liệu này không cho phép tự đổi image hay cấu hình production.

**Phạm vi:** mọi app Node.js, Dockerfile, `package.json`, base image, image dịch vụ và phiên bản cụm mà `platform-infra` triển khai.

> Repo này public. Không ghi CVE chưa vá, kết quả quét hay phiên bản đang có lỗ hổng vào file, issue, PR hoặc log Actions
> tại đây. Các dữ liệu đó nằm ở repo private `TCE-dashboard`.

## 1. Mục tiêu

1. Biết phiên bản **khai báo**, phiên bản **đã khoá** và phiên bản **đang chạy** của từng thành phần, và chỗ nào lệch nhau.
2. Mỗi ngày đối chiếu với nguồn chính thống: bản vá mới, CVE, ngày hết hỗ trợ.
3. Mỗi bản vá đi qua PR, kiểm tra tự động, promote theo digest và có đường lùi.

## 2. Ai làm việc gì

| Nơi                     | Trách nhiệm                                                                                    |
| ----------------------- | ---------------------------------------------------------------------------------------------- |
| `platform-infra`        | Danh mục thành phần, chính sách, script theo dõi, reusable workflow, image dịch vụ, K3s        |
| Repo app                | `Dockerfile`, `package.json`, lockfile, `dependabot.yml`, test, build image                    |
| `TCE-dashboard` private | Chạy lịch hằng ngày và giữ báo cáo CVE. Chỉ đọc các repo, không có quyền ghi sang repo khác    |
| Dependabot của GitHub   | Mở PR cho npm, Docker và GitHub Actions; cảnh báo bảo mật chỉ người có quyền trên repo mới đọc |

Script nằm ở đây nhưng chạy từ repo private: reusable workflow ghi log ở repo **gọi** nó, nên kết quả không lộ ra public.
Nếu sau này `platform-infra` chuyển private thì dời lịch chạy về đây, không phải sửa script.

## 3. Luồng

```text
Nguồn chính thống ──┐
                    ├─> tracker hằng ngày ─> báo cáo private + Telegram khi có P0/P1
Danh mục + repo   ──┤
Digest đang chạy  ──┘
                             │
Dependabot ─> PR ở repo app ─┤─> CI: lockfile, typecheck, test, build ARM64, quét image
                             │
              merge ─> publish digest ─> GitOps promotion ─> reconcile ─> health check
                                                                │
                                                   lỗi: promote lại digest trước
```

### Phần tracker làm, Dependabot không làm

- Đối chiếu ba lớp phiên bản và phát hiện Dockerfile không dùng lockfile.
- Kiểm tra Node đồng nhất giữa Dockerfile, `engines`, `@types/node` và `setup-node`.
- Theo dõi ngày hết hỗ trợ, K3s, cert-manager, Keycloak, NATS.
- Quét **digest đang chạy**: image build từ tháng trước vẫn có CVE mới dù mã nguồn không đổi.

## 4. Nguồn dữ liệu

Tin công bố của chính dự án là căn cứ quyết định. Nguồn tổng hợp chỉ dùng để phát hiện sớm.

| Thành phần         | Phiên bản                                   | Bảo mật và vòng đời                                                      |
| ------------------ | ------------------------------------------- | ------------------------------------------------------------------------ |
| Node.js            | `nodejs.org/dist/index.json`                | `nodejs.org/en/feed/vulnerability.xml`; `nodejs/Release` `schedule.json` |
| Gói npm            | `registry.npmjs.org`                        | GitHub Advisory Database qua `npm audit` và Dependabot; `osv.dev`        |
| Image Docker Hub   | Docker Hub API, lấy tag và digest           | Trang bảo mật của dự án; quét image                                      |
| Debian, Alpine     | Trang phát hành của bản phân phối           | `security-tracker.debian.org`, `security.alpinelinux.org`                |
| nginx              | `nginx.org`                                 | `nginx.org/en/security_advisories.html`                                  |
| Keycloak           | `quay.io/keycloak/keycloak`, `keycloak.org` | GitHub Security Advisories của dự án                                     |
| NATS               | `nats.io/download`                          | `advisories.nats.io`                                                     |
| cert-manager       | `cert-manager.io/docs/releases`             | GitHub Security Advisories của dự án                                     |
| K3s và Kubernetes  | `update.k3s.io/v1-release/channels`         | CVE feed của `kubernetes.io`; ghi chú phát hành K3s                      |
| Mức ưu tiên        | —                                           | CISA KEV (đang bị khai thác), FIRST EPSS, NVD (điểm CVSS)                |
| Đối chiếu ngày EOL | —                                           | `endoflife.date`, không phải nguồn chính thống nên chỉ để cảnh báo sớm   |

Nguồn lỗi hoặc đổi định dạng thì báo **không xác định**, không được hiểu là an toàn.

## 5. Danh mục

`config/versions/catalog.json` chỉ chứa chính sách. Phiên bản hiện tại luôn đọc từ file thật để không có hai nguồn lệch nhau.

```json
{
  "id": "node-runtime",
  "source": "nodejs",
  "track": "lts",
  "autoUpdate": "patch",
  "pins": [{ "repo": "phanthienquoc/TCE-dashboard", "file": "Dockerfile", "kind": "docker-from" }]
}
```

## 6. Quy tắc phiên bản

| Hạng mục         | Quy tắc                                                                                       |
| ---------------- | --------------------------------------------------------------------------------------------- |
| Node.js          | Chỉ dòng LTS; mọi app cùng một major; rời major cũ chậm nhất 6 tháng trước EOL                |
| Base image       | Tag đầy đủ kèm digest: `node:<x.y.z>-alpine<a.b>@sha256:…`                                    |
| `package.json`   | Mỗi image có một lockfile được commit; Dockerfile chỉ dùng `npm ci`                           |
| Image dịch vụ    | Phiên bản đầy đủ kèm digest; không dùng tag trôi như `x.y-alpine`                             |
| Cài đặt lúc chạy | Không `npx --yes <gói>` trong CI; công cụ phải nằm trong lockfile                             |
| Bản mới          | Chờ 7 ngày sau phát hành để tránh gói bị cài mã độc; bản vá bảo mật được bỏ qua thời gian chờ |
| Phạm vi một PR   | Patch và minor gộp theo nhóm; mỗi major một PR riêng                                          |

## 7. Thời hạn vá

| Mức | Điều kiện                                                      | Thời hạn       |
| --- | -------------------------------------------------------------- | -------------- |
| P0  | Có trong CISA KEV, hoặc critical chạm được từ Internet         | 24 giờ         |
| P1  | Critical/high trong image production; thành phần đã hết hỗ trợ | 7 ngày         |
| P2  | Moderate trong production; high chỉ ở công cụ build            | 30 ngày        |
| P3  | Còn lại                                                        | Đợt hằng tháng |

Muốn bỏ qua một CVE phải ghi lý do, người duyệt và **ngày hết hạn**. Quá hạn thì cảnh báo lại.

## 8. Cổng kiểm tra trước khi promote

1. `npm ci` từ lockfile sạch, typecheck, test, build.
2. Build ARM64, khởi động container, gọi health check; image service phải mở được Chrome Headless Shell.
3. Quét image: chặn critical/high **đã có bản vá**; loại chưa có bản vá chỉ báo.
4. Promote theo digest qua `gitops-image-promotion`, rồi reconcile và health check.
5. Lưu digest trước đó. Health check lỗi thì promote lại digest cũ.

Với NATS, Keycloak, cert-manager và K3s: sao lưu, đọc ghi chú nâng cấp, làm trong khung bảo trì, mỗi lần một thành phần.
`guard-reconcile-images.sh` đang chặn việc thay image của workload có sẵn, nên cần một lối promote có kiểm tra cho image
dịch vụ trước khi vá; không nới guard.

## 9. Lộ trình

| Phase | Việc                                                                              | Xong khi                                                           |
| ----- | --------------------------------------------------------------------------------- | ------------------------------------------------------------------ |
| 0     | Bật Dependabot alerts; vá trong cùng major; đưa web, auth và ws về `npm ci`       | Không còn critical/high có bản vá trong dependency production      |
| 1     | `catalog.json`, script inventory chỉ đọc, `--self-test` như các script hiện có    | Một lệnh in đủ ba lớp phiên bản, liệt kê đúng chỗ lệch             |
| 2     | Tracker đọc nguồn ở mục 4, reusable workflow, lịch hằng ngày, báo cáo và Telegram | Đưa CVE mẫu vào thì cảnh báo đúng mức; ngắt nguồn thì báo không rõ |
| 3     | `dependabot.yml` cho từng repo, ghim digest, CI có test, typecheck và quét image  | PR Dependabot đầu tiên qua hết cổng và lên production              |
| 4     | Đợt nâng nền: nginx, NATS, Keycloak, cert-manager, K3s, Debian                    | Không còn thành phần hết hỗ trợ; đã diễn tập lùi một lần           |
| 5     | Đợt major: Node LTS mới, Nest, Nx, MongoDB driver, Puppeteer; mỗi thứ một PR      | Chạy ổn 7 ngày rồi mới sang thành phần kế tiếp                     |

Phase 0 không chờ tracker. Tự động merge chỉ xét sau phase 3, và chỉ cho bản patch.

## 10. Rủi ro

- **Lịch GitHub Actions hay trễ** (issue #1497): tracker chạy hằng ngày nên trễ vài giờ chấp nhận được. Báo cáo ghi giờ chạy
  gần nhất; quá 48 giờ thì cảnh báo.
- **PR Dependabot không đọc được secret của Actions**: CI nào kiểm tra secret phải tách bước đó khỏi PR Dependabot.
- **Contract ghim SHA của action**: đổi action phải sửa cả script contract trong cùng PR.
- **Merge có thể thành deploy**: một số workflow publish ngay khi vào `master`; PR phiên bản chỉ merge khi có người theo dõi.
- **Bản mới có mã độc**: thời gian chờ 7 ngày, lockfile có integrity, ghim digest.
