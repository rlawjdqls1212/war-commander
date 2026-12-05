extends Node3D


const Rules = preload("res://scripts/terrain_rules.gd")
const RuralBuildings = preload("res://scripts/environment_buildings_3d.gd")
const MAP_SCALE : float = 0.1
const WORLD_SIZE = Vector2(2400, 1600)
const WATER_HEIGHT : float = 0.16
var quality_mode : String = "high"
var tree_batches : Array[MultiMeshInstance3D] = []
var crop_batches : Array[MultiMeshInstance3D] = []
var field_centers : PackedVector2Array = PackedVector2Array()
var building_count : int = 0
var _field_lots : Array[Dictionary] = []
var _noise : FastNoiseLite
var _materials : Dictionary = {}
var _terrain_mesh : MeshInstance3D
var _original_height : Image
var _original_height_range : float = 10.0
var _ground_material : ShaderMaterial
var _prop_meshes : Dictionary = {}
var _runtime_height_cache : Dictionary = {}
var _height_cache_frame : int = -1
var _height_cache_enabled : bool = false
var _rice_mesh_resource : ArrayMesh
var staged_loading : bool = false
var build_finished : bool = false

signal build_progress(value : float, message : String)
signal build_complete


func _ready() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = 19870601
	_noise.frequency = 0.014
	_noise.fractal_octaves = 4
	_build_ground()
	apply_original_ground("res://assets/environment/meadow_ground.png")
	await _loading_step(0.35, "지형과 지표면 생성 중")
	_build_river()
	_build_roads()
	await _loading_step(0.5, "하천과 도로 연결 중")
	_build_fields()
	_build_forests()
	await _loading_step(0.7, "숲과 농경지 배치 중")
	_build_towns()
	_build_power_lines()
	await _loading_step(0.9, "시가지와 전장 시설 배치 중")
	_batch_solid_geometry()
	build_finished = true
	build_complete.emit()


func _loading_step(value : float, message : String) -> void:
	build_progress.emit(value, message)
	if staged_loading:
		await get_tree().process_frame


func height_at(point : Vector2) -> float:
	if _original_height != null:
		var uv : Vector2 = point / WORLD_SIZE
		var pixel = Vector2i(clampi(int(uv.x * _original_height.get_width()), 0, _original_height.get_width() - 1), clampi(int(uv.y * _original_height.get_height()), 0, _original_height.get_height() - 1))
		return _original_height.get_pixelv(pixel).r * _original_height_range
	var river_distance : float = _river_distance(point)
	var river_blend : float = smoothstep(40.0, 190.0, river_distance)
	var height : float = 1.15
	height += sin(point.x * 0.0031 + point.y * 0.0014) * 0.7
	height += cos(point.y * 0.0046 - point.x * 0.0008) * 0.45
	for hill in [Vector3(400, 350, 5.2), Vector3(1900, 240, 8.0), Vector3(850, 1220, 3.1), Vector3(2180, 1050, 5.4), Vector3(850, 260, 3.8), Vector3(250, 1480, 2.8)]:
		var distance : float = point.distance_squared_to(Vector2(hill.x, hill.y))
		height += hill.z * exp(-distance / 105000.0)
	if _noise != null:
		height += _noise.get_noise_2d(point.x, point.y) * 0.6
	height = maxf(0.6, height)
	var banks : float = lerpf(-0.12, height, river_blend)
	for bridge in Rules.BRIDGES:
		if point.distance_to(bridge) < 125.0:
			banks = lerpf(0.85, banks, smoothstep(65.0, 125.0, point.distance_to(bridge)))
	return banks


func sample_world(point : Vector2, offset : float = 0.0) -> Vector3:
	if not _height_cache_enabled : return Vector3(point.x * MAP_SCALE, height_at(point) + offset, point.y * MAP_SCALE)
	var frame : int = Engine.get_process_frames()
	if frame != _height_cache_frame:
		_runtime_height_cache.clear()
		_height_cache_frame = frame
	if not _runtime_height_cache.has(point):
		if _runtime_height_cache.size() >= 4096 : _runtime_height_cache.clear()
		_runtime_height_cache[point] = height_at(point)
	return Vector3(point.x * MAP_SCALE, float(_runtime_height_cache[point]) + offset, point.y * MAP_SCALE)


