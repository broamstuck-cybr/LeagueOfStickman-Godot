extends Node

var _heroes: Dictionary = {}
var _hero_order: Array = []
var _monsters: Dictionary = {}
var _missions: Dictionary = {}
var _chapters: Array = []
var _combat_fx: Dictionary = {}
var _language: Dictionary = {}
var _equipment_items: Dictionary = {}
var _equipment_order: Array = []
var _equipment_sets: Dictionary = {}
var _drop_groups: Dictionary = {}
var _skins: Dictionary = {}
var _runes: Dictionary = {}
var _rune_order: Array = []
var _rune_suits: Dictionary = {}
var _endless_floors: Array = []
var _tasks: Array = []
var _boss_pool: Array = []

var _role_cache: Dictionary = {}
var _atlas_cache: Dictionary = {}
var _scene_cache: Dictionary = {}
var _texture_cache: Dictionary = {}
var _audio_cache: Dictionary = {}
var _loaded: bool = false


func _ready() -> void:
	ensure_loaded()
	_ensure_input_actions()


func ensure_loaded() -> void:
	if _loaded:
		return
	var heroes_doc: Dictionary = _load_json_dict("res://data/db/heroes.json")
	_hero_order = heroes_doc.get("order", [])
	_heroes = heroes_doc.get("heroes", {})

	_monsters = _load_json_dict("res://data/db/monsters.json")

	var missions_doc: Dictionary = _load_json_dict("res://data/db/missions.json")
	_chapters = missions_doc.get("chapters", [])
	_missions = missions_doc.get("missions", {})

	_combat_fx = _load_json_dict("res://data/db/combat_fx.json")
	_language = _load_json_dict("res://data/db/language.json")

	var equip_doc: Dictionary = _load_json_dict("res://data/db/equipment.json")
	_equipment_items = equip_doc.get("items", {})
	_equipment_order = _equipment_items.keys()
	_equipment_order.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ia: Dictionary = _equipment_items.get(str(a), {})
		var ib: Dictionary = _equipment_items.get(str(b), {})
		var qa: int = int(ia.get("quality", 1))
		var qb: int = int(ib.get("quality", 1))
		if qa != qb:
			return qa < qb
		return int(a) < int(b)
	)
	_equipment_sets = equip_doc.get("sets", {})
	_drop_groups = equip_doc.get("drops", {})

	_skins = _load_json_dict("res://data/db/skins.json")

	var runes_doc: Dictionary = _load_json_dict("res://data/db/runes.json")
	_runes = runes_doc.get("runes", {})
	_rune_order = _runes.keys()
	_rune_order.sort()
	_rune_suits = runes_doc.get("suits", {})

	var endless_doc: Dictionary = _load_json_dict("res://data/db/endless.json")
	_endless_floors = endless_doc.get("floors", [])
	_tasks = endless_doc.get("tasks", [])
	_boss_pool = endless_doc.get("boss_pool", [])
	_loaded = true


func _ensure_input_actions() -> void:
	_register_key_action("dodge", [KEY_SHIFT, KEY_L])
	_register_key_action("jump", [KEY_K, KEY_UP])
	_register_key_action("assist", [KEY_F, KEY_X])

	_register_joy_button("move_left", JOY_BUTTON_DPAD_LEFT)
	_register_joy_button("move_right", JOY_BUTTON_DPAD_RIGHT)
	_register_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_register_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_register_joy_button("attack", JOY_BUTTON_X)
	_register_joy_button("dodge", JOY_BUTTON_B)
	_register_joy_button("jump", JOY_BUTTON_A)
	_register_joy_button("skill_q", JOY_BUTTON_Y)
	_register_joy_button("skill_w", JOY_BUTTON_DPAD_UP)
	_register_joy_button("skill_e", JOY_BUTTON_DPAD_DOWN)
	_register_joy_button("skill_r", JOY_BUTTON_RIGHT_STICK)
	_register_joy_button("swap_hero", JOY_BUTTON_LEFT_SHOULDER)
	_register_joy_button("assist", JOY_BUTTON_RIGHT_SHOULDER)
	_register_joy_button("pause", JOY_BUTTON_START)


func _register_key_action(action_name: String, keys: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.2)
	var existing: Array[InputEvent] = InputMap.action_get_events(action_name)
	for raw_key in keys:
		var kc: Key = raw_key as Key
		var found: bool = false
		for ev in existing:
			if ev is InputEventKey and (ev as InputEventKey).keycode == kc:
				found = true
				break
		if not found:
			var kev := InputEventKey.new()
			kev.keycode = kc
			InputMap.action_add_event(action_name, kev)


