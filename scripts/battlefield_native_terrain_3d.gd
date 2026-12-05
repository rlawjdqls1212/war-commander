extends "res://scripts/battlefield_terrain_3d.gd"



var terrain_profile
var _profile_data : Dictionary = {}
var _procedural : bool = false
const NaturalShore = preload("res://scripts/natural_shoreline.gd")
const UrbanStreets = preload("res://scripts/urban_streets_3d.gd")
const LandscapeDetails = preload("res://scripts/native_landscape_details.gd")
const GameFonts = preload("res://scripts/game_fonts.gd")
const TacticalAtlas = preload("res://scripts/tactical_terrain_atlas.gd")
var aerial_texture : Texture2D
const GROUND_GRID = Vector2i(600, 440)
const GROUND_START = Vector2(-600, -600)
const GROUND_EXTENT = Vector2(3600, 2800)
var _ground_heights : PackedFloat32Array = PackedFloat32Array()
var shoreline
var shore_reed_batches : Array[MultiMeshInstance3D] = []
var _landscape_details
var _scenario_landmarks


func _ready() -> void:
	if terrain_profile == null : return
	_profile_data = terrain_profile.get_profile_data()
	_procedural = bool(_profile_data.get("procedural", false))
	shoreline = NaturalShore.new(str(_profile_data.get("id", "bp1")))
	if _procedural and (str(_profile_data.get("id", "")) in ["jsa","kaesong_outskirts","kaesong_city"] or shoreline.texture == null):
		shoreline.configure_from_profile(terrain_profile, _profile_data)
	await _build_native_ground()
	await _loading_step(0.35, "전장 고도와 지표면 생성 중")
	_build_native_water()
	_build_native_bridges()
	await _loading_step(0.5, "수계와 교량 연결 중")
	_build_fields()
	_landscape_details = LandscapeDetails.new(self, terrain_profile, _profile_data, shoreline, _field_lots)
	_build_native_forests()
	_build_shore_details()
	await _loading_step(0.7, "숲과 해안 지형 배치 중")
	_build_native_towns()
	if _procedural : UrbanStreets.build(self, _profile_data, terrain_profile.sample_ground_height)
	await _loading_step(0.85, "시가지와 도로 배치 중")
	_landscape_details.build()
	set_quality(quality_mode)
	_batch_solid_geometry()
	if str(_profile_data.get("id", "")) == "jsa":
		_scenario_landmarks = preload("res://scripts/panmunjom_landmarks_3d.gd").new()
		_scenario_landmarks.build(self, terrain_profile.sample_ground_height, _woodland_tree(true))
	elif str(_profile_data.get("id", "")) in ["kaesong_outskirts","kaesong_city"]:
		_build_kaesong_labels()
	build_finished = true
	build_complete.emit()


func update_mission_landmarks(status : Dictionary, delta : float) -> void:
	if _scenario_landmarks != null : _scenario_landmarks.update(status, delta)


func _build_kaesong_labels() -> void:
	var records : Array[Dictionary] = [{"pos":Vector2(980,650),"text":"WESTERN SUPPLY SITE"},{"pos":Vector2(1360,530),"text":"EASTERN SUPPLY SITE"}]
	if str(_profile_data.id) == "kaesong_city":
		records = [{"pos":Vector2(980,950),"text":"SOUTHERN DISTRICT"},{"pos":Vector2(1250,680),"text":"KAESONG CENTRE"},{"pos":Vector2(1540,430),"text":"NORTHERN EXIT"}]
	for record in records:
		var point : Vector2 = record.pos
		var label := Label3D.new()
		label.font = GameFonts.regular()
		label.text = record.text
		label.font_size = 28
		label.pixel_size = 0.025
		label.outline_size = 6
		label.modulate = Color("dcd4aa")
		label.position = Vector3(point.x*MAP_SCALE,terrain_profile.sample_ground_height(point)+2.0,point.y*MAP_SCALE)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(label)


