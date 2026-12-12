class_name BattleScene
extends Node2D

const GROUND_Y: float = 510.0
const LootOrbScript := preload("res://scripts/combat/loot_orb.gd")

const ROGUELITE_PERKS: Array = [
	{"id": "shadow_afterimage", "title": "Shadow Edge", "desc": "+20% ATK and +8% Crit Chance"},
	{"id": "armor_breaker", "title": "Armor Breaker", "desc": "+65% Boss Armor Shred"},
	{"id": "perfect_counter", "title": "Phantom Counter", "desc": "Perfect Dodge Counter +75% DMG"},
	{"id": "blood_siphon", "title": "Blood Siphon", "desc": "Heal 8% of All Damage Dealt"},
	{"id": "cd_surge", "title": "Skill Haste", "desc": "-22% Skill & Dodge Cooldowns"},
	{"id": "crit_tempest", "title": "Crit Tempest", "desc": "+18% Crit Chance and +10% ATK"},
	{"id": "assist_overdrive", "title": "Twin Strike", "desc": "-35% Assist Cooldown and +15% ATK"},
	{"id": "titan_vitality", "title": "Iron Shadow", "desc": "+30% Max HP and Heal 40% Now"},
]

var mission_id: String = "4001"
var battle_mode: String = "campaign"

var _stage: ParallaxStage
var _camera: Camera2D
var _hud: BattleHUD
var _actors_layer: Node2D
var _fx_layer: Node2D

var _mission: Dictionary = {}
var _triggers: Array = []
var _trigger_idx: int = 0
var _wave_idx: int = 0
var _stage_cleared: bool = false
var _stage_failed: bool = false
var _wave_active: bool = false

var _endless_floor: int = 1
var _boss_rush_idx: int = 0
var _boss_rush_queue: Array = []
var _active_perks: Array = []
var _perk_choices_active: bool = false
var _loot_summary_count: int = 0
var _run_coins_earned: int = 0

var _world_max_x: float = 3400.0
var _arena_left: float = 40.0
var _arena_right: float = 3400.0

var _player: FighterActor = null
var _partner_id: String = ""
var _partner_hp: float = -1.0
var _partner_max_hp: float = -1.0
var _partner_cooldowns: Dictionary = {"Q": 0.0, "W": 0.0, "E": 0.0, "R": 0.0}

var _assist_actor: FighterActor = null
var _assist_cooldown: float = 0.0
var _assist_max_cooldown: float = 8.0
var _assist_timer: float = 0.0

var _enemies: Array[FighterActor] = []
var _projectiles: Array[ProjectileActor] = []
var _loot_orbs: Array = []

var _hitstop_timer: float = 0.0
var _slowmo_timer: float = 0.0
var _shake_pts: Array = []
var _shake_idx: int = 0
var _shake_timer: float = 0.0
# Impact juice: a short zoom punch plus a directional recoil so heavy hits read
# in a full silhouette scene where pure translation shake can be missed.
const IMPACT_ZOOM_BASE: float = 1.0
const IMPACT_ZOOM_HIT: float = 0.022
const IMPACT_ZOOM_CRIT: float = 0.05
const IMPACT_ZOOM_CAP: float = 0.075
const IMPACT_ZOOM_DECAY: float = 7.0
const IMPACT_KICK_MAX: float = 9.0
const IMPACT_KICK_DECAY: float = 11.0
var _impact_zoom: float = 0.0
var _impact_kick: float = 0.0
var _combo_count: int = 0
var _combo_timer: float = 0.0
var _touch_move_dir: float = 0.0


func _ready() -> void:
	GameData.ensure_loaded()
	mission_id = SaveData.selected_mission if not SaveData.selected_mission.is_empty() else "4001"
	battle_mode = SaveData.battle_mode if not SaveData.battle_mode.is_empty() else "campaign"

	_stage = ParallaxStage.new()
	add_child(_stage)

	_actors_layer = Node2D.new()
	add_child(_actors_layer)

	_fx_layer = Node2D.new()
	add_child(_fx_layer)

	_camera = Camera2D.new()
	_camera.position = Vector2(640.0, 360.0)
	_camera.enabled = true
	add_child(_camera)

	_hud = BattleHUD.new()
	add_child(_hud)
	_hud.move_input_changed.connect(func(d: float) -> void: _touch_move_dir = d)
	_hud.attack_pressed.connect(_on_attack_pressed)
	_hud.skill_pressed.connect(_on_skill_pressed)
	_hud.swap_pressed.connect(swap_active_hero)
	_hud.dodge_pressed.connect(request_dodge)
	_hud.jump_pressed.connect(request_jump)
	_hud.assist_pressed.connect(request_partner_assist)
	_hud.perk_selected.connect(select_roguelite_perk)
	_hud.pause_pressed.connect(_on_pause_pressed)
	_hud.resume_pressed.connect(_on_resume_pressed)
	_hud.replay_pressed.connect(_on_replay_pressed)
	_hud.next_stage_pressed.connect(_on_next_stage_pressed)
	_hud.menu_pressed.connect(_on_menu_pressed)

	start_mode(battle_mode, mission_id)


