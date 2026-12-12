class_name BattleHUD
extends CanvasLayer

signal move_input_changed(dir_x: float)
signal attack_pressed
signal skill_pressed(slot: String)
signal swap_pressed
signal dodge_pressed
signal jump_pressed
signal assist_pressed
signal perk_selected(perk_id: String)
signal pause_pressed
signal resume_pressed
signal replay_pressed
signal next_stage_pressed
signal menu_pressed

var _hero_icon: TextureRect
var _hero_name_lbl: Label
var _hero_hp_bar: ProgressBar
var _hero_hp_lbl: Label
var _partner_icon: TextureRect
var _partner_hp_bar: ProgressBar
var _combo_lbl: Label

var _stage_lbl: Label
var _wave_lbl: Label
var _boss_panel: PanelContainer
var _boss_name_lbl: Label
var _boss_hp_bar: ProgressBar
var _boss_armor_bar: ProgressBar
var _boss_state_lbl: Label
var _go_lbl: Label
var _callout_lbl: Label
var _callout_timer: float = 0.0

var _skill_btns: Dictionary = {}
var _skill_cd_lbls: Dictionary = {}
var _assist_btn: Button
var _dodge_btn: Button
var _left_held: bool = false
var _right_held: bool = false

var _perk_root: Control
var _perk_cards_box: HBoxContainer

var _overlay_root: Control
var _overlay_title: Label
var _overlay_sub: Label
var _btn_resume: Button
var _btn_next: Button


func _ready() -> void:
	_build_ui()


