class_name AtlasAnimator
extends Node2D

var _role_atlas: Dictionary = {}
var _effup_atlas: Dictionary = {}
var _effdown_atlas: Dictionary = {}

var _role_tex: Texture2D = null
var _effup_tex: Texture2D = null
var _effdown_tex: Texture2D = null

var eff_down_sprite: Sprite2D
var role_sprite: Sprite2D
var eff_up_sprite: Sprite2D


func _init() -> void:
	eff_down_sprite = Sprite2D.new()
	eff_down_sprite.name = "EffDown"
	eff_down_sprite.z_index = -1
	eff_down_sprite.centered = true
	eff_down_sprite.visible = false
	add_child(eff_down_sprite)

	role_sprite = Sprite2D.new()
	role_sprite.name = "Role"
	role_sprite.z_index = 0
	role_sprite.centered = true
	role_sprite.visible = false
	add_child(role_sprite)

	eff_up_sprite = Sprite2D.new()
	eff_up_sprite.name = "EffUp"
	eff_up_sprite.z_index = 2
	eff_up_sprite.centered = true
	eff_up_sprite.visible = false
	add_child(eff_up_sprite)


func setup(atlas_prefix: String) -> void:
	_role_atlas = GameData.get_atlas("%s_role" % atlas_prefix)
	_effup_atlas = GameData.get_atlas("%s_effup" % atlas_prefix)
	_effdown_atlas = GameData.get_atlas("%s_effdown" % atlas_prefix)

	_role_tex = GameData.get_texture(str(_role_atlas.get("texture", "")))
	_effup_tex = GameData.get_texture(str(_effup_atlas.get("texture", "")))
	_effdown_tex = GameData.get_texture(str(_effdown_atlas.get("texture", "")))

	role_sprite.texture = _role_tex
	eff_up_sprite.texture = _effup_tex
	eff_down_sprite.texture = _effdown_tex


func show_frame(fn: String) -> void:
	_apply_layer(role_sprite, _role_tex, _role_atlas, fn)
	_apply_layer(eff_up_sprite, _effup_tex, _effup_atlas, fn)
	_apply_layer(eff_down_sprite, _effdown_tex, _effdown_atlas, fn)


func _apply_layer(sprite: Sprite2D, tex: Texture2D, atlas: Dictionary, fn: String) -> void:
	if tex == null or atlas.is_empty():
		sprite.visible = false
		return
	var frames: Variant = atlas.get("frames", {})
	if not (frames is Dictionary):
		sprite.visible = false
		return
	var frame_info: Variant = (frames as Dictionary).get(fn, null)
	if not (frame_info is Dictionary):
		sprite.visible = false
		return
	var fdict: Dictionary = frame_info
	var reg: Array = fdict.get("region", [])
	var off: Array = fdict.get("offset", [0.0, 0.0])
	if reg.size() < 4:
		sprite.visible = false
		return
	sprite.texture = tex
	sprite.region_enabled = true
	sprite.region_rect = Rect2(float(reg[0]), float(reg[1]), float(reg[2]), float(reg[3]))
	sprite.position = Vector2(float(off[0]), float(off[1])) if off.size() >= 2 else Vector2.ZERO
	sprite.rotation = -PI * 0.5 if bool(fdict.get("rotated", false)) else 0.0
	sprite.visible = true


func set_hit_flash(active: bool) -> void:
	modulate = Color(2.4, 2.4, 2.4, 1.0) if active else Color.WHITE
