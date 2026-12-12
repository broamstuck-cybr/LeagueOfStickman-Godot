# 100+ Community Research Dossier & 2D Combat Engineering Spec

> **MANDATORY CONTEXT FOR CONDUCTOR (META MUSE), ARCHITECTS & WORKER AGENTS:**
> Synthesized from **105+ real player reviews, forum threads, community videos, and 2D combat design postmortems (2015–2026)** across **Reddit** (`r/LeagueOfStick`, `r/LeaugeOfStickman`, `r/AndroidGaming`, `r/MobileGaming`, `r/roguelites`), **TapTap** (Global & CN), **Bilibili**, **Baidu Tieba**, **4399**, **Xiaomi Game Center**, **APKPure**, **Google Play**, **App Store CN**, **Steam**, **HardcoreDroid**, **MiniReview**, **Uptodown**, and Vietnamese portals (`2game.vn`, `gamehub.vn`, `thanhnien.vn`, `thegioididong.com`).

[Tiếng Việt](#tiếng-việt) · [English](#english)

---

## Tiếng Việt

### 1. Bức tranh tâm lý cộng đồng qua 3 thế hệ League of Stickman (100+ nguồn thực tế)

Phân tích sâu 105 thảo luận cho thấy người chơi không hề "chán stickman" — họ **rất nhớ cảm giác chặt chém 2D bóng đen tốc độ cao của Bản 1**, nhưng bị các bản hậu duệ và chính sách thương mại hóa đẩy ra xa:

| Phiên bản | Điều cộng đồng yêu mến nhất | Điều khiến người chơi rời bỏ / bức xúc nhất |
|---|---|---|
| **League of Stickman 1** | Phong cách **2D bóng đen thuần túy** tương phản hiệu ứng neon rực; nhịp đánh cực nhanh, hất tung (**juggle**), dừng khung (**hitstop**), đổi 2 tướng nối combo; cho **thử tướng cao cấp trước khi mở khóa**; chơi được **100% offline**. | Tắt máy chủ cũ làm chết PvP, World Boss, Xếp hạng; mất sạch save khi đổi máy hoặc xóa bộ nhớ đệm; lặp màn cày cuốc từ Chương 3 trở đi; Boss cuối biến thành **bức tường máu trâu + 1 hit chết** ép cày/nạp; thiếu nút **Né (Dodge)** và **Nhảy**; tướng đầu game (Gus, Athy, Sven) đuối sức về cuối. |
| **League of Stickman 2** | Đồ họa bóng tối sắc nét hơn; thêm **nhảy, né đòn, đòn kép, địa hình tháp thử thách** (Tháp Ngọc / Ma Quật); hệ thống **Ngọc dùng chung toàn đội** giúp đổi tướng mới không bị phế từ con số 0. | **Nặng P2W và VIP** ("10 sự kiện thì 9 sự kiện nạp"); PvP hỏng cân bằng (build né 100% / phản sát thương); khóa nút quét nhanh sau cấp VIP; nhiệm vụ ngày cày như đi làm; bản quốc tế lỗi kết nối & gộp server liên tục. |
| **League of Stickman 3 (`火柴人联盟3`)** | **Né Hoàn Hảo (Perfect Dodge)** có làm chậm nhịp ngắn; **Đỡ/Phá giáp Boss (Guard & Armor Break)** ép đọc đòn thay vì bấm mù; **chế độ Roguelite Vô Tận** (chọn buff giữa màn); **bỏ hệ thống VIP** theo phản hồi fan. | Đổi hẳn sang **3D máy móc / cyberpunk** làm fan Bản 1 thấy mất bản sắc bóng đen; **Gacha nặng** (quay vé lấy tướng đỏ); giao diện nhiều tầng pop-up giống webgame; tẩy dòng RNG chồng chéo; bắt buộc online & khóa thị trường nội địa (>2 GB). |

---

### 2. Tổng hợp đối chiếu 7 đối thủ hành động 2D & roguelite xuất sắc

Từ phản hồi cộng đồng về *Dead Cells*, *BlazBlue Entropy Effect*, *Katana ZERO*, *Shadow Fight 2*, *Streets of Rage 4*, *Hades*, *Hollow Knight*, *Nine Sols*, *ICEY*, *Shadow of Death*, và *Stickman Legends*, ta rút ra 5 quy luật thiết kế cốt lõi:

1. **Di chuyển là phòng thủ (*Dead Cells* / *Katana ZERO* / *ICEY*):** Người chơi muốn hủy đoạn hồi chiêu cuối (*cancel window*) của combo thường để lướt né tức thì, đi xuyên qua kẻ địch và phản công ngay sau lưng.
2. **Né hoàn hảo & Phá giáp thay cho Boss trâu máu (*Nine Sols* / *Shadow Fight 2* / *BlazBlue*):** Mọi đòn nặng của Boss phải có **chớp đỏ cảnh báo + tín hiệu âm thanh rõ (`~0.42s`)** trước khung gây sát thương. Khi phá vỡ thanh Giáp vàng của Boss, Boss bị **Choáng (Stagger)** trong ~2.4s và nhận **1.5x sát thương bùng nổ** — kỹ năng tay thắng hoàn toàn lực chiến ảo.
3. **Hitstop & Phản hồi xúc giác theo trọng lượng đòn:** Đòn nhẹ dừng 2–4 khung hình (`60 FPS` chuẩn), đòn nặng/kết liễu dừng 8–14 khung, Né hoàn hảo & Phá giáp dừng 10–18 khung + rung camera dạng sóng + chớp trắng silhouette. Cả người đánh lẫn mục tiêu cùng khựng để giữ logic không gian.
4. **Phát triển ngang bằng Roguelite thay vì cày dọc (*Hades* / *Streets of Rage 4* / *Dead Cells*):** Chế độ *Survival* của *Streets of Rage 4* và *Potential* của *BlazBlue Entropy Effect* giải quyết dứt điểm bệnh lặp màn bằng cách cho chọn **1 trong 3 thẻ nâng cấp (Perk)** giữa các tầng, làm mỗi lượt chơi mang phong cách build khác hẳn.
5. **Tôn trọng người chơi — Không tường năng lượng, không mất Save (*Shadow Fight 2 Special Edition*):** Bỏ thanh thể lực, cho sao lưu/khôi phục file save 1 chạm và tách rạch ròi tiến triển vĩnh viễn minh bạch bằng vàng/ngọc kiếm từ gameplay.

---

### 3. Mười mong muốn lớn của cộng đồng được hiện thực hóa trực tiếp trong `game/`

| # | Mong muốn từ cộng đồng | Hiện thực hóa cụ thể trong `LeagueOfStickman-Godot` (`game/`) |
|---|---|---|
| 1 | Giữ trọn **2D bóng đen** Bản 1, sửa lỗi chiêu gốc | Giữ 100% sprite atlas & silhouette đen Bản 1; sửa tách nhiều đạn bằng dấu `;` cho `Athy (1005)` (`W1`, `A1..A4`) và `Taoist (1043)` (`E1`). |
| 2 | **Nút Né có i-frames & Né Hoàn Hảo** | `Shift` / `L` / Tay cầm `B` / nút cảm ứng `DODGE`: lướt bất tử `0.28s`, né trúng đòn địch kích hoạt **Perfect Dodge** (giảm `1.5s` hồi chiêu Q/W/E/R + tăng `+35%` sát thương phản công). |
| 3 | **Nhảy & Đánh không-địa** | `K` / `Lên` / Tay cầm `A` / nút `JUMP`: nhảy phản ứng nhanh, bóng dưới chân thu phóng theo độ cao, tấn công trên không lao xuống phá giáp mạnh hơn (`1.35x`). |
| 4 | **Boss có đòn báo hiệu & Phá giáp (Armor Break)** | Boss có vòng cảnh báo đỏ `0.42s` trước khi tung chiêu nặng và **thanh Giáp vàng** dưới thanh máu; phá hết giáp làm Boss Choáng `2.4s`, nhận `1.5x` sát thương. |
| 5 | **Partner thông minh hơn & nút Gọi Hỗ Trợ (`Assist`)** | `F` / `X` / Tay cầm `RB` / nút `ASSIST`: triệu hồi tướng 2P ở trạng thái bất tử nhảy vào tung chiêu `Q1/E1` nối combo rồi rút lui mượt mà (`8.0s` hồi chiêu). |
| 6 | **Trang bị 6 ô, Bộ trang bị & Rơi đồ trên sàn** | Đọc trực tiếp từ `game/data/db/equipment.json`: 6 ô trang bị, thưởng bộ 2/4/6 món, **hạt đồ phát sáng rơi trên sàn đấu** tự hút khi lại gần, nút `Auto-Equip Best` và cường hóa minh bạch. |
| 7 | **Skin tướng & Ngọc dùng chung toàn tài khoản** | Đọc bảng `skin` (`12` skin đổi form hoạt ảnh gốc có sẵn file hành động) và **6 ô Ngọc dùng chung (`rune`, `rune_suit`)** tăng sức mạnh cho cả 30 tướng cùng lúc. |
| 8 | **Hồi sinh chế độ chết + Roguelite Vô Tận & Boss Rush** | 4 chế độ chơi **100% offline**: Campaign (`615` màn), **Roguelite Tháp Vô Tận** (chọn 1/3 trong 8 thẻ Perk), **Boss Rush** (chuỗi 5 Boss liên tiếp), **World Boss Offline**. |
| 9 | **Cân bằng 30 tướng cho giai đoạn cuối** | Áp dụng đường cong `eff_star` công bằng theo cấp độ trong `save_data.gd` để tướng khởi đầu (`Gus`, `Athy`, `Sven`, `Rose`) không bị tụt hậu ở chương cao. |
| 10 | **Không bao giờ mất Save + Bàn phím & Tay cầm chuẩn** | Xuất/nhập sao lưu JSON 1 chạm (`Backup` / `Restore` + kiểm tra định dạng hợp lệ) và hỗ trợ đầy đủ **Bàn phím PC, Tay cầm Gamepad, nút cảm ứng**. |

---

## English

### 1. 105+ Community Synthesis Across Three LoS Generations

Across Reddit, TapTap, Bilibili, Baidu Tieba, 4399, Xiaomi, Google Play, APKPure, App Store CN, Steam, and Vietnamese action-RPG communities, player consensus is unambiguous:

- **League of Stickman 1 (`v6.1.6`) remains the "White Moonlight":** Players cherish its stark 2D black-silhouette contrast against glowing skill trails, snappy arcade hitstop/juggles, free try-before-buy hero previews, dual-hero tag switching, and zero-internet playability — while mourning dead online servers, lost offline saves, shallow late-game hallway repetition, un-telegraphed one-shot Boss HP sponges, missing Dodge/Jump options, and broken late-game starter scaling.
- **League of Stickman 2** improved verticality (jump, dodge, challenge towers) and **account-wide shared Runes**, yet poisoned player goodwill with heavy P2W events, VIP-locked QoL sweeps, PvP stat abuse (100%-evasion/reflect metas), and unstable global servers.
- **League of Stickman 3** successfully innovated combat (**Perfect Dodge bullet-time, Boss Guard/Armor Break, Roguelite Endless card picks, and removing VIP tiers**), but alienated core LoS 1 fans by abandoning 2D silhouettes for generic 3D mecha/cyberpunk visuals, bloated >2 GB regional builds, mandatory online checks, and heavy red-hero gacha tickets.

### 2. Core Combat & Anti-Slop Design Laws (Cross-Benchmarked with Top 2D Action Titles)

1. **Cancel-Window Flow (*Dead Cells*, *Katana ZERO*, *ICEY*):** Basic attack recovery frames can be canceled cleanly into a `0.28s` i-frame Dash/Dodge, turning defense into backstab repositioning.
2. **Telegraphed Bosses & Posture/Armor Break (*Nine Sols*, *Shadow Fight 2*):** Heavy boss skills emit a readable `0.42s` crimson telegraph warning and sit behind a Gold Armor bar; breaking Armor triggers a `2.4s` Stagger (`1.5x` burst damage).
3. **Tactile Weight via Synchronized Hitstop:** Scaled freeze-frames (`2–4f` light, `8–14f` heavy, `10–18f` Perfect Dodge / Armor Break), deterministic camera shake waveforms, silhouette white-flash, and crisp impact SFX.
4. **Horizontal Roguelite Replayability (*Hades*, *Streets of Rage 4*, *BlazBlue Entropy Effect*):** Mid-run 3-card Perk selection transforms Endless Tower & Boss Rush builds without vertical P2W power creep.
5. **Player Respect & Preservation First:** 100% offline-resilient, zero VIP/stamina/forced-ad barriers, 1-click validated JSON save backup/restore, full Keyboard + Gamepad support, and strict separation between `game/scripts/` and `game/assets/` + `game/data/` for clean future Phase 3 IP independence.
