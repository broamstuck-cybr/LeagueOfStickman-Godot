# Research, Lessons Learned & Successor Vision / Nghiên Cứu Cộng Đồng, Bài Học & Định Hướng Kế Thừa

> **MANDATORY FIRST READ / TÀI LIỆU BẮT BUỘC ĐỌC TRƯỚC:**
> Mọi lập trình viên, nhà thiết kế và AI agent tham gia dự án này **bắt buộc đọc hết tài liệu này trước khi lập kế hoạch, chỉnh sửa gameplay, thiết kế màn hình mới hoặc thay đổi cân bằng tài nguyên**.
> Every contributor and AI agent working on this repository **must read this document before planning or modifying gameplay, UI, progression, or monetization systems**.

[Tiếng Việt](#tiếng-việt) · [English](#english)

---

## Tiếng Việt

Tài liệu này tổng hợp kết quả khảo sát hơn 60 bài viết, đánh giá và thảo luận cộng đồng (2024–2026) trên Reddit (`r/LeagueOfStick`, `r/LeaugeOfStickman`, `r/MobileGaming`, `r/AndroidGaming`), TapTap Quốc tế & Trung Quốc, Baidu Tieba, Bilibili, App Store, Uptodown, APKPure, MiniReview, HardcoreDroid và báo chí/diễn đàn game Việt Nam, kết hợp phân tích tâm lý giữ chân người chơi ở các game hành động 2D hàng đầu (*Dead Cells*, *BlazBlue Entropy Effect*, *ICEY*, *Shadow Fight 2*).

---

### 1. Thực trạng người chơi giữa 3 bản League of Stickman (2024–2026)

*Lưu ý: Nhà phát hành không công bố số người đang chơi trực tiếp theo ngày; số liệu dưới đây tổng hợp từ mốc công bố công khai, lượt đánh giá cửa hàng ứng dụng và độ sôi động cộng đồng thực tế.*

| Phiên bản | Quy mô & thực trạng hiện tại | Điểm nghẽn thực tế |
|---|---|---|
| **Bản 1 (`v6.1.6`, 2014–2015)** | Từng vượt **10 triệu+ lượt tải** riêng trên Google Play (nhiều biến thể cộng lại lên hàng chục triệu). Hiện đã bị gỡ/ẩn khỏi cửa hàng chính thức và máy chủ cũ đã ngắt kết nối. | Không còn server (chết PvP, World Boss, Ranking, Event, Cloud Save); dễ mất sạch dữ liệu khi đổi máy. |
| **Bản 2** | Đạt mốc công bố **50 triệu+ người chơi/lượt tải** toàn cầu, đạt ~4,5–4,6 sao với hàng chục nghìn đánh giá trên App Store Trung Quốc. Tuy nhiên đến 2024–2026 lượng người chơi giảm rõ rệt: bản quốc tế báo lỗi mạng / bị ẩn ở nhiều vùng, còn server nội địa phải gộp cụm liên tục. | Bị gán mác nặng tính ép nạp, lạm phát chỉ số, PvP hỏng cân bằng (build né 100% / phản sát thương), nhiệm vụ ngày nặng nề. |
| **Bản 3 (`火柴人联盟3`, ra mắt 26/12/2024 tại Trung Quốc)** | **Đông người chơi hoạt động nhất hiện nay**: từng đứng Top 1 bảng tải TapTap Trung Quốc khi mở bán, hiện có hơn **16.000 đánh giá (~4,3 sao) trên App Store Trung Quốc**, ~20.000 lượt tải riêng trên Bilibili và cập nhật đều đặn qua 2025–2026. | Gần như khóa ở thị trường Trung Quốc (hơn 2 GB, tiếng Trung, yêu cầu xác minh tài khoản nội địa). Chuyển sang đồ họa 3D máy móc/cyberpunk khiến nhiều fan cũ mất cảm giác "bóng đen thuần túy". |

**Khoảng trống thị trường ("No True Successor"):** Trên Reddit và TapTap, đa số người chơi nhận xét **chưa có tựa game kế nhiệm nào thực sự thay thế được Bản 1**. Phần lớn game stickman mới rơi vào kiểu bấm nhàn rỗi (idle clicker) hoặc đánh ragdoll hài hước, không giữ được cảm giác chặt chém bóng đen tốc độ cao, dứt khoát như Bản 1.

---

### 2. Bài học rút ra từ Bản 2 và Bản 3 (Học gì và Tránh gì)

#### Từ Bản 2 — Học tinh chỉnh 2D, tránh bẫy "hút máu"
- **Học để kế thừa:**
  1. Giữ trọn bản sắc **2D bóng đen / thủy mặc tối giản** sắc nét, độ tương phản cao giữa nhân vật đen và hiệu ứng chiêu sáng rực.
  2. Bổ sung **nhảy, địa hình có bậc/bẫy và combo hất tung trên không** để mở rộng thao tác ngoài 1 đường thẳng.
  3. Thiết kế các tháp thử thách có mục tiêu rõ ràng (Tháp Ngọc / Ma Quật / Ma Vương) thay vì chỉ lặp lại một kiểu màn Campaign.
- **Tuyệt đối tránh lặp lại:**
  1. Các sự kiện xoay quanh nạp tiền ("10 sự kiện thì 9 sự kiện nạp") và khóa trang bị/pet hiếm sau tường tiền.
  2. Lạm phát chỉ số khiến lực chiến đè bẹp kỹ năng tay; các build cực đoan như 100% né hoặc phản đòn làm hỏng cảm giác đánh thật.
  3. Khóa nút tiện ích (quét màn, bỏ qua phần lặp) sau cấp VIP, và bắt người chơi cày nhiệm vụ ngày nặng nề "như đi làm".

#### Từ Bản 3 — Học chiều sâu đối kháng, tránh làm mất "chất"
- **Học để kế thừa:**
  1. **Né hoàn hảo (Perfect Dodge)** cho khung hình bất tử ngắn hoặc làm chậm nhịp nhẹ khi căn đúng lúc Boss ra đòn.
  2. **Đỡ đòn (Guard/Parry) và Phá giáp (Armor Break)** buộc người chơi quan sát đòn báo hiệu của Boss thay vì bấm chiêu mù quáng.
  3. **Chế độ Roguelite (leo tháp chọn buff ngẫu nhiên giữa trận)** giúp mỗi lần chơi có kiểu build mới, giải quyết dứt điểm bệnh lặp lại của Bản 1.
  4. **Co-op đánh Boss thật** và **Đấu trường cân bằng chỉ số** (ưu tiên kỹ năng thay vì lấy tiền đè người).
  5. Cam kết **không hệ thống VIP** ép phân tầng người chơi.
- **Tuyệt đối tránh lặp lại:**
  1. Bỏ phong cách **2D bóng đen** để chuyển sang 3D máy móc/cyberpunk đại trà — đây là điểm gây chia rẽ lớn nhất với fan gốc.
  2. Giao diện rối rắm, nhiều cửa sổ nạp/túi/tính năng trông giống webgame rẻ tiền.
  3. Tẩy dòng trang bị ngẫu nhiên (RNG reforging) trên quá nhiều tuyến nâng cấp chồng chéo gây mệt mỏi.
  4. Bắt buộc kết nối mạng liên tục, khóa vùng và phình dung lượng hơn 2 GB.

---

### 3. 7 mong muốn lớn của người chơi Bản 1 nhưng chưa được hãng làm

1. **Nút Né/Lướt (có i-frames) và Nhảy / Combo trên không** nhưng vẫn giữ phong cách **2D bóng đen thuần túy** của Bản 1.
2. **Chơi chung 2 người thật (Co-op LAN / Wi-Fi / Online nhẹ)** để hiện thực hóa chế độ Bluetooth từng bị bỏ dở.
3. **Cân bằng lại toàn bộ 30 tướng và bỏ tường nạp tiền:** mở khóa tướng bằng quá trình chơi hợp lý; các tướng đầu game như Gus, Athy, Sven vẫn đánh tốt ở cuối game nếu điều khiển khéo.
4. **Boss có bài đánh báo hiệu rõ + chế độ chơi lại cao:** thay vì đứng im tăng máu/sát thương một hit chết, Boss phải có dấu hiệu né/phản đòn; bổ sung **Roguelite Vô tận** và **Boss Rush**.
5. **Tướng phụ (Partner) thông minh hơn + nút Gọi hỗ trợ (Assist):** khắc phục AI thụ động hay đứng ăn đòn; cho phép bấm gọi tướng phụ nhảy vào tung chiêu nối combo như cơ chế kế thừa (*Legacy Assist*).
6. **File save an toàn (xuất/nhập cục bộ, không mất dữ liệu khi đổi máy) + hỗ trợ Tay cầm (Gamepad) & Bàn phím** mượt như game arcade.
7. **Sống hoàn toàn offline, không quảng cáo nhảy đè, hồi sinh đầy đủ các chế độ từng chết:** World Boss offline, Arena đấu bot thông minh, Daily/Event chạy nội bộ không cần server hãng.

---

### 4. Tâm lý, Mục tiêu và Định hướng 3 giai đoạn với tư cách "Người Kế Thừa"

#### 3 trụ cột tâm lý giữ chân người chơi (Rút từ LoS 1 + *Dead Cells* + *BlazBlue Entropy Effect* + *Shadow Fight 2*)
1. **Vào nhịp tức thì & Đã tay trên từng khung hình (*Instant Flow & Tactile Weight*):**
   - Từ lúc mở game tới lúc vào chém phải thật nhanh (< 10 giây), không qua 5 lớp pop-up nhận quà/nạp thẻ.
   - Đòn đánh phải có sức nặng bằng **dừng khung (hitstop)**, **rung màn hình theo dạng sóng**, **chớp trắng trúng đòn**, âm thanh sắc gọn và cửa sổ đệm phím (*input buffer*) hào phóng.
2. **Kỹ năng tạo ra vị thế, không phải ví tiền (*Skill = Status, Never Wallet*):**
   - Người chơi gắn bó sâu khi thắng một con Boss khó nhờ thuộc đòn, căn chuẩn né hoàn hảo, phá giáp và phối hợp 2 tướng — chứ không phải vì nạp gói tăng lực chiến.
   - Dữ liệu thưởng, giá nâng cấp và tỉ lệ rơi đồ phải minh bạch trong bảng JSON/config để dễ cân bằng công bằng.
3. **Vòng chơi ngắn 5–15 phút tôn trọng thời gian (*Respectful Replayability*):**
   - Phù hợp thói quen chơi từng hiệp ngắn; mỗi hiệp đều mang lại tiến triển thật (mảnh mở khóa, nâng cấp vĩnh viễn, hoặc build Roguelite mới lạ) và lưu save an toàn tuyệt đối.

#### Mục tiêu & Lộ trình 3 giai đoạn

- **Giai đoạn 1 — Hoàn thiện chuẩn Bản Gốc (`Core Faithful`, kho Private):**
  - Hoàn chỉnh toàn bộ trải nghiệm **League of Stickman 6.1.6** trong `game/` bằng dữ liệu gốc:
    - Sửa lỗi bắn chùm tách dấu `;` của `Athy (1005)` và `Taoist (1043)`.
    - Đưa vào đủ **Trang bị 6 ô + rơi đồ trên sàn + Bộ trang bị**, **32 Skin tướng**, **Hệ thống Ngọc (Rune)**, **Tinh linh (Wizard)**, **Màn hình Thành chính**, và hồi sinh **World Boss / Endless / Arena bot** chạy hoàn toàn offline.
- **Giai đoạn 2 — Tiến hóa thành "Người Kế Thừa" (`2D Silhouette Next`):**
  - Giữ nguyên đồ họa **2D bóng đen + hiệu ứng neon tương phản cao** và tốc độ chặt chém đặc trưng của Bản 1, rồi đắp đúng những tinh hoa đã chứng minh từ Bản 2 & Bản 3:
    - Nút **Né/Lướt (có Perfect Dodge)** + **Nhảy / Combo không-địa**.
    - **Boss có đòn báo hiệu rõ + Thanh giáp (Armor Break)** + **Nút gọi Partner Assist** nối combo.
    - **Chế độ Roguelite Endless** (chọn nâng cấp ngẫu nhiên theo lượt) + **Boss Rush**.
    - Hỗ trợ đầy đủ **Tay cầm (Gamepad), Bàn phím PC, nút cảm ứng tùy biến** và **xuất/nhập Save an toàn**.
    - Khám phá **Co-op 2 người qua LAN/Wi-Fi** hoặc máy chủ nhẹ tự chủ.
- **Giai đoạn 3 — Độc lập bản quyền khi phát hành công khai (`Original IP`):**
  - Toàn bộ code gameplay trong `game/scripts/` được tách rời khỏi `game/assets/` và `game/data/`.
  - Nếu về sau muốn phát hành công khai trên Google Play, Steam hoặc itch.io, chỉ cần thay thế bộ sprite nhân vật, âm thanh, tên tướng và cốt truyện tự sáng tạo theo phong cách 2D bóng đen nguyên bản để sạch 100% vấn đề bản quyền.

---

## English

> **Mandatory Context:** Synthesized from 60+ community discussions, store reviews, and design postmortems (2024–2026) across Reddit, TapTap (Global & CN), Baidu Tieba, Bilibili, App Store, Uptodown, APKPure, MiniReview, HardcoreDroid, and Vietnamese gaming forums, paired with 2D action retention benchmarks (*Dead Cells*, *BlazBlue Entropy Effect*, *ICEY*, *Shadow Fight 2*).

### 1. Reality Check Across LoS 1, 2, and 3 (2024–2026)
- **LoS 1 (`v6.1.6`):** Reached 10M+ Google Play installs historically; now delisted/hidden on major stores with its legacy auth servers permanently offline. Lowest active player count today, yet highest emotional goodwill ("white moonlight").
- **LoS 2:** Largest historical reach (50M+ franchise milestone; ~4.5–4.6 stars on CN App Store with tens of thousands of reviews). Now shrinking due to server merges, global connectivity errors, and heavy pay-to-win resentment.
- **LoS 3 (launched Dec 26, 2024 in CN):** Largest active player base today (Top 1 TapTap CN launch, 16k+ CN App Store ratings around 4.3 stars, regular 2025–2026 patches), but heavily CN-gated (2+ GB, region verification, Chinese UI) and polarizes OG fans with its 3D mecha shift.
- **Market Gap:** Community threads consistently agree no true spiritual successor exists that keeps LoS 1's pure 2D black-silhouette combat while solving its shallow plane and repetition.

### 2. Lessons Learned: What to Adopt vs Never Repeat
- **Adopt from LoS 2 & LoS 3:**
  - Crisp 2D dark-silhouette aesthetics (avoid LoS 3's generic 3D mecha shift).
  - Dedicated **Dodge / Perfect Dodge**, **Jump & Air-to-Ground Juggling**, and **Guard / Armor Break** on telegraphed bosses.
  - **Roguelite Endless Tower** (mid-run randomized build perks) and **Boss Rush** to cure repetitive hallway stages.
  - **Real 2-player Co-op** and **normalized-stat fair Arena**, with **zero VIP gating**.
- **Never repeat from LoS 2 & LoS 3:**
  - Predatory P2W events, extreme stat inflation crushing player skill, broken 100%-dodge/reflect metas, VIP-locked QoL sweeps, cluttered cheap-webgame UI, exhausting multi-tree RNG gear reforging, mandatory always-online checks, and 2+ GB bloat.

### 3. Seven Unmet LoS 1 Player Wishes
1. Dodge/Dash (with i-frames) and Jump/Air Combos while preserving 2D black silhouettes.
2. Working 2-player Co-op (LAN / Wi-Fi / lightweight server).
3. Fair non-P2W progression where all 30 heroes stay viable late-game.
4. Telegraphed, skill-based Boss fights plus Roguelite Endless / Boss Rush modes.
5. Smarter Partner AI plus an active Partner Assist combo button.
6. Portable offline Save export/import and native Gamepad + Keyboard controls.
7. Ad-free, 100%-offline resilience with local revivals of World Boss, bot Arena, and Daily challenges.

### 4. Successor Psychology & 3-Phase Strategy
- **Three Psychological Pillars:** (1) Instant Flow & Tactile Weight (<10s launch-to-combat, crisp hitstop/shake/buffers); (2) Skill as Status, Never Wallet; (3) Respectful 5–15 Minute Replay Loops with meaningful progression and safe saves.
- **Phase 1 — Faithful Preservation (`Core Faithful`, Private):** Complete LoS 1 6.1.6 fidelity in `game/` (fix `Athy`/`Taoist` multi-projectile `;` parsing, 6-slot Equipment & ground drops, 32 Skins, Runes, Wizard pets, Main City, offline World Boss & Arena).
- **Phase 2 — Successor Evolution (`2D Silhouette Next`):** Add Dodge/Perfect Dodge, Jump/Air combos, Boss telegraphs & Armor Break, Partner Assist, Gamepad support, Roguelite Tower, and 2P Co-op while keeping pure 2D silhouette identity.
- **Phase 3 — Original IP Independence (for public/commercial release):** Leverage the clean separation between `game/scripts/` and `game/assets/` + `game/data/` to swap in original silhouette art, original SFX, and original lore/names before any public store release.
