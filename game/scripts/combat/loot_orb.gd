class_name LootOrb
extends Node2D

signal collected(orb: LootOrb)

var item_id: String = ""
var bonus_coins: int = 0
var quality: int = 1
var ground_y: float = 510.0
var picked: bool = false

var _vel_y: float = -260.0
var _vel_x: float = 0.0
var _age: float = 0.0
var _gem: Polygon2D


func _init() -> void:
	_gem = Polygon2D.new()
	_gem.polygon = PackedVector2Array([
		Vector2(0.0, -14.0),
		Vector2(11.0, 0.0),
		Vector2(0.0, 14.0),
		Vector2(-11.0, 0.0),
	])
	_gem.color = Color(0.3, 0.85, 1.0, 1.0)
	_gem.z_index = 4
	add_child(_gem)


func setup(p_item_id: String, p_coins: int, p_ground_y: float) -> void:
	item_id = p_item_id
	bonus_coins = p_coins
	ground_y = p_ground_y
	var info: Dictionary = GameData.get_equipment(item_id)
	quality = int(info.get("quality", 1))
	_vel_x = randf_range(-65.0, 65.0)
	_vel_y = randf_range(-290.0, -210.0)
	var col := Color(0.85, 0.88, 0.92, 1.0)
	if quality == 2:
		col = Color(0.28, 0.92, 0.42, 1.0)
	elif quality == 3:
		col = Color(0.26, 0.72, 1.0, 1.0)
	elif quality >= 4 and quality <= 5:
		col = Color(1.0, 0.78, 0.2, 1.0)
	elif quality >= 6:
		col = Color(1.0, 0.32, 0.25, 1.0)
	elif item_id.is_empty():
		col = Color(1.0, 0.88, 0.3, 1.0)
	_gem.color = col


func tick_orb(dt: float, player_pos: Vector2) -> void:
	if picked:
		return
	_age += dt
	if position.y < ground_y or _vel_y < 0.0:
		position.x += _vel_x * dt
		position.y += _vel_y * dt
		_vel_y += 980.0 * dt
		if position.y >= ground_y:
			position.y = ground_y
			_vel_y = 0.0
			_vel_x = 0.0

	_gem.position.y = -18.0 + sin(_age * 6.0) * 4.0
	var dx: float = player_pos.x - position.x
	var dist: float = absf(dx)
	if dist <= 130.0:
		var step: float = minf(dist, 460.0 * dt)
		position.x += signf(dx) * step
	if absf(player_pos.x - position.x) <= 40.0:
		force_collect()


func force_collect() -> void:
	if picked:
		return
	picked = true
	collected.emit(self)
	queue_free()