func _reset_arena_state() -> void:
	for c in _actors_layer.get_children():
		c.queue_free()
	for c in _fx_layer.get_children():
		c.queue_free()
	_enemies.clear()
	_projectiles.clear()
	_loot_orbs.clear()
	_assist_actor = null
	_assist_timer = 0.0
	_assist_cooldown = 0.0

	_stage_cleared = false
	_stage_failed = false
	_wave_active = false
	_perk_choices_active = false
	_trigger_idx = 0
	_wave_idx = 0
	_combo_count = 0
	_combo_timer = 0.0
	_hitstop_timer = 0.0
	_slowmo_timer = 0.0
	_loot_summary_count = 0
	_run_coins_earned = 0
	_hud.hide_modal()
	_hud.hide_perk_picker()
	_hud.set_go_visible(false)
	_hud.set_boss_hp("", 0.0, 1.0, false)


func _init_squad_on_stage(spawn_x: float) -> void:
	var primary_id: String = str(SaveData.team[0]) if SaveData.team.size() >= 1 else "1042"
	_partner_id = str(SaveData.team[1]) if SaveData.team.size() >= 2 else ""
	if not _partner_id.is_empty():
		var pstats: Dictionary = SaveData.get_hero_stats(_partner_id)
		_partner_max_hp = maxf(120.0, float(pstats.get("hp", 300.0)))
		_partner_hp = _partner_max_hp
	else:
		_partner_max_hp = -1.0
		_partner_hp = -1.0
	_partner_cooldowns = {"Q": 0.0, "W": 0.0, "E": 0.0, "R": 0.0}
	_spawn_player_hero(primary_id, Vector2(spawn_x, GROUND_Y), 1)
	_apply_perks_to_player()
	_sync_hud_hero()


func start_mode(mode: String, p_mission_id: String = "") -> void:
	battle_mode = mode if mode in ["campaign", "endless", "boss_rush", "world_boss"] else "campaign"
	if battle_mode == "campaign":
		var target_mid: String = p_mission_id if not p_mission_id.is_empty() else mission_id
		start_mission(target_mid)
		return

	_reset_arena_state()
	_active_perks.clear()
	_world_max_x = _stage.build_stage("3002", GROUND_Y, 640.0)
	_arena_left = 120.0
	_arena_right = minf(_world_max_x - 80.0, 1340.0)
	AudioManager.play_bgm("res://assets/sound/UI/music.mp3")
	_init_squad_on_stage(420.0)

	if battle_mode == "endless":
		_endless_floor = 1
		_spawn_endless_floor(1)
	elif battle_mode == "boss_rush":
		_boss_rush_queue = _build_boss_rush_queue(5)
		_boss_rush_idx = 0
		_spawn_boss_rush_stage(0)
	else:
		_spawn_world_boss()


func start_mission(p_mission_id: String) -> void:
	battle_mode = "campaign"
	mission_id = p_mission_id
	_mission = GameData.get_mission(mission_id)
	if _mission.is_empty():
		_mission = GameData.get_mission("4001")
		mission_id = "4001"

	_reset_arena_state()
	_active_perks.clear()
	var map_id: String = str(_mission.get("map_id", "3002"))
	_world_max_x = _stage.build_stage(map_id, GROUND_Y, 640.0)
	_triggers = _mission.get("triggers", [])
	_arena_left = 60.0
	_arena_right = _world_max_x

	AudioManager.play_bgm(str(_mission.get("sound_path", "")))
	_init_squad_on_stage(280.0)
	_hud.set_stage_info(str(_mission.get("name", "Stage %s" % mission_id)), 1, maxi(1, _triggers.size()))


func _build_boss_rush_queue(count: int) -> Array:
	var pool: Array = GameData.get_boss_pool()
	var queue: Array = []
	for mid in ["2012", "2013", "2014"]:
		if mid in pool and queue.size() < count:
			queue.append(mid)
	for raw_id in pool:
		var sid: String = str(raw_id)
		if sid not in queue:
			queue.append(sid)
		if queue.size() >= count:
			break
	if queue.is_empty():
		queue.append("2012")
	return queue


