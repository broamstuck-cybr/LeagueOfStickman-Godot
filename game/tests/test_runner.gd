# res://tests/test_runner.gd
# Run: godot4 --headless --path game --script res://tests/test_runner.gd
extends SceneTree

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	await process_frame
	var audio: Node = root.get_node_or_null("AudioManager")
	if audio != null:
		audio.call("set_muted", true)
	for t_name: String in [
		"test_game_data_counts",
		"test_save_data_gear_skins_runes_and_backup",
		"test_multi_projectile_semicolon_fix",
		"test_dodge_perfect_dodge_jump_and_armor_break",
		"test_battle_campaign_assist_and_loot",
		"test_roguelite_endless_mode",
		"test_boss_rush_and_world_boss_modes",
		"test_boss_telegraph_slot_resolution",
		"test_hitstop_and_camera_impact_juice",
		"test_late_game_starter_curve_fairness",
		"test_original_art_factory_and_vfx_shaders",
		"test_main_menu_mount",
	]:
		var ok: Variant = await call(t_name)
		if ok != true:
			failed += 1
			push_error("FAIL %s: did not finish cleanly" % t_name)
	print("TEST SUMMARY: %d passed, %d failed" % [passed, failed])
	if audio != null:
		audio.call("stop_all")
	var gd: Node = root.get_node_or_null("GameData")
	if gd != null:
		gd.call("clear_runtime_caches")
	await process_frame
	await process_frame
	quit(1 if failed > 0 else 0)


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func assert_gt(actual: int, minimum: int, label: String) -> void:
	if actual > minimum:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected > %d, got %d" % [label, minimum, actual])


func test_game_data_counts() -> bool:
	var gd: Node = root.get_node("GameData")
	gd.call("ensure_loaded")
	assert_true(gd.call("get_hero_ids").size() == 30, "30 heroes loaded")
	assert_gt(int(gd.call("get_monster_count")), 300, "monsters > 300")
	assert_gt(int(gd.call("get_mission_count")), 500, "missions > 500")
	assert_gt(int(gd.call("get_scene_count")), 10, "scenes > 10")
	assert_gt(int(gd.call("get_equipment_count")), 300, "equipment > 300")
	assert_true(int(gd.call("get_playable_skin_count")) >= 10, "playable skins >= 10")
	assert_gt((gd.call("get_rune_ids") as Array).size(), 50, "runes > 50")
	assert_true((gd.call("get_boss_pool") as Array).size() >= 5, "boss pool >= 5")
	assert_true(InputMap.has_action("dodge") and InputMap.has_action("jump") and InputMap.has_action("assist"), "combat actions registered")
	return true


func test_save_data_gear_skins_runes_and_backup() -> bool:
	var sd: Node = root.get_node("SaveData")
	var gd: Node = root.get_node("GameData")
	var orig_path: String = sd.save_path
	sd.save_path = "user://test_save_tmp.json"
	sd.call("reset_to_defaults")
	sd.coins = 80000
	sd.gems = 1500
	sd.call("save_game")

	assert_true(bool(sd.call("unlock_hero", "1008")), "unlock hero 1008 succeeds")
	assert_true(bool(sd.call("upgrade_hero_level", "1042")), "upgrade hero 1042 succeeds")

	var gus_power_before: int = int((sd.call("get_hero_stats", "1001") as Dictionary).get("power", 0))
	assert_true(bool(sd.call("equip_or_upgrade_rune", "3")), "unlock shared rune slot 3 succeeds")
	var gus_power_after: int = int((sd.call("get_hero_stats", "1001") as Dictionary).get("power", 0))
	var rose_power_before: int = int((sd.call("get_hero_stats", "1042") as Dictionary).get("power", 0))
	assert_gt(gus_power_after, gus_power_before, "shared account rune boosts Gus")

	var all_eq: Array = gd.call("get_all_equipment_ids")
	var drop_entry: Dictionary = sd.call("add_equipment_drop", str(all_eq[all_eq.size() - 1]), true)
	assert_true(not drop_entry.is_empty(), "equipment drop added to inventory")
	assert_true(int(sd.call("auto_equip_best", "1042", true)) >= 1, "auto_equip_best equips gear")
	var rose_power_after: int = int((sd.call("get_hero_stats", "1042") as Dictionary).get("power", 0))
	assert_true(rose_power_after >= rose_power_before, "auto-equipped gear boosts/keeps Rose power")
	assert_true(bool(sd.call("enhance_equipment", str(drop_entry.get("uid", "")))), "enhance equipment works")

	assert_true(bool(sd.call("unlock_skin", "1005", "1005A")), "unlock skin 1005A for Athy succeeds")
	assert_true(str(sd.call("get_equipped_skin", "1005")) == "1005A", "equipped skin resolves to 1005A")

	var snap_json: String = str(sd.call("export_save_json"))
	assert_true(snap_json.contains("\"schema_version\": 2"), "export_save_json includes schema v2")
	sd.call("reset_to_defaults")
	sd.coins = 1
	assert_true(bool(sd.call("import_save_json", snap_json)), "import_save_json restores cleanly")
	assert_true(bool(sd.call("is_hero_owned", "1008")), "restored save preserves hero 1008")
	assert_true(str(sd.call("get_equipped_skin", "1005")) == "1005A", "restored save preserves skin 1005A")
	assert_true(not bool(sd.call("import_save_json", "{invalid_json")), "invalid JSON save rejected safely")

	var abs_tmp: String = ProjectSettings.globalize_path("user://test_save_tmp.json")
	if FileAccess.file_exists("user://test_save_tmp.json"):
		DirAccess.remove_absolute(abs_tmp)
	sd.save_path = orig_path
	sd.call("load_save")
	return true


