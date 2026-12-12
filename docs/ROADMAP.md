# Development Roadmap / Lộ Trình Nâng Cấp

> **Tài liệu nền tảng bắt buộc đọc trước:** [`docs/RESEARCH_AND_VISION.md`](RESEARCH_AND_VISION.md) (bài học từ Bản 1/2/3, tâm lý người chơi và nguyên tắc kế thừa).

[Tiếng Việt](#tiếng-việt) · [English](#english)

---

## Tiếng Việt

Toàn bộ dự án phát triển thuần trên **Godot 4.7.2** (`game/`) kết hợp **Xưởng Đồ Họa Bóng Đen Blender + Shader Godot 4** (`tools/art_factory/` & `game/shaders/`) để vừa giữ trọn bản sắc 2D bóng đen tốc độ cao, vừa mở rộng thêm tướng mới, chiêu mới và chế độ chơi sạch bản quyền.

### Giai đoạn 1 — Nền tảng chiến đấu & RPG chuẩn Bản 1 (`Core Faithful`)
1. **Chiến đấu 2D tốc độ cao:** Bộ điều khiển nhân vật `fighter_actor.gd` (đã vá tách nhiều đạn bằng `;` cho `Athy` và `Taoist`), `AtlasAnimator` đọc sprite sheet + hiệu ứng `effup` / `effdown` tách lớp.
2. **Đủ hệ thống nhập vai trên JSON thuần (`game/data/db/`):** `heroes.json` (30 tướng), `monsters.json`, `missions.json` (615 màn), `equipment.json` (390 món, 6 ô trang bị, bộ 2/4/6 món, hạt rơi trên sàn), `skins.json` (12 skin đổi form), `runes.json` (65 cổ ngữ dùng chung tài khoản), `endless.json` (180 tầng + 138 boss).
3. **Sống 100% Offline & An toàn Save:** Hệ thống lưu `SaveData` JSON có sao lưu/khôi phục 1 chạm, hồi sinh **World Boss Offline**, **Boss Rush**, **Roguelite Vô tận** và sảnh Thành chính.

### Giai đoạn 2 — Tiến hóa thành "Người Kế Thừa" (`2D Silhouette Next`)
Áp dụng các bài học tốt nhất từ Bản 2 & Bản 3 (và 7 mong muốn chưa thành của fan Bản 1) nhưng **giữ nguyên 2D bóng đen + nói không với P2W/VIP**:
1. **Nút Né/Lướt (`0.28s` i-frames & Perfect Dodge)** và **Nhảy / Combo không-địa**.
2. **Boss có đòn báo hiệu rõ + Thanh giáp (Armor Break)** + **Nút gọi Partner Assist** nối combo.
3. **Roguelite Vô tận** (chọn 1/3 thẻ Blessing theo đợt) + **Boss Rush** giải quyết việc lặp màn.
4. **Đồ họa & VFX nguyên bản bằng công cụ thật (Anti-Slop):**
   - Dùng `tools/art_factory/render_silhouette_hero.py` (Blender headless) xuất bộ sprite sheet chiến binh bóng đen có giáp, mắt/khăn phát sáng và vệt chém khớp từng khung hình (`shadow_vanguard` là mẫu mở đường).
   - Dùng `game/shaders/neon_slash_arc.gdshader` + `silhouette_rim_glow.gdshader` cho vệt chém sắc nét, không bao giờ vẽ nhân vật/VFX thô bằng hình tròn đơn điệu.
5. **Co-op 2 người chơi chung (LAN / Wi-Fi qua `ENetMultiplayerPeer`)** và cân bằng sâu cả 30 tướng để không tướng nào bị bỏ phế cuối game.

### Giai đoạn 3 — Độc lập thương mại sạch bản quyền (`Original IP`)
- Giữ mã nguồn `game/scripts/` và `game/shaders/` tách bạch hoàn toàn khỏi `game/data/` và tài nguyên nhân vật.
- Mở rộng dàn tướng/quái nguyên bản xuất trực tiếp từ Blender Art Factory + âm thanh nguyên bản để sẵn sàng phát hành công khai trên Steam, itch.io hoặc store di động.

---

## English

> **Mandatory Context:** Read [`docs/RESEARCH_AND_VISION.md`](RESEARCH_AND_VISION.md) before modifying gameplay, progression, or UI systems.

Development runs purely in **Godot 4.7.2** (`game/`), paired with the **Blender Dark-Silhouette Art Factory (`tools/art_factory/`)** and **Godot 4 Combat Shaders (`game/shaders/`)**.

### Phase 1 — Faithful Core Combat & Offline RPG Systems (`Core Faithful`)
1. Complete GDScript combat & progression stack (`game/scripts/`) driven directly by the 802 structured JSON files in `game/data/` and PNG/MP3 assets in `game/assets/`.
2. Fixed multi-projectile skill spawning (`;`-delimited), 6-slot equipment sets, ground loot orbs, 12 alternate hero skins, account-wide Runes, Town Hub, and validated JSON backup/restore.

### Phase 2 — Spiritual Successor Evolution (`2D Silhouette Next`)
1. Dedicated **Dodge / Perfect Dodge**, **Jump & Air-Dive combos**, **Telegraphed Boss Armor Break**, and **Partner Assist**.
2. **Roguelite Endless Tower** (8 Shadow Blessings, 3-card picks) + **Boss Rush** + **Offline World Boss**.
3. **Anti-Slop Original Art & Combat VFX Pipeline:** Generate crisp armored 2D dark-silhouette sprite sheets via `tools/art_factory/render_silhouette_hero.py` (`shadow_vanguard`) and render razor-sharp additive trails with `game/shaders/neon_slash_arc.gdshader` + `silhouette_rim_glow.gdshader`.
4. **2-Player LAN Co-op (`ENetMultiplayerPeer`)** and full 30-hero late-game parity tuning.

### Phase 3 — Clean Commercial Independence (`Original IP`)
Keep `game/scripts/` data-driven and decoupled from individual character packs so original Blender-rendered silhouette heroes, original audio, and original lore can ship publicly on Steam, itch.io, or mobile stores.