func _spawn_endless_floor(floor_num: int) -> void:
	_wave_active = true
	var fdata: Dictionary = GameData.get_endless_floor_data(floor_num)
	var rating: int = maxi(1, int(fdata.get("rating", floor_num * 4)))
	var mob_lv: int = clampi(1 + int(float(rating) * 0.2), 1, 90)
	var attr_mult: float = 0.85 + float(floor_num - 1) * 0.18
	_hud.set_stage_info("Endless Floor %d" % floor_num, floor_num, 180)

	var entries: Array = [
		{"monster_id": "2001", "count": mini(4, 2 + (floor_num % 3))},
		{"monster_id": "2002", "count": mini(3, 1 + (floor_num / 2))},
	]
	if floor_num % 3 == 0:
		var pool: Array = GameData.get_boss_pool()
		var bid: String = str(pool[floor_num % maxi(1, pool.size())]) if not pool.is_empty() else "2012"
		entries.append({"monster_id": bid, "count": 1})
	_spawn_wave_custom(entries, mob_lv, attr_mult)
	_hud.show_callout("ENDLESS FLOOR %d" % floor_num, Color(1.0, 0.85, 0.25, 1.0))


func _spawn_boss_rush_stage(idx: int) -> void:
	_wave_active = true
	var bid: String = str(_boss_rush_queue[clampi(idx, 0, _boss_rush_queue.size() - 1)])
	var stage_lv: int = 3 + idx * 4
	var attr_mult: float = 1.0 + float(idx) * 0.22
	_hud.set_stage_info("Boss Rush (%d/%d)" % [idx + 1, _boss_rush_queue.size()], idx + 1, _boss_rush_queue.size())
	_spawn_wave_custom([{"monster_id": bid, "count": 1}], stage_lv, attr_mult)
	_hud.show_callout("BOSS %d: %s" % [idx + 1, bid], Color(1.0, 0.35, 0.3, 1.0))


func _spawn_world_boss() -> void:
	_wave_active = true
	var pool: Array = GameData.get_boss_pool()
	var bid: String = "2014" if "2014" in pool else (str(pool[0]) if not pool.is_empty() else "2012")
	_hud.set_stage_info("OFFLINE WORLD BOSS", 1, 1)
	_spawn_wave_custom([{"monster_id": bid, "count": 1}], 12, 1.55)
	if not _enemies.is_empty():
		var wb: FighterActor = _enemies[0]
		wb.is_boss = true
		wb.actor_scale = maxf(wb.actor_scale, 1.55)
		wb._update_visual_transform()
	_hud.show_callout("WORLD BOSS AWAKENS!", Color(1.0, 0.28, 0.25, 1.0))


func _spawn_player_hero(hero_id: String, pos: Vector2, p_facing: int) -> void:
	if _player != null and is_instance_valid(_player):
		_player.queue_free()
	_player = FighterActor.new()
	_player.setup_hero(hero_id)
	_player.position = pos
	_player.arena_left = _arena_left
	_player.arena_right = _arena_right
	_player.set_facing(p_facing)
	_player.hp_changed.connect(func(_c: float, _m: float) -> void: _sync_hud_hero())
	_player.died.connect(_on_player_died)
	_player.hit_landed.connect(_on_actor_hit_landed)
	_player.projectile_spawned.connect(_on_projectile_spawned)
	_player.perfect_dodge_triggered.connect(_on_perfect_dodge)
	_actors_layer.add_child(_player)


func _apply_perks_to_player() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var info: Dictionary = SaveData.get_hero_stats(_player.actor_id)
	var base_atk: float = maxf(12.0, float(info.get("atk", 25.0)))
	var base_hp: float = maxf(120.0, float(info.get("hp", 300.0)))
	var base_crit: float = float(info.get("crit", 0.16))
	var hp_ratio: float = clampf(_player.hp / maxf(1.0, _player.max_hp), 0.0, 1.0)

	var dmg_m: float = 1.0
	var cd_m: float = 1.0
	var ls: float = 0.0
	var shred_m: float = 1.0
	var pcounter: float = 0.35
	var crit_bonus: float = 0.0
	var hp_mult: float = 1.0
	var assist_cd_m: float = 1.0

	for pid in _active_perks:
		match str(pid):
			"shadow_afterimage":
				dmg_m += 0.20
				crit_bonus += 0.08
			"armor_breaker":
				shred_m += 0.65
			"perfect_counter":
				pcounter += 0.40
			"blood_siphon":
				ls += 0.08
			"cd_surge":
				cd_m *= 0.78
			"crit_tempest":
				crit_bonus += 0.18
				dmg_m += 0.10
			"assist_overdrive":
				assist_cd_m *= 0.65
				dmg_m += 0.15
			"titan_vitality":
				hp_mult += 0.30

	_player.atk = base_atk
	_player.max_hp = base_hp * hp_mult
	_player.hp = clampf(_player.max_hp * hp_ratio, 1.0, _player.max_hp)
	_player.crit_rate = clampf(base_crit + crit_bonus, 0.16, 0.85)
	_player.damage_mult = dmg_m
	_player.cd_mult = cd_m
	_player.lifesteal_ratio = ls
	_player.armor_shred_mult = shred_m
	_player.perfect_counter_bonus = pcounter
	_assist_max_cooldown = 8.0 * assist_cd_m