func test_multi_projectile_semicolon_fix() -> bool:
	var fighter_script: GDScript = load("res://scripts/combat/fighter_actor.gd") as GDScript
	var container := Node2D.new()
	root.add_child(container)

	var athy: Node2D = fighter_script.new()
	assert_true(bool(athy.call("setup_hero", "1005")), "setup Athy 1005")
	container.add_child(athy)
	var athy_projs: Array = []
	athy.connect("projectile_spawned", func(p: Node) -> void:
		athy_projs.append(p)
		container.add_child(p)
	)
	assert_true(bool(athy.call("request_skill", "W")), "Athy casts W1")
	for _i in range(20):
		athy.call("tick_combat", 1.0 / 30.0, [])
	assert_true(athy_projs.size() == 4, "Athy W1 spawns all 4 semicolon projectiles (got %d)" % athy_projs.size())

	var taoist: Node2D = fighter_script.new()
	assert_true(bool(taoist.call("setup_hero", "1043")), "setup Taoist 1043")
	container.add_child(taoist)
	var tao_projs: Array = []
	taoist.connect("projectile_spawned", func(p: Node) -> void:
		tao_projs.append(p)
		container.add_child(p)
	)
	assert_true(bool(taoist.call("request_skill", "E")), "Taoist casts E1")
	for _i in range(25):
		taoist.call("tick_combat", 1.0 / 30.0, [])
	assert_true(tao_projs.size() == 4, "Taoist E1 spawns all 4 semicolon projectiles (got %d)" % tao_projs.size())

	container.queue_free()
	await process_frame
	return true


func test_dodge_perfect_dodge_jump_and_armor_break() -> bool:
	var fighter_script: GDScript = load("res://scripts/combat/fighter_actor.gd") as GDScript
	var container := Node2D.new()
	root.add_child(container)

	var rose: Node2D = fighter_script.new()
	assert_true(bool(rose.call("setup_hero", "1042")), "spawn Rose 1042")
	rose.position = Vector2(300.0, 510.0)
	rose.call("set_facing", 1)
	container.add_child(rose)

	var pd_hits: Array = [0]
	rose.connect("perfect_dodge_triggered", func(_a: Node) -> void: pd_hits[0] += 1)
	rose.set("cooldowns", {"Q": 4.0, "W": 0.0, "E": 0.0, "R": 0.0})

	assert_true(bool(rose.call("request_dodge", 1.0)), "Rose starts Dodge")
	assert_true(bool(rose.call("is_dodging")), "Rose is in dodge i-frames")
	var hp_before: float = float(rose.get("hp"))
	rose.call("receive_hit", 120.0, 2, [], false)
	assert_true(is_equal_approx(float(rose.get("hp")), hp_before), "Dodge i-frames prevent damage")
	assert_true(pd_hits[0] == 1, "Perfect Dodge signal emitted")
	assert_true(float((rose.get("cooldowns") as Dictionary).get("Q", 4.0)) < 3.0, "Perfect Dodge shaves skill cooldown")

	# Wait dodge cooldown/recovery then test jump
	for _i in range(35):
		rose.call("tick_combat", 1.0 / 30.0, [])
	assert_true(bool(rose.call("request_jump")), "Rose jumps")
	rose.call("tick_combat", 1.0 / 30.0, [])
	assert_true(float(rose.get("_air_y")) < 0.0, "Jump lifts Rose off ground")
	for _i in range(40):
		rose.call("tick_combat", 1.0 / 30.0, [])
	assert_true(is_equal_approx(float(rose.get("_air_y")), 0.0), "Rose lands cleanly back at y=0")

	# Boss Telegraph & Armor Break
	var boss: Node2D = fighter_script.new()
	assert_true(bool(boss.call("setup_monster", "2012", 1, 1.0)), "spawn Boss 2012")
	boss.position = Vector2(380.0, 510.0)
	container.add_child(boss)
	assert_true(float(boss.get("max_armor")) > 50.0, "Boss initializes Gold Armor bar")
	var broke: Array = [0]
	var tel_seen: Array = [0]
	boss.connect("armor_broken", func(_b: Node) -> void: broke[0] += 1)
	boss.connect("telegraph_started", func(_b: Node, _s: String) -> void: tel_seen[0] += 1)

	if boss.call("start_telegraph_skill", "Q"):
		assert_true(tel_seen[0] == 1 and bool(boss.call("is_telegraphing")), "Boss telegraph warning active before skill")

	var giant_shred: float = float(boss.get("max_armor")) * 3.0
	boss.call("receive_hit", giant_shred, 2, [], false, 1.5)
	assert_true(broke[0] == 1 and bool(boss.call("is_staggered")), "Boss enters Armor Break stagger")

	container.queue_free()
	await process_frame
	return true


