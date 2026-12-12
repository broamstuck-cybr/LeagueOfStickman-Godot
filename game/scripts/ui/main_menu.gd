class_name MainMenu
extends Control

var _selected_hero_id: String = "1042"
var _selected_chapter_idx: int = 0
var _chapters: Array = []
var _center_tab: int = 0
var _mode_tab: String = "campaign"

var _coins_lbl: Label
var _gems_lbl: Label
var _power_lbl: Label
var _team_lbl: Label
var _status_lbl: Label
var _mute_btn: Button

var _hero_grid: GridContainer
var _preview_holder: Node2D
var _preview_actor: FighterActor = null
var _preview_projs: Array[ProjectileActor] = []

var _hero_title_lbl: Label
var _tab_stats_box: VBoxContainer
var _tab_gear_box: VBoxContainer
var _tab_runes_box: VBoxContainer

var _hero_stats_lbl: Label
var _hero_desc_lbl: Label
var _btn_unlock: Button
var _btn_level_up: Button
var _btn_set_main: Button
var _btn_set_partner: Button
var _skill_up_btns: Dictionary = {}

var _equip_summary_lbl: Label
var _equip_inv_box: VBoxContainer
var _skins_row: HBoxContainer
var _runes_list_box: VBoxContainer
var _selected_equip_uid: String = ""
var _btn_enhance_sel: Button

var _chapter_nav_row: HBoxContainer
var _chapter_lbl: Label
var _stage_scroll: ScrollContainer
var _stage_list_box: VBoxContainer
var _mode_info_lbl: Label
var _play_btn: Button


func _ready() -> void:
	GameData.ensure_loaded()
	_chapters = GameData.get_chapters()
	_selected_hero_id = str(SaveData.team[0]) if not SaveData.team.is_empty() else "1042"
	_mode_tab = SaveData.battle_mode if SaveData.battle_mode in ["campaign", "endless", "boss_rush", "world_boss"] else "campaign"
	AudioManager.play_bgm("res://assets/sound/UI/mainbg.mp3")
	_build_ui()
	SaveData.save_changed.connect(_refresh_all)
	_refresh_all()