func swap_active_hero() -> bool:
	if _stage_cleared or _stage_failed or _perk_choices_active or _player == null or _partner_id.is_empty() or _partner_hp <= 0.0:
		return false
	var old_id: String = _player.actor_id
	var old_hp: float = _player.hp
	var old_max: float = _player.max_hp
	var old_cds: Dictionary = _player.cooldowns.duplicate()
	var old_pos: Vector2 = _player.position
	var old_facing: int = _player.facing

	var new_id: String = _partner_id
	var new_hp: float = _partner_hp
	var new_cds: Dictionary = _partner_cooldowns.duplicate()

	_partner_id = old_id
	_partner_hp = old_hp
	_partner_max_hp = old_max
	_partner_cooldowns = old_cds

	_spawn_player_hero(new_id, old_pos, old_facing)
	_player.hp = minf(_player.max_hp, new_hp)
	_player.cooldowns = new_cds
	_apply_perks_to_player()
	_sync_hud_hero()
	return true


func request_dodge() -> bool:
	if _stage_cleared or _stage_failed or _perk_choices_active or _player == null:
		return false
	return _player.request_dodge(_touch_move_dir)


func request_jump() -> bool:
	if _stage_cleared or _stage_failed or _perk_choices_active or _player == null:
		return false
	return _player.request_jump()


func request_partner_assist() -> bool:
	if _stage_cleared or _stage_failed or _perk_choices_active or _player == null:
		return false
	if _partner_id.is_empty() or _partner_hp <= 0.0 or _assist_cooldown > 0.0 or _assist_actor != null:
		return false
	var assist := FighterActor.new()
	if not assist.setup_hero(_partner_id):
		assist.queue_free()
		return false
	assist.is_assist_phantom = true
	assist.arena_left = _arena_left
	assist.arena_right = _arena_right
	assist.position = Vector2(clampf(_player.position.x - float(_player.facing) * 64.0, _arena_left, _arena_right), GROUND_Y)
	assist.set_facing(_player.facing)
	assist.hit_landed.connect(_on_actor_hit_landed)
	assist.projectile_spawned.connect(_on_projectile_spawned)
	_actors_layer.add_child(assist)
	if not assist.request_skill("E"):
		if not assist.request_skill("Q"):
			assist.request_attack()
	_assist_actor = assist
	_assist_timer = 0.85
	_assist_cooldown = _assist_max_cooldown * _player.cd_mult
	_hud.show_callout("PARTNER ASSIST!", Color(0.35, 0.9, 1.0, 1.0))
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if get_tree().paused:
			_on_resume_pressed()
		else:
			_on_pause_pressed()
		return
	if _stage_cleared or _stage_failed or _perk_choices_active or get_tree().paused:
		return
	if event.is_action_pressed("dodge"):
		request_dodge()
	elif event.is_action_pressed("jump"):
		request_jump()
	elif event.is_action_pressed("assist"):
		request_partner_assist()
	elif event.is_action_pressed("attack"):
		_on_attack_pressed()
	elif event.is_action_pressed("skill_q"):
		_on_skill_pressed("Q")
	elif event.is_action_pressed("skill_w"):
		_on_skill_pressed("W")
	elif event.is_action_pressed("skill_e"):
		_on_skill_pressed("E")
	elif event.is_action_pressed("skill_r"):
		_on_skill_pressed("R")
	elif event.is_action_pressed("swap_hero"):
		swap_active_hero()


func _on_attack_pressed() -> void:
	if _player != null and not _stage_cleared and not _stage_failed and not _perk_choices_active:
		_player.request_attack()


func _on_skill_pressed(slot: String) -> void:
	if _player != null and not _stage_cleared and not _stage_failed and not _perk_choices_active:
		_player.request_skill(slot)


func _physics_process(delta: float) -> void:
	if _stage_cleared or _stage_failed:
		return
	tick_step(delta, true)


