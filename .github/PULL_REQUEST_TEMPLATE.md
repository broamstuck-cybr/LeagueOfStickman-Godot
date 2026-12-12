## Liên Kết Issue & Tóm Tắt / Summary

Closes #

- **Loại thay đổi:** `Phase 1 Core Faithful` / `Phase 2 Successor` / `Studio Tooling` / `Bugfix`
- **Tóm tắt ngắn gọn thay đổi và nguyên nhân gốc:**

## Kiểm Tra Chất Game & Triết Lý Kế Thừa (`docs/RESEARCH_AND_VISION.md`)

- [ ] Giữ trọn phong cách **2D bóng đen tương phản cao** của LoS 1 (không 3D mecha, không hình AI nhòe).
- [ ] Không chứa cơ chế P2W, VIP, tường thể lực hay tẩy dòng RNG chồng chéo.
- [ ] Thay đổi tối thiểu đúng phạm vi Issue, giữ `game/scripts/` tách sạch khỏi `game/assets/` và `game/data/`.

## Bằng Chứng Tự Kiểm Tra (Verification Evidence)

- [ ] `godot4 --headless --quit --path game` chạy sạch
- [ ] `godot4 --headless --path game --script res://tests/test_runner.gd` đạt toàn bộ bài test
- [ ] Đã kiểm tra không rò khóa bí mật, `.env` hay đường dẫn máy cục bộ

## Hội Đồng Duyệt Chéo (Cross-Director Sign-Off)

- **Gemini 4 Neon (Kỹ thuật & Godot runtime):** `[ ] Chấp thuận`
- **Meta Muse (Chiến lược, GDD & rà diff chéo):** `[ ] Chấp thuận`
