extends Node

signal save_changed

var save_path: String = "user://save_v1.json"
var backup_path: String = "user://save_backup.json"

var coins: int = 50000
var gems: int = 500
var team: Array = ["1042", "1036"]
var selected_mission: String = "4001"
var battle_mode: String = "campaign"
var cleared_missions: Array = []
var heroes: Dictionary = {}

var inventory: Array = []
var _next_uid: int = 100
var owned_skins: Array = []
var equipped_skins: Dictionary = {}
var equipped_runes: Dictionary = {}
var best_endless_floor: int = 0
var boss_rush_best: int = 0
var world_boss_kills: int = 0

const STARTER_OWNED := ["1042", "1036", "1001", "1005", "1003"]


func _ready() -> void:
	GameData.ensure_loaded()
	load_save()


func reset_to_defaults() -> void:
	coins = 50000
	gems = 500
	team = ["1042", "1036"]
	selected_mission = "4001"
	battle_mode = "campaign"
	cleared_missions = []
	heroes = {}
	inventory = []
	_next_uid = 100
	owned_skins = []
	equipped_skins = {}
	equipped_runes = {}
	best_endless_floor = 0
	boss_rush_best = 0
	world_boss_kills = 0
	_ensure_all_heroes_registered()
	_seed_starter_gear_and_runes()


func _seed_starter_gear_and_runes() -> void:
	var picked_slots: Dictionary = {1: 0, 2: 0, 3: 0}
	var caps: Dictionary = {1: 1, 2: 2, 3: 1}
	for raw_id in GameData.get_all_equipment_ids():
		var eid: String = str(raw_id)
		var info: Dictionary = GameData.get_equipment(eid)
		var stype: int = int(info.get("slot_type", 1))
		if int(picked_slots.get(stype, 0)) < int(caps.get(stype, 0)):
			_next_uid += 1
			inventory.append({"uid": "eq_%d" % _next_uid, "id": eid, "lv": 1})
			picked_slots[stype] = int(picked_slots.get(stype, 0)) + 1
		if int(picked_slots[1]) >= 1 and int(picked_slots[2]) >= 2 and int(picked_slots[3]) >= 1:
			break
	if not inventory.is_empty():
		auto_equip_best("1042", false)

	for raw_rid in GameData.get_rune_ids():
		var rid: String = str(raw_rid)
		var rinfo: Dictionary = GameData.get_rune(rid)
		var slot_key: String = str(int(rinfo.get("slot", 1)))
		if slot_key in ["1", "2"] and not equipped_runes.has(slot_key):
			equipped_runes[slot_key] = {"id": rid, "lv": 1}
		if equipped_runes.size() >= 2:
			break


func _ensure_all_heroes_registered() -> void:
	for raw_id in GameData.get_hero_ids():
		var hid: String = str(raw_id)
		if not heroes.has(hid):
			var info: Dictionary = GameData.get_hero(hid)
			var base_star: int = int(info.get("star", 1))
			var is_starter: bool = hid in STARTER_OWNED
			heroes[hid] = {
				"owned": is_starter,
				"lv": 3 if hid in ["1042", "1036"] else 1,
				"exp": 0,
				"star": base_star,
				"skills": {"Q": 1, "W": 1, "E": 1, "R": 1},
				"equips": ["", "", "", "", "", ""],
			}
		else:
			var st: Dictionary = heroes[hid]
			if not st.has("equips") or not (st["equips"] is Array):
				st["equips"] = ["", "", "", "", "", ""]
			while (st["equips"] as Array).size() < 6:
				(st["equips"] as Array).append("")
		if hid not in owned_skins:
			owned_skins.append(hid)
		if not equipped_skins.has(hid):
			equipped_skins[hid] = hid


func load_save() -> void:
	if not FileAccess.file_exists(save_path):
		reset_to_defaults()
		save_game()
		return
	var text: String = FileAccess.get_file_as_string(save_path)
	if not _apply_save_json(text):
		reset_to_defaults()
		save_game()
		return
	save_changed.emit()