func enable_runtime_cache() -> void:
	_height_cache_enabled = true


func get_environment_metrics() -> Dictionary:
	var rice_instances : int = 0
	for batch in crop_batches : rice_instances += batch.multimesh.instance_count
	return {"fields" : field_centers.size(), "buildings" : building_count, "rice_instances" : rice_instances}


func set_quality(mode : String) -> void:
	quality_mode = mode
	for batch in tree_batches:
		batch.multimesh.visible_instance_count = int(batch.multimesh.instance_count * (0.58 if mode == "low" else 1.0))
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mode == "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for batch in crop_batches:
		batch.multimesh.visible_instance_count = int(batch.multimesh.instance_count * (0.55 if mode == "low" else 1.0))


func apply_original_ground(texture_path : String, height_path : String = "") -> bool:
	if not texture_path.is_empty() and ResourceLoader.exists(texture_path):
		var texture = load(texture_path)
		if texture is Texture2D:
			_ground_material.set_shader_parameter("detail_texture", texture)
			_ground_material.set_shader_parameter("use_detail_texture", true)
			return true
	return false


func _river_distance(point : Vector2) -> float:
	return Rules.distance_to_polyline(point, Rules.RIVER)


func _material(key : String, color : Color, roughness : float = 0.85) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	_materials[key] = material
	return material


func _build_ground() -> void:
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns : int = 192
	var rows : int = 144
	var vertices : PackedVector3Array = PackedVector3Array()
	var colors : PackedColorArray = PackedColorArray()
	for row in range(rows + 1):
		for column in range(columns + 1):
			var point = Vector2(-800.0 + float(column) / columns * (WORLD_SIZE.x + 1600.0), -800.0 + float(row) / rows * (WORLD_SIZE.y + 1600.0))
			vertices.append(sample_world(point))
			var terrain : String = Rules.terrain_at(point)
			var shade : float = 0.0 if _noise == null else _noise.get_noise_2d(point.x * 0.4, point.y * 0.4)
			var color = Color(0.38 + shade * 0.025, 0.38 + shade * 0.03, 0.26 + shade * 0.015)
			if terrain == "forest" : color = Color(0.24, 0.33, 0.19)
			elif terrain == "urban" : color = Color(0.47, 0.45, 0.35)
			elif terrain == "water" : color = Color(0.31, 0.33, 0.23)
			elif terrain == "road" or terrain == "bridge" : color = Color(0.46, 0.44, 0.34)
			colors.append(color)
	for row in range(rows):
		for column in range(columns):
			var first : int = row * (columns + 1) + column
			for index in [first, first + columns + 1, first + 1, first + 1, first + columns + 1, first + columns + 2]:
				surface.set_color(colors[index])
				surface.set_uv(Vector2(vertices[index].x, vertices[index].z) * 0.05)
				surface.add_vertex(vertices[index])
	surface.generate_normals()
	_terrain_mesh = MeshInstance3D.new()
	_terrain_mesh.mesh = surface.commit()
	_ground_material = ShaderMaterial.new()
	_ground_material.shader = load("res://shaders/battlefield_ground.gdshader")
	_terrain_mesh.material_override = _ground_material
	_terrain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_terrain_mesh)


func _build_river() -> void:
	var water_surface = SurfaceTool.new()
	water_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points = Rules.RIVER
	for index in range(points.size() - 1):
		var from : Vector2 = points[index]
		var to : Vector2 = points[index + 1]
		var sideways : Vector2 = (to - from).normalized().orthogonal() * 46.0
		var corners = [from + sideways, from - sideways, to + sideways, to - sideways]
		for vertex in [0, 1, 2, 2, 1, 3]:
			var point : Vector2 = corners[vertex]
			water_surface.set_uv(point * 0.01)
			water_surface.add_vertex(Vector3(point.x * MAP_SCALE, WATER_HEIGHT, point.y * MAP_SCALE))
	water_surface.generate_normals()
	var water = MeshInstance3D.new()
	water.mesh = water_surface.commit()
	var water_material = ShaderMaterial.new()
	water_material.shader = load("res://shaders/battlefield_water.gdshader")
	water.material_override = water_material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	for direction in [-1.0, 1.0]:
		var bank_points : Array[Vector2] = []
		for index in range(points.size()):
			var tangent : Vector2 = (points[mini(index + 1, points.size() - 1)] - points[maxi(0, index - 1)]).normalized()
			bank_points.append(points[index] + tangent.orthogonal() * 52.0 * direction)
		_ribbon(bank_points, 1.5, _material("riverbank", Color("8d8664")), 0.04)


