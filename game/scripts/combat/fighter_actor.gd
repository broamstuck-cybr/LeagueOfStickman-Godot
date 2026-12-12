class_name FighterActor
extends Node2D

signal hp_changed(current: float, max_hp: float)
signal died(actor: FighterActor)
signal hit_landed(attacker: FighterActor, target: FighterActor, damage: float, is_crit: bool, hit_level_id: String, shake_id: String)
signal projectile_spawned(proj: ProjectileActor)
signal skill_cooldown_started(slot: String, duration: float)
signal perfect_dodge_triggered(actor: FighterActor)
signal armor_broken(actor: FighterActor)
signal telegraph_started(actor: FighterActor, skill_slot: String)

const TEAM_PLAYER: int = 0
const TEAM_ENEMY: int = 1
const FRAME_TIME: float = 1.0 / 30.0

var team: int = TEAM_PLAYER
var actor_id: String = ""
var res_id: String = ""
var display_name: String = ""
var level: int = 1
var is_boss: bool = false
var super_armor: int = 0
var is_assist_phantom: bool = false

var max_hp: float = 500.0
var hp: float = 500.0
var atk: float = 40.0
var def_stat: float = 10.0
var crit_rate: float = 0.16
var move_speed_px: float = 360.0
var actor_scale: float = 1.0
var foot_y: float = 115.0
var facing: int = 1

var max_armor: float = 0.0
var armor: float = 0.0

# Run modifiers (Roguelite Endless & Boss Rush)
var damage_mult: float = 1.0
var cd_mult: float = 1.0
var lifesteal_ratio: float = 0.0
var armor_shred_mult: float = 1.0
var perfect_counter_bonus: float = 0.35

var arena_left: float = 40.0
var arena_right: float = 3600.0

var skill_base: Dictionary = {"Q": 50.0, "W": 80.0, "E": 120.0, "R": 250.0}
var skill_up: Dictionary = {"Q": 25.0, "W": 40.0, "E": 60.0, "R": 120.0}
var skill_levels: Dictionary = {"Q": 1, "W": 1, "E": 1, "R": 1}
var attacks_map: Dictionary = {}
var hits_map: Dictionary = {}
var cooldowns: Dictionary = {"Q": 0.0, "W": 0.0, "E": 0.0, "R": 0.0}
var max_cooldowns: Dictionary = {"Q": 4.0, "W": 5.0, "E": 7.0, "R": 22.0}

var _role_data: Dictionary = {}
var _states: Dictionary = {}
var _state: String = "stand"
var _frame_idx: int = 0
var _frame_timer: float = 0.0
var _combo_buffered: bool = false
var _hit_registry: Dictionary = {}
var _spawn_registry: Dictionary = {}
var _move_dir: float = 0.0

var _air_y: float = 0.0
var _jump_vel: float = 0.0
var _is_jumping: bool = false
var _sd_queue: Array = []
var _sd_idx: int = 0
var _hit_flash_timer: float = 0.0

var _dodge_timer: float = 0.0
var _dodge_cooldown: float = 0.0
var _dodge_dir: float = 1.0
var _invuln_timer: float = 0.0
var _perfect_dodge_buff: float = 0.0
var _perfect_dodge_triggered_this_dash: bool = false

var _stagger_timer: float = 0.0
var _telegraph_timer: float = 0.0
var _telegraph_slot: String = ""

var _visual_root: Node2D
var _animator: AtlasAnimator
var _shadow: Polygon2D
var _aura: Polygon2D
var _telegraph_ring: Polygon2D
var _hp_bg: ColorRect
var _hp_fill: ColorRect