func _process(delta: float) -> void:
	if _callout_timer > 0.0:
		_callout_timer -= delta
		if _callout_timer <= 0.0:
			_callout_lbl.visible = false


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left: Player & Partner status
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(16.0, 14.0)
	tl_panel.custom_minimum_size = Vector2(330.0, 84.0)
	root.add_child(tl_panel)

	var tl_hbox := HBoxContainer.new()
	tl_hbox.add_theme_constant_override("separation", 10)
	tl_panel.add_child(tl_hbox)

	_hero_icon = TextureRect.new()
	_hero_icon.custom_minimum_size = Vector2(68.0, 68.0)
	_hero_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tl_hbox.add_child(_hero_icon)

	var bars_vbox := VBoxContainer.new()
	bars_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_vbox.add_theme_constant_override("separation", 4)
	tl_hbox.add_child(bars_vbox)

	_hero_name_lbl = Label.new()
	_hero_name_lbl.text = "Rose Lv.1"
	_hero_name_lbl.add_theme_font_size_override("font_size", 16)
	bars_vbox.add_child(_hero_name_lbl)

	_hero_hp_bar = ProgressBar.new()
	_hero_hp_bar.custom_minimum_size = Vector2(210.0, 18.0)
	_hero_hp_bar.show_percentage = false
	_hero_hp_bar.modulate = Color(0.25, 0.95, 0.35, 1.0)
	bars_vbox.add_child(_hero_hp_bar)

	_hero_hp_lbl = Label.new()
	_hero_hp_lbl.text = "500 / 500"
	_hero_hp_lbl.add_theme_font_size_override("font_size", 13)
	bars_vbox.add_child(_hero_hp_lbl)

	var partner_row := HBoxContainer.new()
	partner_row.add_theme_constant_override("separation", 6)
	bars_vbox.add_child(partner_row)

	_partner_icon = TextureRect.new()
	_partner_icon.custom_minimum_size = Vector2(26.0, 26.0)
	_partner_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_partner_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	partner_row.add_child(_partner_icon)

	_partner_hp_bar = ProgressBar.new()
	_partner_hp_bar.custom_minimum_size = Vector2(170.0, 10.0)
	_partner_hp_bar.show_percentage = false
	_partner_hp_bar.modulate = Color(0.2, 0.78, 0.95, 1.0)
	partner_row.add_child(_partner_hp_bar)

	_combo_lbl = Label.new()
	_combo_lbl.position = Vector2(24.0, 118.0)
	_combo_lbl.text = ""
	_combo_lbl.add_theme_font_size_override("font_size", 28)
	_combo_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.15, 1.0))
	_combo_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_combo_lbl.add_theme_constant_override("outline_size", 5)
	_combo_lbl.visible = false
	root.add_child(_combo_lbl)

	# Top-center: Stage, Wave, Boss HP & Armor, Callout
	var tc_vbox := VBoxContainer.new()
	tc_vbox.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tc_vbox.offset_top = 12.0
	tc_vbox.offset_bottom = 175.0
	tc_vbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	tc_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tc_vbox)

	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 18)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc_vbox.add_child(top_bar)

	_stage_lbl = Label.new()
	_stage_lbl.text = "Stage 1"
	_stage_lbl.add_theme_font_size_override("font_size", 18)
	top_bar.add_child(_stage_lbl)

	var pause_btn := Button.new()
	pause_btn.text = "||"
	pause_btn.custom_minimum_size = Vector2(46.0, 42.0)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	top_bar.add_child(pause_btn)

	_wave_lbl = Label.new()
	_wave_lbl.text = "Wave 1/2"
	_wave_lbl.add_theme_font_size_override("font_size", 18)
	top_bar.add_child(_wave_lbl)

	_boss_panel = PanelContainer.new()
	_boss_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_boss_panel.custom_minimum_size = Vector2(430.0, 58.0)
	_boss_panel.visible = false
	tc_vbox.add_child(_boss_panel)

	var boss_vb := VBoxContainer.new()
	boss_vb.add_theme_constant_override("separation", 2)
	_boss_panel.add_child(boss_vb)

	var boss_hdr := HBoxContainer.new()
	boss_hdr.add_theme_constant_override("separation", 10)
	boss_vb.add_child(boss_hdr)

	_boss_name_lbl = Label.new()
	_boss_name_lbl.text = "BOSS"
	_boss_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_name_lbl.add_theme_font_size_override("font_size", 14)
	boss_hdr.add_child(_boss_name_lbl)

	_boss_state_lbl = Label.new()
	_boss_state_lbl.text = "ARMOR"
	_boss_state_lbl.add_theme_font_size_override("font_size", 13)
	_boss_state_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25, 1.0))
	boss_hdr.add_child(_boss_state_lbl)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.custom_minimum_size = Vector2(410.0, 14.0)
	_boss_hp_bar.show_percentage = false
	_boss_hp_bar.modulate = Color(0.95, 0.2, 0.2, 1.0)
	boss_vb.add_child(_boss_hp_bar)

	_boss_armor_bar = ProgressBar.new()
	_boss_armor_bar.custom_minimum_size = Vector2(410.0, 7.0)
	_boss_armor_bar.show_percentage = false
	_boss_armor_bar.modulate = Color(0.96, 0.78, 0.18, 1.0)
	boss_vb.add_child(_boss_armor_bar)

	_callout_lbl = Label.new()
	_callout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout_lbl.add_theme_font_size_override("font_size", 24)
	_callout_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0, 1.0))
	_callout_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_callout_lbl.add_theme_constant_override("outline_size", 5)
	_callout_lbl.visible = false
	tc_vbox.add_child(_callout_lbl)

	_go_lbl = Label.new()
	_go_lbl.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_go_lbl.position = Vector2(-180.0, -40.0)
	_go_lbl.text = "GO >>"
	_go_lbl.add_theme_font_size_override("font_size", 36)
	_go_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2, 1.0))
	_go_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_go_lbl.add_theme_constant_override("outline_size", 6)
	_go_lbl.visible = false
	root.add_child(_go_lbl)

	# Bottom-left: Move Left / Move Right + Swap Hero + Partner Assist
	var swap_btn := Button.new()
	swap_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	swap_btn.position = Vector2(24.0, -206.0)
	swap_btn.size = Vector2(106.0, 48.0)
	swap_btn.text = "SWAP [Tab]"
	swap_btn.pressed.connect(func() -> void: swap_pressed.emit())
	root.add_child(swap_btn)

	_assist_btn = Button.new()
	_assist_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_assist_btn.position = Vector2(142.0, -206.0)
	_assist_btn.size = Vector2(114.0, 48.0)
	_assist_btn.text = "ASSIST [F]"
	_assist_btn.pressed.connect(func() -> void: assist_pressed.emit())
	root.add_child(_assist_btn)

	var left_btn := _make_dir_button("<  [A]", Vector2(24.0, -138.0), Vector2(106.0, 106.0), true)
	root.add_child(left_btn)
	var right_btn := _make_dir_button("[D]  >", Vector2(146.0, -138.0), Vector2(106.0, 106.0), false)
	root.add_child(right_btn)

	# Bottom-right: Attack + Q/W/E/R + Dodge & Jump
	var atk_btn := Button.new()
	atk_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	atk_btn.position = Vector2(-146.0, -148.0)
	atk_btn.size = Vector2(120.0, 120.0)
	atk_btn.text = "ATK [J]"
	var atk_tex: Texture2D = GameData.get_texture("res://assets/new_ui/common_res/ui_icon_gongji_1.png")
	if atk_tex != null:
		atk_btn.icon = atk_tex
		atk_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		atk_btn.expand_icon = true
		atk_btn.text = ""
	atk_btn.pressed.connect(func() -> void: attack_pressed.emit())
	root.add_child(atk_btn)

	_dodge_btn = Button.new()
	_dodge_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_dodge_btn.position = Vector2(-378.0, -104.0)
	_dodge_btn.size = Vector2(84.0, 68.0)
	_dodge_btn.text = "DODGE"
	_dodge_btn.pressed.connect(func() -> void: dodge_pressed.emit())
	root.add_child(_dodge_btn)

	var jump_btn := Button.new()
	jump_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump_btn.position = Vector2(-378.0, -184.0)
	jump_btn.size = Vector2(84.0, 68.0)
	jump_btn.text = "JUMP [K]"
	jump_btn.pressed.connect(func() -> void: jump_pressed.emit())
	root.add_child(jump_btn)

	var arc_offsets: Dictionary = {
		"Q": Vector2(-282.0, -104.0),
		"W": Vector2(-258.0, -196.0),
		"E": Vector2(-190.0, -262.0),
		"R": Vector2(-102.0, -280.0),
	}
	for slot in ["Q", "W", "E", "R"]:
		var off: Vector2 = arc_offsets[slot]
		var sbtn := Button.new()
		sbtn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		sbtn.position = off
		sbtn.size = Vector2(78.0, 78.0)
		sbtn.text = slot
		sbtn.expand_icon = true
		sbtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sbtn.pressed.connect(func() -> void: skill_pressed.emit(slot))
		root.add_child(sbtn)
		_skill_btns[slot] = sbtn

		var cdl := Label.new()
		cdl.set_anchors_preset(Control.PRESET_FULL_RECT)
		cdl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cdl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cdl.add_theme_font_size_override("font_size", 20)
		cdl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.25, 1.0))
		cdl.add_theme_color_override("font_outline_color", Color.BLACK)
		cdl.add_theme_constant_override("outline_size", 4)
		cdl.text = slot
		sbtn.add_child(cdl)
		_skill_cd_lbls[slot] = cdl

	# Roguelite 3-Card Perk Picker Overlay
	_perk_root = Control.new()
	_perk_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_perk_root.visible = false
	root.add_child(_perk_root)

	var perk_dim := ColorRect.new()
	perk_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	perk_dim.color = Color(0.0, 0.0, 0.0, 0.72)
	_perk_root.add_child(perk_dim)

	var perk_panel := PanelContainer.new()
	perk_panel.set_anchors_preset(Control.PRESET_CENTER)
	perk_panel.position = Vector2(-360.0, -165.0)
	perk_panel.custom_minimum_size = Vector2(720.0, 330.0)
	_perk_root.add_child(perk_panel)

	var perk_vb := VBoxContainer.new()
	perk_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	perk_vb.add_theme_constant_override("separation", 16)
	perk_panel.add_child(perk_vb)

	var perk_hdr := Label.new()
	perk_hdr.text = "CHOOSE 1 SHADOW BLESSING"
	perk_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	perk_hdr.add_theme_font_size_override("font_size", 24)
	perk_hdr.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25, 1.0))
	perk_vb.add_child(perk_hdr)

	_perk_cards_box = HBoxContainer.new()
	_perk_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_perk_cards_box.add_theme_constant_override("separation", 14)
	perk_vb.add_child(_perk_cards_box)

	# Modal overlay (Pause / Victory / Defeat)
	_overlay_root = Control.new()
	_overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_root.visible = false
	_overlay_root.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(_overlay_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	_overlay_root.add_child(dim)

	var modal := PanelContainer.new()
	modal.set_anchors_preset(Control.PRESET_CENTER)
	modal.position = Vector2(-210.0, -150.0)
	modal.custom_minimum_size = Vector2(420.0, 290.0)
	_overlay_root.add_child(modal)

	var mvb := VBoxContainer.new()
	mvb.alignment = BoxContainer.ALIGNMENT_CENTER
	mvb.add_theme_constant_override("separation", 14)
	modal.add_child(mvb)

	_overlay_title = Label.new()
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_title.add_theme_font_size_override("font_size", 32)
	mvb.add_child(_overlay_title)

	_overlay_sub = Label.new()
	_overlay_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_sub.add_theme_font_size_override("font_size", 17)
	mvb.add_child(_overlay_sub)

	_btn_resume = Button.new()
	_btn_resume.text = "Resume"
	_btn_resume.custom_minimum_size = Vector2(220.0, 42.0)
	_btn_resume.pressed.connect(func() -> void: resume_pressed.emit())
	mvb.add_child(_btn_resume)

	_btn_next = Button.new()
	_btn_next.text = "Next Stage"
	_btn_next.custom_minimum_size = Vector2(220.0, 42.0)
	_btn_next.pressed.connect(func() -> void: next_stage_pressed.emit())
	mvb.add_child(_btn_next)

	var btn_replay := Button.new()
	btn_replay.text = "Replay"
	btn_replay.custom_minimum_size = Vector2(220.0, 42.0)
	btn_replay.pressed.connect(func() -> void: replay_pressed.emit())
	mvb.add_child(btn_replay)

	var btn_menu := Button.new()
	btn_menu.text = "Return to Town"
	btn_menu.custom_minimum_size = Vector2(220.0, 42.0)
	btn_menu.pressed.connect(func() -> void: menu_pressed.emit())
	mvb.add_child(btn_menu)


func _make_dir_button(label_txt: String, offset: Vector2, sz: Vector2, is_left: bool) -> Button:
	var btn := Button.new()
	btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn.position = offset
	btn.size = sz
	btn.text = label_txt
	btn.button_down.connect(func() -> void:
		if is_left:
			_left_held = true
		else:
			_right_held = true
		_emit_touch_dir()
	)
	btn.button_up.connect(func() -> void:
		if is_left:
			_left_held = false
		else:
			_right_held = false
		_emit_touch_dir()
	)
	return btn


func _emit_touch_dir() -> void:
	var d: float = 0.0
	if _left_held:
		d -= 1.0
	if _right_held:
		d += 1.0
	move_input_changed.emit(d)


func set_hero_display(hero_id: String, hero_lv: int, hp: float, max_hp: float, partner_id: String, partner_hp: float, partner_max_hp: float) -> void:
	var info: Dictionary = GameData.get_hero(hero_id)
	_hero_name_lbl.text = "%s  Lv.%d" % [str(info.get("en_name", hero_id)), hero_lv]
	_hero_icon.texture = GameData.get_texture(str(info.get("icon_path", "")))
	_hero_hp_bar.max_value = maxf(1.0, max_hp)
	_hero_hp_bar.value = clampf(hp, 0.0, max_hp)
	_hero_hp_lbl.text = "%d / %d" % [int(ceil(hp)), int(ceil(max_hp))]

	var skill_icons: Dictionary = info.get("skill_icons", {})
	for slot in ["Q", "W", "E", "R"]:
		var btn: Button = _skill_btns.get(slot, null)
		if btn != null:
			var tex: Texture2D = GameData.get_texture(str(skill_icons.get(slot, "")))
			btn.icon = tex
			btn.text = "" if tex != null else slot

	if not partner_id.is_empty():
		var pinfo: Dictionary = GameData.get_hero(partner_id)
		_partner_icon.texture = GameData.get_texture(str(pinfo.get("icon_path", "")))
		_partner_hp_bar.max_value = maxf(1.0, partner_max_hp)
		_partner_hp_bar.value = clampf(partner_hp, 0.0, partner_max_hp)
		_partner_icon.visible = true
		_partner_hp_bar.visible = true
	else:
		_partner_icon.visible = false
		_partner_hp_bar.visible = false


func update_skill_cooldowns(cooldowns: Dictionary, assist_cd: float = 0.0, dodge_cd: float = 0.0) -> void:
	for slot in ["Q", "W", "E", "R"]:
		var rem: float = float(cooldowns.get(slot, 0.0))
		var lbl: Label = _skill_cd_lbls.get(slot, null)
		var btn: Button = _skill_btns.get(slot, null)
		if lbl != null:
			lbl.text = ("%.1f" % rem) if rem > 0.05 else slot
		if btn != null:
			btn.modulate = Color(0.5, 0.5, 0.5, 0.9) if rem > 0.05 else Color.WHITE
	if _assist_btn != null:
		_assist_btn.text = ("ASSIST %.1f" % assist_cd) if assist_cd > 0.05 else "ASSIST [F]"
		_assist_btn.modulate = Color(0.55, 0.55, 0.6, 0.9) if assist_cd > 0.05 else Color.WHITE
	if _dodge_btn != null:
		_dodge_btn.modulate = Color(0.55, 0.55, 0.6, 0.9) if dodge_cd > 0.05 else Color.WHITE


func set_stage_info(stage_name: String, wave_idx: int, total_waves: int) -> void:
	_stage_lbl.text = stage_name
	_wave_lbl.text = "Wave %d / %d" % [wave_idx, maxi(1, total_waves)]


func set_combo(combo_count: int) -> void:
	if combo_count >= 2:
		_combo_lbl.text = "%d HITS" % combo_count
		_combo_lbl.visible = true
	else:
		_combo_lbl.visible = false


func set_boss_hp(boss_name: String, hp: float, max_hp: float, show: bool, armor: float = 0.0, max_armor: float = 0.0, staggered: bool = false, telegraphing: bool = false) -> void:
	_boss_panel.visible = show
	if show:
		_boss_name_lbl.text = boss_name
		_boss_hp_bar.max_value = maxf(1.0, max_hp)
		_boss_hp_bar.value = clampf(hp, 0.0, max_hp)
		_boss_armor_bar.visible = max_armor > 0.0
		_boss_armor_bar.max_value = maxf(1.0, max_armor)
		_boss_armor_bar.value = clampf(armor, 0.0, max_armor)
		if staggered:
			_boss_state_lbl.text = "STAGGERED 1.5x!"
			_boss_state_lbl.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5, 1.0))
		elif telegraphing:
			_boss_state_lbl.text = "! INCOMING !"
			_boss_state_lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25, 1.0))
		else:
			_boss_state_lbl.text = "ARMOR %d" % int(ceil(armor))
			_boss_state_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25, 1.0))


