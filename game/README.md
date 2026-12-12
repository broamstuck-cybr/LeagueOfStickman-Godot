# League of Stickman (Godot 4.7.2 Runtime)

## Chạy nhanh / Quick Run

```bash
# Mở trực tiếp hoặc chạy thử game bằng Godot 4.7+
godot --path .

# Hoặc chạy từ thư mục gốc repo:
godot --path game
```

Chạy bộ kiểm thử tự động (trên bản clone mới, chạy `--import` một lần trước để Godot lập chỉ mục `class_name`):

```bash
godot --headless --path game --import
godot --headless --path game --script res://tests/test_runner.gd
```

## Cấu trúc thư mục `game/`

```text
game/
  project.godot                 Cấu hình Godot 4.7.2 (GL Compatibility, input Keyboard/Gamepad)
  addons.lock.json              Danh sách addon mã nguồn mở (beehave, gdUnit4, phantom_camera)
  addons/                       Plugin hỗ trợ AI BT, camera và kiểm thử
  scenes/                       MainMenu (main_menu.tscn) & BattleScene (battle_scene.tscn)
  scripts/
    autoload/
      game_data.gd              Nạp 802 file JSON + bộ nhớ đệm texture/audio (tự đọc MP3 fallback)
      save_data.gd              Lưu tiến trình v2, 6 ô trang bị, Ngọc dùng chung, Skin, Backup JSON
      audio_manager.gd          Quản lý BGM/SFX sạch leak
    combat/
      fighter_actor.gd          Điều khiển tướng & Boss (Combo, Dodge i-frames, Jump, Armor Break)
      atlas_animator.gd         Hiển thị đồng bộ 3 lớp Role / EffDown / EffUp từ sprite sheet JSON
      battle_scene.gd           Campaign, Roguelite Endless Tower, Boss Rush, World Boss, Assist
      battle_hud.gd             HUD chiến đấu, thanh Giáp Boss, chọn 1/3 thẻ Blessing
      enemy_ai.gd               AI quái & nhịp báo hiệu đỏ trước chiêu nặng của Boss
      projectile_actor.gd       Đạn/chiêu đa hướng & tự hủy an toàn
      slash_vfx.gd              Node tạo vệt chém neon dùng shader Godot 4
      loot_orb.gd               Hạt đồ phát sáng rơi trên sàn
      parallax_stage.gd         Nền nhiều lớp có chiều sâu
      floating_damage.gd        Số sát thương nổi
    ui/
      main_menu.gd              Thành chính 3 tab (Tướng / Trang bị & Skin / Ngọc), chọn chế độ
  shaders/
    neon_slash_arc.gdshader     Shader vệt chém cộng sáng sắc nét (tương thích GL Compatibility)
    silhouette_rim_glow.gdshader Shader viền sáng rim-light, chớp trúng đòn & báo hiệu Boss
  data/                         JSON database (`db/`, `roles/`, `atlases/`, `scenes/`)
  assets/                       Sprite sheet, hiệu ứng, UI, âm thanh, và `original_heroes/`
  tests/test_runner.gd          Bộ kiểm thử tự động toàn diện
```

## Tạo tướng mới chuẩn bóng đen bằng Blender Art Factory

Từ thư mục gốc repo, chạy:

```bash
blender --background --factory-startup --python tools/art_factory/render_silhouette_hero.py -- \
  --hero-id shadow_vanguard \
  --accent-hex 1CE6FF \
  --out-dir game
```

Kết quả tự động sinh đồng bộ:
- `game/assets/original_heroes/shadow_vanguard_role.png` & `game/data/atlases/shadow_vanguard_role.json`
- `game/assets/original_heroes/shadow_vanguard_effup.png` & `game/data/atlases/shadow_vanguard_effup.json`
sẵn sàng cho `AtlasAnimator` đọc ngay.