func _init() -> void:
	_shadow = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var ang: float = float(i) * TAU / 16.0
		pts.append(Vector2(cos(ang) * 38.0, sin(ang) * 10.0))
	_shadow.polygon = pts
	_shadow.color = Color(0.0, 0.0, 0.0, 0.45)
	_shadow.z_index = -3
	add_child(_shadow)

	_aura = Polygon2D.new()
	var apts := PackedVector2Array()
	for i in range(16):
		var ang: float = float(i) * TAU / 16.0
		apts.append(Vector2(cos(ang) * 46.0, sin(ang) * 13.0))
	_aura.polygon = apts
	_aura.color = Color(0.15, 0.95, 0.25, 0.35)
	_aura.z_index = -2
	_aura.visible = false
	add_child(_aura)

	_telegraph_ring = Polygon2D.new()
	var tpts := PackedVector2Array()
	for i in range(16):
		var ang: float = float(i) * TAU / 16.0
		tpts.append(Vector2(cos(ang) * 58.0, sin(ang) * 16.0))
	_telegraph_ring.polygon = tpts
	_telegraph_ring.color = Color(1.0, 0.16, 0.18, 0.6)
	_telegraph_ring.z_index = -1
	_telegraph_ring.visible = false
	add_child(_telegraph_ring)

	_visual_root = Node2D.new()
	add_child(_visual_root)

	_animator = AtlasAnimator.new()
	_visual_root.add_child(_animator)

	_hp_bg = ColorRect.new()
	_hp_bg.color = Color(0.08, 0.08, 0.1, 0.85)
	_hp_bg.size = Vector2(84.0, 8.0)
	_hp_bg.position = Vector2(-42.0, -150.0)
	_hp_bg.z_index = 5
	add_child(_hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.2, 0.88, 0.25, 1.0)
	_hp_fill.size = Vector2(82.0, 6.0)
	_hp_fill.position = Vector2(1.0, 1.0)
	_hp_bg.add_child(_hp_fill)


func _reset_runtime_combat_state() -> void:
	_dodge_timer = 0.0
	_dodge_cooldown = 0.0
	_invuln_timer = 0.0
	_perfect_dodge_buff = 0.0
	_perfect_dodge_triggered_this_dash = false
	_jump_vel = 0.0
	_is_jumping = false
	_air_y = 0.0
	_stagger_timer = 0.0
	_telegraph_timer = 0.0
	_telegraph_slot = ""
	_telegraph_ring.visible = false
	_animator.modulate = Color.WHITE


func setup_hero(hero_id: String) -> bool:
	team = TEAM_PLAYER
	actor_id = hero_id
	res_id = SaveData.get_equipped_skin(hero_id)
	var info: Dictionary = GameData.get_hero(hero_id)
	if info.is_empty():
		return false
	var st: Dictionary = SaveData.get_hero_state(hero_id)
	var stats: Dictionary = SaveData.get_hero_stats(hero_id)

	display_name = str(info.get("en_name", hero_id))
	level = int(stats.get("lv", 1))
	max_hp = maxf(120.0, float(stats.get("hp", 300.0)))
	hp = max_hp
	atk = maxf(12.0, float(stats.get("atk", 25.0)))
	def_stat = float(stats.get("def", 5.0))
	crit_rate = float(stats.get("crit", 0.16))
	is_boss = false
	super_armor = 1
	max_armor = 0.0
	armor = 0.0
	is_assist_phantom = false
	damage_mult = 1.0
	cd_mult = 1.0
	lifesteal_ratio = 0.0
	armor_shred_mult = 1.0
	perfect_counter_bonus = 0.35
	move_speed_px = clampf(float(info.get("speed", 14.0)) * 28.0, 260.0, 520.0)
	actor_scale = clampf(float(info.get("scale", 2.0)) * 0.56, 0.9, 1.5)

	skill_base = info.get("skill_base", skill_base)
	skill_up = info.get("skill_up", skill_up)
	skill_levels = st.get("skills", {"Q": 1, "W": 1, "E": 1, "R": 1})
	attacks_map = info.get("attacks", {})
	hits_map = info.get("hits", {})

	for slot in ["Q", "W", "E", "R"]:
		var atk_entry: Variant = attacks_map.get("%s1" % slot, {})
		var cd_val: float = float((atk_entry as Dictionary).get("cd", 5.0)) if atk_entry is Dictionary else 5.0
		max_cooldowns[slot] = maxf(1.5, cd_val)
		cooldowns[slot] = 0.0

	_reset_runtime_combat_state()
	_aura.visible = true
	_hp_fill.color = Color(0.18, 0.9, 0.25, 1.0)
	return _load_role_visuals()