func show_callout(txt: String, col: Color = Color(0.45, 0.95, 1.0, 1.0)) -> void:
	_callout_lbl.text = txt
	_callout_lbl.add_theme_color_override("font_color", col)
	_callout_lbl.visible = true
	_callout_timer = 1.4


func show_perk_picker(cards: Array) -> void:
	for c in _perk_cards_box.get_children():
		c.queue_free()
	for raw_card in cards:
		if not (raw_card is Dictionary):
			continue
		var card: Dictionary = raw_card
		var pid: String = str(card.get("id", ""))
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(210.0, 190.0)
		btn.text = "%s\n\n%s" % [str(card.get("title", pid)), str(card.get("desc", ""))]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(func() -> void: perk_selected.emit(pid))
		_perk_cards_box.add_child(btn)
	_perk_root.visible = true


func hide_perk_picker() -> void:
	_perk_root.visible = false


func set_go_visible(show: bool) -> void:
	_go_lbl.visible = show


func show_modal(mode: String, sub_text: String, allow_next: bool = true) -> void:
	_overlay_root.visible = true
	_overlay_sub.text = sub_text
	if mode == "pause":
		_overlay_title.text = "PAUSED"
		_btn_resume.visible = true
		_btn_next.visible = false
	elif mode == "win":
		_overlay_title.text = "YOU WIN!"
		_btn_resume.visible = false
		_btn_next.visible = allow_next
	else:
		_overlay_title.text = "DEFEAT"
		_btn_resume.visible = false
		_btn_next.visible = false


func hide_modal() -> void:
	_overlay_root.visible = false