func _process(delta: float) -> void:
	if _preview_actor != null and is_instance_valid(_preview_actor):
		_preview_actor.tick_combat(delta, [])
	for i in range(_preview_projs.size() - 1, -1, -1):
		var proj: ProjectileActor = _preview_projs[i]
		if not is_instance_valid(proj):
			_preview_projs.remove_at(i)
		else:
			proj.tick_combat(delta, [])


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.06, 0.09, 1.0)
	add_child(bg)

	var bg_tex: Texture2D = GameData.get_texture("res://assets/scene/bg_1.png")
	if bg_tex != null:
		var bg_img := TextureRect.new()
		bg_img.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_img.texture = bg_tex
		bg_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_img.modulate = Color(0.45, 0.45, 0.55, 0.55)
		add_child(bg_img)

	var main_vbox := VBoxContainer.new()
	main_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_vbox.offset_left = 14.0
	main_vbox.offset_top = 10.0
	main_vbox.offset_right = -14.0
	main_vbox.offset_bottom = -12.0
	main_vbox.add_theme_constant_override("separation", 10)
	add_child(main_vbox)

	# Top bar
	var top_panel := PanelContainer.new()
	top_panel.custom_minimum_size = Vector2(0.0, 52.0)
	main_vbox.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	top_panel.add_child(top_hbox)

	var title := Label.new()
	title.text = "LEAGUE OF STICKMAN"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.95, 0.3, 0.22, 1.0))
	top_hbox.add_child(title)

	_coins_lbl = Label.new()
	_coins_lbl.add_theme_font_size_override("font_size", 15)
	top_hbox.add_child(_coins_lbl)

	_gems_lbl = Label.new()
	_gems_lbl.add_theme_font_size_override("font_size", 15)
	top_hbox.add_child(_gems_lbl)

	_power_lbl = Label.new()
	_power_lbl.add_theme_font_size_override("font_size", 15)
	_power_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25, 1.0))
	top_hbox.add_child(_power_lbl)

	_team_lbl = Label.new()
	_team_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_team_lbl.add_theme_font_size_override("font_size", 14)
	top_hbox.add_child(_team_lbl)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 0.65, 1.0))
	top_hbox.add_child(_status_lbl)

	var backup_btn := Button.new()
	backup_btn.text = "Backup"
	backup_btn.custom_minimum_size = Vector2(72.0, 34.0)
	backup_btn.pressed.connect(func() -> void:
		var out_p: String = SaveData.export_backup_file()
		_status_lbl.text = "Saved backup" if not out_p.is_empty() else "Backup err"
	)
	top_hbox.add_child(backup_btn)

	var restore_btn := Button.new()
	restore_btn.text = "Restore"
	restore_btn.custom_minimum_size = Vector2(74.0, 34.0)
	restore_btn.pressed.connect(func() -> void:
		var ok: bool = SaveData.import_backup_file()
		_status_lbl.text = "Restored!" if ok else "No backup"
		if ok:
			_refresh_all()
	)
	top_hbox.add_child(restore_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "Audio: ON"
	_mute_btn.custom_minimum_size = Vector2(96.0, 34.0)
	_mute_btn.pressed.connect(_on_toggle_mute)
	top_hbox.add_child(_mute_btn)

	# Body 3 columns
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 12)
	main_vbox.add_child(body_hbox)

	# Left: Hero Roster (30 heroes)
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(350.0, 0.0)
	body_hbox.add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vb)

	var roster_hdr := Label.new()
	roster_hdr.text = "HEROES (30)"
	roster_hdr.add_theme_font_size_override("font_size", 18)
	left_vb.add_child(roster_hdr)

	var hero_scroll := ScrollContainer.new()
	hero_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(hero_scroll)

	_hero_grid = GridContainer.new()
	_hero_grid.columns = 3
	_hero_grid.add_theme_constant_override("h_separation", 6)
	_hero_grid.add_theme_constant_override("v_separation", 6)
	hero_scroll.add_child(_hero_grid)

	# Center: Hero Preview & Tabs (Stats / Gear & Skins / Runes)
	var center_panel := PanelContainer.new()
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hbox.add_child(center_panel)

	var center_vb := VBoxContainer.new()
	center_vb.add_theme_constant_override("separation", 6)
	center_panel.add_child(center_vb)

	var hdr_tabs := HBoxContainer.new()
	hdr_tabs.add_theme_constant_override("separation", 8)
	center_vb.add_child(hdr_tabs)

	_hero_title_lbl = Label.new()
	_hero_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_title_lbl.add_theme_font_size_override("font_size", 20)
	hdr_tabs.add_child(_hero_title_lbl)

	var tab_names: Array[String] = ["Stats", "Gear & Skins", "Runes"]
	for idx in range(tab_names.size()):
		var tbtn := Button.new()
		tbtn.text = tab_names[idx]
		tbtn.custom_minimum_size = Vector2(96.0, 32.0)
		var captured_idx: int = idx
		tbtn.pressed.connect(func() -> void:
			_center_tab = captured_idx
			_refresh_center_tabs()
		)
		hdr_tabs.add_child(tbtn)

	var stage_box := Panel.new()
	stage_box.custom_minimum_size = Vector2(0.0, 215.0)
	stage_box.clip_contents = true
	center_vb.add_child(stage_box)

	var stage_floor := ColorRect.new()
	stage_floor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	stage_floor.offset_top = -34.0
	stage_floor.color = Color(0.02, 0.02, 0.03, 1.0)
	stage_box.add_child(stage_floor)

	_preview_holder = Node2D.new()
	_preview_holder.position = Vector2(230.0, 182.0)
	stage_box.add_child(_preview_holder)

	var anim_row := HBoxContainer.new()
	anim_row.alignment = BoxContainer.ALIGNMENT_CENTER
	anim_row.add_theme_constant_override("separation", 6)
	center_vb.add_child(anim_row)
	for st_name in ["stand", "A1", "Q1", "W1", "E1", "R1"]:
		var abtn := Button.new()
		abtn.text = st_name
		abtn.custom_minimum_size = Vector2(54.0, 28.0)
		abtn.pressed.connect(func() -> void:
			if _preview_actor != null:
				_preview_actor.position = Vector2.ZERO
				_preview_actor.cooldowns = {"Q": 0.0, "W": 0.0, "E": 0.0, "R": 0.0}
				_preview_actor.force_play_state(st_name)
		)
		anim_row.add_child(abtn)

	# Subtab 0: Stats & Skills
	_tab_stats_box = VBoxContainer.new()
	_tab_stats_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_stats_box.add_theme_constant_override("separation", 8)
	center_vb.add_child(_tab_stats_box)

	_hero_stats_lbl = Label.new()
	_hero_stats_lbl.add_theme_font_size_override("font_size", 14)
	_tab_stats_box.add_child(_hero_stats_lbl)

	_hero_desc_lbl = Label.new()
	_hero_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_desc_lbl.custom_minimum_size = Vector2(0.0, 52.0)
	_hero_desc_lbl.add_theme_font_size_override("font_size", 13)
	_hero_desc_lbl.add_theme_color_override("font_color", Color(0.82, 0.84, 0.88, 1.0))
	_tab_stats_box.add_child(_hero_desc_lbl)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	_tab_stats_box.add_child(act_row)

	_btn_unlock = Button.new()
	_btn_unlock.custom_minimum_size = Vector2(126.0, 36.0)
	_btn_unlock.pressed.connect(func() -> void:
		if SaveData.unlock_hero(_selected_hero_id):
			_refresh_all()
	)
	act_row.add_child(_btn_unlock)

	_btn_level_up = Button.new()
	_btn_level_up.custom_minimum_size = Vector2(126.0, 36.0)
	_btn_level_up.pressed.connect(func() -> void:
		if SaveData.upgrade_hero_level(_selected_hero_id):
			_refresh_all()
	)
	act_row.add_child(_btn_level_up)

	_btn_set_main = Button.new()
	_btn_set_main.text = "Set Main (1P)"
	_btn_set_main.custom_minimum_size = Vector2(110.0, 36.0)
	_btn_set_main.pressed.connect(func() -> void:
		SaveData.set_team_slot(0, _selected_hero_id)
	)
	act_row.add_child(_btn_set_main)

	_btn_set_partner = Button.new()
	_btn_set_partner.text = "Set Partner (2P)"
	_btn_set_partner.custom_minimum_size = Vector2(118.0, 36.0)
	_btn_set_partner.pressed.connect(func() -> void:
		SaveData.set_team_slot(1, _selected_hero_id)
	)
	act_row.add_child(_btn_set_partner)

	var skill_row := HBoxContainer.new()
	skill_row.add_theme_constant_override("separation", 8)
	_tab_stats_box.add_child(skill_row)
	for slot in ["Q", "W", "E", "R"]:
		var sbtn := Button.new()
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.custom_minimum_size = Vector2(0.0, 36.0)
		sbtn.pressed.connect(func() -> void:
			SaveData.upgrade_hero_skill(_selected_hero_id, slot)
		)
		skill_row.add_child(sbtn)
		_skill_up_btns[slot] = sbtn

	# Subtab 1: Gear (6 slots) & Skins
	_tab_gear_box = VBoxContainer.new()
	_tab_gear_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_gear_box.add_theme_constant_override("separation", 6)
	_tab_gear_box.visible = false
	center_vb.add_child(_tab_gear_box)

	var gear_top := HBoxContainer.new()
	gear_top.add_theme_constant_override("separation", 8)
	_tab_gear_box.add_child(gear_top)

	var btn_auto_eq := Button.new()
	btn_auto_eq.text = "Auto-Equip Best"
	btn_auto_eq.custom_minimum_size = Vector2(138.0, 32.0)
	btn_auto_eq.pressed.connect(func() -> void:
		SaveData.auto_equip_best(_selected_hero_id)
	)
	gear_top.add_child(btn_auto_eq)

	_btn_enhance_sel = Button.new()
	_btn_enhance_sel.text = "Enhance +1"
	_btn_enhance_sel.custom_minimum_size = Vector2(146.0, 32.0)
	_btn_enhance_sel.pressed.connect(func() -> void:
		if not _selected_equip_uid.is_empty():
			SaveData.enhance_equipment(_selected_equip_uid)
	)
	gear_top.add_child(_btn_enhance_sel)

	var skin_lbl := Label.new()
	skin_lbl.text = "Skins:"
	gear_top.add_child(skin_lbl)

	_skins_row = HBoxContainer.new()
	_skins_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skins_row.add_theme_constant_override("separation", 6)
	gear_top.add_child(_skins_row)

	_equip_summary_lbl = Label.new()
	_equip_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equip_summary_lbl.add_theme_font_size_override("font_size", 12)
	_tab_gear_box.add_child(_equip_summary_lbl)

	var inv_scroll := ScrollContainer.new()
	inv_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_gear_box.add_child(inv_scroll)

	_equip_inv_box = VBoxContainer.new()
	_equip_inv_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_inv_box.add_theme_constant_override("separation", 4)
	inv_scroll.add_child(_equip_inv_box)

	# Subtab 2: Account-Wide Shared Runes
	_tab_runes_box = VBoxContainer.new()
	_tab_runes_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_runes_box.add_theme_constant_override("separation", 6)
	_tab_runes_box.visible = false
	center_vb.add_child(_tab_runes_box)

	var rune_hdr := Label.new()
	rune_hdr.text = "SHARED ACCOUNT RUNES (Boost All 30 Heroes)"
	rune_hdr.add_theme_font_size_override("font_size", 14)
	rune_hdr.add_theme_color_override("font_color", Color(0.45, 0.9, 1.0, 1.0))
	_tab_runes_box.add_child(rune_hdr)

	var rune_scroll := ScrollContainer.new()
	rune_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_runes_box.add_child(rune_scroll)

	_runes_list_box = VBoxContainer.new()
	_runes_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_runes_list_box.add_theme_constant_override("separation", 6)
	rune_scroll.add_child(_runes_list_box)

	# Right: Modes & Campaign Chapters/Stages
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(360.0, 0.0)
	body_hbox.add_child(right_panel)

	var right_vb := VBoxContainer.new()
	right_vb.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_vb)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 4)
	right_vb.add_child(mode_row)
	var mode_defs: Array = [
		["campaign", "Campaign"],
		["endless", "Endless"],
		["boss_rush", "Boss Rush"],
		["world_boss", "W.Boss"],
	]
	for md in mode_defs:
		var mbtn := Button.new()
		mbtn.text = md[1]
		mbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mbtn.custom_minimum_size = Vector2(0.0, 34.0)
		var captured_mode: String = md[0]
		mbtn.pressed.connect(func() -> void:
			_mode_tab = captured_mode
			SaveData.battle_mode = captured_mode
			_refresh_right_panel()
		)
		mode_row.add_child(mbtn)

	_chapter_nav_row = HBoxContainer.new()
	_chapter_nav_row.add_theme_constant_override("separation", 8)
	right_vb.add_child(_chapter_nav_row)

	var ch_prev := Button.new()
	ch_prev.text = "<"
	ch_prev.custom_minimum_size = Vector2(44.0, 34.0)
	ch_prev.pressed.connect(func() -> void: _step_chapter(-1))
	_chapter_nav_row.add_child(ch_prev)

	_chapter_lbl = Label.new()
	_chapter_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chapter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chapter_lbl.add_theme_font_size_override("font_size", 15)
	_chapter_nav_row.add_child(_chapter_lbl)

	var ch_next := Button.new()
	ch_next.text = ">"
	ch_next.custom_minimum_size = Vector2(44.0, 34.0)
	ch_next.pressed.connect(func() -> void: _step_chapter(1))
	_chapter_nav_row.add_child(ch_next)

	_stage_scroll = ScrollContainer.new()
	_stage_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(_stage_scroll)

	_stage_list_box = VBoxContainer.new()
	_stage_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_list_box.add_theme_constant_override("separation", 6)
	_stage_scroll.add_child(_stage_list_box)

	_mode_info_lbl = Label.new()
	_mode_info_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mode_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_info_lbl.add_theme_font_size_override("font_size", 15)
	_mode_info_lbl.visible = false
	right_vb.add_child(_mode_info_lbl)

	_play_btn = Button.new()
	_play_btn.text = "PLAY STAGE"
	_play_btn.custom_minimum_size = Vector2(0.0, 56.0)
	_play_btn.add_theme_font_size_override("font_size", 21)
	_play_btn.modulate = Color(1.0, 0.45, 0.35, 1.0)
	_play_btn.pressed.connect(_on_play_pressed)
	right_vb.add_child(_play_btn)