func height_at(point : Vector2) -> float:


	if _procedural : return terrain_profile.sample_height(point)
	if _ground_heights.is_empty() : return _source_height_at(point)
	if terrain_profile.is_bridge(point) : return terrain_profile.sample_height(point)
	var coordinate : Vector2 = (point - GROUND_START) / GROUND_EXTENT * Vector2(GROUND_GRID)
	if coordinate.x < 0 or coordinate.y < 0 or coordinate.x > GROUND_GRID.x or coordinate.y > GROUND_GRID.y:
		return _source_height_at(point)
	var cell = Vector2i(floori(coordinate.x), floori(coordinate.y))
	cell = cell.clamp(Vector2i.ZERO, GROUND_GRID - Vector2i.ONE)
	var fraction : Vector2 = coordinate - Vector2(cell)
	var index : int = cell.y * (GROUND_GRID.x + 1) + cell.x
	var a : float = _ground_heights[index]
	var b : float = _ground_heights[index + 1]
	var c : float = _ground_heights[index + GROUND_GRID.x + 1]
	var d : float = _ground_heights[index + GROUND_GRID.x + 2]
	if fraction.x + fraction.y <= 1.0:
		return a + (b - a) * fraction.x + (c - a) * fraction.y
	return d + (c - d) * (1.0 - fraction.x) + (b - d) * (1.0 - fraction.y)


func _source_height_at(point : Vector2) -> float:
	if terrain_profile == null : return 0.0
	var inside : Vector2 = point.clamp(Vector2.ZERO, WORLD_SIZE)
	var height : float = terrain_profile.sample_ground_height(inside) if _procedural else terrain_profile.sample_height(inside)
	var outside_distance : float = point.distance_to(inside) * MAP_SCALE
	if outside_distance > 0:
		var continuation : float = 1.8 + sin(point.x * 0.004) * cos(point.y * 0.003) * 0.8
		height = lerpf(height, continuation, smoothstep(0.0, 60.0, outside_distance))
	return height


func _visual_source_height_at(point : Vector2) -> float:
	var height : float = _source_height_at(point)
	if _procedural : return height
	if shoreline == null : return height
	var distance : float = shoreline.distance_at(point)
	var water_y : float = float(_profile_data.get("water_y", 0.442))
	if distance < 0.0:
		var depth : float = 0.025 + smoothstep(0.0, 1.5, -distance) * 0.7
		return minf(height, water_y - depth)
	if distance < 3.2:
		var graded : float = lerpf(water_y + 0.025, height, smoothstep(0.0, 2.6, distance))
		return maxf(height - 0.45, graded)
	return height


func _field_ground_type(point : Vector2) -> String:
	return terrain_profile.terrain_at(point)


func _commit_field_surfaces(_surface : SurfaceTool) -> void:


	var size = Vector2i(1200, 800)
	var mask = Image.create(size.x, size.y, false, Image.FORMAT_RGBAH)
	mask.fill(Color(0.5, 0.5, 0, 0))
	for lot in _field_lots:
		var center : Vector2 = lot.center
		var half : Vector2 = lot.half
		var angle : float = float(lot.angle)
		var extent = Vector2(absf(cos(angle)) * half.x + absf(sin(angle)) * half.y, absf(sin(angle)) * half.x + absf(cos(angle)) * half.y)
		var first = Vector2i((center - extent) / WORLD_SIZE * Vector2(size)).clamp(Vector2i.ZERO, size - Vector2i.ONE)
		var last = Vector2i((center + extent) / WORLD_SIZE * Vector2(size)).clamp(Vector2i.ZERO, size - Vector2i.ONE)
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var point : Vector2 = (Vector2(x, y) + Vector2.ONE * 0.5) / Vector2(size) * WORLD_SIZE
				var local : Vector2 = (point - center).rotated(-angle)
				var edge : float = minf(half.x - absf(local.x), half.y - absf(local.y)) * MAP_SCALE
				if edge <= 0 : continue
				mask.set_pixel(x, y, Color(0.5 + local.x * MAP_SCALE / 20.0, 0.5 + local.y * MAP_SCALE / 20.0, float(lot.color.a), smoothstep(0.0, 0.1, edge)))
	_ground_material.set_shader_parameter("field_mask", ImageTexture.create_from_image(mask))
	_ground_material.set_shader_parameter("use_fields", true)