func tick_step(delta: float, read_keyboard: bool = false) -> void:
	if _perk_choices_active:
		_update_camera(delta)
		return

	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_count = 0
			_hud.set_combo(0)

	_assist_cooldown = maxf(0.0, _assist_cooldown - delta)
	for slot in ["Q", "W", "E", "R"]:
		var pcd: float = float(_partner_cooldowns.get(slot, 0.0))
		if pcd > 0.0:
			_partner_cooldowns[slot] = maxf(0.0, pcd - delta)

	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta
		_update_camera(delta)
		return

	var sim_dt: float = delta
	if _slowmo_timer > 0.0:
		_slowmo_timer -= delta
		sim_dt = delta * 0.28

	if read_keyboard and _player != null:
		var kdir: float = Input.get_axis("move_left", "move_right")
		var final_dir: float = kdir if absf(kdir) > 0.05 else _touch_move_dir
		_player.request_move(final_dir)

	var all_targets_for_player: Array = []
	for e in _enemies:
		if is_instance_valid(e) and not e.is_dead():
			all_targets_for_player.append(e)

	if _player != null and is_instance_valid(_player):
		_player.tick_combat(sim_dt, all_targets_for_player)

	if _assist_actor != null:
		if is_instance_valid(_assist_actor):
			_assist_timer -= delta
			_assist_actor.tick_combat(sim_dt, all_targets_for_player)
			if _assist_timer <= 0.0:
				_assist_actor.queue_free()
				_assist_actor = null
		else:
			_assist_actor = null

	var player_targets: Array = [_player] if (_player != null and is_instance_valid(_player)) else []
	for i in range(_enemies.size() - 1, -1, -1):
		var enemy: FighterActor = _enemies[i]
		if not is_instance_valid(enemy):
			_enemies.remove_at(i)
			continue
		var ai := enemy.get_node_or_null("EnemyAI") as EnemyAI
		if ai != null:
			ai.tick_ai(sim_dt)
		enemy.tick_combat(sim_dt, player_targets)

	for i in range(_projectiles.size() - 1, -1, -1):
		var proj: ProjectileActor = _projectiles[i]
		if not is_instance_valid(proj) or proj.is_queued_for_deletion():
			_projectiles.remove_at(i)
			continue
		var proj_targets: Array = all_targets_for_player if proj.team == FighterActor.TEAM_PLAYER else player_targets
		proj.tick_combat(sim_dt, proj_targets)

	for i in range(_loot_orbs.size() - 1, -1, -1):
		var orb: Node2D = _loot_orbs[i]
		if not is_instance_valid(orb) or bool(orb.get("picked")):
			_loot_orbs.remove_at(i)
			continue
		if _player != null and is_instance_valid(_player):
			orb.call("tick_orb", sim_dt, _player.position)

	_cleanup_dead_enemies()
	_check_wave_progression()
	_update_camera(delta)
	_sync_hud_hero()


func _cleanup_dead_enemies() -> void:
	for i in range(_enemies.size() - 1, -1, -1):
		var e: FighterActor = _enemies[i]
		if not is_instance_valid(e):
			_enemies.remove_at(i)


func _check_wave_progression() -> void:
	if _stage_cleared or _stage_failed or _player == null or _perk_choices_active:
		return

	var alive_count: int = 0
	var active_boss: FighterActor = null
	for e in _enemies:
		if is_instance_valid(e) and not e.is_dead():
			alive_count += 1
			if e.is_boss:
				active_boss = e

	if active_boss != null:
		_hud.set_boss_hp(
			"BOSS %s" % active_boss.actor_id,
			active_boss.hp,
			active_boss.max_hp,
			true,
			active_boss.armor,
			active_boss.max_armor,
			active_boss.is_staggered(),
			active_boss.is_telegraphing()
		)
	else:
		_hud.set_boss_hp("", 0.0, 1.0, false)

	if battle_mode != "campaign":
		if _wave_active and alive_count == 0:
			_wave_active = false
			if battle_mode == "endless":
				var fdata: Dictionary = GameData.get_endless_floor_data(_endless_floor)
				var fcoins: int = int(fdata.get("copper", 450)) + int(fdata.get("coin", 80))
				_run_coins_earned += fcoins
				SaveData.record_endless_floor(_endless_floor, fcoins, 15)
				_open_perk_selection()
			elif battle_mode == "boss_rush":
				_boss_rush_idx += 1
				SaveData.record_boss_rush_clear(_boss_rush_idx, 1200, 25)
				_run_coins_earned += 1200
				if _boss_rush_idx >= _boss_rush_queue.size():
					_on_mode_victory("Boss Rush Mastered! +%d Coins, +125 Gems" % _run_coins_earned)
				else:
					_open_perk_selection()
			else:
				SaveData.record_world_boss_kill(3500, 60)
				_run_coins_earned += 3500
				_on_mode_victory("World Boss Slain! +%d Coins, +60 Gems, +%d Gear" % [_run_coins_earned, _loot_summary_count])
		return

	if _wave_active:
		if alive_count > 0:
			return
		var trig: Dictionary = _triggers[_trigger_idx]
		var waves: Array = trig.get("waves", [])
		_wave_idx += 1
		if _wave_idx < waves.size():
			_spawn_wave(waves[_wave_idx])
		else:
			_wave_active = false
			_trigger_idx += 1
			if _trigger_idx >= _triggers.size():
				_on_victory()
			else:
				_arena_left = 60.0
				_arena_right = _world_max_x
				_player.arena_left = _arena_left
				_player.arena_right = _arena_right
				_hud.set_go_visible(true)
		return

	if _trigger_idx < _triggers.size():
		var next_trig: Dictionary = _triggers[_trigger_idx]
		var trig_x: float = float(next_trig.get("x", 600.0))
		if _player.position.x >= trig_x:
			_hud.set_go_visible(false)
			_hud.set_stage_info(str(_mission.get("name", "Stage")), _trigger_idx + 1, _triggers.size())
			_arena_left = maxf(60.0, trig_x - 580.0)
			_arena_right = minf(_world_max_x, trig_x + 620.0)
			_player.arena_left = _arena_left
			_player.arena_right = _arena_right
			_wave_active = true
			_wave_idx = 0
			var waves: Array = next_trig.get("waves", [])
			if not waves.is_empty():
				_spawn_wave(waves[0])