func setup_monster(monster_id: String, stage_lv: int = 1, attr_mult: float = 1.0) -> bool:
	team = TEAM_ENEMY
	actor_id = monster_id
	var info: Dictionary = GameData.get_monster(monster_id)
	if info.is_empty():
		return false
	res_id = str(info.get("res_id", monster_id))
	display_name = monster_id
	level = stage_lv
	var m_type: int = int(info.get("type", 1))
	is_boss = m_type >= 3
	super_armor = int(info.get("super_armor", 0))
	var attrs: Dictionary = info.get("attrs", {})

	var lv_delta: float = float(maxi(0, stage_lv - 1))
	max_hp = maxf(60.0, (float(attrs.get("base_hp", 140.0)) + lv_delta * float(attrs.get("grow_hp", 20.0))) * attr_mult)
	hp = max_hp
	atk = maxf(6.0, (float(attrs.get("base_atk", 15.0)) + lv_delta * float(attrs.get("grow_atk", 2.5))) * attr_mult)
	def_stat = (float(attrs.get("base_def", 4.0)) + lv_delta * float(attrs.get("grow_def", 0.8))) * attr_mult
	crit_rate = 0.06
	move_speed_px = clampf(float(info.get("speed", 7.0)) * 25.0, 120.0, 340.0)
	actor_scale = clampf(float(info.get("scale", 1.4)) * 0.72, 0.8, 1.8)

	if is_boss or super_armor >= 3:
		max_armor = maxf(80.0, max_hp * 0.28)
		armor = max_armor
	else:
		max_armor = 0.0
		armor = 0.0

	attacks_map = info.get("attacks", {})
	hits_map = info.get("hits", {})
	for slot in ["Q", "W", "E", "R"]:
		var atk_entry: Variant = attacks_map.get("%s1" % slot, {})
		var cd_val: float = float((atk_entry as Dictionary).get("cd", 5.0)) if atk_entry is Dictionary else 5.0
		max_cooldowns[slot] = maxf(2.0, cd_val)
		cooldowns[slot] = 0.0

	_reset_runtime_combat_state()
	_aura.visible = false
	_hp_fill.color = Color(0.95, 0.22, 0.22, 1.0)
	return _load_role_visuals()


func _load_role_visuals() -> bool:
	_role_data = GameData.get_role_data(res_id)
	var states_raw: Variant = _role_data.get("states", {})
	if not (states_raw is Dictionary) or (states_raw as Dictionary).is_empty():
		return false
	_states = states_raw
	foot_y = float(_role_data.get("foot_y", 115.0))
	_animator.setup(res_id)
	_animator.position = Vector2(0.0, -foot_y)
	_hp_bg.position = Vector2(-42.0, -(foot_y + 38.0) * actor_scale)
	_update_visual_transform()
	_enter_state("stand")
	_refresh_hp_bar()
	return true


func is_dead() -> bool:
	return hp <= 0.0 or _state == "die"


func is_in_action() -> bool:
	return _state not in ["stand", "move"]


func is_dodging() -> bool:
	return _dodge_timer > 0.0


func is_staggered() -> bool:
	return _stagger_timer > 0.0


func is_telegraphing() -> bool:
	return _telegraph_timer > 0.0


func has_perfect_dodge_buff() -> bool:
	return _perfect_dodge_buff > 0.0


func set_facing(new_dir: int) -> void:
	if new_dir == 0:
		return
	facing = 1 if new_dir > 0 else -1
	_update_visual_transform()