func _apply_save_json(raw_json: String) -> bool:
	if raw_json.is_empty():
		return false
	var parser := JSON.new()
	if parser.parse(raw_json) != OK:
		return false
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return false
	var doc: Dictionary = parsed
	if not doc.has("heroes") or not (doc.get("heroes") is Dictionary):
		return false
	if not doc.has("coins"):
		return false

	coins = int(doc.get("coins", 50000))
	gems = int(doc.get("gems", 500))
	var saved_team: Variant = doc.get("team", ["1042", "1036"])
	if saved_team is Array and (saved_team as Array).size() >= 1:
		team = (saved_team as Array).duplicate()
	else:
		team = ["1042", "1036"]
	selected_mission = str(doc.get("selected_mission", "4001"))
	var cleared_raw: Variant = doc.get("cleared_missions", [])
	cleared_missions = (cleared_raw as Array).duplicate() if cleared_raw is Array else []
	var heroes_raw: Variant = doc.get("heroes", {})
	heroes = (heroes_raw as Dictionary).duplicate(true) if heroes_raw is Dictionary else {}
	var inv_raw: Variant = doc.get("inventory", [])
	inventory = (inv_raw as Array).duplicate(true) if inv_raw is Array else []
	_next_uid = int(doc.get("next_uid", 100 + inventory.size()))
	var oskins_raw: Variant = doc.get("owned_skins", [])
	owned_skins = (oskins_raw as Array).duplicate() if oskins_raw is Array else []
	var eskins_raw: Variant = doc.get("equipped_skins", {})
	equipped_skins = (eskins_raw as Dictionary).duplicate(true) if eskins_raw is Dictionary else {}
	var erunes_raw: Variant = doc.get("equipped_runes", {})
	equipped_runes = (erunes_raw as Dictionary).duplicate(true) if erunes_raw is Dictionary else {}
	best_endless_floor = int(doc.get("best_endless_floor", 0))
	boss_rush_best = int(doc.get("boss_rush_best", 0))
	world_boss_kills = int(doc.get("world_boss_kills", 0))
	_ensure_all_heroes_registered()
	return true


func _build_save_payload() -> Dictionary:
	_ensure_all_heroes_registered()
	return {
		"schema_version": 2,
		"coins": coins,
		"gems": gems,
		"team": team,
		"selected_mission": selected_mission,
		"cleared_missions": cleared_missions,
		"heroes": heroes,
		"inventory": inventory,
		"next_uid": _next_uid,
		"owned_skins": owned_skins,
		"equipped_skins": equipped_skins,
		"equipped_runes": equipped_runes,
		"best_endless_floor": best_endless_floor,
		"boss_rush_best": boss_rush_best,
		"world_boss_kills": world_boss_kills,
	}


func save_game() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_build_save_payload(), "\t"))
		file.close()
	save_changed.emit()


func export_save_json() -> String:
	return JSON.stringify(_build_save_payload(), "\t")


func import_save_json(raw_json: String) -> bool:
	if not _apply_save_json(raw_json):
		return false
	save_game()
	return true