func _ribbon(points : Array[Vector2], width : float, material : Material, height_offset : float = 0.025) -> void:
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(points.size() - 1):
		var from : Vector2 = points[index]
		var to : Vector2 = points[index + 1]
		var segments : int = maxi(1, ceili(from.distance_to(to) / 22.0))
		var across : Vector2 = (to - from).normalized().orthogonal() * width / MAP_SCALE * 0.5
		for segment in range(segments):
			var first : Vector2 = from.lerp(to, float(segment) / segments)
			var last : Vector2 = from.lerp(to, float(segment + 1) / segments)
			var corners = [first + across, first - across, last + across, last - across]
			for vertex in [0, 1, 2, 2, 1, 3]:
				var point : Vector2 = corners[vertex]
				surface.set_uv(Vector2(point.x, point.y) * 0.02)
				surface.add_vertex(sample_world(point, height_offset))
	surface.generate_normals()
	var mesh = MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _build_roads() -> void:
	for route in [Rules.ROAD_MAIN, Rules.ROAD_CROSS]:
		_ribbon(route, 2.8, _material("road_shoulder", Color("8d866a")), 0.04)
		_ribbon(route, 1.95, _material("asphalt", Color("55564d")), 0.065)
		_ribbon(route, 0.04, _material("lane", Color("bfb58a")), 0.074)
	for city in Rules.CITIES:
		for index in range(4):
			var from = Vector2(city.position.x + index * 55, city.position.y - 25)
			var to = from + Vector2(0, city.size.y + 50)
			_ribbon([from, to], 0.8, _material("town_street", Color("827c65")), 0.08)
	for bridge in Rules.BRIDGES:
		_build_bridge(bridge)


func _build_bridge(point : Vector2) -> void:
	var root = Node3D.new()
	root.position = Vector3(point.x * MAP_SCALE, 0.93, point.y * MAP_SCALE)
	root.rotation.y = -0.58
	add_child(root)
	_box(root, Vector3(10.8, 0.36, 2.45), Vector3.ZERO, _material("bridge_deck", Color("929083")))
	_box(root, Vector3(11.3, 0.09, 2.2), Vector3(0, 0.23, 0), _material("asphalt", Color("55564d")))
	for side in [-1.0, 1.0]:
		_box(root, Vector3(11.0, 0.3, 0.1), Vector3(0, 0.55, side * 1.2), _material("rail", Color("8c8e87")))
		for index in range(9):
			_box(root, Vector3(0.1, 0.7, 0.1), Vector3(-5 + index * 1.25, 0.3, side * 1.2), _material("rail", Color("8c8e87")))
	for x in [-3.5, 0.0, 3.5]:
		_box(root, Vector3(0.6, 1.4, 2.0), Vector3(x, -0.65, 0), _material("bridge_pier", Color("76786b")))