func _texture_with_mips(path : String) -> Texture2D:
	if not ResourceLoader.exists(path) : return null
	return load(path) as Texture2D


func _build_native_ground() -> void:
	var columns : int = GROUND_GRID.x
	var rows : int = GROUND_GRID.y
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ground_heights.resize((columns + 1) * (rows + 1))
	for row in range(rows + 1):
		for column in range(columns + 1):
			var point = GROUND_START + Vector2(float(column) / columns, float(row) / rows) * GROUND_EXTENT
			var height : float = _visual_source_height_at(point)
			_ground_heights[row * (columns + 1) + column] = height
			tool.set_uv(point / WORLD_SIZE)
			tool.add_vertex(Vector3(point.x * MAP_SCALE, height, point.y * MAP_SCALE))
		if staged_loading and row % 40 == 0:
			await _loading_step(0.04 + float(row) / rows * 0.14, "전장 고도 생성 중")
	for row in range(rows):
		for column in range(columns):
			var first : int = row * (columns + 1) + column
			tool.add_index(first)
			tool.add_index(first + columns + 1)
			tool.add_index(first + 1)
			tool.add_index(first + 1)
			tool.add_index(first + columns + 1)
			tool.add_index(first + columns + 2)
		if staged_loading and row % 40 == 0:
			await _loading_step(0.18 + float(row) / rows * 0.14, "전장 표면 연결 중")
	tool.generate_normals()
	tool.generate_tangents()
	_terrain_mesh = MeshInstance3D.new()
	_terrain_mesh.name = "NaturalValleyGround" if _procedural else "OriginalBP1HeightMesh"
	_terrain_mesh.mesh = tool.commit()
	var material = ShaderMaterial.new()
	material.shader = load("res://shaders/battlefield_native_ground.gdshader")
	material.set_shader_parameter("meadow", _texture_with_mips("res://assets/environment/meadow_ground.png"))
	material.set_shader_parameter("land_cover", shoreline.cover_texture)
	material.set_shader_parameter("shore_distance", shoreline.texture)
	material.set_shader_parameter("use_asphalt_roads", _procedural)
	aerial_texture = TacticalAtlas.texture(str(_profile_data.get("id","")))
	if aerial_texture != null:
		material.set_shader_parameter("aerial_ground", aerial_texture)
		material.set_shader_parameter("use_aerial", true)
	_ground_material = material
	_terrain_mesh.material_override = material
	_terrain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_terrain_mesh)

	var border_material : ShaderMaterial = _valley_material(Color("34462c"))
	var border = PlaneMesh.new()
	border.size = Vector2(2200, 2000)
	var backdrop = MeshInstance3D.new()
	backdrop.name = "VistaHorizonPlain"
	backdrop.mesh = border
	backdrop.material_override = border_material
	backdrop.position = Vector3(120, -0.35, 80)
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(backdrop)
	_build_vista_mountains()


func set_satellite_amount(amount : float) -> void:
	if aerial_texture != null and _ground_material != null:
		_ground_material.set_shader_parameter("satellite_amount",amount)