func test_battle_campaign_assist_and_loot() -> bool:
	var sd: Node = root.get_node("SaveData")
	var orig_path: String = sd.save_path
	sd.save_path = "user://test_battle_tmp.json"
	sd.call("reset_to_defaults")

	var scene_res: PackedScene = load("res://scenes/battle_scene.tscn") as PackedScene
	assert_true(scene_res != null, "battle_scene.tscn loads")
	if scene_res == null:
		return false
	var battle: Node2D = scene_res.instantiate() as Node2D
	root.add_child(battle)
	await process_frame

	battle.call("tick_step", 1.0 / 30.0, false)
	assert_true(bool(battle.call("swap_active_hero")), "swap active hero works in BattleScene")
	assert_true(bool(battle.call("request_partner_assist")), "Partner Assist spawns burst cleanly")

	for _i in range(60):
		var player: Node2D = battle.get("_player")
		if player != null:
			player.call("request_move", 1.0)
		battle.call("tick_step", 1.0 / 30.0, false)
	var enemies: Array = battle.get("_enemies")
	assert_gt(enemies.size(), 0, "wave 1 spawned enemies after crossing trigger x")

	var inv_before: int = (sd.get("inventory") as Array).size()
	var gd: Node = root.get_node("GameData")
	var eq_id: String = str((gd.call("get_all_equipment_ids") as Array)[0])
	battle.call("_spawn_loot_orb", Vector2(300.0, 510.0), eq_id, 50)
	battle.call("_collect_all_remaining_loot")
	assert_gt((sd.get("inventory") as Array).size(), inv_before, "LootOrb collection adds equipment to inventory")

	battle.queue_free()
	await process_frame
	if FileAccess.file_exists("user://test_battle_tmp.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_battle_tmp.json"))
	sd.save_path = orig_path
	sd.call("load_save")
	return true


func test_roguelite_endless_mode() -> bool:
	var sd: Node = root.get_node("SaveData")
	var orig_path: String = sd.save_path
	sd.save_path = "user://test_endless_tmp.json"
	sd.call("reset_to_defaults")

	var scene_res: PackedScene = load("res://scenes/battle_scene.tscn") as PackedScene
	var battle: Node2D = scene_res.instantiate() as Node2D
	root.add_child(battle)
	await process_frame

	battle.call("start_mode", "endless")
	assert_gt((battle.get("_enemies") as Array).size(), 0, "Endless Floor 1 spawns enemies")
	for e in battle.get("_enemies"):
		if is_instance_valid(e):
			e.set("hp", 0.0)
			e.call("_enter_state", "die")
	battle.call("tick_step", 1.0 / 30.0, false)
	assert_true(bool(battle.get("_perk_choices_active")), "Clearing Endless floor opens 3-card Perk Picker")
	assert_true(bool(battle.call("select_roguelite_perk", "shadow_afterimage")), "Selecting perk succeeds")
	assert_true(int(battle.get("_endless_floor")) == 2, "Endless advances to Floor 2")
	assert_true(int(sd.get("best_endless_floor")) >= 1, "SaveData records Endless best floor")

	battle.queue_free()
	await process_frame
	if FileAccess.file_exists("user://test_endless_tmp.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_endless_tmp.json"))
	sd.save_path = orig_path
	sd.call("load_save")
	return true