func _build_fields() -> void:


	var rng = RandomNumberGenerator.new()
	rng.seed = 198711
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bunds = SurfaceTool.new()
	bunds.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crops : Array = []
	for index in range(8) : crops.append([])
	var lot_count : int = 0


	for row in range(16):
		for column in range(21):
			var center = Vector2(60 + column * 112, 55 + row * 96) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
			var half = Vector2(rng.randf_range(34, 45), rng.randf_range(26, 35))
			var angle : float = sin(float(column / 4) * 1.7 + float(row / 4)) * 0.15
			var accepted : bool = false
			for factor in [1.0, 0.6, 0.32]:
				var candidate : Vector2 = half * factor
				if _field_lot_allowed(center, candidate, angle):
					half = candidate
					accepted = true
					break
			if not accepted : continue
			var flooded : bool = rng.randf() > 0.28
			var color = Color.from_hsv(rng.randf_range(0.18, 0.23), rng.randf_range(0.29, 0.41), rng.randf_range(0.33, 0.43))
			color.a = 1.0 if flooded else 0.0
			_append_field_surface(surface, center, half, angle, color)
			var points : Array[Vector2] = []
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
				points.append(center + (corner * half).rotated(angle))
			for edge in range(4):
				_append_field_bund(bunds, points[edge], points[edge + 1], 0.16)


			if flooded:
				var ditch_center : Vector2 = center + Vector2(0, -half.y - 2.1).rotated(angle)
				_append_field_surface(surface, ditch_center, Vector2(half.x, 0.8), angle, Color(0.18, 0.23, 0.18, 1.0))
				_append_rice_transforms(crops, center, half, angle, rng)
			field_centers.append(center)
			_field_lots.append({"center" : center, "half" : half, "angle" : angle, "color" : color})
			lot_count += 1
	if lot_count == 0 : return
	_commit_field_surfaces(surface)
	bunds.generate_normals()
	var banks = MeshInstance3D.new()
	banks.name = "RaisedEarthBunds"
	banks.mesh = bunds.commit()
	var bank_material = StandardMaterial3D.new()
	bank_material.vertex_color_use_as_albedo = true
	bank_material.vertex_color_is_srgb = true
	bank_material.roughness = 0.97
	banks.material_override = bank_material
	banks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(banks)
	_build_rice_batches(crops)
	set_quality(quality_mode)


func _commit_field_surfaces(surface : SurfaceTool) -> void:
	surface.generate_normals()
	var fields = MeshInstance3D.new()
	fields.name = "RuralPaddySurfaces"
	fields.mesh = surface.commit()
	var field_material = ShaderMaterial.new()
	field_material.shader = load("res://shaders/rural_paddy.gdshader")
	fields.material_override = field_material
	fields.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fields.set_meta("lot_count", field_centers.size())
	add_child(fields)


func _field_ground_type(point : Vector2) -> String:
	return Rules.terrain_at(point)


func _field_sample_world(point : Vector2, offset : float) -> Vector3:
	return sample_world(point, offset)


func _field_lot_allowed(center : Vector2, half : Vector2, angle : float) -> bool:
	var minimum : float = INF
	var maximum : float = -INF
	var columns : int = ceili(half.x * 2.0 / 12.0)
	var rows : int = ceili(half.y * 2.0 / 12.0)
	for row in range(rows + 1):
		for column in range(columns + 1):
			var local = Vector2(lerpf(-half.x - 3.0, half.x + 3.0, float(column) / columns), lerpf(-half.y - 3.0, half.y + 3.0, float(row) / rows))
			var point : Vector2 = center + local.rotated(angle)
			if point.x < 20 or point.y < 20 or point.x > 2380 or point.y > 1580 : return false
			if _field_ground_type(point) != "open" : return false
			var height : float = height_at(point)
			minimum = minf(minimum, height)
			maximum = maxf(maximum, height)


	return maximum - minimum < 0.32


func _append_field_surface(tool : SurfaceTool, center : Vector2, half : Vector2, angle : float, color : Color) -> void:
	var columns : int = maxi(1, ceili(half.x * 2.0 / 10.0))
	var rows : int = maxi(1, ceili(half.y * 2.0 / 10.0))
	for row in range(rows):
		for column in range(columns):
			var corners : Array[Vector2] = []
			for offset in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
				corners.append(Vector2(lerpf(-half.x, half.x, (column + offset.x) / columns), lerpf(-half.y, half.y, (row + offset.y) / rows)))
			for vertex in [0, 2, 1, 1, 2, 3]:
				var local : Vector2 = corners[vertex]
				tool.set_uv(local * MAP_SCALE)
				tool.set_color(color)
				tool.add_vertex(_field_sample_world(center + local.rotated(angle), 0.055))


