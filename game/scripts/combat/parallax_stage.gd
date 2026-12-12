class_name ParallaxStage
extends Node2D

var _layer_nodes: Array[Dictionary] = []
var _cam_origin_x: float = 640.0
var _ground_y: float = 510.0


func build_stage(scene_id: String, ground_y: float, cam_origin_x: float = 640.0) -> float:
	for child in get_children():
		child.queue_free()
	_layer_nodes.clear()
	_ground_y = ground_y
	_cam_origin_x = cam_origin_x

	# Deep sky & solid floor silhouette so every stage matches original high-contrast look
	var sky_fill := ColorRect.new()
	sky_fill.color = Color(0.05, 0.05, 0.09, 1.0)
	sky_fill.position = Vector2(-2000.0, -900.0)
	sky_fill.size = Vector2(12000.0, 1400.0)
	sky_fill.z_index = -100
	add_child(sky_fill)

	var floor_fill := ColorRect.new()
	floor_fill.color = Color(0.02, 0.02, 0.03, 1.0)
	floor_fill.position = Vector2(-2000.0, _ground_y)
	floor_fill.size = Vector2(12000.0, 600.0)
	floor_fill.z_index = -8
	add_child(floor_fill)

	var scene_doc: Dictionary = GameData.get_scene_data(scene_id)
	var layers: Array = scene_doc.get("layers", [])
	var max_world_x: float = 3400.0

	for idx in range(layers.size()):
		var layer_data: Dictionary = layers[idx]
		var speed: float = float(layer_data.get("speed", 1.0))
		var lzd: int = int(layer_data.get("lzd", 0))
		var pieces: Array = layer_data.get("pieces", [])
		if pieces.is_empty():
			continue

		var layer_node := Node2D.new()
		layer_node.name = str(layer_data.get("name", "layer_%d" % idx))
		layer_node.z_index = -60 + (10 - clampi(lzd, 0, 10)) * 5
		if speed >= 0.99:
			layer_node.z_index = -10
		layer_node.position = Vector2(0.0, _ground_y - 110.0)
		add_child(layer_node)

		for p in pieces:
			if not (p is Dictionary):
				continue
			var pdict: Dictionary = p
			var tex_path: String = str(pdict.get("texture", ""))
			var tex: Texture2D = GameData.get_texture(tex_path)
			if tex == null:
				continue
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.centered = true
			var px: float = float(pdict.get("x", 0.0))
			var py: float = float(pdict.get("y", 0.0))
			var sx: float = float(pdict.get("sx", 1.0))
			var sy: float = float(pdict.get("sy", 1.0))
			sp.position = Vector2(px, py)
			sp.scale = Vector2(sx, sy)
			sp.rotation_degrees = float(pdict.get("ro", 0.0))
			sp.z_index = int(pdict.get("zd", 0))
			layer_node.add_child(sp)
			if speed >= 0.95:
				var half_w: float = tex.get_width() * absf(sx) * 0.5
				max_world_x = maxf(max_world_x, px + half_w - 80.0)

		_layer_nodes.append({"node": layer_node, "speed": speed})

	return max_world_x


func update_parallax(cam_x: float) -> void:
	for entry in _layer_nodes:
		var layer_node: Node2D = entry["node"]
		var speed: float = float(entry["speed"])
		layer_node.position.x = (cam_x - _cam_origin_x) * (1.0 - speed)