func _update_visual_transform() -> void:
	_visual_root.scale = Vector2(float(facing) * actor_scale, actor_scale)
	_visual_root.position = Vector2(0.0, _air_y * actor_scale)
	var shadow_scale: float = clampf(1.0 + _air_y / 300.0, 0.45, 1.0)
	_shadow.scale = Vector2(actor_scale * shadow_scale, actor_scale * shadow_scale)
	_aura.scale = Vector2(actor_scale, actor_scale)
	_telegraph_ring.scale = Vector2(actor_scale, actor_scale)


func request_move(dir_x: float) -> void:
	if is_dead() or _stagger_timer > 0.0 or _telegraph_timer > 0.0 or _dodge_timer > 0.0:
		_move_dir = 0.0
		return
	_move_dir = clampf(dir_x, -1.0, 1.0)
	if not is_in_action():
		if absf(_move_dir) > 0.05:
			set_facing(1 if _move_dir > 0.0 else -1)
			if _state != "move":
				_enter_state("move")
		else:
			if _state != "stand":
				_enter_state("stand")


func request_dodge(dir_hint: float = 0.0) -> bool:
	if is_dead() or _stagger_timer > 0.0 or _dodge_cooldown > 0.0 or _dodge_timer > 0.0:
		return false
	if _state in ["beAttack", "boom", "fall", "getUp", "R1"]:
		return false
	if _state in ["Q1", "W1", "E1"]:
		var frames: Array = _get_current_frames()
		if _frame_idx < int(float(frames.size()) * 0.55):
			return false
	var chosen_dir: float = float(facing)
	if absf(dir_hint) > 0.05:
		chosen_dir = 1.0 if dir_hint > 0.0 else -1.0
	set_facing(int(chosen_dir))
	_dodge_dir = chosen_dir
	_dodge_timer = 0.24
	_invuln_timer = 0.28
	_dodge_cooldown = 0.85 * cd_mult
	_perfect_dodge_triggered_this_dash = false
	_combo_buffered = false
	_enter_state("move" if _states.has("move") else "stand")
	_animator.modulate = Color(0.45, 0.78, 1.0, 0.68)
	return true


func request_jump() -> bool:
	if is_dead() or _stagger_timer > 0.0 or _is_jumping or _air_y < -2.0:
		return false
	if _state in ["beAttack", "boom", "fall", "getUp", "R1"]:
		return false
	_is_jumping = true
	_jump_vel = -640.0
	_air_y = -4.0
	_update_visual_transform()
	return true


func request_attack() -> bool:
	if is_dead() or _stagger_timer > 0.0 or _telegraph_timer > 0.0:
		return false
	if _state in ["beAttack", "boom", "fall", "getUp"]:
		return false
	if _state in ["Q1", "W1", "E1", "R1"]:
		return false
	if _state in ["A1", "A2", "A3", "A4"]:
		_combo_buffered = true
		return true
	if _state == "A5" or _state == "A6":
		return false
	if _is_jumping:
		_jump_vel = maxf(_jump_vel, 180.0)
	_enter_state("A1")
	return true


func request_skill(slot: String) -> bool:
	if is_dead() or _stagger_timer > 0.0 or _telegraph_timer > 0.0:
		return false
	if _state in ["beAttack", "boom", "fall", "getUp", "R1"]:
		return false
	if float(cooldowns.get(slot, 0.0)) > 0.0:
		return false
	var st_name: String = "%s1" % slot
	if not _states.has(st_name):
		return false
	var cd_dur: float = float(max_cooldowns.get(slot, 5.0)) * cd_mult
	cooldowns[slot] = cd_dur
	skill_cooldown_started.emit(slot, cd_dur)
	_enter_state(st_name)
	return true


func get_telegraph_slots() -> Array[String]:
	# Only slots that own a matching `<slot>1` role state can wind up cleanly.
	var slots: Array[String] = []
	for slot: String in ["Q", "W", "E", "R"]:
		if _states.has("%s1" % slot):
			slots.append(slot)
	return slots