func _open_perk_selection() -> void:
	var pool: Array = ROGUELITE_PERKS.duplicate()
	pool.shuffle()
	var picks: Array = pool.slice(0, 3)
	_perk_choices_active = true
	_hud.show_perk_picker(picks)


func select_roguelite_perk(perk_id: String) -> bool:
	if not _perk_choices_active:
		return false
	if perk_id not in _active_perks:
		_active_perks.append(perk_id)
	_perk_choices_active = false
	_hud.hide_perk_picker()
	_apply_perks_to_player()
	if perk_id == "titan_vitality" and _player != null:
		_player.heal_hp(_player.max_hp * 0.4)
	if battle_mode == "endless":
		_endless_floor += 1
		_spawn_endless_floor(_endless_floor)
	elif battle_mode == "boss_rush":
		if _player != null:
			_player.heal_hp(_player.max_hp * 0.35)
		_spawn_boss_rush_stage(_boss_rush_idx)
	return true


func _spawn_wave(wave_entries: Array) -> void:
	var stage_lv: int = int(_mission.get("attrlv", 1))
	var attr_mult: float = float(_mission.get("attr", 1.0))
	_spawn_wave_custom(wave_entries, stage_lv, attr_mult)


func _spawn_wave_custom(wave_entries: Array, stage_lv: int, attr_mult: float) -> void:
	var spawn_idx: int = 0
	for item in wave_entries:
		if not (item is Dictionary):
			continue
		var mid: String = str((item as Dictionary).get("monster_id", "2001"))
		var cnt: int = int((item as Dictionary).get("count", 1))
		for _k in range(cnt):
			var enemy := FighterActor.new()
			if not enemy.setup_monster(mid, stage_lv, attr_mult):
				enemy.queue_free()
				continue
			var from_right: bool = (spawn_idx % 2 == 0)
			var sx: float = (_arena_right - 70.0 - float(spawn_idx * 45)) if from_right else (_arena_left + 70.0 + float(spawn_idx * 45))
			sx = clampf(sx, _arena_left + 40.0, _arena_right - 40.0)
			enemy.position = Vector2(sx, GROUND_Y)
			enemy.arena_left = _arena_left
			enemy.arena_right = _arena_right
			enemy.set_facing(-1 if from_right else 1)
			enemy.hit_landed.connect(_on_actor_hit_landed)
			enemy.projectile_spawned.connect(_on_projectile_spawned)
			enemy.died.connect(_on_enemy_died)
			enemy.armor_broken.connect(_on_boss_armor_broken)
			enemy.telegraph_started.connect(func(_a: FighterActor, _s: String) -> void:
				_hud.show_callout("BOSS ATTACK INCOMING — DODGE!", Color(1.0, 0.3, 0.28, 1.0))
			)
			_actors_layer.add_child(enemy)
			_enemies.append(enemy)

			var ai := EnemyAI.new()
			ai.name = "EnemyAI"
			ai.setup(enemy, func() -> FighterActor: return _player)
			enemy.add_child(ai)
			spawn_idx += 1