func _append_field_bund(tool : SurfaceTool, from : Vector2, to : Vector2, width : float) -> void:
	var across : Vector2 = (to - from).normalized().orthogonal()
	var segments : int = maxi(1, ceili(from.distance_to(to) / 10.0))
	var profile : Array[Vector2] = [Vector2(-0.5, 0.025), Vector2(-0.22, 0.1), Vector2(0.22, 0.1), Vector2(0.5, 0.025)]
	for segment in range(segments):
		var first : Vector2 = from.lerp(to, float(segment) / segments)
		var last : Vector2 = from.lerp(to, float(segment + 1) / segments)
		for band in range(3):
			var corners : Array[Vector3] = []
			for step in [Vector2(0, band), Vector2(0, band + 1), Vector2(1, band), Vector2(1, band + 1)]:
				var section : Vector2 = profile[int(step.y)]
				var point : Vector2 = (first if step.x == 0 else last) + across * section.x * width / MAP_SCALE
				corners.append(_field_sample_world(point, section.y))
			for vertex in [0, 2, 1, 1, 2, 3]:
				tool.set_color(Color("626346") if band == 1 else Color("655d43"))
				tool.add_vertex(corners[vertex])


func _append_rice_transforms(groups : Array, center : Vector2, half : Vector2, angle : float, rng : RandomNumberGenerator) -> void:
	var first_x : float = ceil((-half.x + 3.0) / 2.8) * 2.8 + 0.7
	var first_y : float = -half.y + 3.0
	var columns : int = maxi(1, int((half.x - 3.0 - first_x) / 2.8) + 1)
	var rows : int = maxi(1, int((half.y * 2.0 - 6.0) / 2.8) + 1)
	for row in range(rows):
		for column in range(columns):
			var local = Vector2(first_x + column * 2.8, first_y + row * 2.8)
			local += Vector2(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.3, 0.3))
			var point : Vector2 = center + local.rotated(angle)
			var group : int = clampi(int(point.x / 600.0), 0, 3) + clampi(int(point.y / 800.0), 0, 1) * 4
			var factor : float = rng.randf_range(0.72, 1.05)
			var basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(factor, factor, factor))
			groups[group].append(Transform3D(basis, _field_sample_world(point, 0.015)))


func _build_rice_batches(groups : Array) -> void:
	var mesh : ArrayMesh = _rice_mesh()
	for index in range(groups.size()):
		var transforms : Array = groups[index]
		if transforms.is_empty() : continue
		var multi = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = transforms.size()
		for slot in range(transforms.size()) : multi.set_instance_transform(slot, transforms[slot])
		var batch = MultiMeshInstance3D.new()
		batch.name = "RiceSeedlings_%d" % index
		batch.multimesh = multi
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visibility_range_end = 80.0
		batch.visibility_range_end_margin = 12.0
		add_child(batch)
		crop_batches.append(batch)


func _rice_mesh() -> ArrayMesh:
	if _rice_mesh_resource != null : return _rice_mesh_resource
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf in range(7):
		var angle : float = leaf * TAU / 7.0 + sin(leaf * 2.7) * 0.11
		var direction = Vector3(cos(angle), 0, sin(angle))
		var side = direction.cross(Vector3.UP) * 0.01
		var height : float = 0.18 + float((leaf * 5) % 7) / 6.0 * 0.06
		var bent : Vector3 = direction * 0.035 + Vector3.UP * height * 0.67
		var tip : Vector3 = direction * (0.07 + float(leaf % 3) * 0.014) + Vector3.UP * height
		var vertices : Array[Vector3] = [-side, side, bent - side * 0.65, bent + side * 0.65, tip]
		for index in [0, 2, 1, 1, 2, 3, 2, 4, 3]:
			tool.set_color([Color("596d32"), Color("697c3e"), Color("52692c")][leaf % 3].srgb_to_linear())
			tool.set_uv(Vector2(0, float(vertices[index].y) / 0.24))
			tool.add_vertex(vertices[index])
	tool.generate_normals()
	var mesh : ArrayMesh = tool.commit()
	var material = ShaderMaterial.new()
	material.shader = load("res://shaders/rural_rice.gdshader")
	mesh.surface_set_material(0, material)
	_rice_mesh_resource = mesh
	return mesh