func start_telegraph_skill(slot: String) -> bool:
	if is_dead() or _stagger_timer > 0.0 or _telegraph_timer > 0.0 or is_in_action():
		return false
	if float(cooldowns.get(slot, 0.0)) > 0.0:
		return false
	var st_name: String = "%s1" % slot
	if not _states.has(st_name):
		return false
	_telegraph_slot = slot
	_telegraph_timer = 0.42
	_move_dir = 0.0
	_enter_state("stand")
	_telegraph_ring.visible = true
	_animator.modulate = Color(1.6, 0.4, 0.4, 1.0)
	telegraph_started.emit(self, slot)
	return true


func force_play_state(state_name: String) -> bool:
	if not _states.has(state_name):
		return false
	_enter_state(state_name)
	return true


func tick_combat(dt: float, targets: Array) -> void:
	for slot in ["Q", "W", "E", "R"]:
		var rem: float = float(cooldowns.get(slot, 0.0))
		if rem > 0.0:
			cooldowns[slot] = maxf(0.0, rem - dt)

	_dodge_cooldown = maxf(0.0, _dodge_cooldown - dt)
	_invuln_timer = maxf(0.0, _invuln_timer - dt)
	_perfect_dodge_buff = maxf(0.0, _perfect_dodge_buff - dt)

	if _stagger_timer > 0.0:
		_stagger_timer -= dt
		if _stagger_timer <= 0.0 and max_armor > 0.0:
			armor = max_armor
			_animator.modulate = Color.WHITE

	if _telegraph_timer > 0.0:
		_telegraph_timer -= dt
		var pulse: float = 1.0 + 0.14 * sin(_telegraph_timer * 28.0)
		_telegraph_ring.scale = Vector2(actor_scale * pulse, actor_scale * pulse)
		if _telegraph_timer <= 0.0:
			_telegraph_ring.visible = false
			_animator.modulate = Color.WHITE
			var fire_slot: String = _telegraph_slot
			_telegraph_slot = ""
			request_skill(fire_slot)
			return

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= dt
		if _hit_flash_timer <= 0.0:
			_animator.set_hit_flash(false)

	if _dodge_timer > 0.0:
		_dodge_timer -= dt
		position.x = clampf(position.x + _dodge_dir * move_speed_px * 1.95 * dt, arena_left, arena_right)
		if _dodge_timer <= 0.0:
			_animator.modulate = Color.WHITE
			if not is_in_action():
				_enter_state("stand")

	if _is_jumping:
		_air_y += _jump_vel * dt
		_jump_vel += 1680.0 * dt
		if _air_y >= 0.0:
			_air_y = 0.0
			_jump_vel = 0.0
			_is_jumping = false
		_update_visual_transform()

	if _dodge_timer <= 0.0 and _stagger_timer <= 0.0 and _telegraph_timer <= 0.0:
		if (not is_in_action() or _is_jumping) and absf(_move_dir) > 0.05:
			position.x = clampf(position.x + _move_dir * move_speed_px * dt, arena_left, arena_right)

	_frame_timer += dt
	while _frame_timer >= FRAME_TIME:
		_frame_timer -= FRAME_TIME
		_step_frame(targets)


func _enter_state(new_state: String) -> void:
	if not _states.has(new_state):
		new_state = "stand"
	_state = new_state
	_frame_idx = 0
	_frame_timer = 0.0
	_combo_buffered = false
	_hit_registry.clear()
	_spawn_registry.clear()
	if not _is_jumping and _state not in ["beAttack", "boom", "fall"]:
		_air_y = 0.0
		_sd_queue.clear()
		_sd_idx = 0
		_update_visual_transform()
	_apply_current_frame()