func _pick_drop_item_for_stage(guarantee: bool) -> String:
	if not guarantee and randf() > 0.28:
		return ""
	var dgroup: Dictionary = GameData.get_mission_drops(mission_id)
	var items: Array = dgroup.get("items", [])
	if not items.is_empty():
		var picked: Variant = items[randi() % items.size()]
		if picked is Dictionary:
			return str((picked as Dictionary).get("id", ""))
	var all_ids: Array = GameData.get_all_equipment_ids()
	if all_ids.is_empty():
		return ""
	var limit: int = mini(all_ids.size(), 90)
	return str(all_ids[randi() % limit])


func _spawn_loot_orb(pos: Vector2, item_id: String, bonus_coins: int) -> void:
	if item_id.is_empty() and bonus_coins <= 0:
		return
	var orb: Node2D = LootOrbScript.new()
	orb.position = Vector2(clampf(pos.x, _arena_left + 20.0, _arena_right - 20.0), GROUND_Y - 12.0)
	orb.call("setup", item_id, bonus_coins, GROUND_Y)
	orb.connect("collected", _on_loot_orb_collected)
	_actors_layer.add_child(orb)
	_loot_orbs.append(orb)


func _on_loot_orb_collected(orb: Node2D) -> void:
	var bcoins: int = int(orb.get("bonus_coins"))
	var oid: String = str(orb.get("item_id"))
	if bcoins > 0:
		SaveData.coins += bcoins
	if not oid.is_empty():
		var added: Dictionary = SaveData.add_equipment_drop(oid, false)
		if not added.is_empty():
			_loot_summary_count += 1
			var info: Dictionary = GameData.get_equipment(oid)
			_hud.show_callout("LOOT: %s" % str(info.get("name", oid)), Color(1.0, 0.85, 0.3, 1.0))


func _collect_all_remaining_loot() -> void:
	for i in range(_loot_orbs.size() - 1, -1, -1):
		var orb: Node2D = _loot_orbs[i]
		if is_instance_valid(orb) and not bool(orb.get("picked")):
			orb.call("force_collect")
	_loot_orbs.clear()


func _on_enemy_died(enemy: FighterActor) -> void:
	var drop_id: String = _pick_drop_item_for_stage(enemy.is_boss or battle_mode != "campaign")
	_spawn_loot_orb(enemy.position, drop_id, 65 if enemy.is_boss else 20)
	var tw := enemy.create_tween()
	tw.tween_interval(0.45)
	tw.tween_property(enemy, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void:
		if is_instance_valid(enemy):
			enemy.queue_free()
	)


func _on_player_died(_actor: FighterActor) -> void:
	if not _partner_id.is_empty() and _partner_hp > 0.0:
		swap_active_hero()
		return
	_stage_failed = true
	_collect_all_remaining_loot()
	var msg: String = "Reached Floor %d!" % _endless_floor if battle_mode == "endless" else "Both heroes fell in battle."
	_hud.show_modal("lose", msg, false)


func _on_victory() -> void:
	_stage_cleared = true
	_collect_all_remaining_loot()
	var reward: Dictionary = _mission.get("reward", {})
	SaveData.record_mission_clear(mission_id, reward)
	var summary: String = "Reward: +%d Coins   +%d Gems   +%d Loot" % [
		int(reward.get("copper", 0)),
		int(reward.get("diamond", 0)),
		_loot_summary_count,
	]
	_hud.show_modal("win", summary, true)


func _on_mode_victory(summary: String) -> void:
	_stage_cleared = true
	_collect_all_remaining_loot()
	SaveData.save_game()
	_hud.show_modal("win", summary, false)


func _on_perfect_dodge(_actor: FighterActor) -> void:
	_slowmo_timer = maxf(_slowmo_timer, 0.18)
	_hud.show_callout("PERFECT DODGE! +DMG / -CD", Color(0.35, 0.95, 1.0, 1.0))


func _on_boss_armor_broken(_boss: FighterActor) -> void:
	_hitstop_timer = maxf(_hitstop_timer, 0.16)
	var pts: Array = GameData.get_shake("3")
	if not pts.is_empty():
		_shake_pts = pts
		_shake_idx = 0
		_shake_timer = 0.0
	_hud.show_callout("ARMOR BREAK! 1.5x BURST DMG", Color(1.0, 0.85, 0.2, 1.0))


func _on_projectile_spawned(proj: ProjectileActor) -> void:
	proj.hit_target.connect(_on_projectile_hit_target)
	_actors_layer.add_child(proj)
	_projectiles.append(proj)