func _build_forests() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 198706
	var transforms : Array[Transform3D] = []
	for forest in Rules.FORESTS:
		var count : int = int(float(forest.radius) * 0.95)
		for index in range(count):
			var direction : float = rng.randf() * TAU
			var radius : float = sqrt(rng.randf()) * float(forest.radius) * 0.95
			var point : Vector2 = forest.pos + Vector2.from_angle(direction) * radius
			if Rules.is_water(point) or Rules.is_road(point):
				continue
			var scale_value : float = rng.randf_range(0.7, 1.35)
			var basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale_value)
			transforms.append(Transform3D(basis, sample_world(point)))

	for index in range(180):
		var point = Vector2(rng.randf_range(60, 2340), rng.randf_range(60, 1540))
		if Rules.terrain_at(point) == "open":
			transforms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.65, 1.05)), sample_world(point)))
	var original_tree : Mesh = _woodland_tree(false)
	var original_teak : Mesh = _woodland_tree(true)
	if original_tree != null and original_teak != null:
		for variant in range(2):
			var multi = MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = original_tree if variant == 0 else original_teak
			multi.instance_count = (transforms.size() + 1 - variant) / 2
			var slot : int = 0
			for index in range(variant, transforms.size(), 2):
				var transform : Transform3D = transforms[index]
				transform.basis = transform.basis.scaled(Vector3.ONE * (2.5 if variant == 0 else 3.0))
				multi.set_instance_transform(slot, transform)
				slot += 1
			var batch = MultiMeshInstance3D.new()
			batch.multimesh = multi
			add_child(batch)
			tree_batches.append(batch)
		set_quality(quality_mode)
		return
	var canopy_material = _material("tree_leaves", Color("355034"))
	var trunk_material = _material("tree_bark", Color("5b503b"))
	var canopy_mesh = SphereMesh.new()
	canopy_mesh.radius = 0.65
	canopy_mesh.height = 1.8
	canopy_mesh.radial_segments = 8
	canopy_mesh.rings = 4
	var trunk_mesh = CylinderMesh.new()
	trunk_mesh.top_radius = 0.065
	trunk_mesh.bottom_radius = 0.1
	trunk_mesh.height = 1.4
	trunk_mesh.radial_segments = 5
	for layer in [0, 1]:
		var multi = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = canopy_mesh if layer == 0 else trunk_mesh
		multi.instance_count = transforms.size()
		for index in range(transforms.size()):
			var transform : Transform3D = transforms[index]
			transform.origin += Vector3(0, 1.4 if layer == 0 else 0.7, 0) * transform.basis.get_scale().x
			multi.set_instance_transform(index, transform)
			multi.set_instance_color(index, Color.WHITE.lerp(Color("b7c49a"), rng.randf_range(0.0, 0.25)))
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = multi
		batch.material_override = canopy_material if layer == 0 else trunk_material
		add_child(batch)
		tree_batches.append(batch)
	set_quality(quality_mode)


func _build_towns() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 198705
	var placements : Array = []
	for city_index in range(Rules.CITIES.size()):
		var city : Rect2 = Rules.CITIES[city_index]
		for row in range(6):
			for column in range(7):
				if rng.randf() < 0.08:
					continue
				var point = city.position + Vector2(12 + column * 24, 11 + row * 24)
				if Rules.is_water(point) : continue
				var dimensions = Vector2(rng.randf_range(1.6, 2.2), rng.randf_range(1.7, 2.4))
				if column == 0 and row == 0 : dimensions = Vector2(2.2, 3.6)
				placements.append(_building_placement(point, dimensions, 0.0 if rng.randf() > 0.3 else PI * 0.5, city_index * 100 + row * 7 + column))
	building_count = placements.size()
	RuralBuildings.build(self, placements, _building_ground_height)


func _building_ground_height(world_point : Vector2) -> float:
	return height_at(world_point / MAP_SCALE)