func _register_joy_button(action_name: String, btn: JoyButton) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.2)
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == btn:
			return
	var jev := InputEventJoypadButton.new()
	jev.button_index = btn
	InputMap.action_add_event(action_name, jev)


func _register_joy_axis(action_name: String, axis: JoyAxis, axis_value: float) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.25)
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadMotion:
			var jm := ev as InputEventJoypadMotion
			if jm.axis == axis and signf(jm.axis_value) == signf(axis_value):
				return
	var jmv := InputEventJoypadMotion.new()
	jmv.axis = axis
	jmv.axis_value = axis_value
	InputMap.action_add_event(action_name, jmv)


func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("GameData: missing JSON file %s" % path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_warning("GameData: invalid JSON dictionary at %s" % path)
	return {}


func get_hero_ids() -> Array:
	ensure_loaded()
	return _hero_order


func get_hero(hero_id: String) -> Dictionary:
	ensure_loaded()
	var item: Variant = _heroes.get(hero_id, {})
	return item if item is Dictionary else {}


func get_monster(monster_id: String) -> Dictionary:
	ensure_loaded()
	var item: Variant = _monsters.get(monster_id, {})
	if item is Dictionary and not item.is_empty():
		return item
	var stripped: String = monster_id.replace("+", "")
	var fallback: Variant = _monsters.get(stripped, {})
	return fallback if fallback is Dictionary else {}


func get_chapters() -> Array:
	ensure_loaded()
	return _chapters


func get_mission(mission_id: String) -> Dictionary:
	ensure_loaded()
	var item: Variant = _missions.get(mission_id, {})
	return item if item is Dictionary else {}


func get_mission_count() -> int:
	ensure_loaded()
	return _missions.size()


func get_monster_count() -> int:
	ensure_loaded()
	return _monsters.size()


func get_equipment(item_id: String) -> Dictionary:
	ensure_loaded()
	var item: Variant = _equipment_items.get(item_id, {})
	return item if item is Dictionary else {}


func get_equipment_count() -> int:
	ensure_loaded()
	return _equipment_items.size()


func get_all_equipment_ids() -> Array:
	ensure_loaded()
	return _equipment_order


func get_equipment_set(set_id: String) -> Dictionary:
	ensure_loaded()
	var s: Variant = _equipment_sets.get(set_id, {})
	return s if s is Dictionary else {}


func get_all_equipment_sets() -> Dictionary:
	ensure_loaded()
	return _equipment_sets


func get_mission_drops(mission_id: String) -> Dictionary:
	ensure_loaded()
	var d: Variant = _drop_groups.get(mission_id, {})
	return d if d is Dictionary else {}


func get_hero_skins(hero_id: String) -> Array:
	ensure_loaded()
	var list_val: Variant = _skins.get(hero_id, [])
	return list_val if list_val is Array else []


func get_playable_skin_count() -> int:
	ensure_loaded()
	var total: int = 0
	for raw_list in _skins.values():
		if raw_list is Array:
			for item in raw_list:
				if item is Dictionary and bool((item as Dictionary).get("playable", false)):
					total += 1
	return total


func get_rune(rune_id: String) -> Dictionary:
	ensure_loaded()
	var r: Variant = _runes.get(rune_id, {})
	return r if r is Dictionary else {}


func get_rune_ids() -> Array:
	ensure_loaded()
	return _rune_order


func get_rune_suit(suit_id: String) -> Dictionary:
	ensure_loaded()
	var rs: Variant = _rune_suits.get(suit_id, {})
	return rs if rs is Dictionary else {}


func get_all_rune_suits() -> Dictionary:
	ensure_loaded()
	return _rune_suits


func get_endless_floors() -> Array:
	ensure_loaded()
	return _endless_floors


func get_endless_floor_data(floor_num: int) -> Dictionary:
	ensure_loaded()
	if _endless_floors.is_empty():
		return {"id": 100 + floor_num, "rating": floor_num * 10, "copper": 500 + floor_num * 120, "coin": 120, "items": []}
	var idx: int = clampi(floor_num - 1, 0, _endless_floors.size() - 1)
	var item: Variant = _endless_floors[idx]
	return item if item is Dictionary else {}


func get_tasks() -> Array:
	ensure_loaded()
	return _tasks


func get_boss_pool() -> Array:
	ensure_loaded()
	return _boss_pool


func get_hit_level(hl_id: String) -> Dictionary:
	ensure_loaded()
	var map: Variant = _combat_fx.get("hit_levels", {})
	if map is Dictionary:
		var item: Variant = map.get(hl_id, map.get("1", {}))
		if item is Dictionary:
			return item
	return {}


func get_shake(shake_id: String) -> Array:
	ensure_loaded()
	var map: Variant = _combat_fx.get("shakes", {})
	if map is Dictionary:
		var item: Variant = map.get(shake_id, [])
		if item is Array:
			return item
	return []


func get_thrrow(thrrow_id: String) -> Dictionary:
	ensure_loaded()
	var map: Variant = _combat_fx.get("thrrow", {})
	if map is Dictionary:
		var item: Variant = map.get(thrrow_id, {})
		if item is Dictionary:
			return item
	return {}


func get_role_data(role_id: String) -> Dictionary:
	ensure_loaded()
	if _role_cache.has(role_id):
		return _role_cache[role_id]
	var path: String = "res://data/roles/%s.json" % role_id
	var doc: Dictionary = _load_json_dict(path)
	_role_cache[role_id] = doc
	return doc


func get_atlas(atlas_name: String) -> Dictionary:
	ensure_loaded()
	if _atlas_cache.has(atlas_name):
		return _atlas_cache[atlas_name]
	var path: String = "res://data/atlases/%s.json" % atlas_name
	if not FileAccess.file_exists(path):
		_atlas_cache[atlas_name] = {}
		return {}
	var doc: Dictionary = _load_json_dict(path)
	_atlas_cache[atlas_name] = doc
	return doc


func get_scene_data(scene_id: String) -> Dictionary:
	ensure_loaded()
	if _scene_cache.has(scene_id):
		return _scene_cache[scene_id]
	var path: String = "res://data/scenes/%s.json" % scene_id
	if not FileAccess.file_exists(path):
		path = "res://data/scenes/3002.json"
	var doc: Dictionary = _load_json_dict(path)
	_scene_cache[scene_id] = doc
	return doc


func get_scene_count() -> int:
	var dir := DirAccess.open("res://data/scenes")
	if dir == null:
		return 0
	var count: int = 0
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if fname.ends_with(".json"):
			count += 1
		fname = dir.get_next()
	dir.list_dir_end()
	return count


func get_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _texture_cache.has(res_path):
		return _texture_cache[res_path]
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			tex = loaded
	if tex == null and FileAccess.file_exists(res_path):
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var img := Image.load_from_file(abs_path)
		if img != null:
			tex = ImageTexture.create_from_image(img)
	_texture_cache[res_path] = tex
	return tex


func get_role_sfx_path(role_id: String, cue: String) -> String:
	if cue.is_empty():
		return ""
	var clean_cue: String = cue.strip_edges()
	var base_role: String = role_id.split("_")[0]
	var candidates: Array[String] = [
		"res://assets/sound/%s/%s.mp3" % [role_id, clean_cue],
		"res://assets/sound/%s/%s.mp3" % [base_role, clean_cue],
		"res://assets/sound/%s/%s.mp3" % [base_role, clean_cue.to_upper()],
	]
	if clean_cue.ends_with("1"):
		var short_cue: String = clean_cue.substr(0, clean_cue.length() - 1)
		candidates.append("res://assets/sound/%s/%s.mp3" % [base_role, short_cue])
	for cand in candidates:
		if FileAccess.file_exists(cand):
			return cand
	return ""


func get_audio_stream(res_path: String) -> AudioStream:
	if res_path.is_empty():
		return null
	if _audio_cache.has(res_path):
		return _audio_cache[res_path]
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is AudioStream:
			stream = loaded
	if stream == null and res_path.to_lower().ends_with(".mp3") and FileAccess.file_exists(res_path):
		var mp3_bytes: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
		if not mp3_bytes.is_empty():
			var mp3_stream := AudioStreamMP3.new()
			mp3_stream.data = mp3_bytes
			stream = mp3_stream
	_audio_cache[res_path] = stream
	return stream


func clear_runtime_caches() -> void:
	_texture_cache.clear()
	_audio_cache.clear()


func tr_key(key: String, fallback: String = "") -> String:
	ensure_loaded()
	var entry: Variant = _language.get(key, {})
	if entry is Dictionary:
		var en_txt: String = str((entry as Dictionary).get("en", ""))
		if not en_txt.is_empty():
			return en_txt
	return fallback if not fallback.is_empty() else key