func test_boss_rush_and_world_boss_modes() -> bool:
	var sd: Node = root.get_node("SaveData")
	var orig_path: String = sd.save_path
	sd.save_path = "user://test_modes_tmp.json"
	sd.call("reset_to_defaults")

	var scene_res: PackedScene = load("res://scenes/battle_scene.tscn") as PackedScene
	var battle: Node2D = scene_res.instantiate() as Node2D
	root.add_child(battle)
	await process_frame

	battle.call("start_mode", "boss_rush")
	var br_enemies: Array = battle.get("_enemies")
	assert_true(br_enemies.size() >= 1 and bool((br_enemies[0] as Node).get("is_boss")), "Boss Rush spawns armored Boss")
	assert_true(float((br_enemies[0] as Node).get("max_armor")) > 50.0, "Boss Rush boss has Gold Armor")

	battle.call("start_mode", "world_boss")
	var wb_enemies: Array = battle.get("_enemies")
	assert_true(wb_enemies.size() >= 1 and bool((wb_enemies[0] as Node).get("is_boss")), "Offline World Boss spawns cleanly")

	battle.queue_free()
	await process_frame
	if FileAccess.file_exists("user://test_modes_tmp.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_modes_tmp.json"))
	sd.save_path = orig_path
	sd.call("load_save")
	return true


func test_boss_telegraph_slot_resolution() -> bool:
	# Many boss role JSONs only ship a subset of Q1/W1/E1/R1. EnemyAI must ask
	# the actor for usable slots instead of assuming Q/W/E all exist.
	var fighter_script: GDScript = load("res://scripts/combat/fighter_actor.gd") as GDScript
	var container := Node2D.new()
	root.add_child(container)

	var boss: Node2D = fighter_script.new()
	assert_true(bool(boss.call("setup_monster", "2012", 1, 1.0)), "spawn boss 2012")
	container.add_child(boss)
	var boss_slots: Array = boss.call("get_telegraph_slots")
	assert_true(boss_slots.size() >= 1, "Boss 2012 exposes at least one telegraphed slot")
	assert_true("Q" in boss_slots, "Boss 2012 keeps its Q1 telegraph")
	assert_true(not bool(boss.call("start_telegraph_skill", "W")), "Missing W1 state rejects telegraph")
	assert_true(not bool(boss.call("is_telegraphing")), "Rejected telegraph leaves the boss idle")
	assert_true(bool(boss.call("start_telegraph_skill", str(boss_slots[0]))), "Usable telegraph slot starts cleanly")

	var full_role: Node2D = fighter_script.new()
	assert_true(bool(full_role.call("setup_hero", "1001")), "spawn Gus role 1001")
	container.add_child(full_role)
	assert_true((full_role.call("get_telegraph_slots") as Array).size() == 4, "Full role exposes Q/W/E/R telegraph slots")

	container.queue_free()
	await process_frame
	return true


func test_hitstop_and_camera_impact_juice() -> bool:
	var sd: Node = root.get_node("SaveData")
	var orig_path: String = sd.save_path
	sd.save_path = "user://test_juice_tmp.json"
	sd.call("reset_to_defaults")

	var scene_res: PackedScene = load("res://scenes/battle_scene.tscn") as PackedScene
	var battle: Node2D = scene_res.instantiate() as Node2D
	root.add_child(battle)
	await process_frame

	var player: Node2D = battle.get("_player")
	assert_true(player != null, "BattleScene spawns a player for juice test")
	if player == null:
		battle.queue_free()
		await process_frame
		return false

	var fighter_script: GDScript = load("res://scripts/combat/fighter_actor.gd") as GDScript
	var dummy: Node2D = fighter_script.new()
	assert_true(bool(dummy.call("setup_monster", "2001", 1, 1.0)), "spawn juice dummy 2001")
	battle.add_child(dummy)
	dummy.position = player.position + Vector2(40.0, 0.0)

	battle.call("_on_actor_hit_landed", player, dummy, 180.0, true, "2", "0")
	assert_true(float(battle.get("_hitstop_timer")) > 0.0, "Critical hit applies hitstop freeze")
	assert_true(float(battle.get("_impact_zoom")) > 0.0, "Critical hit kicks camera impact zoom")

	var cam: Camera2D = battle.get("_camera")
	battle.call("_update_camera", 1.0 / 60.0)
	assert_true(cam.zoom.x > 1.0, "Camera punches in on impact")
	for _i in range(180):
		battle.call("_update_camera", 1.0 / 60.0)
	assert_true(cam.zoom.x < 1.002, "Camera zoom settles back to the 1.0 baseline")

	battle.queue_free()
	await process_frame
	if FileAccess.file_exists("user://test_juice_tmp.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_juice_tmp.json"))
	sd.save_path = orig_path
	sd.call("load_save")
	return true


