extends RefCounted



const MAP_SCALE : float = 0.1
const WORLD_SIZE := Vector2(2400, 1600)
const CELL : float = 80.0
const MAX_GRASS : int = 7500
const MAX_SHRUBS : int = 450
const PLANT_SHADER = preload("res://shaders/native_verge_plants.gdshader")
var batches : Array[MultiMeshInstance3D] = []
var metrics : Dictionary = {"verge_grass" : 0, "verge_shrubs" : 0, "detail_batches" : 0}
var _parent : Node3D
var _profile
var _data : Dictionary
var _shore
var _lots : Array[Dictionary]
var _road_cells : Dictionary = {}
var _building_cells : Dictionary = {}


func _init(parent : Node3D, profile, data : Dictionary, shore, lots : Array[Dictionary]) -> void:
	_parent = parent
	_profile = profile
	_data = data
	_shore = shore
	_lots = lots

	for record in data.get("road_records", []):
		var points : PackedVector2Array = record.points
		for index in range(points.size() - 1):
			var radius : float = float(record.width) * 0.5 + 12.0
			_index(_road_cells, Rect2(points[index].min(points[index + 1]) - Vector2.ONE * radius, points[index].max(points[index + 1]) - points[index].min(points[index + 1]) + Vector2.ONE * radius * 2.0), [points[index], points[index + 1], radius])
	for building in data.get("buildings", []):
		var polygon : PackedVector2Array = building.polygon
		if polygon.size() < 3 : continue
		var bounds := Rect2(polygon[0], Vector2.ZERO)
		for vertex in polygon : bounds = bounds.expand(vertex)
		if building.has("road_anchor") : bounds = bounds.expand(building.road_anchor)
		_index(_building_cells, bounds.grow(22.0), building)


func _index(table : Dictionary, bounds : Rect2, value) -> void:
	var low := Vector2i((bounds.position / CELL).floor())
	var high := Vector2i((bounds.end / CELL).floor())
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var key := Vector2i(x, y)
			if not table.has(key) : table[key] = []
			table[key].append(value)


func clear_at(point : Vector2, footprint_margin : float = 7.0) -> bool:
	if point.x < 10 or point.y < 10 or point.x > WORLD_SIZE.x - 10 or point.y > WORLD_SIZE.y - 10 : return false
	if _profile.is_water(point) or _profile.is_bridge(point) or _profile.is_road(point) : return false
	var cell := Vector2i((point / CELL).floor())
	for segment in _road_cells.get(cell, []):
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])) < float(segment[2]) * float(segment[2]) : return false
	for building in _building_cells.get(cell, []):
		var polygon : PackedVector2Array = building.polygon
		if Geometry2D.is_point_in_polygon(point, polygon) : return false
		for edge in range(polygon.size()):
			if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, polygon[edge], polygon[(edge + 1) % polygon.size()])) < footprint_margin * footprint_margin : return false


		if building.has("road_anchor") and point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, building.pos, building.road_anchor)) < 81.0 : return false
	for square in _data.get("public_spaces", []):
		var polygon : PackedVector2Array = square.polygon
		if Geometry2D.is_point_in_polygon(point, polygon) : return false
		for edge in range(polygon.size()):
			if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, polygon[edge], polygon[(edge + 1) % polygon.size()])) < footprint_margin * footprint_margin : return false
	return true


func _field_edge(point : Vector2) -> float:
	var nearest : float = INF
	for lot in _lots:
		var local : Vector2 = (point - Vector2(lot.center)).rotated(-float(lot.angle)).abs() - Vector2(lot.half)
		if local.x < 0 and local.y < 0 : return -1.0
		nearest = minf(nearest, local.max(Vector2.ZERO).length())
	return nearest