func _build_vista_mountains() -> void:
	var ridge_mat_near : ShaderMaterial = _valley_material(Color("2e3f29"))
	var ridge_mat_far : ShaderMaterial = _valley_material(Color("344738"))
	var rng = RandomNumberGenerator.new()
	rng.seed = 19870915
	for ring in range(2):
		var count : int = 44 if ring == 0 else 56
		var dist_x : float = 285.0 if ring == 0 else 430.0
		var dist_z : float = 225.0 if ring == 0 else 360.0
		for index in range(count):
			var angle : float = float(index) / float(count) * TAU + rng.randf_range(-0.04, 0.04)
			var radius : float = rng.randf_range(28.0, 58.0) * (1.0 + ring * 0.45)
			var hill = SphereMesh.new()
			hill.radius = radius
			hill.height = radius * rng.randf_range(0.42, 0.78)
			hill.radial_segments = 16
			hill.rings = 8
			var mesh = MeshInstance3D.new()
			mesh.name = "VistaRidge_%d_%d" % [ring, index]
			mesh.mesh = hill
			mesh.material_override = ridge_mat_near if ring == 0 else ridge_mat_far
			var jitter : float = rng.randf_range(-22.0, 22.0)
			mesh.position = Vector3(120.0 + cos(angle) * (dist_x + jitter), -hill.height * 0.32, 80.0 + sin(angle) * (dist_z + jitter))
			mesh.scale = Vector3(rng.randf_range(1.1, 1.8), 1.0, rng.randf_range(1.1, 1.8))
			mesh.rotation.y = angle + rng.randf_range(-0.5, 0.5)
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mesh)


func _build_native_water() -> void:
	if shoreline == null or shoreline.texture == null : return
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var water_y : float = float(_profile_data.get("water_y", 0.6493))
	var corners = [Vector2(-600, -600), Vector2(-600, WORLD_SIZE.y + 600), Vector2(WORLD_SIZE.x + 600, -600), WORLD_SIZE + Vector2(600, 600)]
	for index in [0, 1, 2, 2, 1, 3]:
		var point : Vector2 = corners[index]
		tool.set_uv(point / WORLD_SIZE)
		tool.add_vertex(Vector3(point.x * MAP_SCALE, water_y, point.y * MAP_SCALE))
	tool.generate_normals()
	tool.generate_tangents()
	var water = MeshInstance3D.new()
	water.name = "OriginalBP1WaterMaskMesh"
	water.mesh = tool.commit()
	var material = ShaderMaterial.new()
	material.shader = load("res://shaders/battlefield_native_water.gdshader")
	material.set_shader_parameter("shore_distance", shoreline.texture)
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _build_native_bridges() -> void:
	_build_valley_bridges()
	return


func _valley_material(color : Color) -> ShaderMaterial:


	var material = ShaderMaterial.new()
	material.shader = load("res://shaders/valley_structure.gdshader")
	var linear : Color = color.srgb_to_linear()
	material.set_shader_parameter("surface_color", Vector3(linear.r, linear.g, linear.b))
	return material


