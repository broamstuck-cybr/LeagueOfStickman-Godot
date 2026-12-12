class_name ProjectileActor
extends Node2D

signal hit_target(attacker: FighterActor, target: FighterActor, damage: float, is_crit: bool, hit_level_id: String, shake_id: String, launch_sd: Array)

var team: int = 0
var owner_actor: FighterActor = null
var role_id: String = ""
var skill_slot: String = "W"
var facing: int = 1
var actor_scale: float = 1.0
var base_damage: float = 40.0
var owner_hits: Dictionary = {}
var hit_level_default: String = "2"
var arena_left: float = -400.0
var arena_right: float = 5000.0

var _role_data: Dictionary = {}
var _frames: Array = []
var _is_loop: bool = false
var _frame_idx: int = 0
var _frame_timer: float = 0.0
var _lifetime: float = 0.0
var _finished: bool = false
var _hit_registry: Dictionary = {}
var _penetration: bool = false
var _hits_done: int = 0
var _max_hits: int = 999

var _visual_root: Node2D
var _animator: AtlasAnimator


func _init() -> void:
	_visual_root = Node2D.new()
	add_child(_visual_root)
	_animator = AtlasAnimator.new()
	_visual_root.add_child(_animator)


func setup(p_owner: FighterActor, p_role_id: String, p_slot: String, p_facing: int, p_scale: float, p_damage: float, p_arena_left: float, p_arena_right: float) -> bool:
	owner_actor = p_owner
	team = p_owner.team
	role_id = p_role_id
	skill_slot = p_slot
	facing = p_facing
	actor_scale = p_scale
	base_damage = p_damage
	owner_hits = p_owner.hits_map
	arena_left = p_arena_left
	arena_right = p_arena_right

	_role_data = GameData.get_role_data(role_id)
	var states: Variant = _role_data.get("states", {})
	if not (states is Dictionary) or (states as Dictionary).is_empty():
		return false

	var state_dict: Dictionary = states as Dictionary
	var chosen_key: String = ""
	if state_dict.has("T"):
		chosen_key = "T"
		_is_loop = false
	elif state_dict.has("move"):
		chosen_key = "move"
		_is_loop = true
	else:
		chosen_key = str(state_dict.keys()[0])
		_is_loop = false

	var st: Dictionary = state_dict.get(chosen_key, {})
	_frames = st.get("frames", [])
	if _frames.is_empty():
		return false

	var thr: Dictionary = GameData.get_thrrow(role_id)
	if not thr.is_empty():
		_penetration = bool(thr.get("ispenetration", false))
		var atk_times: int = int(thr.get("attack_times", 1))
		_max_hits = 999 if _penetration else maxi(1, atk_times)

	_animator.setup(role_id)
	_visual_root.scale = Vector2(float(facing) * actor_scale, actor_scale)
	_apply_current_frame()
	return true


func tick_combat(dt: float, targets: Array) -> void:
	if _finished or is_queued_for_deletion() or _frames.is_empty():
		return
	_lifetime += dt
	if _is_loop and _lifetime > 1.8:
		_finished = true
		queue_free()
		return

	_frame_timer += dt
	while _frame_timer >= (1.0 / 30.0):
		_frame_timer -= (1.0 / 30.0)
		if _frame_idx < 0 or _frame_idx >= _frames.size():
			_finished = true
			queue_free()
			return
		var fr: Dictionary = _frames[_frame_idx]
		var sd: Array = fr.get("sd", [])
		if not sd.is_empty():
			var step: Array = sd[0]
			if step.size() >= 2:
				position.x += float(step[0]) * float(facing) * actor_scale
				position.y += float(step[1]) * actor_scale
		_check_hits(fr, targets)
		_frame_idx += 1
		if _frame_idx >= _frames.size():
			if _is_loop:
				_frame_idx = 0
				_hit_registry.clear()
			else:
				_finished = true
				queue_free()
				return
		_apply_current_frame()

	if _is_loop and (position.x < arena_left - 240.0 or position.x > arena_right + 240.0):
		_finished = true
		queue_free()


func _apply_current_frame() -> void:
	if _frame_idx < 0 or _frame_idx >= _frames.size():
		return
	var fr: Dictionary = _frames[_frame_idx]
	_animator.show_frame(str(fr.get("fn", "")))


func _check_hits(fr: Dictionary, targets: Array) -> void:
	if not fr.has("ar"):
		return
	var ar: Array = fr.get("ar", [])
	if ar.size() < 4:
		return
	var rx: float = float(ar[0])
	var ry: float = float(ar[1])
	var rw: float = float(ar[2])
	var rh: float = float(ar[3])
	var world_x: float = position.x + ((rx if facing > 0 else -(rx + rw)) * actor_scale)
	var world_y: float = position.y + ry * actor_scale
	var hitbox := Rect2(world_x, world_y, rw * actor_scale, rh * actor_scale)
	var hid: String = str(fr.get("hid", "t1"))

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
			_hits_done += 1
			var hit_meta: Dictionary = owner_hits.get(hid, {})
			var mult: float = float(hit_meta.get("hurt", 1.0)) if not hit_meta.is_empty() else 1.0
			var hl_id: String = str(hit_meta.get("effect", hit_level_default)) if not hit_meta.is_empty() else hit_level_default
			var shake_id: String = str(hit_meta.get("shakelv", "1")) if not hit_meta.is_empty() else "1"
			var is_crit: bool = randf() < 0.18
			var dmg: float = base_damage * maxf(0.25, mult) * (1.5 if is_crit else 1.0)
			var sd_arr: Array = []
			hit_target.emit(owner_actor, target, dmg, is_crit, hl_id, shake_id, sd_arr)
			if _is_loop and _hits_done >= _max_hits:
				queue_free()
				return
