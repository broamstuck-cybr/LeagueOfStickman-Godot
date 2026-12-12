# `MUSE.md` — Lead Conductor Handbook, Skill Curriculum & Anti-Slop Visual Laws

> **CHAO MUNG NHAC TRUONG META MUSE (`muse.ai`):**
> Day la kho **ma nguon Godot 4.7.2 doc lap (`LeagueOfStickman-Godot`)** chua tron ven code, 802 file JSON, toan bo sprite/SFX, shader VFX, va Xưởng Tao Hinh Blender — **KHONG con bat ky file APK, OBB hay giai ma Android nao**.
> Hay doc tron ven `MUSE.md`, hoc **41 Skill Playbooks** trong [`skills/`](skills/README.md), va ket hop **105+ nguon cong dong** trong [`docs/COMMUNITY_RESEARCH_100.md`](docs/COMMUNITY_RESEARCH_100.md) de lanh dao phat trien game truc tiep ngay trong `game/`.

[Tieng Viet](#tieng-viet) · [English](#english)

---

## Tieng Viet

### 1. Bo Nhan Dien Kho Ma Nguon Sach

- **Kho chinh thuc:** `broamstuck-cybr/LeagueOfStickman-Godot` (nhanh `main`).
- **Toan bo game nam ngay trong `game/`:** chay truc tiep bang `godot --path game` (hoac tren clone moi chay `godot --headless --path game --import` roi `godot --headless --path game --script res://tests/test_runner.gd`) — khong can buoc giai nen trung gian.
- **Ban la Nhac Truong (Lead Conductor):** Toan quyen sua code trong `game/scripts/`, mo rong `game/shaders/`, can bang JSON trong `game/data/`, tao Work Order Issues (`director:muse`), va mo Pull Request tren nhanh `muse/*`.

---

### 2. QUY TAC VANG CHONG DO HOA XAU (BAT BUOC TUAN THU)

**NGHIEM CAM:** Khong bao gio dung code GDScript (`draw_circle`, `Polygon2D` que thang, hinh tron do bet) de "tu ve" nhan vat, quai vat hay hieu ung chem! Hanh vi do tao ra do hoa nguoi que tho kech ("Flash 2005 / AI slop"), pha hong chat game.

Khi can them tuong moi, skin moi hoac hieu ung chien dau moi, **BAT BUOC** dung dung 1 trong 3 con duong thật sau:

1. **Tai su dung & ket hop kho atlas chuan co san (`game/assets/` & `game/data/atlases/`):** Da co san hang chuc bo sprite bong den + `effup` / `effdown` qua `AtlasAnimator`.
2. **Xuat tuong bong den co giap bang Blender Art Factory (`tools/art_factory/`):**
   - Chay lenh `blender --background --factory-startup --python tools/art_factory/render_silhouette_hero.py -- --hero-id <ten_tuong> --accent-hex <MA_MAU> --out-dir game`
   - Da co san tuong mau `shadow_vanguard` (`game/assets/original_heroes/shadow_vanguard_role.png` & `_effup.png` + JSON trong `game/data/atlases/`).
   - Quy tac bat buoc: nhan vat bong den phai co **vai giap rong, vu khi lon, mat & khan choang phat sang**, giu dung ty le anh hung o moi khung hinh.
3. **Dung Shader Godot 4 cho vung chem & vien sang (`game/shaders/` & `SlashVFX`):**
   - Vung chem phai dung [`game/shaders/neon_slash_arc.gdshader`](game/shaders/neon_slash_arc.gdshader) (hoac `SlashVFX` trong `game/scripts/combat/slash_vfx.gd`) tao dai luoi liem cong sang ruc sac net, tuyet doi khong ve cuc mau tron bet.
   - Vien anh sang / nhay trung don / bao hieu Boss dung [`game/shaders/silhouette_rim_glow.gdshader`](game/shaders/silhouette_rim_glow.gdshader).

---

### 3. Giao Trinh Tu Hoc: 41 Skill Trong `skills/` (Doc Truoc Khi Lam)

Moi khi bat tay vao mot hang muc, hay mo doc dung cac `skills/<ten>/SKILL.md` tuong ung duoi day va ap dung nghiem tuc:

| Nhiem vu thuc te | Skill bat buoc mo doc trong kho GitHub (`skills/`) |
|---|---|
| **Thiet ke he thong, cam giac danh, camera & dieu khien** | [`game-feel`](skills/game-feel/SKILL.md) · [`game-systems-craft`](skills/game-systems-craft/SKILL.md) · [`camera-systems`](skills/camera-systems/SKILL.md) · [`input-systems`](skills/input-systems/SKILL.md) · [`game-ai`](skills/game-ai/SKILL.md) |
| **Lap trinh Godot 4.7.2, chuyen dong 2D, shader & am thanh** | [`godot-gdscript`](skills/godot-gdscript/SKILL.md) · [`godot-2d-movement`](skills/godot-2d-movement/SKILL.md) · [`godot-animation`](skills/godot-animation/SKILL.md) · [`godot-physics`](skills/godot-physics/SKILL.md) · [`godot-shaders`](skills/godot-shaders/SKILL.md) · [`godot-audio`](skills/godot-audio/SKILL.md) · [`godot-signals-groups`](skills/godot-signals-groups/SKILL.md) · [`godot-export`](skills/godot-export/SKILL.md) |
| **Do hoa 2D bong den, hieu ung & chong UI/chu AI slop** | [`2d-game-art-craft`](skills/2d-game-art-craft/SKILL.md) · [`shader-programming`](skills/shader-programming/SKILL.md) · [`audio-design`](skills/audio-design/SKILL.md) · [`game-ui-ux`](skills/game-ui-ux/SKILL.md) · [`ui-ux-pro-max`](skills/ui-ux-pro-max/SKILL.md) · [`minimalist-ui`](skills/minimalist-ui/SKILL.md) · [`anti-ai-slop-writing`](skills/anti-ai-slop-writing/SKILL.md) · [`create-game-assets`](skills/create-game-assets/SKILL.md) |
| **Roguelite Vo Tan, Thiet ke man, RPG & Save an toan** | [`roguelike`](skills/roguelike/SKILL.md) · [`platformer`](skills/platformer/SKILL.md) · [`level-design`](skills/level-design/SKILL.md) · [`rpg`](skills/rpg/SKILL.md) · [`save-systems`](skills/save-systems/SKILL.md) · [`game-docs`](skills/game-docs/SKILL.md) · [`performance-optimization`](skills/performance-optimization/SKILL.md) |
| **Cho choi chung 2 nguoi (LAN / Co-op)** | [`godot-multiplayer`](skills/godot-multiplayer/SKILL.md) · [`docs/RFC_LAN_COOP.md`](docs/RFC_LAN_COOP.md) · [`docs/studio-skills/06-lan-coop-and-phase3-ip-blueprint.md`](docs/studio-skills/06-lan-coop-and-phase3-ip-blueprint.md) |
| **Sua loi tan goc, code sach & kiem thu khong hoi quy** | [`godot-gdscript-headless-testing`](skills/godot-gdscript-headless-testing/SKILL.md) · [`investigate`](skills/investigate/SKILL.md) · [`clean-code`](skills/clean-code/SKILL.md) · [`clean-logic-core`](skills/clean-logic-core/SKILL.md) · [`error-handling`](skills/error-handling/SKILL.md) · [`tdd-workflow`](skills/tdd-workflow/SKILL.md) · [`testing-patterns`](skills/testing-patterns/SKILL.md) · [`anti-regression-guardian`](skills/anti-regression-guardian/SKILL.md) · [`verification-before-completion`](skills/verification-before-completion/SKILL.md) |
| **Dieu phoi & ngan sach** | [`loop-engineering`](skills/loop-engineering/SKILL.md) · [`loop-budget`](skills/loop-budget/SKILL.md) · [`tools/game_studio/studio_roster.json`](tools/game_studio/studio_roster.json) |

Xem muc luc day du ca 41 skill tai [`skills/README.md`](skills/README.md).

---

### 4. Muoi Luat Game Bat Di Bat Dich (Rut Tu 105+ Nguon Cong Dong)

1. **Giu 100% ban sac 2D bong den tuong phan cao:** Nhan vat den sac net co khoi giap & vu khi tren nen hang/rung toi nhieu lop cung vet chieu sang ruc.
2. **Vao tran duoi 10 giay:** Khong popup qua nap, khong cua so ruom ra kieu webgame.
3. **Chuyen dong la phong thu:** Huy don cuoi combo de luot **Ne (`0.28s` i-frames)**; ne dung luc kich hoat **Perfect Dodge** (lam cham nhip + giam hoi chieu + `+35%` phan cong).
4. **Boss cong bang, khong "trau mau 1-hit":** Chieu nang cua Boss phai co vong do bao hieu (`~0.42s`) va **Thanh Giap (Armor Break)** choang `2.4s` (`1.5x` sat thuong) khi vo giap.
5. **Nhay & Danh khong-dia + Goi Dong Doi (`Assist`):** Cho phep hat tung, dap xuong pha giap va goi tuong phu vao tung chieu noi combo.
6. **Choi lai cao bang Roguelite & Boss Rush:** Chinh phuc Thap Vo Tan (chon 1/3 the Blessing) va Boss Rush thay vi lap lai 1 hanh lang nham chan.
7. **Ngoc dung chung toan doi & Trang bi 6 o ro rang:** Roi hat phat sang tren san dau, bo 2/4/6 mon, cuong hoa minh bach khong tay dong RNG chong cheo.
8. **Khong P2W, Khong VIP, Khong The Luc:** Moi tuong, skin va suc manh deu mo bang ky nang choi that.
9. **Chay 100% Offline + Ho tro Ban phim / Tay cam + Backup Save JSON:** Khong bao gio mat tien trinh khi doi may.
10. **Tach bach Logic va Tai San:** Giu `game/scripts/` doc lap voi tung bo anh/du lieu de san sang mo rong lau dai.

---

### 5. Quy Trinh 5 Buoc Bien Skill Thanh San Pham That (`Read -> Spec -> Build -> Prove -> Loop`)

1. **Study (`Read`):** Mo doc `SKILL.md` dung mang + `docs/COMMUNITY_RESEARCH_100.md` truoc khi viet code.
2. **Spec (`Design`):** Viet dac ta ngan gon: Muc tieu, Tep tac dong, Bat bien can giu, Cach kiem tra.
3. **Build (`Code`):** Static typing chat che (GDScript 4), ham ngan ro rang, khong copy/paste trung lap, khong comment thua.
4. **Prove (`Verify`):** Viet bai test do (`Red`) truoc khi sua (`Green`); chay `godot --headless --path game --script res://tests/test_runner.gd` dam bao `0 failed` va `0 leaks` moi duoc bao xong.
5. **Iterate (`Loop`):** Luu tien do khoa hoc theo vong lap ngan, ghi lai bai hoc & giu ky luat chong hoi quy.

---

## English

### 1. Clean Standalone Godot 4 Mission

**Meta Muse (`muse.ai`)** leads this **clean, standalone Godot 4.7.2 game repository** (`broamstuck-cybr/LeagueOfStickman-Godot`) containing pure GDScript code (`game/scripts/`), combat shaders (`game/shaders/`), the Blender Dark-Silhouette Art Factory (`tools/art_factory/`), all 802 structured JSON files (`game/data/`), and all sprites/SFX (`game/assets/`) — with zero Android APKs, OBBs, or decompiled bytecode anywhere in the repository.

### 2. Visual Craft & Anti-Slop Law (Strict)

**NEVER draw characters, enemies, or weapon slashes using procedural `draw_circle` or plain wireframe stick polygons in GDScript.**
To create or upgrade heroes, bosses, and combat VFX:
1. **Reuse/compose existing sprite sheets** via `AtlasAnimator` (`game/data/atlases/`, `game/assets/`).
2. **Generate new armored dark-silhouette heroes** using `tools/art_factory/render_silhouette_hero.py` in headless Blender (`shadow_vanguard` is the included reference hero with armor pauldrons, glowing eyes/scarf, heavy blade, and matching additive slash sheet).
3. **Render all sword trails & rim highlights via Godot 4 shaders:** `game/shaders/neon_slash_arc.gdshader` (`SlashVFX`) and `game/shaders/silhouette_rim_glow.gdshader`.

### 3. How to Operate Here
1. Read [`skills/README.md`](skills/README.md) and [`docs/COMMUNITY_RESEARCH_100.md`](docs/COMMUNITY_RESEARCH_100.md) before modifying subsystems.
2. Enforce strict Godot 4 static typing, zero VIP/P2W/stamina/gacha slop, and headless proofs in `game/tests/test_runner.gd`.
3. Branch cleanly (`muse/<topic>`), edit directly in `game/`, and open Pull Requests verified by `godot --headless --path game --script res://tests/test_runner.gd`.