func _refresh_all() -> void:
	_coins_lbl.text = "Coins: %d" % SaveData.coins
	_gems_lbl.text = "Gems: %d" % SaveData.gems
	_power_lbl.text = "Power: %d" % SaveData.get_team_power()

	var p1_id: String = str(SaveData.team[0]) if SaveData.team.size() >= 1 else ""
	var p2_id: String = str(SaveData.team[1]) if SaveData.team.size() >= 2 else ""
	var p1_name: String = str(GameData.get_hero(p1_id).get("en_name", p1_id))
	var p2_name: String = str(GameData.get_hero(p2_id).get("en_name", p2_id))
	_team_lbl.text = "Team: 1P %s | 2P %s" % [p1_name, p2_name]
	_mute_btn.text = "Audio: OFF" if AudioManager.muted else "Audio: ON"

	_rebuild_hero_grid()
	_refresh_hero_detail()
	_refresh_center_tabs()
	_refresh_right_panel()


func _refresh_center_tabs() -> void:
	_tab_stats_box.visible = (_center_tab == 0)
	_tab_gear_box.visible = (_center_tab == 1)
	_tab_runes_box.visible = (_center_tab == 2)


func _rebuild_hero_grid() -> void:
	for c in _hero_grid.get_children():
		c.queue_free()

	for raw_id in GameData.get_hero_ids():
		var hid: String = str(raw_id)
		var info: Dictionary = GameData.get_hero(hid)
		var owned: bool = SaveData.is_hero_owned(hid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(102.0, 88.0)
		var tag: String = ""
		if SaveData.team.size() >= 1 and str(SaveData.team[0]) == hid:
			tag = " [1P]"
		elif SaveData.team.size() >= 2 and str(SaveData.team[1]) == hid:
			tag = " [2P]"
		elif not owned:
			tag = " [LOCK]"

		btn.text = "%s%s" % [str(info.get("en_name", hid)), tag]
		btn.icon = GameData.get_texture(str(info.get("icon_path", "")))
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.expand_icon = true
		if hid == _selected_hero_id:
			btn.modulate = Color(1.15, 0.92, 0.5, 1.0)
		elif not owned:
			btn.modulate = Color(0.55, 0.55, 0.62, 0.9)
		btn.pressed.connect(func() -> void:
			_selected_hero_id = hid
			_refresh_all()
		)
		_hero_grid.add_child(btn)


func _refresh_hero_detail() -> void:
	var info: Dictionary = GameData.get_hero(_selected_hero_id)
	var st: Dictionary = SaveData.get_hero_state(_selected_hero_id)
	var stats: Dictionary = SaveData.get_hero_stats(_selected_hero_id)
	var owned: bool = bool(st.get("owned", false))
	var lv: int = int(stats.get("lv", 1))
	var star: int = int(stats.get("star", 1))
	var active_sets: Array = stats.get("active_sets", [])
	var active_skin: String = SaveData.get_equipped_skin(_selected_hero_id)

	_hero_title_lbl.text = "%s (%d*) — Lv.%d [%s]" % [str(info.get("en_name", _selected_hero_id)), star, lv, active_skin]
	_hero_stats_lbl.text = "ATK: %d  DEF: %d  HP: %d  Crit: %d%%  Power: %d" % [
		int(round(float(stats.get("atk", 0.0)))),
		int(round(float(stats.get("def", 0.0)))),
		int(round(float(stats.get("hp", 0.0)))),
		int(round(float(stats.get("crit", 0.16)) * 100.0)),
		int(stats.get("power", 0)),
	]
	_hero_desc_lbl.text = str(info.get("desc_en", "")) + ((" | Sets: " + ", ".join(active_sets)) if not active_sets.is_empty() else "")

	_btn_unlock.visible = not owned
	_btn_unlock.text = "Unlock (%d)" % SaveData.get_unlock_cost(_selected_hero_id)
	_btn_unlock.disabled = SaveData.coins < SaveData.get_unlock_cost(_selected_hero_id)

	_btn_level_up.visible = owned
	var lv_cost: int = SaveData.get_level_up_cost(_selected_hero_id)
	_btn_level_up.text = "Lv Up (%d)" % lv_cost
	_btn_level_up.disabled = not owned or SaveData.coins < lv_cost
	_btn_set_main.disabled = not owned
	_btn_set_partner.disabled = not owned

	var skills: Dictionary = st.get("skills", {})
	for slot in ["Q", "W", "E", "R"]:
		var sbtn: Button = _skill_up_btns.get(slot, null)
		if sbtn != null:
			var slv: int = int(skills.get(slot, 1))
			var scost: int = SaveData.get_skill_upgrade_cost(_selected_hero_id, slot)
			sbtn.text = "%s Lv.%d (+%d)" % [slot, slv, scost]
			sbtn.disabled = not owned or SaveData.coins < scost

	_refresh_gear_and_skins_tab(st)
	_refresh_runes_tab()

	if _preview_actor == null or not is_instance_valid(_preview_actor) or _preview_actor.actor_id != _selected_hero_id or _preview_actor.res_id != active_skin:
		for c in _preview_holder.get_children():
			c.queue_free()
		_preview_projs.clear()
		_preview_actor = FighterActor.new()
		_preview_actor.setup_hero(_selected_hero_id)
		_preview_actor.arena_left = -160.0
		_preview_actor.arena_right = 160.0
		_preview_actor.projectile_spawned.connect(func(p: ProjectileActor) -> void:
			_preview_holder.add_child(p)
			_preview_projs.append(p)
		)
		_preview_holder.add_child(_preview_actor)


func _refresh_gear_and_skins_tab(st: Dictionary) -> void:
	for c in _skins_row.get_children():
		c.queue_free()
	var current_skin: String = SaveData.get_equipped_skin(_selected_hero_id)
	for raw_sk in GameData.get_hero_skins(_selected_hero_id):
		if not (raw_sk is Dictionary):
			continue
		var sk: Dictionary = raw_sk
		var sk_id: String = str(sk.get("skin_id", ""))
		if not bool(sk.get("playable", false)):
			continue
		var is_owned: bool = SaveData.is_skin_owned(_selected_hero_id, sk_id)
		var sk_btn := Button.new()
		sk_btn.custom_minimum_size = Vector2(90.0, 32.0)
		if sk_id == current_skin:
			sk_btn.text = "[ON] %s" % str(sk.get("name", sk_id))
			sk_btn.modulate = Color(1.0, 0.9, 0.4, 1.0)
		elif is_owned:
			sk_btn.text = str(sk.get("name", sk_id))
		else:
			sk_btn.text = "%s (%dG)" % [str(sk.get("name", sk_id)), int(sk.get("price", 100))]
		sk_btn.pressed.connect(func() -> void:
			if is_owned:
				SaveData.equip_skin(_selected_hero_id, sk_id)
			else:
				SaveData.unlock_skin(_selected_hero_id, sk_id)
		)
		_skins_row.add_child(sk_btn)

	var eqs: Array = st.get("equips", ["", "", "", "", "", ""])
	var slot_names: Array[String] = ["Wpn", "Arm1", "Arm2", "Arm3", "Acc1", "Acc2"]
	var parts: PackedStringArray = PackedStringArray()
	for i in range(6):
		var uid: String = str(eqs[i]) if i < eqs.size() else ""
		if uid.is_empty():
			parts.append("%s: -" % slot_names[i])
		else:
			var inv: Dictionary = SaveData.get_inventory_item(uid)
			var einfo: Dictionary = GameData.get_equipment(str(inv.get("id", "")))
			parts.append("%s: %s+%d" % [slot_names[i], str(einfo.get("name", uid)), int(inv.get("lv", 1))])
			if _selected_equip_uid.is_empty():
				_selected_equip_uid = uid
	_equip_summary_lbl.text = " | ".join(parts)

	var sel_cost: int = SaveData.get_enhance_cost(_selected_equip_uid)
	_btn_enhance_sel.text = ("Enhance (+%d)" % sel_cost) if sel_cost > 0 else "Enhance +1"
	_btn_enhance_sel.disabled = sel_cost <= 0 or SaveData.coins < sel_cost

	for c in _equip_inv_box.get_children():
		c.queue_free()
	var shown: int = 0
	for raw_entry in SaveData.inventory:
		if not (raw_entry is Dictionary):
			continue
		var entry: Dictionary = raw_entry
		var uid: String = str(entry.get("uid", ""))
		var einfo: Dictionary = GameData.get_equipment(str(entry.get("id", "")))
		if einfo.is_empty():
			continue
		var stype: int = int(einfo.get("slot_type", 1))
		var ebtn := Button.new()
		ebtn.custom_minimum_size = Vector2(0.0, 30.0)
		ebtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var is_eq: bool = uid in eqs
		ebtn.text = " %s %s Lv.%d (ATK+%d DEF+%d HP+%d)" % [
			"[EQ]" if is_eq else "[INV]",
			str(einfo.get("name", uid)),
			int(entry.get("lv", 1)),
			int(einfo.get("atk", 0)),
			int(einfo.get("def", 0)),
			int(einfo.get("hp", 0)),
		]
		if uid == _selected_equip_uid:
			ebtn.modulate = Color(1.0, 0.9, 0.45, 1.0)
		ebtn.pressed.connect(func() -> void:
			_selected_equip_uid = uid
			var target_slot: int = 0 if stype == 1 else (1 if stype == 2 else 4)
			SaveData.equip_item(_selected_hero_id, target_slot, uid)
		)
		_equip_inv_box.add_child(ebtn)
		shown += 1
		if shown >= 24:
			break


func _refresh_runes_tab() -> void:
	for c in _runes_list_box.get_children():
		c.queue_free()
	var rn_b: Dictionary = SaveData.get_account_rune_bonuses()
	var sum_lbl := Label.new()
	sum_lbl.text = "Total Rune Bonus: ATK+%d DEF+%d HP+%d Crit+%d%%" % [
		int(round(float(rn_b.get("atk", 0.0)))),
		int(round(float(rn_b.get("def", 0.0)))),
		int(round(float(rn_b.get("hp", 0.0)))),
		int(round(float(rn_b.get("crit", 0.0)) * 100.0)),
	]
	sum_lbl.add_theme_font_size_override("font_size", 13)
	_runes_list_box.add_child(sum_lbl)

	for slot_num in range(1, 7):
		var slot_key: String = str(slot_num)
		var rbtn := Button.new()
		rbtn.custom_minimum_size = Vector2(0.0, 34.0)
		rbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var cost: int = SaveData.get_rune_cost(slot_key)
		if SaveData.equipped_runes.has(slot_key):
			var ren: Dictionary = SaveData.equipped_runes[slot_key]
			rbtn.text = " Slot %s: Rune #%s Lv.%d -> Upgrade (%d Coins)" % [slot_key, str(ren.get("id", "")), int(ren.get("lv", 1)), cost]
		else:
			rbtn.text = " Slot %s: Empty -> Unlock Shared Rune (%d Coins)" % [slot_key, cost]
		rbtn.disabled = SaveData.coins < cost
		rbtn.pressed.connect(func() -> void:
			SaveData.equip_or_upgrade_rune(slot_key)
		)
		_runes_list_box.add_child(rbtn)


func _step_chapter(delta_idx: int) -> void:
	if _chapters.is_empty():
		return
	_selected_chapter_idx = posmod(_selected_chapter_idx + delta_idx, _chapters.size())
	_refresh_right_panel()


func _refresh_right_panel() -> void:
	var is_camp: bool = (_mode_tab == "campaign")
	_chapter_nav_row.visible = is_camp
	_stage_scroll.visible = is_camp
	_mode_info_lbl.visible = not is_camp
	SaveData.battle_mode = _mode_tab

	if is_camp:
		_refresh_chapters()
	elif _mode_tab == "endless":
		_mode_info_lbl.text = "ROGUELITE ENDLESS TOWER\n\nBattle escalating waves of monsters and bosses.\nPick 1 of 3 Shadow Blessings between every floor!\n\nPersonal Best Floor: %d\nControls: Shift = Dodge | K = Jump | F = Partner Assist" % SaveData.best_endless_floor
		_play_btn.text = "PLAY ENDLESS TOWER"
	elif _mode_tab == "boss_rush":
		_mode_info_lbl.text = "BOSS RUSH GAUNTLET (5 BOSSES)\n\nFight 5 consecutive telegraphed Bosses.\nWatch Crimson attack rings, trigger Perfect Dodge, and break Gold Armor for 1.5x burst damage!\n\nBest Cleared: %d / 5" % SaveData.boss_rush_best
		_play_btn.text = "PLAY BOSS RUSH"
	else:
		_mode_info_lbl.text = "OFFLINE WORLD BOSS\n\nSolo the towering World Boss offline — zero lag, zero stamina walls.\nGuaranteed equipment & high-tier coin/gem drop on slay!\n\nTotal World Bosses Slain: %d" % SaveData.world_boss_kills
		_play_btn.text = "CHALLENGE WORLD BOSS"


func _refresh_chapters() -> void:
	for c in _stage_list_box.get_children():
		c.queue_free()
	if _chapters.is_empty():
		return

	var ch: Dictionary = _chapters[_selected_chapter_idx]
	var num_id: int = int(ch.get("num_id", 1))
	var prefix: String = ""
	if num_id >= 1000 and num_id < 2000:
		prefix = "[Elite] "
	elif num_id >= 2000 and num_id < 3000:
		prefix = "[Endless] "
	elif num_id >= 3000 and num_id < 10000:
		prefix = "[Hero Trial] "
	elif num_id >= 10000:
		prefix = "[Challenge] "
	_chapter_lbl.text = "%s%s" % [prefix, str(ch.get("name", "Chapter"))]

	var m_ids: Array = ch.get("missions", [])
	for raw_mid in m_ids:
		var mid: String = str(raw_mid)
		var m: Dictionary = GameData.get_mission(mid)
		if m.is_empty():
			continue
		var cleared: bool = mid in SaveData.cleared_missions
		var reward: Dictionary = m.get("reward", {})
		var trigs: Array = m.get("triggers", [])
		var sbtn := Button.new()
		sbtn.custom_minimum_size = Vector2(0.0, 52.0)
		sbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sbtn.text = "  %s%s | Waves: %d | +%d Coins, +%d Gems" % [
			"[CLEAR] " if cleared else "",
			str(m.get("name", mid)),
			trigs.size(),
			int(reward.get("copper", 0)),
			int(reward.get("diamond", 0)),
		]
		if mid == SaveData.selected_mission:
			sbtn.modulate = Color(1.15, 0.9, 0.45, 1.0)
		sbtn.pressed.connect(func() -> void:
			SaveData.selected_mission = mid
			SaveData.save_game()
			_refresh_chapters()
		)
		_stage_list_box.add_child(sbtn)

	var sel_m: Dictionary = GameData.get_mission(SaveData.selected_mission)
	_play_btn.text = "PLAY: %s" % str(sel_m.get("name", SaveData.selected_mission))


func _on_toggle_mute() -> void:
	AudioManager.set_muted(not AudioManager.muted)
	_refresh_all()


func _on_play_pressed() -> void:
	SaveData.battle_mode = _mode_tab
	get_tree().change_scene_to_file("res://scenes/battle_scene.tscn")