func _build_valley_bridges() -> void:
	var concrete : Material = _valley_material(Color("77796c"))
	var asphalt : Material = _valley_material(Color("434740"))
	var rail : Material = _valley_material(Color("7f887e"))
	var paint : Material = _valley_material(Color("b0ac86"))
	for bridge in _profile_data.get("bridges", []):
		var from : Vector2 = bridge.from
		var to : Vector2 = bridge.to
		var center : Vector2 = (from + to) * 0.5
		var length : float = from.distance_to(to) * MAP_SCALE
		var width : float = float(bridge.width) * MAP_SCALE
		var deck_y : float = float(bridge.get("height", height_at(center)))
		var root = Node3D.new()
		root.name = "ValleyRoadBridge"
		root.position = Vector3(center.x * MAP_SCALE, deck_y, center.y * MAP_SCALE)
		root.rotation.y = -(to - from).angle()
		add_child(root)

		_box(root, Vector3(length, 0.23, width), Vector3(0, -0.16, 0), concrete)
		_box(root, Vector3(length, 0.045, width - 0.22), Vector3(0, -0.0225, 0), asphalt)
		for side in [-1.0, 1.0]:
			_box(root, Vector3(length, 0.13, 0.13), Vector3(0, 0.02, side * (width * 0.5 - 0.08)), concrete)
			_box(root, Vector3(length, 0.065, 0.065), Vector3(0, 0.47, side * (width * 0.5 - 0.07)), rail)
			_box(root, Vector3(length, 0.045, 0.045), Vector3(0, 0.27, side * (width * 0.5 - 0.07)), rail)
			var posts : int = maxi(2, ceili(length / 1.65) + 1)
			for index in range(posts):
				_box(root, Vector3(0.055, 0.48, 0.055), Vector3(lerpf(-length * 0.5, length * 0.5, float(index) / (posts - 1)), 0.23, side * (width * 0.5 - 0.07)), rail)

		for side in [-1.0, 1.0]:
			_box(root, Vector3(length, 0.006, 0.035), Vector3(0, 0.004, side * (width * 0.5 - 0.3)), paint)
		for index in range(maxi(1, int(length / 2.6))):
			var x : float = -length * 0.5 + 1.0 + index * 2.6
			_box(root, Vector3(minf(1.1, length), 0.006, 0.045), Vector3(x, 0.004, 0), paint)

		for endpoint in [from, to]:
			var bank_y : float = terrain_profile.sample_ground_height(endpoint) if _procedural else _source_height_at(endpoint)
			var wall_height : float = maxf(0.42, deck_y - bank_y + 0.2)
			var x : float = -length * 0.5 + 0.16 if endpoint == from else length * 0.5 - 0.16
			_box(root, Vector3(0.48, wall_height, width + 0.34), Vector3(x, -wall_height * 0.5 - 0.09, 0), concrete)
		for fraction in [0.32, 0.68]:
			var sample_pt : Vector2 = from.lerp(to, fraction)
			var bed_y : float = (terrain_profile.sample_ground_height(sample_pt) if _procedural else _source_height_at(sample_pt)) - 0.12
			var pier_height : float = maxf(0.35, deck_y - 0.25 - bed_y)
			_box(root, Vector3(0.38, pier_height, width * 0.66), Vector3(lerpf(-length * 0.5, length * 0.5, fraction), bed_y - deck_y + pier_height * 0.5, 0), concrete)


func _build_native_forests() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 198712
	var transforms : Array[Transform3D] = []
	var pattern = FastNoiseLite.new()
	pattern.seed = 198771
	pattern.frequency = 0.025
	for forest in _profile_data.get("forests", []):
		var radius : float = float(forest.radius)
		var target : int = clampi(roundi(radius * radius * 0.0085), 200, 350) if _procedural else 55
		var planted : int = 0
		var local_trees : Array[Vector2] = []
		for index in range(target * 6 if _procedural else 55):
			if planted >= target : break
			var point : Vector2 = Vector2(forest.pos) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(forest.radius)
			if terrain_profile.is_water(point) or terrain_profile.is_road(point) : continue
			if _procedural:


				var separation : float = point.distance_to(Vector2(forest.pos)) / radius
				if separation > 0.81 + pattern.get_noise_2dv(point) * 0.18 : continue
				if pattern.get_noise_2dv(point + Vector2(181, 419)) > 0.48 : continue
				if terrain_profile.river_distance(point) < 73.0 : continue
				if _near_valley_road(point, 39.0) or _near_valley_building(point, 45.0) : continue
				var overlaps : bool = false
				for other in local_trees:
					if point.distance_squared_to(other) < 49.0:
						overlaps = true
						break
				if overlaps : continue
				local_trees.append(point)
			var height_scale := rng.randf_range(1.06, 1.75)
			var width_scale := height_scale * rng.randf_range(0.85, 1.16)
			var shape_scale := Vector3(width_scale, height_scale, width_scale)
			transforms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(shape_scale), sample_world(point)))
			planted += 1
	for variant in range(2):
		var mesh : Mesh = _woodland_tree(variant == 1)
		if mesh == null : continue
		var multi = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = (transforms.size() + 1 - variant) / 2
		var slot : int = 0
		for index in range(variant, transforms.size(), 2):
			multi.set_instance_transform(slot, transforms[index])
			slot += 1
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = multi
		add_child(batch)
		tree_batches.append(batch)
	set_quality(quality_mode)


