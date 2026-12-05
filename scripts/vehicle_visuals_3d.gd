extends RefCounted


const SURFACE_SHADER = preload("res://shaders/unit_vehicle_surface.gdshader")
const EQUIPMENT_SHADER = preload("res://shaders/unit_equipment.gdshader")
static var _meshes : Dictionary = {}
static var _equipment_material : ShaderMaterial
var _surface : SurfaceTool


static func source_material(original : StandardMaterial3D, height : float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE_SHADER
	material.set_shader_parameter("source_texture", original.albedo_texture)
	material.set_shader_parameter("use_texture", original.albedo_texture != null)
	material.set_shader_parameter("base_colour", original.albedo_color)
	material.set_shader_parameter("source_height", height)
	return material


static func offset_material(original : Material, origin : Vector3) -> Material:
	if original is ShaderMaterial and original.shader == SURFACE_SHADER:
		var material : ShaderMaterial = original.duplicate()
		material.set_shader_parameter("mesh_origin", origin)
		return material
	return original


static func add_fittings(wrapper : Node3D, body : MeshInstance3D, kind : String, team : int, bounds : AABB) -> void:
	if kind not in ["tank", "transport", "command", "recon", "aa", "artillery", "supply"] : return
	var turret : Node3D = wrapper.get_meta("turret") if wrapper.has_meta("turret") else null
	var rotating_fittings : bool = is_instance_valid(turret) and not (kind == "artillery" and team == 1)
	var parts : int = 2 if rotating_fittings else 1
	for part in range(parts):
		var key : String = "%s_%d_%d" % [kind, team, part]
		if not _meshes.has(key):
			var builder = load("res://scripts/vehicle_visuals_3d.gd").new()
			_meshes[key] = builder._build(kind, team, bounds, turret.position if part == 1 else Vector3.ZERO, part == 1)
		var mesh : ArrayMesh = _meshes[key]
		if mesh == null : continue
		var fittings := MeshInstance3D.new()
		fittings.name = "TurretEquipment" if part == 1 else "HullEquipment"
		fittings.mesh = mesh
		fittings.visibility_range_end = 100.0
		fittings.visibility_range_end_margin = 12.0
		if part == 1 : turret.add_child(fittings)
		else : body.add_child(fittings)
	wrapper.set_meta("enhanced_vehicle", true)


func _build(kind : String, team : int, bounds : AABB, pivot : Vector3, turret : bool) -> ArrayMesh:
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width : float = bounds.size.x
	var height : float = bounds.size.y
	var length : float = bounds.size.z
	var canvas := Color("777961") if team == 0 else Color("79745b")
	var strap := Color("464c3d")
	var steel := Color("4c534e")
	if turret:

		for side in [-1.0, 1.0]:
			var center := Vector3(side * width * 0.21, height * 0.82, length * 0.15) - pivot
			var size_value := Vector3(width * 0.24, height * 0.15, length * 0.095)
			_chamfered_box(size_value, center, canvas, 0.16)
			for band in [-0.25, 0.25]:
				_box(Vector3(size_value.x * 0.13, size_value.y * 1.04, size_value.z * 1.03), center + Vector3(band * size_value.x, 0, 0), strap)
		var aerial := Vector3(-width * 0.28, height * 0.86, length * 0.19) - pivot
		_antenna(aerial, length * 0.21, steel)
		for side in [-1.0, 1.0]:
			_handle(Vector3(side * width * 0.25, height * 0.84, length * 0.045) - pivot, width * 0.12, length * 0.007, steel)
	else :
		var roof : float = height * 0.56
		if kind in ["tank", "artillery"] and not (kind == "artillery" and team == 1):
			for side in [-1.0, 1.0]:
				var center := Vector3(side * width * 0.32, height * 0.48, length * 0.32)
				_chamfered_box(Vector3(width * 0.18, height * 0.13, length * 0.08), center, canvas, 0.12)
				_handle(center + Vector3(0, height * 0.08, 0), width * 0.1, length * 0.006, steel)
		elif kind in ["transport", "command", "aa"]:
			roof = height * 0.78
			var aerial := Vector3(-width * 0.32, roof, length * 0.23)
			_antenna(aerial, length * (0.27 if kind == "command" else 0.16), steel)
			var center := Vector3(width * 0.29, roof, length * 0.23)
			_chamfered_box(Vector3(width * 0.21, height * 0.11, length * 0.09), center, canvas, 0.15)
			_box(Vector3(width * 0.035, height * 0.115, length * 0.095), center, strap)
		elif kind == "recon":
			_antenna(Vector3(-width * 0.35, height * 0.62, length * 0.3), length * 0.27, steel)
		elif kind in ["supply", "artillery"]:
			for side in [-1.0, 1.0]:
				var center := Vector3(side * width * 0.38, height * 0.35, length * 0.37)
				_chamfered_box(Vector3(width * 0.16, height * 0.19, length * 0.065), center, canvas, 0.1)
				_handle(center + Vector3(0, height * 0.105, 0), width * 0.09, length * 0.006, steel)
	_surface.index()
	_surface.generate_tangents()
	var mesh : ArrayMesh = _surface.commit()
	if _equipment_material == null:
		_equipment_material = ShaderMaterial.new()
		_equipment_material.shader = EQUIPMENT_SHADER
	mesh.surface_set_material(0, _equipment_material)
	return mesh


func _antenna(base : Vector3, height : float, colour : Color) -> void:
	for index in range(3):
		var radius : float = height * (0.007 - index * 0.0015)
		var segment_height : float = height / 3.0
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = radius
		mesh.top_radius = radius * 0.75
		mesh.height = segment_height
		mesh.radial_segments = 5
		_append(mesh, Transform3D(Basis.IDENTITY, base + Vector3(0, segment_height * (index + 0.5), 0)), colour, 3.0)


func _handle(center : Vector3, width : float, thickness : float, colour : Color) -> void:
	_box(Vector3(width, thickness, thickness), center + Vector3(0, thickness * 2.0, 0), colour, 3.0)
	for side in [-1.0, 1.0]:
		_box(Vector3(thickness, thickness * 2.0, thickness), center + Vector3(side * width * 0.43, thickness, 0), colour, 3.0)


func _box(size_value : Vector3, center : Vector3, colour : Color, finish : float = 2.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size_value
	_append(mesh, Transform3D(Basis.IDENTITY, center), colour, finish)


func _chamfered_box(size_value : Vector3, center : Vector3, colour : Color, bevel : float) -> void:
	var half := size_value * 0.5
	var rings : Array[PackedVector3Array] = []
	for level in range(3):
		var points := PackedVector3Array()
		var scale_value : float = 0.82 if level != 1 else 1.0
		var y : float = [-half.y, half.y * 0.28, half.y][level]
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var first := Vector3(corner.x * half.x * (1.0 - bevel), y, corner.y * half.z)
			var last := Vector3(corner.x * half.x, y, corner.y * half.z * (1.0 - bevel))
			if corner.x * corner.y < 0.0:
				points.append(center + Vector3(first.x * scale_value, first.y, first.z * scale_value))
				points.append(center + Vector3(last.x * scale_value, last.y, last.z * scale_value))
			else :
				points.append(center + Vector3(last.x * scale_value, last.y, last.z * scale_value))
				points.append(center + Vector3(first.x * scale_value, first.y, first.z * scale_value))
		rings.append(points)
	for level in range(2):
		for edge in range(8):
			var next : int = (edge + 1) % 8
			_quad(rings[level][edge], rings[level][next], rings[level + 1][next], rings[level + 1][edge], colour)
	for edge in range(8):
		_triangle(center + Vector3(0, half.y, 0), rings[2][edge], rings[2][(edge + 1) % 8], colour)


func _append(mesh : Mesh, transform : Transform3D, colour : Color, finish : float) -> void:
	var arrays : Array = mesh.surface_get_arrays(0)
	var vertices : PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals : PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices : PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index in indices:
		_surface.set_color(colour)
		_surface.set_uv(Vector2(vertices[index].x, vertices[index].z))
		_surface.set_uv2(Vector2(finish, 0))
		_surface.set_normal(transform.basis * normals[index])
		_surface.add_vertex(transform * vertices[index])


func _quad(first : Vector3, second : Vector3, third : Vector3, fourth : Vector3, colour : Color) -> void:
	_triangle(first, second, third, colour)
	_triangle(first, third, fourth, colour)


func _triangle(first : Vector3, second : Vector3, third : Vector3, colour : Color) -> void:
	var normal : Vector3 = (third - first).cross(second - first).normalized()
	for point in [first, second, third]:
		_surface.set_color(colour)
		_surface.set_normal(normal)
		_surface.set_uv(Vector2(point.x, point.z))
		_surface.set_uv2(Vector2(2, 0))
		_surface.add_vertex(point)