func export_backup_file() -> String:
	var file := FileAccess.open(backup_path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(export_save_json())
	file.close()
	return backup_path


func import_backup_file() -> bool:
	if not FileAccess.file_exists(backup_path):
		return false
	return import_save_json(FileAccess.get_file_as_string(backup_path))


func get_hero_state(hero_id: String) -> Dictionary:
	_ensure_all_heroes_registered()
	var st: Variant = heroes.get(hero_id, {})
	return st if st is Dictionary else {}


func is_hero_owned(hero_id: String) -> bool:
	return bool(get_hero_state(hero_id).get("owned", false))


func get_inventory_item(uid: String) -> Dictionary:
	for entry in inventory:
		if entry is Dictionary and str((entry as Dictionary).get("uid", "")) == uid:
			return entry as Dictionary
	return {}


func add_equipment_drop(item_id: String, emit_save: bool = true) -> Dictionary:
	if GameData.get_equipment(item_id).is_empty():
		return {}
	_next_uid += 1
	var entry: Dictionary = {"uid": "eq_%d" % _next_uid, "id": item_id, "lv": 1}
	inventory.append(entry)
	if emit_save:
		save_game()
	return entry


func _slot_matches_type(slot_idx: int, slot_type: int) -> bool:
	if slot_idx == 0:
		return slot_type == 1
	if slot_idx >= 1 and slot_idx <= 3:
		return slot_type == 2
	if slot_idx >= 4 and slot_idx <= 5:
		return slot_type == 3
	return false


func equip_item(hero_id: String, slot_idx: int, uid: String, emit_save: bool = true) -> bool:
	if slot_idx < 0 or slot_idx > 5 or not is_hero_owned(hero_id):
		return false
	var inv_entry: Dictionary = get_inventory_item(uid)
	if inv_entry.is_empty():
		return false
	var info: Dictionary = GameData.get_equipment(str(inv_entry.get("id", "")))
	if not _slot_matches_type(slot_idx, int(info.get("slot_type", 1))):
		return false
	var st: Dictionary = get_hero_state(hero_id)
	var eqs: Array = st.get("equips", ["", "", "", "", "", ""])
	for i in range(eqs.size()):
		if str(eqs[i]) == uid:
			eqs[i] = ""
	eqs[slot_idx] = uid
	st["equips"] = eqs
	heroes[hero_id] = st
	if emit_save:
		save_game()
	return true


func _score_item_entry(inv_entry: Dictionary) -> float:
	var info: Dictionary = GameData.get_equipment(str(inv_entry.get("id", "")))
	if info.is_empty():
		return 0.0
	var lv: int = maxi(1, int(inv_entry.get("lv", 1)))
	var lv_d: float = float(lv - 1)
	var atk_v: float = float(info.get("atk", 0.0)) + lv_d * float(info.get("add_atk", 0.0))
	var def_v: float = float(info.get("def", 0.0)) + lv_d * float(info.get("add_def", 0.0))
	var hp_v: float = float(info.get("hp", 0.0)) + lv_d * float(info.get("add_hp", 0.0))
	var crit_v: float = float(info.get("crit", 0.0)) + lv_d * float(info.get("add_crit", 0.0))
	return atk_v * 4.5 + def_v * 3.0 + hp_v * 0.35 + crit_v * 4000.0


func auto_equip_best(hero_id: String, emit_save: bool = true) -> int:
	if not is_hero_owned(hero_id):
		return 0
	var used_by_others: Dictionary = {}
	for other_id in heroes.keys():
		if str(other_id) == hero_id:
			continue
		var ost: Dictionary = heroes[other_id]
		for u in ost.get("equips", []):
			if not str(u).is_empty():
				used_by_others[str(u)] = true

	var buckets: Dictionary = {1: [], 2: [], 3: []}
	for entry in inventory:
		if not (entry is Dictionary):
			continue
		var uid: String = str((entry as Dictionary).get("uid", ""))
		if uid.is_empty() or used_by_others.has(uid):
			continue
		var info: Dictionary = GameData.get_equipment(str((entry as Dictionary).get("id", "")))
		var stype: int = int(info.get("slot_type", 1))
		if buckets.has(stype):
			(buckets[stype] as Array).append(entry)

	for stype in [1, 2, 3]:
		(buckets[stype] as Array).sort_custom(func(a: Variant, b: Variant) -> bool:
			return _score_item_entry(a as Dictionary) > _score_item_entry(b as Dictionary)
		)

	var st: Dictionary = get_hero_state(hero_id)
	var new_eqs: Array = ["", "", "", "", "", ""]
	var count: int = 0
	if not (buckets[1] as Array).is_empty():
		new_eqs[0] = str((buckets[1][0] as Dictionary).get("uid", ""))
		count += 1
	for idx in range(mini(3, (buckets[2] as Array).size())):
		new_eqs[1 + idx] = str((buckets[2][idx] as Dictionary).get("uid", ""))
		count += 1
	for idx in range(mini(2, (buckets[3] as Array).size())):
		new_eqs[4 + idx] = str((buckets[3][idx] as Dictionary).get("uid", ""))
		count += 1
	st["equips"] = new_eqs
	heroes[hero_id] = st
	if emit_save:
		save_game()
	return count


func get_enhance_cost(uid: String) -> int:
	var entry: Dictionary = get_inventory_item(uid)
	if entry.is_empty():
		return 0
	var info: Dictionary = GameData.get_equipment(str(entry.get("id", "")))
	var lv: int = maxi(1, int(entry.get("lv", 1)))
	var base_p: float = float(info.get("base_price", 100))
	var pmod: float = float(info.get("price_mod", 1.4))
	return int(round(base_p * (1.0 + float(lv - 1) * pmod * 0.45)))


func enhance_equipment(uid: String) -> bool:
	var entry: Dictionary = get_inventory_item(uid)
	if entry.is_empty():
		return false
	var info: Dictionary = GameData.get_equipment(str(entry.get("id", "")))
	var lv: int = maxi(1, int(entry.get("lv", 1)))
	var max_lv: int = int(info.get("max_lv", 10))
	if lv >= max_lv:
		return false
	var cost: int = get_enhance_cost(uid)
	if coins < cost:
		return false
	coins -= cost
	entry["lv"] = lv + 1
	save_game()
	return true


func get_equipment_bonuses(hero_id: String) -> Dictionary:
	var out: Dictionary = {"atk": 0.0, "def": 0.0, "hp": 0.0, "crit": 0.0, "active_sets": []}
	var st: Dictionary = get_hero_state(hero_id)
	var eqs: Array = st.get("equips", [])
	var set_counts: Dictionary = {}
	for raw_uid in eqs:
		var uid: String = str(raw_uid)
		if uid.is_empty():
			continue
		var entry: Dictionary = get_inventory_item(uid)
		if entry.is_empty():
			continue
		var info: Dictionary = GameData.get_equipment(str(entry.get("id", "")))
		if info.is_empty():
			continue
		var lv_d: float = float(maxi(0, int(entry.get("lv", 1)) - 1))
		out["atk"] = float(out["atk"]) + float(info.get("atk", 0.0)) + lv_d * float(info.get("add_atk", 0.0))
		out["def"] = float(out["def"]) + float(info.get("def", 0.0)) + lv_d * float(info.get("add_def", 0.0))
		out["hp"] = float(out["hp"]) + float(info.get("hp", 0.0)) + lv_d * float(info.get("add_hp", 0.0))
		out["crit"] = float(out["crit"]) + float(info.get("crit", 0.0)) + lv_d * float(info.get("add_crit", 0.0))
		var sid: String = str(info.get("set_id", "0"))
		if sid != "0" and not sid.is_empty():
			set_counts[sid] = int(set_counts.get(sid, 0)) + 1

	for raw_sid in set_counts.keys():
		var sid: String = str(raw_sid)
		var cnt: int = int(set_counts[sid])
		var set_info: Dictionary = GameData.get_equipment_set(sid)
		if set_info.is_empty():
			continue
		var bonuses: Dictionary = set_info.get("bonuses", {})
		for tier_key in ["2", "4", "6"]:
			if cnt >= int(tier_key) and bonuses.has(tier_key):
				(out["active_sets"] as Array).append("%s (%s/%s)" % [str(set_info.get("name", sid)), tier_key, "6"])
				for b in bonuses[tier_key]:
					if b is Dictionary:
						var stat_name: String = str((b as Dictionary).get("stat", ""))
						if out.has(stat_name):
							out[stat_name] = float(out[stat_name]) + float((b as Dictionary).get("value", 0.0))
	return out


func get_account_rune_bonuses() -> Dictionary:
	var out: Dictionary = {"atk": 0.0, "def": 0.0, "hp": 0.0, "crit": 0.0, "active_suits": []}
	var suit_counts: Dictionary = {}
	for slot_key in ["1", "2", "3", "4", "5", "6"]:
		if not equipped_runes.has(slot_key):
			continue
		var rentry: Variant = equipped_runes[slot_key]
		if not (rentry is Dictionary):
			continue
		var rid: String = str((rentry as Dictionary).get("id", ""))
		var rinfo: Dictionary = GameData.get_rune(rid)
		if rinfo.is_empty():
			continue
		var lv_d: float = float(maxi(0, int((rentry as Dictionary).get("lv", 1)) - 1))
		out["atk"] = float(out["atk"]) + float(rinfo.get("atk", 0.0)) + lv_d * float(rinfo.get("add_atk", 0.0))
		out["def"] = float(out["def"]) + float(rinfo.get("def", 0.0)) + lv_d * float(rinfo.get("add_def", 0.0))
		out["hp"] = float(out["hp"]) + float(rinfo.get("hp", 0.0)) + lv_d * float(rinfo.get("add_hp", 0.0))
		out["crit"] = float(out["crit"]) + float(rinfo.get("crit", 0.0)) + lv_d * float(rinfo.get("add_crit", 0.0))
		var suid: String = str(rinfo.get("suit_id", "0"))
		if suid != "0" and not suid.is_empty():
			suit_counts[suid] = int(suit_counts.get(suid, 0)) + 1

	for raw_suid in suit_counts.keys():
		var suid: String = str(raw_suid)
		var cnt: int = int(suit_counts[suid])
		var sinfo: Dictionary = GameData.get_rune_suit(suid)
		if sinfo.is_empty() or cnt < 2:
			continue
		for b in sinfo.get("bonuses", []):
			if b is Dictionary:
				var req: int = maxi(2, int((b as Dictionary).get("req", 2)))
				if cnt >= req:
					var stat_name: String = str((b as Dictionary).get("stat", ""))
					if out.has(stat_name):
						out[stat_name] = float(out[stat_name]) + float((b as Dictionary).get("value", 0.0))
						var label: String = str(sinfo.get("name", suid))
						if label not in (out["active_suits"] as Array):
							(out["active_suits"] as Array).append(label)
	return out


func get_rune_cost(slot_key: String) -> int:
	if not equipped_runes.has(slot_key):
		return 1500
	var lv: int = maxi(1, int((equipped_runes[slot_key] as Dictionary).get("lv", 1)))
	return 900 + lv * 500


func equip_or_upgrade_rune(slot_key: String, rune_id: String = "") -> bool:
	if slot_key not in ["1", "2", "3", "4", "5", "6"]:
		return false
	var chosen_id: String = rune_id
	if chosen_id.is_empty():
		if equipped_runes.has(slot_key):
			chosen_id = str((equipped_runes[slot_key] as Dictionary).get("id", ""))
		else:
			var slot_i: int = int(slot_key)
			for raw_rid in GameData.get_rune_ids():
				var rinfo: Dictionary = GameData.get_rune(str(raw_rid))
				if int(rinfo.get("slot", 0)) == slot_i:
					chosen_id = str(raw_rid)
					break
	var rinfo: Dictionary = GameData.get_rune(chosen_id)
	if rinfo.is_empty():
		return false
	var cost: int = get_rune_cost(slot_key)
	if coins < cost:
		return false
	coins -= cost
	if equipped_runes.has(slot_key) and str((equipped_runes[slot_key] as Dictionary).get("id", "")) == chosen_id:
		var cur_lv: int = int((equipped_runes[slot_key] as Dictionary).get("lv", 1))
		if cur_lv >= int(rinfo.get("max_lv", 50)):
			coins += cost
			return false
		equipped_runes[slot_key]["lv"] = cur_lv + 1
	else:
		equipped_runes[slot_key] = {"id": chosen_id, "lv": 1}
	save_game()
	return true


func get_equipped_skin(hero_id: String) -> String:
	_ensure_all_heroes_registered()
	var sk_id: String = str(equipped_skins.get(hero_id, hero_id))
	var role_doc: Dictionary = GameData.get_role_data(sk_id)
	return sk_id if not role_doc.is_empty() else hero_id


func is_skin_owned(hero_id: String, skin_id: String) -> bool:
	return skin_id == hero_id or skin_id in owned_skins


func unlock_skin(hero_id: String, skin_id: String) -> bool:
	if is_skin_owned(hero_id, skin_id):
		return equip_skin(hero_id, skin_id)
	var price: int = 100
	for item in GameData.get_hero_skins(hero_id):
		if item is Dictionary and str((item as Dictionary).get("skin_id", "")) == skin_id:
			price = int((item as Dictionary).get("price", 100))
			break
	if gems < price:
		return false
	gems -= price
	owned_skins.append(skin_id)
	equipped_skins[hero_id] = skin_id
	save_game()
	return true


func equip_skin(hero_id: String, skin_id: String) -> bool:
	if not is_skin_owned(hero_id, skin_id):
		return false
	equipped_skins[hero_id] = skin_id
	save_game()
	return true


func get_hero_stats(hero_id: String) -> Dictionary:
	var info: Dictionary = GameData.get_hero(hero_id)
	var st: Dictionary = get_hero_state(hero_id)
	var lv: int = maxi(1, int(st.get("lv", 1)))
	var star: int = maxi(1, int(st.get("star", int(info.get("star", 1)))))
	# Fair 30-Hero Rebalance Curve so classic 1-2 star starters stay strong late-game
	var eff_star: float = maxf(float(star), 1.0 + minf(2.2, float(lv - 1) * 0.08))
	var star_mult: float = 1.0 + (eff_star - 1.0) * 0.12

	var eq_b: Dictionary = get_equipment_bonuses(hero_id)
	var rn_b: Dictionary = get_account_rune_bonuses()

	var atk: float = (float(info.get("base_atk", 10.0)) + float(lv - 1) * float(info.get("atk_up", 6.0))) * star_mult + float(eq_b["atk"]) + float(rn_b["atk"])
	var def_val: float = (float(info.get("base_def", 5.0)) + float(lv - 1) * float(info.get("def_up", 3.0))) * star_mult + float(eq_b["def"]) + float(rn_b["def"])
	var max_hp: float = (float(info.get("base_hp", 200.0)) + float(lv - 1) * float(info.get("hp_up", 100.0))) * star_mult + float(eq_b["hp"]) + float(rn_b["hp"])
	var crit_rate: float = clampf(0.16 + float(eq_b["crit"]) + float(rn_b["crit"]), 0.16, 0.75)
	var power: int = int(round(atk * 4.5 + def_val * 3.0 + max_hp * 0.35 + crit_rate * 1000.0))
	return {
		"lv": lv,
		"star": star,
		"atk": atk,
		"def": def_val,
		"hp": max_hp,
		"crit": crit_rate,
		"power": power,
		"active_sets": eq_b.get("active_sets", []),
	}


func get_team_power() -> int:
	var total: int = 0
	for raw_id in team:
		total += int(get_hero_stats(str(raw_id)).get("power", 0))
	return total


func get_unlock_cost(hero_id: String) -> int:
	var info: Dictionary = GameData.get_hero(hero_id)
	var star: int = maxi(1, int(info.get("star", 1)))
	return star * 5000


func unlock_hero(hero_id: String) -> bool:
	if is_hero_owned(hero_id):
		return true
	var cost: int = get_unlock_cost(hero_id)
	if coins < cost:
		return false
	coins -= cost
	var st: Dictionary = get_hero_state(hero_id)
	st["owned"] = true
	heroes[hero_id] = st
	save_game()
	return true


func get_level_up_cost(hero_id: String) -> int:
	var lv: int = maxi(1, int(get_hero_state(hero_id).get("lv", 1)))
	return 800 + lv * 450


func upgrade_hero_level(hero_id: String) -> bool:
	if not is_hero_owned(hero_id):
		return false
	var cost: int = get_level_up_cost(hero_id)
	if coins < cost:
		return false
	coins -= cost
	var st: Dictionary = get_hero_state(hero_id)
	st["lv"] = int(st.get("lv", 1)) + 1
	heroes[hero_id] = st
	save_game()
	return true


func get_skill_upgrade_cost(hero_id: String, slot: String) -> int:
	var st: Dictionary = get_hero_state(hero_id)
	var skills: Dictionary = st.get("skills", {})
	var slv: int = maxi(1, int(skills.get(slot, 1)))
	return 600 + slv * 350


func upgrade_hero_skill(hero_id: String, slot: String) -> bool:
	if not is_hero_owned(hero_id):
		return false
	var cost: int = get_skill_upgrade_cost(hero_id, slot)
	if coins < cost:
		return false
	coins -= cost
	var st: Dictionary = get_hero_state(hero_id)
	var skills: Dictionary = st.get("skills", {"Q": 1, "W": 1, "E": 1, "R": 1})
	skills[slot] = int(skills.get(slot, 1)) + 1
	st["skills"] = skills
	heroes[hero_id] = st
	save_game()
	return true


func set_team_slot(slot_idx: int, hero_id: String) -> bool:
	if slot_idx < 0 or slot_idx > 1 or not is_hero_owned(hero_id):
		return false
	while team.size() < 2:
		team.append("1036")
	var other_idx: int = 1 - slot_idx
	if str(team[other_idx]) == hero_id:
		team[other_idx] = team[slot_idx]
	team[slot_idx] = hero_id
	save_game()
	return true


func record_mission_clear(mission_id: String, reward: Dictionary) -> void:
	coins += int(reward.get("copper", 0))
	gems += int(reward.get("diamond", 0))
	if mission_id not in cleared_missions:
		cleared_missions.append(mission_id)
	save_game()


func record_endless_floor(floor_num: int, reward_coins: int, reward_gems: int) -> void:
	coins += maxi(0, reward_coins)
	gems += maxi(0, reward_gems)
	if floor_num > best_endless_floor:
		best_endless_floor = floor_num
	save_game()


func record_boss_rush_clear(bosses_defeated: int, reward_coins: int, reward_gems: int) -> void:
	coins += maxi(0, reward_coins)
	gems += maxi(0, reward_gems)
	if bosses_defeated > boss_rush_best:
		boss_rush_best = bosses_defeated
	save_game()


func record_world_boss_kill(reward_coins: int, reward_gems: int) -> void:
	coins += maxi(0, reward_coins)
	gems += maxi(0, reward_gems)
	world_boss_kills += 1
	save_game()