func _near_valley_road(point : Vector2, clearance : float) -> bool:
	for road in _profile_data.get("roads", []):
		for index in range(road.size() - 1):
			if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, road[index], road[index + 1])) < clearance * clearance:
				return true
	return false


func _near_valley_building(point : Vector2, clearance : float) -> bool:
	for building in _profile_data.get("buildings", []):
		if point.distance_squared_to(Vector2(building.pos)) < clearance * clearance : return true
	return false


func _build_fields() -> void:
	if not _procedural:
		super._build_fields()
		return


	var clusters : Array[Dictionary] = [
		{"pos" : Vector2(940, 470), "angle" : 0.59},
		{"pos" : Vector2(1060, 340), "angle" : 0.12},
		{"pos" : Vector2(1080, 155), "angle" : 0.12},
		{"pos" : Vector2(1500, 1010), "angle" : 0.61},
		{"pos" : Vector2(1635, 1260), "angle" : 0.61},
		{"pos" : Vector2(1870, 620), "angle" : -0.43},
		{"pos" : Vector2(400, 1090), "angle" : -0.33},
		{"pos" : Vector2(300, 1320), "angle" : -0.33},
		{"pos" : Vector2(2070, 1270), "angle" : 0.59},
		{"pos" : Vector2(1810, 1400), "angle" : 0.59}
	]
	var rng = RandomNumberGenerator.new()
	rng.seed = 198711
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bunds = SurfaceTool.new()
	bunds.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crops : Array = []
	for index in range(8) : crops.append([])
	for cluster in clusters:
		var accepted : int = 0
		for attempt in range(130):
			if accepted >= 2 : break
			var angle : float = float(cluster.angle)
			var offset = Vector2(rng.randf_range(-125, 125), rng.randf_range(-105, 105))
			var center : Vector2 = Vector2(cluster.pos) + offset.rotated(angle)
			var half = Vector2(rng.randf_range(29, 43), rng.randf_range(21, 31))
			var valid : bool = false
			for factor in [1.0, 0.8]:
				if _field_lot_allowed(center, half * factor, angle):
					half *= factor
					valid = true
					break
			if not valid or _near_valley_building(center, 75.0) : continue
			for lot in _field_lots:
				if center.distance_to(Vector2(lot.center)) < half.length() + Vector2(lot.half).length() + 8.0:
					valid = false
					break
			if not valid : continue
			var flooded : bool = accepted % 2 == 0 and super._field_lot_allowed(center, half, angle)
			var color = Color(0.36, 0.37, 0.21, 1.0 if flooded else 0.0)
			_append_field_surface(surface, center, half, angle, color)
			var points : Array[Vector2] = []
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
				points.append(center + (corner * half).rotated(angle))
			for edge in range(4) : _append_field_bund(bunds, points[edge], points[edge + 1], 0.13)
			if flooded : _append_rice_transforms(crops, center, half, angle, rng)
			field_centers.append(center)
			_field_lots.append({"center" : center, "half" : half, "angle" : angle, "color" : color})
			accepted += 1
	if _field_lots.is_empty() : return
	_commit_field_surfaces(surface)
	bunds.generate_normals()
	var banks = MeshInstance3D.new()
	banks.name = "ValleyFarmEarthBunds"
	banks.mesh = bunds.commit()
	var material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.97
	banks.material_override = material
	banks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(banks)
	_build_rice_batches(crops)
	set_quality(quality_mode)