func _step_frame(targets: Array) -> void:
	var frames: Array = _get_current_frames()
	if frames.is_empty():
		if _state != "stand" and _state != "die":
			_enter_state("stand")
		return

	if _sd_idx < _sd_queue.size():
		var delta_pt: Array = _sd_queue[_sd_idx]
		if delta_pt.size() >= 2:
			position.x = clampf(position.x + float(delta_pt[0]) * actor_scale, arena_left, arena_right)
			_air_y = minf(0.0, _air_y + float(delta_pt[1]))
			_update_visual_transform()
		_sd_idx += 1
	elif not _is_jumping and _air_y < 0.0:
		_air_y = minf(0.0, _air_y + 18.0)
		_update_visual_transform()

	var fr: Dictionary = frames[_frame_idx]
	var fx_move: float = float(fr.get("fx", 0.0))
	if fx_move != 0.0:
		position.x = clampf(position.x + fx_move * float(facing) * actor_scale, arena_left, arena_right)

	if _combo_buffered and _state in ["A1", "A2", "A3", "A4"]:
		var can_cancel: bool = int(fr.get("c", 0)) > 0 or _frame_idx >= int(float(frames.size()) * 0.65)
		if can_cancel:
			var next_combo: String = "A%d" % (int(_state.substr(1)) + 1)
			if _states.has(next_combo):
				_enter_state(next_combo)
				return

	_evaluate_frame_attacks(fr, targets)
	_check_frame_spawn(fr)

	_frame_idx += 1
	if _frame_idx >= frames.size():
		_on_state_finished()
		return
	_apply_current_frame()


func _on_state_finished() -> void:
	if _state == "die":
		var frames: Array = _get_current_frames()
		_frame_idx = maxi(0, frames.size() - 1)
		_air_y = 0.0
		_is_jumping = false
		_update_visual_transform()
		return
	if _state in ["stand", "move"]:
		_frame_idx = 0
		_apply_current_frame()
		return
	if _state in ["beAttack", "boom", "fall"]:
		if not _is_jumping:
			_air_y = 0.0
			_update_visual_transform()
		if hp <= 0.0:
			_enter_state("die")
			died.emit(self)
			return
		if _state != "beAttack" and _states.has("getUp"):
			_enter_state("getUp")
			return
	if _state in ["A1", "A2", "A3", "A4"] and _combo_buffered:
		var next_combo: String = "A%d" % (int(_state.substr(1)) + 1)
		if _states.has(next_combo):
			_enter_state(next_combo)
			return
	if absf(_move_dir) > 0.05:
		set_facing(1 if _move_dir > 0.0 else -1)
		_enter_state("move")
	else:
		_enter_state("stand")


func _get_current_frames() -> Array:
	var st: Variant = _states.get(_state, {})
	if st is Dictionary:
		var arr: Variant = (st as Dictionary).get("frames", [])
		if arr is Array:
			return arr
	return []


func _get_current_frame_dict() -> Dictionary:
	var frames: Array = _get_current_frames()
	if _frame_idx >= 0 and _frame_idx < frames.size():
		var item: Variant = frames[_frame_idx]
		if item is Dictionary:
			return item
	return {}


func _apply_current_frame() -> void:
	var fr: Dictionary = _get_current_frame_dict()
	if fr.is_empty():
		return
	_animator.show_frame(str(fr.get("fn", "")))
	if fr.has("s"):
		AudioManager.play_role_sfx(res_id, str(fr.get("s", "")))


func _compute_world_rect(raw_rect: Array) -> Rect2:
	if raw_rect.size() < 4:
		return Rect2()
	var rx: float = float(raw_rect[0])
	var ry: float = float(raw_rect[1])
	var rw: float = float(raw_rect[2])
	var rh: float = float(raw_rect[3])
	var world_x: float = position.x + ((rx if facing > 0 else -(rx + rw)) * actor_scale)
	var world_y: float = position.y + ((ry - foot_y) + _air_y) * actor_scale
	return Rect2(world_x, world_y, rw * actor_scale, rh * actor_scale)


func get_hurtbox_rect() -> Rect2:
	var fr: Dictionary = _get_current_frame_dict()
	if not fr.has("br"):
		return Rect2(position.x - 24.0 * actor_scale, position.y - 105.0 * actor_scale, 48.0 * actor_scale, 105.0 * actor_scale)
	return _compute_world_rect(fr.get("br", []))


