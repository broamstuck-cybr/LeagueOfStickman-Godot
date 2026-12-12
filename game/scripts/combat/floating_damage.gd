class_name FloatingDamage
extends Node2D

var _label: Label
var _age: float = 0.0
var _vel_y: float = -75.0
var _vel_x: float = 0.0
var _duration: float = 0.72


func setup(amount: float, is_crit: bool, is_player_hit: bool) -> void:
	_label = Label.new()
	var dmg_int: int = maxi(1, int(round(amount)))
	_label.text = ("%d!" % dmg_int) if is_crit else str(dmg_int)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 32 if is_crit else 24)
	if is_player_hit:
		_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25, 1.0))
	elif is_crit:
		_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.15, 1.0))
	else:
		_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.2, 1.0))
	_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_label.add_theme_constant_override("outline_size", 5)
	_label.position = Vector2(-50.0, -20.0)
	_label.size = Vector2(100.0, 40.0)
	add_child(_label)
	_vel_x = randf_range(-24.0, 24.0)
	scale = Vector2(1.3, 1.3) if is_crit else Vector2.ONE
	z_index = 40


func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	position.x += _vel_x * delta
	position.y += _vel_y * delta
	_vel_y += 120.0 * delta
	var alpha: float = clampf(1.0 - (_age / _duration) * (_age / _duration), 0.0, 1.0)
	modulate.a = alpha