func _field_lot_allowed(center : Vector2, half : Vector2, angle : float) -> bool:
	if not _procedural : return super._field_lot_allowed(center, half, angle)
	var minimum : float = INF
	var maximum : float = -INF
	var columns : int = ceili(half.x * 2.0 / 12.0)
	var rows : int = ceili(half.y * 2.0 / 12.0)
	for row in range(rows + 1):
		for column in range(columns + 1):
			var local = Vector2(lerpf(-half.x - 5.0, half.x + 5.0, float(column) / columns), lerpf(-half.y - 5.0, half.y + 5.0, float(row) / rows))
			var point : Vector2 = center + local.rotated(angle)
			if point.x < 35 or point.y < 35 or point.x > 2365 or point.y > 1565 : return false
			if _field_ground_type(point) != "open" or _near_valley_road(point, 25.0) : return false
			var height : float = height_at(point)
			minimum = minf(minimum, height)
			maximum = maxf(maximum, height)


	return maximum - minimum < 0.62


func _build_shore_details() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 19880817
	var patches = FastNoiseLite.new()
	patches.seed = 3821
	patches.frequency = 0.019
	var reeds : Array = []
	var rocks : Array = []
	for index in range(8):
		reeds.append([])
		rocks.append([])
	for row in range(114):
		for column in range(171):
			var point = Vector2(8 + column * 14, 8 + row * 14) + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
			var distance : float = shoreline.distance_at(point)
			if terrain_profile.is_road(point) or terrain_profile.is_bridge(point) : continue
			if not _landscape_details.clear_at(point, 5.0) : continue
			var group : int = clampi(int(point.x / 600.0), 0, 3) + clampi(int(point.y / 800.0), 0, 1) * 4
			if distance > 0.08 and distance < 1.15 and patches.get_noise_2dv(point) > -0.05:
				for stem in range(rng.randi_range(2, 5)):
					var position : Vector2 = point + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
					if shoreline.distance_at(position) < 0.02 or not _landscape_details.clear_at(position, 4.0) : continue
					var basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(0.5, 0.8), rng.randf_range(1.3, 2.2), rng.randf_range(0.5, 0.8)))
					reeds[group].append(Transform3D(basis, sample_world(position, -0.015)))
			if distance > -0.22 and distance < 1.4 and rng.randf() < 0.34:
				var factor : float = rng.randf_range(0.65, 2.1)
				var basis = Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled(Vector3(factor * 1.2, factor * 0.75, factor))
				rocks[group].append(Transform3D(basis, sample_world(point, 0.055 * factor)))
	var reed_material = ShaderMaterial.new()
	reed_material.shader = load("res://shaders/rural_rice.gdshader")
	reed_material.set_shader_parameter("vegetation_tint", Vector3(0.88, 0.93, 0.67))
	var sphere = SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.18
	sphere.radial_segments = 8
	sphere.rings = 4
	var arrays : Array = sphere.surface_get_arrays(0)
	var vertices : PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for index in range(vertices.size()):
		var point : Vector3 = vertices[index]
		vertices[index] *= 0.96 + sin(point.x * 73.0 + point.y * 61.0) * 0.07 + cos(point.z * 59.0 - point.x * 43.0) * 0.06
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var rock_mesh = ArrayMesh.new()
	rock_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var rock_material = ShaderMaterial.new()
	rock_material.shader = load("res://shaders/natural_rock.gdshader")
	for group in range(8):
		var reed_batch : MultiMeshInstance3D = _natural_batch("RiverReeds_%d" % group, _rice_mesh(), reeds[group], reed_material, 150.0)
		if reed_batch != null : shore_reed_batches.append(reed_batch)
		_natural_batch("ShoreRocks_%d" % group, rock_mesh, rocks[group], rock_material, 185.0)
	set_quality(quality_mode)