func get_hitbox_rect() -> Rect2:
	var fr: Dictionary = _get_current_frame_dict()
	if not fr.has("ar"):
		return Rect2()
	return _compute_world_rect(fr.get("ar", []))


func _compute_state_base_damage() -> float:
	var raw_val: float = atk
	if team == TEAM_PLAYER and _state in ["Q1", "W1", "E1", "R1"]:
		var slot: String = _state.substr(0, 1)
		var slv: int = maxi(1, int(skill_levels.get(slot, 1)))
		var sb: float = float(skill_base.get(slot, 50.0))
		var su: float = float(skill_up.get(slot, 25.0))
		raw_val = sb + float(slv - 1) * su + atk * 1.15
	else:
		var atk_entry: Variant = attacks_map.get(_state, {})
		if atk_entry is Dictionary:
			var bonus: float = float((atk_entry as Dictionary).get("base_atk", 0.0))
			if bonus > 5.0:
				raw_val = atk + bonus
	var mult: float = damage_mult * (1.0 + perfect_counter_bonus if _perfect_dodge_buff > 0.0 else 1.0)
	return raw_val * mult


func _evaluate_frame_attacks(fr: Dictionary, targets: Array) -> void:
	if not fr.has("ar"):
		return
	var hitbox: Rect2 = _compute_world_rect(fr.get("ar", []))
	if hitbox.size.x <= 0.0:
		return
	var hid: String = str(fr.get("hid", "%s_%d" % [_state, _frame_idx]))
	var atk_lv: int = int(fr.get("lv", 1))
	var hit_meta: Dictionary = hits_map.get(hid, {})
	var hurt_mult: float = float(hit_meta.get("hurt", 1.0)) if not hit_meta.is_empty() else 1.0
	var hl_id: String = str(hit_meta.get("effect", "1")) if not hit_meta.is_empty() else "1"
	var shake_id: String = str(hit_meta.get("shakelv", "0")) if not hit_meta.is_empty() else "0"
	var raw_sd: Array = fr.get("sd", [])
	var shred_val: float = armor_shred_mult * (1.35 if _is_jumping else 1.0)

	for item in targets:
		if not (item is FighterActor):
			continue
		var target: FighterActor = item
		if not is_instance_valid(target) or target.is_dead() or target.team == team:
			continue
		var key: String = "%d_%s" % [target.get_instance_id(), hid]
		if _hit_registry.has(key):
			continue
		var hurtbox: Rect2 = target.get_hurtbox_rect()
		if hurtbox.size.x > 0.0 and hitbox.intersects(hurtbox):
			_hit_registry[key] = true
			var is_crit: bool = randf() < crit_rate
			var base_dmg: float = _compute_state_base_damage() * maxf(0.25, hurt_mult) * (1.5 if is_crit else 1.0)
			var oriented_sd: Array = []
			for pt in raw_sd:
				if pt is Array and (pt as Array).size() >= 2:
					oriented_sd.append([float(pt[0]) * float(facing), float(pt[1])])
			target.receive_hit(base_dmg, atk_lv, oriented_sd, is_crit, shred_val)
			if team == TEAM_PLAYER and lifesteal_ratio > 0.0 and hp < max_hp:
				heal_hp(base_dmg * lifesteal_ratio)
			hit_landed.emit(self, target, base_dmg, is_crit, hl_id, shake_id)


