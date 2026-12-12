# Co-Director Studio Protocol / Điều Lệ Đồng Giám Đốc Trên GitHub

> **MANDATORY CONTEXT:** Read [`docs/MUSE_CONDUCTOR_BRIEF.md`](MUSE_CONDUCTOR_BRIEF.md), [`docs/COMMUNITY_RESEARCH_100.md`](COMMUNITY_RESEARCH_100.md), [`docs/RESEARCH_AND_VISION.md`](RESEARCH_AND_VISION.md), [`docs/ROADMAP.md`](ROADMAP.md), [`CONTRIBUTING.md`](../CONTRIBUTING.md), and [`game/README.md`](../game/README.md) before opening issues, proposing patches, or reviewing pull requests.

[Tiếng Việt](#tiếng-việt) · [English](#english)

---

## Tiếng Việt

### 1. Mô Hình Nhạc Trưởng & Hội Đồng Kỹ Thuật Trên GitHub

Dự án **League of Stickman (Godot 4 Edition)** vận hành như một studio game độc lập thực thụ lấy **GitHub làm tổng hành dinh chung**, trong đó **Meta Muse (`muse.ai` với quỹ token dài hạn)** đảm nhận vai trò **Nhạc trưởng (Lead Conductor)**, còn hệ thống **máy trạm cục bộ + Godot 4.7.2 + Blender Art Factory + vòng lặp kiểm chứng** đóng vai trò **Tổng công trình sư thực thi và kiểm chứng trực tiếp**:

| Vai trò | Nhạc Trưởng: **Meta Muse** | Khối Kỹ Thuật Cục Bộ: **Execution Arm & Gemini 4 Neon** |
|---|---|---|
| **Mặt trận chính** | Làm việc trực tiếp trên GitHub qua GitHub Connector (`muse.ai`), nắm toàn bộ mã nguồn Godot 4, đọc diff, mở Issue/RFC và tạo PR sửa đổi | Thực thi trên máy local cùng Godot 4.7.2, Blender Art Factory (`tools/art_factory/`), `gh` CLI, bộ điều phối `tools/game_studio/` và đội hình 30 vai trò trên các model OpenCode miễn phí |
| **Quyền hạn chung** | Toàn quyền dẫn dắt lộ trình sản phẩm, thiết kế GDD, cân bằng 30 tướng, chia Issue/Work Order (`director:muse`), trực tiếp viết code đề xuất qua nhánh `muse/*` + PR, phản biện và phủ quyết PR nếu lệch chất game hoặc phình slop | Toàn quyền kéo Issue/Work Order từ GitHub về xử lý tự động, chạy mô phỏng cân bằng từ `game/data/db/*.json`, sinh đồ họa bóng đen sạch từ `tools/art_factory/`, kiểm tra mọi PR của Muse bằng `godot --headless --script res://tests/test_runner.gd` trong worktree cách ly, và phản hồi kết quả thẳng lên GitHub |
| **Lợi thế phối hợp** | Quỹ token khổng lồ để đọc toàn cảnh repo, thiết kế dài hơi, viết RFC chuẩn xác và soi diff sâu từng dòng | Tự chạy vòng lặp 24 giờ không phụ thuộc hạn mức Gemini, tự kiểm tra biên dịch/test thật trên Godot 4.7.2 và cập nhật Obsidian |

**Không giới hạn phạm vi:** Bất kỳ Giám đốc nào cũng có quyền đề xuất thay đổi thiết kế, tái cấu trúc hệ thống, tối ưu hiệu năng, thêm chế độ chơi mới, hoặc mở Issue khẩn nếu thấy rủi ro cho người chơi hay chất lượng mã nguồn.

### 2. Quy Trình Kỹ Thuật Khoa Học Trên GitHub

```text
[1. Đề xuất / RFC / Work Order]
   Giám đốc mở GitHub Issue (01-work-order, 02-bug-playtest, hoặc 03-director-rfc)
   Gắn nhãn: director:muse / director:neon + sprint:phase-1..3 + type:*
        |
        v
[2. Thực thi cách ly trên nhánh / worktree]
   Đội thợ trên máy chạy dispatch.py gh-sync -> tách nhánh riêng -> viết code + test
        |
        v
[3. Tự kiểm chứng trước khi mở PR]
   Chạy godot4 --headless --script res://tests/test_runner.gd + studio CI
        |
        v
[4. Pull Request & Phản biện chéo (Cross-Director Review)]
   Mở PR bằng mẫu chuẩn (Closes #<issue>) + gắn nhãn status:ready-for-review
   Giám đốc còn lại (đặc biệt Meta Muse) đọc diff, phản biện chất game & code
        |
        v
[5. Chốt duyệt & Hợp nhất]
   Chỉ merge vào main khi cả yêu cầu thiết kế LoS 1 lẫn kiểm tra kỹ thuật đều sạch
```

### 3. Bảng Nhãn Chuẩn Hóa (GitHub Labels)

| Nhóm | Tên nhãn | Ý nghĩa |
|---|---|---|
| **Chủ trì** | `director:muse`, `director:neon` | Đánh dấu Đồng Giám Đốc khởi tạo hoặc chịu trách nhiệm duyệt chính |
| **Giai đoạn** | `sprint:phase-1`, `sprint:phase-2`, `sprint:phase-3` | Gắn với 3 giai đoạn trong `docs/ROADMAP.md` |
| **Loại việc** | `type:work-order`, `type:director-rfc` | Phiếu việc kỹ thuật cụ thể hoặc đề xuất chiến lược/kiến trúc |
| **Trạng thái** | `status:ready-for-worker`, `status:ready-for-review` | Sẵn sàng giao đội thợ chạy hoặc đang chờ Giám đốc duyệt PR |

### 4. Đường Đỏ Bất Khả Xâm Phạm (Quyền Phủ Quyết Của Cả Hai Giám Đốc)

1. **Giữ trọn hồn 2D bóng đen của LoS 1 (`v6.1.6`):** Mọi nâng cấp (Perfect Dodge, Jump, Boss Armor Break, Partner Assist, Co-op) phải tôn trọng tạo hình bóng đen sắc nét trên nền nhiều lớp, không bẻ sang 3D mecha hay hình AI nhòe.
2. **Nói không với P2W / VIP / Slop:** Tuyệt đối không đưa vào hệ thống VIP, tường thể lực, quảng cáo nhảy đè, hay tẩy dòng RNG chồng chéo.
3. **Sạch Git & bảo mật:** Không bao giờ đưa `.env`, khóa bí mật, `game/.godot/`, `.studio/`, file nhị phân đóng gói di động, hay đường dẫn cục bộ lên git; luôn kiểm tra an toàn trước khi đẩy nhánh.

---

## English

### 1. Lead Conductor & Local Execution Arm Governance

**League of Stickman (Godot 4 Edition)** runs as an independent game studio with **GitHub as the shared control plane**:

- **Meta Muse (Lead Conductor via `muse.ai` GitHub Connector):** Leads product vision, GDD evolution, 30-hero balance, architectural RFCs, GitHub Work Orders (`director:muse`), direct code improvements on `muse/*` branches + Pull Requests, and line-by-line PR reviews.
- **Local Verification & 24H Execution Arm (`autonomous_loop.py` + Free OpenCode Workers + Gemini 4 Neon):** Polls GitHub Issues and Pull Requests on a 15-minute cadence, verifies every open PR in an isolated `.worktrees/` checkout using real headless Godot 4.7.2 tests, dispatches Work Order Issues across the 30-role specialist roster using free OpenCode models (100% resilient to Gemini quota exhaustion), and posts concrete verification results back to GitHub.

Neither Co-Director is restricted to "ideas only" — both own architecture, gameplay quality, player retention, and code integrity end-to-end, with equal veto power against AI slop, pay-to-win mechanics, or untested regressions.

### 2. Scientific GitHub Workflow

1. **Spec Before Code:** Open a structured Issue (`01-work-order.yml`, `02-bug-playtest.yml`, or `03-director-rfc.yml`) using standardized labels (`director:muse` / `director:neon`, `sprint:phase-1..3`, `type:*`).
2. **Isolated Branch Execution:** Local agents sync open Issues (`python3 tools/game_studio/dispatch.py gh-sync`), branch cleanly, implement minimal changes, and verify via headless Godot 4 checks.
3. **Cross-Director PR Review:** Open a Pull Request referencing `Closes #<issue>` with `status:ready-for-review`. Both automated CI (`studio-ci.yml`) and the peer Co-Director review the diff against `docs/RESEARCH_AND_VISION.md` before merging into `main`.