func _natural_batch(name_value : String, mesh : Mesh, transforms : Array, material : Material, visibility : float) -> MultiMeshInstance3D:
	if transforms.is_empty() : return null
	var multi = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()) : multi.set_instance_transform(index, transforms[index])
	var batch = MultiMeshInstance3D.new()
	batch.name = name_value
	batch.multimesh = multi
	batch.material_override = material
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.visibility_range_end = visibility
	batch.visibility_range_end_margin = 10.0
	add_child(batch)
	return batch


func set_quality(mode : String) -> void:
	super.set_quality(mode)
	for batch in shore_reed_batches:
		batch.multimesh.visible_instance_count = int(batch.multimesh.instance_count * (0.6 if mode == "low" else 1.0))
	if _landscape_details != null : _landscape_details.set_quality(mode)


func get_environment_metrics() -> Dictionary:
	var result : Dictionary = super.get_environment_metrics()
	if _landscape_details != null : result.merge(_landscape_details.metrics)
	return result


func _build_native_towns() -> void:
	if not _profile_data.get("buildings", []).is_empty():
		_build_source_buildings()
		return
	var rng = RandomNumberGenerator.new()
	rng.seed = 198713
	var placements : Array = []
	for city in _profile_data.get("cities", []):
		var columns : int = maxi(2, int(city.size.x / 21.0))
		var rows : int = maxi(2, int(city.size.y / 21.0))
		for row in range(rows):
			for column in range(columns):
				if rng.randf() < 0.08 : continue
				var point : Vector2 = city.position + Vector2((column + 0.5) / columns, (row + 0.5) / rows) * city.size
				if terrain_profile.is_water(point) or terrain_profile.is_road(point) : continue
				var dimensions = Vector2(rng.randf_range(1.5, 2.1), rng.randf_range(1.7, 2.3))
				if row == 0 and column == 0 : dimensions = Vector2(2.3, 3.6)
				placements.append(_building_placement(point, dimensions, 0.0 if rng.randf() > 0.4 else PI * 0.5, placements.size()))
	building_count = placements.size()
	RuralBuildings.build(self, placements, _building_ground_height)


func _build_source_buildings() -> void:
	var placements : Array = []
	var index : int = 0
	for building in _profile_data.buildings:
		if str(building.get("building_kind", "")) == "jsa_hut": continue
		var point : Vector2 = building.pos
		var polygon : PackedVector2Array = building.polygon
		var angle : float = float(building.angle)
		var along = Vector2.from_angle(angle)
		var across = along.orthogonal()
		var low = Vector2(INF, INF)
		var high = Vector2(-INF, -INF)
		for vertex in polygon:
			var coordinate = Vector2(vertex.dot(across), vertex.dot(along))
			low = low.min(coordinate)
			high = high.max(coordinate)
		var dimensions : Vector2 = (high - low) * MAP_SCALE
		if polygon.size() < 3 : dimensions = Vector2(1.1, 2.0)
		var placement : Dictionary = _building_placement(point, dimensions, -angle - PI * 0.5, index)
		placement["seed"] = int(building.get("layout_seed", index))
		for key in ["building_kind", "style", "density", "storeys"]:
			if building.has(key) : placement[key] = building[key]
		if building.has("road_anchor"):
			var anchor : Vector2 = building.road_anchor
			var setback : float = 0.0
			for record in _profile_data.get("road_records", []):
				var road : PackedVector2Array = record.points
				for segment in range(road.size() - 1):
					if anchor.distance_to(Geometry2D.get_closest_point_to_segment(anchor, road[segment], road[segment + 1])) < 0.2:
						setback = maxf(setback, float(record.width) * 0.5 + (0.0 if str(building.get("density", "")) == "farm" else UrbanStreets.SIDEWALK_WIDTH))
			placement["road_connection"] = sample_world(anchor.move_toward(point, setback))
		placements.append(placement)
		index += 1
	building_count = placements.size()
	RuralBuildings.build(self, placements, _building_ground_height)