func _on_projectile_hit_target(attacker: FighterActor, target: FighterActor, damage: float, is_crit: bool, hl_id: String, shake_id: String, launch_sd: Array) -> void:
	if not is_instance_valid(target) or target.is_dead():
		return
	var shred: float = attacker.armor_shred_mult if (attacker != null and is_instance_valid(attacker)) else 1.0
	target.receive_hit(damage, 3, launch_sd, is_crit, shred)
	_on_actor_hit_landed(attacker, target, damage, is_crit, hl_id, shake_id)


func _on_actor_hit_landed(attacker: FighterActor, target: FighterActor, damage: float, is_crit: bool, hl_id: String, shake_id: String) -> void:
	if is_instance_valid(target):
		var dmg_node := FloatingDamage.new()
		dmg_node.setup(damage, is_crit, target.team == FighterActor.TEAM_PLAYER)
		dmg_node.position = target.position + Vector2(randf_range(-12.0, 12.0), -110.0 * target.actor_scale)
		_fx_layer.add_child(dmg_node)

	if attacker != null and is_instance_valid(attacker) and attacker.team == FighterActor.TEAM_PLAYER:
		var zoom_add: float = IMPACT_ZOOM_CRIT if is_crit else IMPACT_ZOOM_HIT
		_impact_zoom = minf(IMPACT_ZOOM_CAP, _impact_zoom + zoom_add)
		var weight: float = clampf(damage / 120.0, 0.25, 1.0) * (1.6 if is_crit else 1.0)
		_impact_kick = clampf(-float(attacker.facing) * 6.0 * weight, -IMPACT_KICK_MAX, IMPACT_KICK_MAX)

	if attacker != null and is_instance_valid(attacker) and attacker.team == FighterActor.TEAM_PLAYER:
		_combo_count += 1
		_combo_timer = 2.6
		_hud.set_combo(_combo_count)

		var hl: Dictionary = GameData.get_hit_level(hl_id)
		var freeze_frames: int = int(hl.get("freeze_frames", 0))
		if freeze_frames > 0:
			_hitstop_timer = maxf(_hitstop_timer, float(freeze_frames) / 60.0)
		var eff_shake: String = shake_id if shake_id != "0" else str(hl.get("shake", "0"))
		if eff_shake != "0":
			var pts: Array = GameData.get_shake(eff_shake)
			if not pts.is_empty():
				_shake_pts = pts
				_shake_idx = 0
				_shake_timer = 0.0


func _update_camera(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var lead: float = float(_player.facing) * 75.0
	var target_x: float = clampf(_player.position.x + lead, 640.0, maxf(640.0, _world_max_x - 640.0))
	var cam_x: float = lerpf(_camera.position.x, target_x, clampf(delta * 8.5, 0.0, 1.0))
	var shake_off := Vector2.ZERO
	if _shake_idx < _shake_pts.size():
		_shake_timer += delta
		var pt: Array = _shake_pts[_shake_idx]
		if pt.size() >= 2:
			shake_off = Vector2(float(pt[0]), float(pt[1]))
		if _shake_timer >= (1.0 / 30.0):
			_shake_timer -= (1.0 / 30.0)
			_shake_idx += 1
	_impact_zoom = lerpf(_impact_zoom, 0.0, clampf(delta * IMPACT_ZOOM_DECAY, 0.0, 1.0))
	_impact_kick = lerpf(_impact_kick, 0.0, clampf(delta * IMPACT_KICK_DECAY, 0.0, 1.0))
	_camera.position = Vector2(cam_x, 360.0) + shake_off + Vector2(_impact_kick, 0.0)
	_camera.zoom = Vector2.ONE * (IMPACT_ZOOM_BASE + _impact_zoom)
	_stage.update_parallax(cam_x)


func _sync_hud_hero() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_hud.set_hero_display(_player.actor_id, _player.level, _player.hp, _player.max_hp, _partner_id, _partner_hp, _partner_max_hp)
	_hud.update_skill_cooldowns(_player.cooldowns, _assist_cooldown, _player._dodge_cooldown)


func _on_pause_pressed() -> void:
	if _stage_cleared or _stage_failed or _perk_choices_active:
		return
	get_tree().paused = true
	_hud.show_modal("pause", str(_mission.get("name", battle_mode.to_upper())))


func _on_resume_pressed() -> void:
	get_tree().paused = false
	_hud.hide_modal()


func _on_replay_pressed() -> void:
	get_tree().paused = false
	start_mode(battle_mode, mission_id)


func _on_next_stage_pressed() -> void:
	get_tree().paused = false
	if battle_mode != "campaign":
		start_mode(battle_mode, mission_id)
		return
	var next_id: String = str(int(mission_id) + 1)
	if not GameData.get_mission(next_id).is_empty():
		SaveData.selected_mission = next_id
		SaveData.save_game()
		start_mission(next_id)
	else:
		_on_menu_pressed()


func _on_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