func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19870917
	var pattern := FastNoiseLite.new()
	pattern.seed = 90872
	pattern.frequency = 0.026
	var grass : Array = []
	var shrubs : Array = []
	for index in range(8):
		grass.append([])
		shrubs.append([])


	for row in range(123):
		for column in range(185):
			var point := Vector2(9 + column * 13, 9 + row * 13) + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
			var bank : float = _shore.distance_at(point)
			if bank < 0.45 : continue
			var field_edge : float = _field_edge(point)
			if field_edge < 0 : continue
			var roughness : float = pattern.get_noise_2dv(point)
			var near_field : bool = field_edge < 18.0
			var near_bank : bool = bank < 3.2
			var near_town : bool = false
			for city in _data.get("cities", []):
				var area : Rect2 = city
				if area.grow(22.0).has_point(point):
					near_town = true
					break
			var meadow_island : bool = roughness > 0.29 and (column + row) % 3 == 0 and _profile.terrain_at(point) == "open"
			if not (near_field or near_bank or near_town or meadow_island) : continue
			if roughness < (-0.36 if near_field else -0.05) : continue
			if not clear_at(point) : continue
			var group : int = clampi(int(point.x / 600.0), 0, 3) + clampi(int(point.y / 800.0), 0, 1) * 4
			var clumps : int = rng.randi_range(2, 4) if near_field or near_bank else rng.randi_range(1, 2)
			for clump in range(clumps):
				var position := point + Vector2(rng.randf_range(-3.1, 3.1), rng.randf_range(-3.1, 3.1))
				if _field_edge(position) < 0 or not clear_at(position, 5.0) : continue
				var factor : float = rng.randf_range(0.65, 1.2)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(factor * rng.randf_range(0.85, 1.25), factor, factor))
				grass[group].append(Transform3D(basis, _parent.sample_world(position, -0.012)))
			if (near_bank or near_town or near_field) and roughness > 0.04 and rng.randf() < 0.21 and clear_at(point, 11.0):
				var factor : float = rng.randf_range(0.65, 1.18)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(factor, factor * rng.randf_range(0.8, 1.2), factor))
				shrubs[group].append(Transform3D(basis, _parent.sample_world(point, -0.02)))
	_trim_groups(grass, MAX_GRASS)
	_trim_groups(shrubs, MAX_SHRUBS)
	var grass_mesh : ArrayMesh = _grass_mesh()
	var shrub_mesh : ArrayMesh = _shrub_mesh()
	var grass_material := ShaderMaterial.new()
	grass_material.shader = PLANT_SHADER
	var shrub_material := ShaderMaterial.new()
	shrub_material.shader = PLANT_SHADER
	shrub_material.set_shader_parameter("plant_kind", 1.0)
	for group in range(8):
		_batch("RoughVergeGrass_%d" % group, grass_mesh, grass[group], grass_material, 145.0)
		_batch("LowVergeShrubs_%d" % group, shrub_mesh, shrubs[group], shrub_material, 185.0)
		metrics.verge_grass += grass[group].size()
		metrics.verge_shrubs += shrubs[group].size()
	metrics.detail_batches = batches.size()
	metrics["verge_triangles"] = int(metrics.verge_grass) * 18 + int(metrics.verge_shrubs) * 42


func _trim_groups(groups : Array, maximum : int) -> void:
	var total : int = 0
	for group in groups : total += group.size()
	if total <= maximum : return
	for index in range(groups.size()):
		var source : Array = groups[index]
		var count : int = floori(float(source.size()) * maximum / total)
		var kept : Array = []


		for slot in range(count) : kept.append(source[floori(float(slot) * source.size() / count)])
		groups[index] = kept


func _batch(name_value : String, mesh : Mesh, transforms : Array, material : Material, visibility : float) -> void:
	if transforms.is_empty() : return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()) : multi.set_instance_transform(index, transforms[index])
	var batch := MultiMeshInstance3D.new()
	batch.name = name_value
	batch.multimesh = multi
	batch.material_override = material
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.visibility_range_end = visibility
	batch.visibility_range_end_margin = 12.0
	batch.extra_cull_margin = 0.12
	_parent.add_child(batch)
	batches.append(batch)


func set_quality(mode : String) -> void:
	for batch in batches:
		batch.multimesh.visible_instance_count = int(batch.multimesh.instance_count * (0.48 if mode == "low" else 1.0))


static func _grass_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in range(6):
		var angle : float = blade * TAU / 6.0 + sin(blade * 2.7) * 0.13
		var direction := Vector3(cos(angle), 0, sin(angle))
		var side := direction.cross(Vector3.UP) * (0.018 + float(blade % 2) * 0.006)
		var height : float = 0.17 + float((blade * 5) % 7) * 0.014
		var middle := direction * 0.06 + Vector3.UP * height * 0.62
		var tip := direction * (0.14 + float(blade % 3) * 0.018) + Vector3.UP * height
		var vertices : Array[Vector3] = [-side, side, middle - side * 0.52, middle + side * 0.52, tip]
		for index in [0, 2, 1, 1, 2, 3, 2, 4, 3]:
			tool.set_color([Color("707b43"), Color("617642"), Color("87905a")][blade % 3].srgb_to_linear())
			tool.set_uv(Vector2(0, vertices[index].y / 0.26))
			tool.add_vertex(vertices[index])
	tool.generate_normals()
	return tool.commit()


static func _shrub_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for crown in range(3):
		var center : Vector3 = [Vector3(-0.1, 0.0, 0.02), Vector3(0.11, 0.0, 0.03), Vector3(0.0, 0.06, -0.09)][crown]
		var radius : float = [0.2, 0.17, 0.18][crown]
		var height : float = [0.32, 0.26, 0.36][crown]
		for segment in range(7):
			var angle : float = float(segment) * TAU / 7.0
			var next : float = float(segment + 1) * TAU / 7.0
			var first := center + Vector3(cos(angle) * radius, height * 0.49, sin(angle) * radius)
			var last := center + Vector3(cos(next) * radius, height * 0.49, sin(next) * radius)
			var top := center + Vector3(0, height, 0)
			var bottom := center + Vector3(0, 0.025, 0)
			for vertex in [first, top, last, first, last, bottom]:
				tool.set_color([Color("4d6540"), Color("596f42"), Color("63764c")][(segment + crown) % 3].srgb_to_linear())
				tool.set_uv(Vector2(0, clampf(vertex.y / 0.42, 0, 1)))
				tool.add_vertex(vertex)
	tool.generate_normals()
	return tool.commit()
