class_name SlashVFX
extends ColorRect

const SLASH_SHADER: Shader = preload("res://shaders/neon_slash_arc.gdshader")

var _duration: float = 0.22
var _elapsed: float = 0.0
var _active: bool = false
var _mat: ShaderMaterial


func _init() -> void:
	size = Vector2(240.0, 220.0)
	pivot_offset = size * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color(1.0, 1.0, 1.0, 1.0)
	_mat = ShaderMaterial.new()
	_mat.shader = SLASH_SHADER
	material = _mat


func play_slash(facing: float = 1.0, tint: Color = Color(0.11, 0.90, 1.0, 1.0), duration: float = 0.22) -> void:
	_duration = maxf(0.05, duration)
	_elapsed = 0.0
	_active = true
	if _mat != null:
		_mat.set_shader_parameter("facing", -1.0 if facing < 0.0 else 1.0)
		_mat.set_shader_parameter("edge_color", tint)
		_mat.set_shader_parameter("core_color", Color(
			clampf(tint.r * 0.35 + 0.65, 0.0, 1.0),
			clampf(tint.g * 0.35 + 0.65, 0.0, 1.0),
			clampf(tint.b * 0.35 + 0.65, 0.0, 1.0),
			1.0
		))
		_mat.set_shader_parameter("progress", 0.05)


func step(delta: float) -> bool:
	if not _active:
		return false
	_elapsed += maxf(0.0, delta)
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	if _mat != null:
		_mat.set_shader_parameter("progress", t)
	if t >= 1.0:
		_active = false
		return false
	return true


func _process(delta: float) -> void:
	if not _active:
		return
	if not step(delta):
		queue_free()
