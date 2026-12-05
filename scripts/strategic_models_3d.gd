extends SubViewport

const Models = preload("res://scripts/unit_models_3d.gd")
const Divisions = preload("res://scripts/campaign_divisions.gd")
const SOURCE_PAINT = preload("res://shaders/unit_vehicle_surface.gdshader")
const EQUIPMENT_PAINT = preload("res://shaders/unit_equipment.gdshader")
const MAP_PAINT = preload("res://shaders/strategic_model_paint.gdshader")
const CAMERA_PITCH := PI / 5.0
const WORLD_PER_PIXEL := 0.045

var _factory := Models.new()
var _pieces := Node3D.new()
var _camera := Camera3D.new()
var _models : Dictionary = {}
var _turns : Dictionary = {}
var _bounds : Dictionary = {}
var _paints : Dictionary = {}


func _ready() -> void:
	own_world_3d = true
	transparent_bg = true
	handle_input_locally = false
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	positional_shadow_atlas_size = 0
	msaa_3d = Viewport.MSAA_DISABLED if OS.has_feature("web") else Viewport.MSAA_2X
	_pieces.name = "Pieces"
	add_child(_pieces)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e5ebed")
	environment.ambient_light_energy = 0.80
	_camera.environment = environment
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position = Vector3(0, sin(CAMERA_PITCH), cos(CAMERA_PITCH)) * 160.0
	_camera.rotation.x = -CAMERA_PITCH
	_camera.far = 360.0
	add_child(_camera)
	_camera.current = true
	_add_light(Vector3(-48, -36, 0), Color("fff3d3"), 1.65)
	_add_light(Vector3(-30, 142, 0), Color("d6edff"), 0.58)


func _add_light(angles : Vector3, tint : Color, energy : float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = tint
	light.light_energy = energy
	add_child(light)


func sync(map_size : Vector2, markers : Array[Dictionary], focus_id : String, inspect_angle : float) -> void:
	var frame := Vector2i(map_size.ceil())
	if frame.x < 2 or frame.y < 2:
		return
	var changed := frame != size
	if changed:
		size = frame
		_camera.size = size.y * WORLD_PER_PIXEL
	var visible_ids : Dictionary = {}
	for marker in markers:
		var group : Dictionary = marker.group
		var id : String = group.id
		var kind := Divisions.representative(group)
		var team : int = group.team
		var key := "%s_%d" % [kind, team]
		visible_ids[id] = true
		var model : Node3D = _models.get(id)
		if model == null or model.get_meta("model_key") != key:
			_remove_piece(id)
			model = _make_piece(id, key, kind, team)
			changed = true
		var hit_size : Vector2 = marker.rect.size
		if model.get_meta("hit_size", Vector2.ZERO) != hit_size:
			var silhouette : Vector2 = model.get_meta("silhouette")
			model.scale = Vector3.ONE * WORLD_PER_PIXEL * minf(hit_size.x * 0.96 / silhouette.x, hit_size.y * 0.98 / silhouette.y)
			model.set_meta("hit_size", hit_size)
			changed = true
		var footprint : Vector2 = marker.position + Vector2.DOWN * marker.rect.size.y * 0.19
		var delta := (footprint - Vector2(frame) * 0.5) * WORLD_PER_PIXEL
		var location := Vector3(delta.x, 0, delta.y / sin(CAMERA_PITCH))
		if not model.position.is_equal_approx(location):
			model.position = location
			changed = true
		var heading := _heading(team, id == focus_id)
		if id == focus_id:
			heading += inspect_angle
		if not is_equal_approx(model.get_meta("heading"), heading):
			model.set_meta("heading", heading)
			_turn_piece(id, model, heading)
	for id in _models.keys():
		if not visible_ids.has(id):
			_remove_piece(id)
			changed = true
	if changed:
		render_target_update_mode = SubViewport.UPDATE_ONCE


func _make_piece(id : String, key : String, kind : String, team : int) -> Node3D:
	var model := _factory.build(kind, team)
	var piece := Node3D.new()
	piece.name = id
	piece.set_meta("model_key", key)
	piece.rotation.y = _heading(team, false)
	piece.set_meta("heading", piece.rotation.y)
	piece.add_child(model)
	for mesh : MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 0.0
		var override := mesh.material_override as ShaderMaterial
		if override != null and override.shader in [SOURCE_PAINT, EQUIPMENT_PAINT]:
			mesh.material_override = _map_paint(override, team)
			continue
		for surface in mesh.get_surface_override_material_count():
			var material := mesh.get_active_material(surface) as ShaderMaterial
			if material != null and material.shader in [SOURCE_PAINT, EQUIPMENT_PAINT]:
				mesh.set_surface_override_material(surface, _map_paint(material, team))
	if not _bounds.has(key):
		_bounds[key] = _factory.model_bounds(model)
	var bounds : AABB = _bounds[key]
	var center := bounds.get_center()
	model.position -= Vector3(center.x, bounds.position.y, center.z)
	# The orthographic projection fits each silhouette, including its gun barrel.
	var extent := Transform3D(Basis(Vector3.UP, piece.rotation.y), Vector3.ZERO) * bounds
	var width : float = maxf(0.01, extent.size.x)
	var height : float = maxf(0.01, extent.size.y * cos(CAMERA_PITCH) + extent.size.z * sin(CAMERA_PITCH))
	piece.set_meta("silhouette", Vector2(width, height))
	_pieces.add_child(piece)
	_models[id] = piece
	return piece


func _map_paint(source : ShaderMaterial, team : int) -> ShaderMaterial:
	var vertex_paint := source.shader == EQUIPMENT_PAINT
	var source_texture : Texture2D = null if vertex_paint else source.get_shader_parameter("source_texture")
	var key := [team, vertex_paint, source_texture]
	if not _paints.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = MAP_PAINT
		paint.set_shader_parameter("hull_color", Color("748671") if team == 0 else Color("8b7c60"))
		paint.set_shader_parameter("source_texture", source_texture)
		paint.set_shader_parameter("textured", source_texture != null)
		paint.set_shader_parameter("vertex_paint", vertex_paint)
		_paints[key] = paint
	return _paints[key]


func _heading(team : int, focused : bool) -> float:
	var angle := deg_to_rad(40.0 if focused else 25.0)
	return -angle if team == 0 else PI + angle


func _turn_piece(id : String, piece : Node3D, heading : float) -> void:
	if _turns.has(id):
		_turns[id].kill()
	var turn := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_turns[id] = turn
	turn.tween_method(func(angle : float):
		piece.rotation.y = angle
		render_target_update_mode = SubViewport.UPDATE_ONCE
	, piece.rotation.y, piece.rotation.y + angle_difference(piece.rotation.y, heading), 0.24)


func _remove_piece(id : String) -> void:
	if _turns.has(id):
		_turns[id].kill()
		_turns.erase(id)
	if _models.has(id):
		var piece : Node3D = _models[id]
		_pieces.remove_child(piece)
		piece.queue_free()
		_models.erase(id)
