extends RefCounted


const MAP_SCALE : float = 0.1
const SIDEWALK_WIDTH : float = 5.0
const PAVING_SHADER = preload("res://shaders/urban_paving.gdshader")


static func build(parent : Node3D, data : Dictionary, height_sampler : Callable) -> void:
	var surfaces : Array[SurfaceTool] = []
	for index in range(3):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces.append(surface)
	var records : Array = data.get("road_records", [])
	var lamp_positions : Array[Vector3] = []
	for road_index in range(records.size()):
		var record : Dictionary = records[road_index]
		var points : PackedVector2Array = record.points
		var radius : float = float(record.width) * 0.5
		for segment in range(points.size() - 1):
			var first : Vector2 = points[segment]
			var last : Vector2 = points[segment + 1]
			var normal : Vector2 = first.direction_to(last).orthogonal()
			var steps : int = maxi(1, ceili(first.distance_to(last) / 8.0))
			for step in range(steps):
				var from : Vector2 = first.lerp(last, float(step) / steps)
				var to : Vector2 = first.lerp(last, float(step + 1) / steps)
				var middle : Vector2 = (from + to) * 0.5
				if not _inside_town(middle, data.cities) : continue
				for side in [-1.0, 1.0]:
					var pavement : Vector2 = middle + normal * side * (radius + SIDEWALK_WIDTH * 0.5)
					if _at_junction(pavement, road_index, records) : continue
					_strip(surfaces[0], from, to, normal, side * radius, side * (radius + SIDEWALK_WIDTH), height_sampler, 0.07)
					_strip(surfaces[1], from, to, normal, side * radius, side * (radius + 0.8), height_sampler, 0.085)
					if step % 13 == 6 and side > 0.0:
						var point : Vector2 = middle + normal * (radius + SIDEWALK_WIDTH - 1.0)
						lamp_positions.append(_world(point, height_sampler, 0.07))
	for square in data.get("public_spaces", []):
		var polygon : PackedVector2Array = square.polygon
		var surface : SurfaceTool = surfaces[2] if str(square.get("kind", "")) == "worksite" else surfaces[0]

		var steps : int = maxi(1, ceili(polygon[0].distance_to(polygon[1]) / 4.0))
		for row in range(steps):
			var first : Vector2 = polygon[0].lerp(polygon[1], float(row) / steps)
			var last : Vector2 = polygon[0].lerp(polygon[1], float(row + 1) / steps)
			var across : Vector2 = polygon[3] - polygon[0]
			for column in range(steps):
				var corners : Array[Vector2] = [first + across * float(column) / steps, last + across * float(column) / steps, last + across * float(column + 1) / steps, first + across * float(column + 1) / steps]
				var positions : Array[Vector3] = []
				for corner in corners:
					positions.append(_world(corner, height_sampler, 0.065))
				_paving_quad(surface, positions)
	for index in range(surfaces.size()):
		var mesh : ArrayMesh = surfaces[index].commit()
		if mesh == null or mesh.get_surface_count() == 0 : continue
		var material := ShaderMaterial.new()
		material.shader = PAVING_SHADER
		material.set_shader_parameter("surface_kind", index + 1)
		mesh.surface_set_material(0, material)
		var node := MeshInstance3D.new()
		node.name = ["TownSidewalksAndSquares", "TownCurbs", "WorksiteGround"][index]
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	_build_lamps(parent, lamp_positions)
	parent.set_meta("urban_street_count", records.size() - 2)
	parent.set_meta("urban_square_count", data.get("public_spaces", []).size())


static func _inside_town(point : Vector2, cities : Array) -> bool:
	for city in cities:
		if Rect2(city).has_point(point) : return true
	return false


static func _at_junction(point : Vector2, own_road : int, records : Array) -> bool:
	for road_index in range(records.size()):
		if road_index == own_road : continue
		var road : PackedVector2Array = records[road_index].points
		var radius : float = float(records[road_index].width) * 0.5 + 1.0
		for segment in range(road.size() - 1):
			if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, road[segment], road[segment + 1])) < radius * radius:
				return true
	return false


static func _strip(surface : SurfaceTool, first : Vector2, last : Vector2, normal : Vector2, inner : float, outer : float, height_sampler : Callable, elevation : float) -> void:
	var corners : Array[Vector3] = [
		_world(first + normal * inner, height_sampler, elevation),
		_world(last + normal * inner, height_sampler, elevation),
		_world(last + normal * outer, height_sampler, elevation),
		_world(first + normal * outer, height_sampler, elevation)
	]
	_paving_quad(surface, corners)


static func _paving_quad(surface : SurfaceTool, corners : Array[Vector3]) -> void:
	var clockwise : bool = (corners[1] - corners[0]).cross(corners[3] - corners[0]).y < 0.0
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3]) if clockwise else PackedInt32Array([0, 2, 1, 0, 3, 2])
	for index in indices:
		_vertex(surface, corners[index])


static func _world(point : Vector2, height_sampler : Callable, elevation : float) -> Vector3:
	return Vector3(point.x * MAP_SCALE, float(height_sampler.call(point)) + elevation, point.y * MAP_SCALE)


static func _vertex(surface : SurfaceTool, point : Vector3) -> void:
	surface.set_normal(Vector3.UP)
	surface.set_uv(Vector2(point.x, point.z))
	surface.add_vertex(point)


static func _build_lamps(parent : Node3D, positions : Array[Vector3]) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("505652")
	material.roughness = 0.85
	var pole := CylinderMesh.new()
	pole.top_radius = 0.018
	pole.bottom_radius = 0.025
	pole.height = 1.65
	pole.radial_segments = 5
	var head := BoxMesh.new()
	head.size = Vector3(0.23, 0.055, 0.11)
	var arm := BoxMesh.new()
	arm.size = Vector3(0.26, 0.022, 0.022)
	var parts : Array[Dictionary] = [
		{"mesh" : pole, "offset" : Vector3(0, 0.825, 0)},
		{"mesh" : arm, "offset" : Vector3(0.11, 1.62, 0)},
		{"mesh" : head, "offset" : Vector3(0.22, 1.6, 0)}
	]
	for part in parts:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = part.mesh
		multi.mesh.material = material
		multi.instance_count = positions.size()
		for index in range(positions.size()):
			multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, positions[index] + Vector3(part.offset)))
		var node := MultiMeshInstance3D.new()
		node.name = "TownStreetFurniture"
		node.multimesh = multi
		node.visibility_range_end = 140.0
		node.visibility_range_end_margin = 15.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
