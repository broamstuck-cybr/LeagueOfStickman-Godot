# Contributing Guidelines / Hướng Dẫn Đóng Góp

## Tiếng Việt

### 1. Phạm vi dự án thuần Godot 4
- Đây là kho mã nguồn **Godot 4.7.2** độc lập (`game/`), đi kèm dữ liệu JSON (`game/data/`), tài nguyên hình ảnh/âm thanh (`game/assets/`), bộ hiệu ứng shader (`game/shaders/`) và xưởng tạo hình bóng đen Blender (`tools/art_factory/`).
- Tuyệt đối không đưa file nhị phân đóng gói di động (`.apk`, `.obb`, `.xapk`, `.aab`, `.smali`), cache cục bộ (`game/.godot/`), `.import` dư thừa, khóa bí mật hoặc đường dẫn máy cá nhân lên git.

### 2. Nguyên tắc bắt buộc trước khi sửa game
1. Đọc [`MUSE.md`](MUSE.md), [`docs/RESEARCH_AND_VISION.md`](docs/RESEARCH_AND_VISION.md) và [`docs/COMMUNITY_RESEARCH_100.md`](docs/COMMUNITY_RESEARCH_100.md).
2. Không biến game thành 3D máy móc đại trà, không thêm hệ thống VIP, tường thể lực, gacha hay quảng cáo ép xem.
3. **Cấm vẽ nhân vật/chiêu thức sơ sài bằng hình học code (`draw_circle`, nét que gầy):** mọi tướng mới hoặc skin mới phải sinh bằng [`tools/art_factory/render_silhouette_hero.py`](tools/art_factory/render_silhouette_hero.py) hoặc lấy từ bộ atlas chuẩn; hiệu ứng chém dùng [`game/shaders/neon_slash_arc.gdshader`](game/shaders/neon_slash_arc.gdshader).

### 3. Quy trình kiểm tra trước khi tạo PR
1. Giữ kiểu tĩnh (static typing) chuẩn GDScript 4, tránh cảnh báo biến `Variant` mơ hồ và luôn giải phóng node/cache sạch sẽ.
2. Thêm hoặc cập nhật kiểm thử tương ứng trong `game/tests/test_runner.gd`.
3. Chạy kiểm tra thực tế và đảm bảo `0 failed` cùng `0` ObjectDB leaks:
   ```bash
   godot --headless --path game --import
   godot --headless --path game --script res://tests/test_runner.gd
   python3 -m py_compile game/tools/*.py tools/game_studio/*.py tools/art_factory/*.py
   ```

---

## English

### 1. Standalone Godot 4 Scope
- This repository contains clean standalone **Godot 4.7.2** source (`game/`), JSON databases (`game/data/`), game assets (`game/assets/`), combat shaders (`game/shaders/`), and the headless Blender Silhouette Art Factory (`tools/art_factory/`).
- Never commit mobile binary packages (`.apk`, `.obb`, `.xapk`, `.smali`), `game/.godot/`, `*.import` files, `.env`, secrets, or machine-local paths.

### 2. Core Engineering & Visual Laws
1. Read [`MUSE.md`](MUSE.md), [`docs/RESEARCH_AND_VISION.md`](docs/RESEARCH_AND_VISION.md), and [`docs/COMMUNITY_RESEARCH_100.md`](docs/COMMUNITY_RESEARCH_100.md) first.
2. Preserve crisp 2D pitch-black silhouettes over atmospheric dark layers + glowing combat FX. Zero VIP, zero stamina walls, zero gacha bloat.
3. **Anti-Slop Visual Rule:** Never draw characters or sword slashes with bare geometric circles/sticks in GDScript. Generate new armored silhouette sheets via [`tools/art_factory/render_silhouette_hero.py`](tools/art_factory/render_silhouette_hero.py) and use `game/shaders/` for neon trails and rim lighting.

### 3. Mandatory Verification Before Opening a PR
```bash
godot --headless --path game --script res://tests/test_runner.gd
python3 -m py_compile game/tools/*.py tools/game_studio/*.py tools/art_factory/*.py
```
All tests must pass with zero script errors and zero leaked instances on exit.