func _building_placement(point : Vector2, dimensions : Vector2, angle : float, seed_value : int) -> Dictionary:
	var minimum : float = INF
	var maximum : float = -INF
	var footprint : Vector2 = dimensions.max(Vector2(0.65, 0.65))
	for row in [-0.53, 0.0, 0.53]:
		for column in [-0.53, 0.0, 0.53]:
			var offset : Vector2 = (Vector2(column, row) * footprint).rotated(-angle) / MAP_SCALE
			var height : float = height_at(point + offset)
			minimum = minf(minimum, height)
			maximum = maxf(maximum, height)
	return {"position" : Vector3(point.x * MAP_SCALE, maximum, point.y * MAP_SCALE), "dimensions" : dimensions, "rotation" : angle, "seed" : seed_value, "id" : seed_value, "foundation_depth" : maximum - minimum}


func _woodland_tree(columnar : bool) -> Mesh:
	if not _prop_meshes.has(columnar):
		_prop_meshes[columnar] = preload("res://scripts/woodland_mesh.gd").create(columnar)
	return _prop_meshes[columnar]


func _batch_solid_geometry() -> void:

	var instances : Array[MeshInstance3D] = []
	_collect_solid_instances(self, instances)
	if instances.is_empty() : return
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for instance in instances:
		var transform : Transform3D = global_transform.affine_inverse() * instance.global_transform
		var material : StandardMaterial3D = instance.material_override
		for surface in range(instance.mesh.get_surface_count()):
			var arrays = instance.mesh.surface_get_arrays(surface)
			var vertices : PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals : PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices : PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
			if indices.is_empty() : indices = PackedInt32Array(range(vertices.size()))
			for index in indices:
				tool.set_color(material.albedo_color)
				tool.set_normal((transform.basis * normals[index]).normalized())
				tool.add_vertex(transform * vertices[index])
		instance.queue_free()
	var merged = MeshInstance3D.new()
	merged.name = "BatchedRoadsFieldsStructures"
	merged.mesh = tool.commit()
	var material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.92
	merged.material_override = material
	add_child(merged)


func _collect_solid_instances(node : Node, output : Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and child.mesh != null and child.material_override is StandardMaterial3D:
			if child.material_override.albedo_texture == null and not child.material_override.vertex_color_use_as_albedo : output.append(child)
		_collect_solid_instances(child, output)


func _build_power_lines() -> void:
	var pole_material = _material("pole", Color("665d49"))
	var wire_material = _material("wire", Color("3f433c"))
	for route in [Rules.ROAD_MAIN, Rules.ROAD_CROSS]:
		for index in range(route.size() - 1):
			var from : Vector2 = route[index]
			var to : Vector2 = route[index + 1]
			var normal : Vector2 = (to - from).normalized().orthogonal() * 34
			var count : int = maxi(1, ceili(from.distance_to(to) / 100))
			for step in range(count):
				var point : Vector2 = from.lerp(to, float(step) / count) + normal
				if Rules.is_water(point) : continue
				var position : Vector3 = sample_world(point)
				_box(self, Vector3(0.07, 2.0, 0.07), position + Vector3(0, 1, 0), pole_material)
				_box(self, Vector3(0.7, 0.06, 0.06), position + Vector3(0, 1.8, 0), pole_material)


func _build_horizon() -> void:
	var terrain_material = _material("horizon", Color("5a6d4d"))
	var rng = RandomNumberGenerator.new()
	rng.seed = 6741
	for index in range(38):
		var hill = SphereMesh.new()
		hill.radius = rng.randf_range(16, 35)
		hill.height = hill.radius * rng.randf_range(0.8, 1.5)
		hill.radial_segments = 12
		hill.rings = 8
		var mesh = MeshInstance3D.new()
		mesh.mesh = hill
		mesh.material_override = terrain_material
		var angle : float = float(index) / 38 * TAU
		mesh.position = Vector3(120 + cos(angle) * 190, -10, 80 + sin(angle) * 145)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)


func _box(parent : Node, size_value : Vector3, position : Vector3, material : Material) -> MeshInstance3D:
	var mesh = BoxMesh.new()
	mesh.size = size_value
	var instance = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = material
	parent.add_child(instance)
	return instance