func test_late_game_starter_curve_fairness() -> bool:
	# Guards the eff_star catch-up curve in save_data.gd: a 1-star starter must
	# not become dead weight next to natural 5-star heroes at the level cap.
	var sd: Node = root.get_node("SaveData")
	var gd: Node = root.get_node("GameData")
	var orig_path: String = sd.save_path
	sd.save_path = "user://test_curve_tmp.json"
	sd.call("reset_to_defaults")

	var heroes: Dictionary = sd.get("heroes")
	var gus_state: Dictionary = heroes.get("1001", {})
	gus_state["lv"] = 80
	heroes["1001"] = gus_state

	var best_five_star: int = 0
	for raw_id in gd.call("get_hero_ids"):
		var hid: String = str(raw_id)
		var info: Dictionary = gd.call("get_hero", hid)
		if int(info.get("star", 1)) >= 5:
			var st: Dictionary = heroes.get(hid, {})
			st["lv"] = 80
			heroes[hid] = st
			best_five_star = maxi(best_five_star, int((sd.call("get_hero_stats", hid) as Dictionary).get("power", 0)))

	var gus_power: int = int((sd.call("get_hero_stats", "1001") as Dictionary).get("power", 0))
	assert_true(best_five_star > 0, "5-star reference hero found at Lv80")
	assert_true(float(gus_power) >= float(best_five_star) * 0.80, "Lv80 starter keeps >= 80%% of top 5-star power")

	if FileAccess.file_exists("user://test_curve_tmp.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_curve_tmp.json"))
	sd.save_path = orig_path
	sd.call("load_save")
	return true


func test_original_art_factory_and_vfx_shaders() -> bool:
	var anim_script: GDScript = load("res://scripts/combat/atlas_animator.gd") as GDScript
	var slash_script: GDScript = load("res://scripts/combat/slash_vfx.gd") as GDScript
	assert_true(anim_script != null and slash_script != null, "AtlasAnimator and SlashVFX scripts load cleanly")
	if anim_script == null or slash_script == null:
		return false

	var anim: Node2D = anim_script.new() as Node2D
	root.add_child(anim)
	anim.call("setup", "shadow_vanguard")

	anim.call("show_frame", "stand_00")
	var role_sp: Sprite2D = anim.get("role_sprite") as Sprite2D
	var eff_sp: Sprite2D = anim.get("eff_up_sprite") as Sprite2D
	assert_true(role_sp != null and role_sp.visible and role_sp.texture != null, "shadow_vanguard stand_00 sprite loads cleanly")
	assert_true(eff_sp != null and not eff_sp.visible, "shadow_vanguard stand_00 keeps additive slash hidden")

	anim.call("show_frame", "attack_03")
	assert_true(role_sp != null and role_sp.visible, "shadow_vanguard attack_03 hero frame visible")
	assert_true(eff_sp != null and eff_sp.visible and eff_sp.texture != null, "shadow_vanguard attack_03 additive slash frame visible")

	var slash_shader: Shader = ResourceLoader.load("res://shaders/neon_slash_arc.gdshader") as Shader
	var rim_shader: Shader = ResourceLoader.load("res://shaders/silhouette_rim_glow.gdshader") as Shader
	assert_true(slash_shader != null and rim_shader != null, "Both Godot 4 combat VFX shaders compile and load")

	var vfx: ColorRect = slash_script.new() as ColorRect
	root.add_child(vfx)
	vfx.call("play_slash", 1.0, Color(0.11, 0.90, 1.0, 1.0), 0.15)
	var mid_alive: bool = bool(vfx.call("step", 0.05))
	var end_done: bool = not bool(vfx.call("step", 0.20))
	assert_true(mid_alive and end_done, "SlashVFX sweeps progress cleanly and completes at duration")

	vfx.queue_free()
	anim.queue_free()
	await process_frame
	return true


func test_main_menu_mount() -> bool:
	var menu_res: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	assert_true(menu_res != null, "main_menu.tscn loads")
	if menu_res == null:
		return false
	var menu: Control = menu_res.instantiate() as Control
	root.add_child(menu)
	await process_frame
	await process_frame
	assert_true(menu.get("_hero_grid") != null, "MainMenu mounts all UI panels cleanly")
	menu.queue_free()
	await process_frame
	return true