func _check_frame_spawn(fr: Dictionary) -> void:
	if not fr.has("t"):
		return
	if _spawn_registry.has(_frame_idx):
		return
	_spawn_registry[_frame_idx] = true
	var raw_t: String = str(fr.get("t", "")).strip_edges()
	if raw_t.is_empty():
		return
	var proj_ids: PackedStringArray = raw_t.split(";", false)
	var tp: Array = fr.get("tp", [0.0, -75.0])
	var tx: float = float(tp[0]) if tp.size() >= 1 else 0.0
	var ty: float = float(tp[1]) if tp.size() >= 2 else -75.0
	var slot: String = _state.substr(0, 1) if _state in ["Q1", "W1", "E1", "R1"] else "A"
	var proj_dmg: float = _compute_state_base_damage()
	var multi_count: int = proj_ids.size()

	for idx in range(multi_count):
		var proj_id: String = proj_ids[idx].strip_edges()
		if proj_id.is_empty():
			continue
		var proj := ProjectileActor.new()
		if proj.setup(self, proj_id, slot, facing, actor_scale, proj_dmg, arena_left, arena_right):
			var fan_x: float = float(idx) * 10.0 if multi_count > 1 else 0.0
			var fan_y: float = (float(idx) - float(multi_count - 1) * 0.5) * 14.0 if multi_count > 1 else 0.0
			proj.position = Vector2(
				position.x + float(facing) * (tx + fan_x) * actor_scale,
				position.y + (-foot_y + ty + fan_y) * actor_scale
			)
			projectile_spawned.emit(proj)
		else:
			proj.queue_free()


func heal_hp(amount: float) -> void:
	if is_dead() or amount <= 0.0:
		return
	hp = minf(max_hp, hp + amount)
	_refresh_hp_bar()
	hp_changed.emit(hp, max_hp)


func receive_hit(raw_damage: float, attack_lv: int, launch_sd: Array, _is_crit: bool, armor_shred: float = 1.0) -> void:
	if is_dead() or is_assist_phantom:
		return
	if _invuln_timer > 0.0:
		if _dodge_timer > 0.0 and not _perfect_dodge_triggered_this_dash and team == TEAM_PLAYER:
			_perfect_dodge_triggered_this_dash = true
			_perfect_dodge_buff = 3.2
			for slot in ["Q", "W", "E", "R"]:
				cooldowns[slot] = maxf(0.0, float(cooldowns.get(slot, 0.0)) - 1.5)
			perfect_dodge_triggered.emit(self)
		return

	var stagger_mult: float = 1.5 if _stagger_timer > 0.0 else 1.0
	var final_dmg: float = maxf(1.0, (raw_damage * stagger_mult) - def_stat * 0.35)
	hp = maxf(0.0, hp - final_dmg)
	_refresh_hp_bar()
	hp_changed.emit(hp, max_hp)

	_hit_flash_timer = 0.08
	_animator.set_hit_flash(true)

	if hp <= 0.0:
		_telegraph_timer = 0.0
		_telegraph_ring.visible = false
		if not launch_sd.is_empty() and _states.has("boom"):
			_sd_queue = launch_sd
			_sd_idx = 0
			_enter_state("boom")
		else:
			_enter_state("die")
			died.emit(self)
		return

	if max_armor > 0.0 and _stagger_timer <= 0.0 and armor > 0.0:
		var shred: float = raw_damage * 0.45 * (1.8 if attack_lv >= 2 else 1.0) * armor_shred
		armor = maxf(0.0, armor - shred)
		if armor <= 0.0:
			_stagger_timer = 2.4
			_telegraph_timer = 0.0
			_telegraph_ring.visible = false
			_animator.modulate = Color(1.0, 0.92, 0.4, 1.0)
			if _states.has("beAttack"):
				_enter_state("beAttack")
			armor_broken.emit(self)
			return

	if _stagger_timer > 0.0 or attack_lv > super_armor:
		if not launch_sd.is_empty() and _states.has("boom"):
			_sd_queue = launch_sd
			_sd_idx = 0
			_enter_state("boom")
		elif _states.has("beAttack"):
			_enter_state("beAttack")


func _refresh_hp_bar() -> void:
	if _hp_fill == null:
		return
	var ratio: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	_hp_fill.size.x = 82.0 * ratio
	_hp_bg.visible = team == TEAM_ENEMY and not is_dead()
