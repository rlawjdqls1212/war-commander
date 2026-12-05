extends RefCounted




const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const INFANTRY_SHADER = preload("res://scripts/infantry_visuals_3d.gdshader")
var _meshes : Dictionary = {}
var _builder : SurfaceTool
var _bone : int = 0
var _fabric : int = 0
var _color : Color
var _uniform : Color
var _canvas : Color
var _strap : Color
var _skin : Color
var _metal : Color = Color("343b36")
var _boot : Color = Color("30332c")


func build_squad(kind : String, team : int, height : float, formation : Array[Vector3]) -> Node3D:
	var kit : String = kind if kind in ["light_infantry", "mg_team", "field_engineers"] else "rifleman"
	var cache_key := "%s_%d" % [kit, team]
	if not _meshes.has(cache_key):
		_meshes[cache_key] = _build_rifleman(team, kit)
	var root = Node3D.new()
	root.name = "ArticulatedRifleSquad"
	var count : int = UnitCatalog.squad_size(kind, team)
	var multi = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = _meshes[cache_key]
	multi.instance_count = count
	var rest : Array[Transform3D] = []
	var formation_bounds := AABB()
	for index in range(count):
		var basis = Basis(Vector3.UP, -PI * 0.5 + sin(index * 2.4) * 0.045).scaled(Vector3.ONE * height)
		var transform = Transform3D(basis, formation[index])
		var soldier_bounds : AABB = transform * multi.mesh.get_aabb()
		formation_bounds = soldier_bounds if index == 0 else formation_bounds.merge(soldier_bounds)
		multi.set_instance_transform(index, transform)
		multi.set_instance_color(index, Color.WHITE)
		multi.set_instance_custom_data(index, Color(fposmod(index * 0.381966 + team * 0.21, 1.0), float(index == 0), 0, 1))
		rest.append(transform)
	multi.custom_aabb = formation_bounds.grow(height * 0.15)
	var batch = MultiMeshInstance3D.new()
	batch.name = "ArticulatedRiflemen"
	batch.multimesh = multi

	batch.extra_cull_margin = height * 0.25
	var material = ShaderMaterial.new()
	material.shader = INFANTRY_SHADER
	batch.material_override = material
	root.add_child(batch)
	root.set_meta("infantry_batch", batch)
	root.set_meta("infantry_rest", rest)
	root.set_meta("infantry_material", material)
	root.set_meta("enhanced_infantry", true)
	root.set_meta("squad_size", count)
	root.set_meta("visual_height", height)
	root.set_meta("visual_length", height * 0.84)
	var muzzle = Node3D.new()
	muzzle.name = "RifleMuzzle"
	muzzle.position = formation[0] + Vector3(height * 0.46, height * 0.69, -height * 0.035)
	root.add_child(muzzle)
	root.set_meta("muzzle", muzzle)
	return root


func animate(root : Node3D, unit : Dictionary, clock : float, delta : float) -> void:
	var batch : MultiMeshInstance3D = root.get_meta("infantry_batch")
	var maximum : int = int(root.get_meta("squad_size"))
	var health_ratio : float = clampf(float(unit.get("hp", maximum)) / maxf(0.001, float(unit.get("max_hp", maximum))), 0.0, 1.0)
	var living : int = clampi(ceili(maximum * health_ratio), 0, maximum)
	if batch.multimesh.visible_instance_count != living : batch.multimesh.visible_instance_count = living
	# The stride follows rendered displacement, so stopped/blocked soldiers do not
	# run in place and camera interpolation cannot make their feet skate.
	var previous : Vector3 = root.get_meta("infantry_previous_position", root.position)
	var displacement : float = Vector2(root.position.x - previous.x, root.position.z - previous.z).length()
	root.set_meta("infantry_previous_position", root.position)
	var height : float = maxf(0.1, float(root.get_meta("visual_height", 0.5)))
	var velocity : Vector2 = unit.get("velocity", Vector2.ZERO)
	var world_speed : float = velocity.length() * 0.1
	var moving : bool = bool(unit.get("moving", false)) and world_speed > 0.015
	var desired : float = clampf(world_speed / (height * 0.55), 0.0, 1.0) if moving else 0.0
	var amount : float = move_toward(float(root.get_meta("infantry_run_blend", 0.0)), desired, delta * 5.0)
	root.set_meta("infantry_run_blend", amount)
	var phase : float = float(root.get_meta("infantry_gait_phase", 0.0))
	if delta > 0.0 and moving:
		var travel : float = minf(displacement, maxf(0.02, world_speed * delta * 1.6))
		# Shorter walking steps must advance at the same ground speed, including
		# acceleration and suppression, rather than sliding during a partial blend.
		phase = fposmod(phase + travel / (height * 0.70 * maxf(amount, 0.15)) * TAU, TAU)
	root.set_meta("infantry_gait_phase", phase)
	var lean : float = lerpf(float(root.get_meta("infantry_turn_lean", 0.0)), clampf(float(unit.get("turn_rate", 0.0)) * 0.014, -0.065, 0.065), 1.0 - exp(-delta * 8.0))
	root.set_meta("infantry_turn_lean", lean)
	var material : ShaderMaterial = batch.material_override
	material.set_shader_parameter("animation_time", clock)
	material.set_shader_parameter("gait_phase", phase)
	material.set_shader_parameter("running", amount)
	material.set_shader_parameter("turn_lean", lean * amount)
	material.set_shader_parameter("aiming", 1.0 if not moving and int(unit.get("attack_target", -1)) >= 0 else 0.0)


func cached_mesh_count() -> int:
	return _meshes.size()


func _build_rifleman(team : int, kit : String) -> ArrayMesh:
	_uniform = Color("657150") if team == 0 else Color("777451")
	_canvas = Color("7b8058") if team == 0 else Color("918960")
	_strap = Color("3e4834") if team == 0 else Color("57583d")
	_skin = Color("b08e6e") if team == 0 else Color("ac8969")
	_builder = SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)

	_part(0, 0, _uniform)
	_torso()
	_part(0, 3, _strap)
	_box(Vector3(0.223, 0.027, 0.132), Vector3(0, 0.529, 0.005))

	_part(0, 3, _canvas.darkened(0.05))
	if kit == "light_infantry":
		_segment(Vector3(-.10,.638,.096),Vector3(.10,.638,.096),.032,.032,8)
	else:
		_rounded_box(Vector3(0.159, 0.218, 0.073), Vector3(0, 0.666, 0.107), 0.016)
	_part(0, 3, _canvas.lightened(0.04))
	if kit != "light_infantry":
		_rounded_box(Vector3(0.168, 0.055, 0.082), Vector3(0, 0.759, 0.11), 0.01)
	_part(0, 3, _strap)
	_box(Vector3(0.017, 0.196, 0.079), Vector3(-0.052, 0.672, 0.112))
	_box(Vector3(0.017, 0.196, 0.079), Vector3(0.052, 0.672, 0.112))
	if kit == "field_engineers":
		# Tool roll, folding spade and canvas tool case share the torso rig.
		_part(0, 3, _canvas.lightened(.13))
		_segment(Vector3(-.132,.769,.126), Vector3(.132,.769,.126),.044,.044,10)
		_rounded_box(Vector3(.081,.091,.092),Vector3(.132,.536,.053),.008)
		_part(0, 3, _strap)
		for x in [-.070,.070]:
			_segment(Vector3(x,.769,.126), Vector3(x+.012,.769,.126),.046,.046,8)
		_part(0, 4, Color("907456"))
		_segment(Vector3(-.12,.535,.137),Vector3(.086,.817,.145),.011,.011,8)
		_part(0, 4, _metal)
		_box(Vector3(.060,.088,.017),Vector3(-.091,.568,.147),Vector3(0,0,-.62))

	_segment(Vector3(-0.086, 0.769, -0.004), Vector3(-0.064, 0.544, -0.068), 0.01, 0.01, 6)
	_segment(Vector3(0.086, 0.769, -0.004), Vector3(0.064, 0.544, -0.068), 0.01, 0.01, 6)
	_part(0, 3, _canvas)
	for x in [-0.078, -0.027, 0.027, 0.078]:
		_rounded_box(Vector3(0.041, 0.069, 0.035), Vector3(x, 0.565, -0.079), 0.006)
	_part(0, 3, _strap.lightened(0.08))
	for x in [-0.078, -0.027, 0.027, 0.078]:
		_box(Vector3(0.029, 0.009, 0.038), Vector3(x, 0.591, -0.079))
	_part(0, 4, Color("777a62"))
	_box(Vector3(0.022, 0.018, 0.005), Vector3(0, 0.529, -0.065))

	_part(0, 3, _canvas.darkened(0.1))
	_ellipsoid(Vector3(-0.122, 0.516, 0.032), Vector3(0.035, 0.052, 0.027), 8, 5)
	_rounded_box(Vector3(0.048, 0.065, 0.042), Vector3(0.111, 0.516, 0.035), 0.007)

	_part(1, 1, _skin.darkened(0.08))
	_segment(Vector3(0, 0.795, 0), Vector3(0, 0.862, -0.002), 0.029, 0.028, 8)
	_part(1, 1, _skin)
	_ellipsoid(Vector3(0, 0.898, -0.008), Vector3(0.049, 0.068, 0.047), 10, 7)
	_ellipsoid(Vector3(-0.049, 0.893, -0.002), Vector3(0.01, 0.019, 0.011), 6, 4)
	_ellipsoid(Vector3(0.049, 0.893, -0.002), Vector3(0.01, 0.019, 0.011), 6, 4)
	_ellipsoid(Vector3(0, 0.9, -0.056), Vector3(0.01, 0.015, 0.011), 6, 4)
	_part(1, 1, _skin.darkened(0.24))
	_box(Vector3(0.037, 0.004, 0.004), Vector3(0, 0.913, -0.052))
	_box(Vector3(0.019, 0.003, 0.003), Vector3(0, 0.872, -0.049))

	_part(1, 2, _uniform.darkened(0.12))
	if kit == "light_infantry":
		_ellipsoid(Vector3(0,.949,0),Vector3(.061,.031,.062),10,5)
		_box(Vector3(.085,.009,.046),Vector3(0,.942,-.061))
	else:
		_helmet()
	_part(1, 3, _strap.darkened(0.12))
	_segment(Vector3(-0.056, 0.931, 0.003), Vector3(-0.032, 0.851, -0.012), 0.004, 0.004, 5)
	_segment(Vector3(0.056, 0.931, 0.003), Vector3(0.032, 0.851, -0.012), 0.004, 0.004, 5)
	_segment(Vector3(-0.032, 0.851, -0.012), Vector3(0.032, 0.851, -0.012), 0.004, 0.004, 5)

	_leg(true)
	_leg(false)

	_arm(Vector3(-0.107, 0.756, 0), Vector3(-0.151, 0.634, -0.084), Vector3(-0.012, 0.678, -0.258))
	_arm(Vector3(0.107, 0.756, 0), Vector3(0.155, 0.625, -0.039), Vector3(0.048, 0.663, -0.15))
	_rifle(team)
	if kit == "mg_team":
		# All members carry the distinctive ammunition case. The lead soldier's
		# heavier weapon shares the arm rig and disappears with its instance.
		_part(0, 3, _canvas)
		_rounded_box(Vector3(.078,.093,.115),Vector3(-.119,.544,.037),.009)
		_part(9, 4, _metal)
		_box(Vector3(.05,.055,.17),Vector3(.035,.697,-.216))
		_segment(Vector3(.035,.691,-.28),Vector3(.035,.682,-.58),.013,.009,8)
		for side in [-1.0,1.0]:
			_segment(Vector3(.035,.681,-.43),Vector3(.035+side*.034,.628,-.395),.006,.004,5)
		_part(9, 3, _canvas.darkened(.16))
		_box(Vector3(.066,.058,.073),Vector3(.080,.664,-.223))
	var result : ArrayMesh = _builder.commit()
	result = _clockwise_mesh(result)
	_builder = null
	return result


func _leg(left : bool) -> void:
	var side : float = -1.0 if left else 1.0
	var hip = Vector3(side * 0.069, 0.51, 0.004)
	var knee = Vector3(side * 0.078, 0.284, -0.063 if left else 0.042)
	var ankle = Vector3(side * 0.079, 0.067, -0.043 if left else 0.064)
	var thigh_bone : int = 2 if left else 5
	_part(thigh_bone, 0, _uniform)
	_segment(hip, knee, 0.057, 0.043, 9)
	_part(thigh_bone, 0, _uniform.darkened(0.08))
	_rounded_box(Vector3(0.045, 0.073, 0.05), hip.lerp(knee, 0.45) + Vector3(side * 0.044, 0, 0.003), 0.007)
	_part(thigh_bone + 1, 0, _uniform)
	_segment(knee, ankle, 0.043, 0.032, 9)

	_ellipsoid(knee, Vector3(0.043, 0.038, 0.043), 8, 5)
	_part(thigh_bone + 1, 0, _uniform.darkened(0.12))
	_segment(ankle + Vector3(0, 0.041, 0), ankle + Vector3(0, 0.012, 0), 0.035, 0.032, 8)
	_part(thigh_bone + 2, 5, _boot)
	_ellipsoid(ankle + Vector3(0, -0.013, -0.017), Vector3(0.034, 0.05, 0.058), 9, 5)
	_ellipsoid(ankle + Vector3(0, -0.041, -0.035), Vector3(0.035, 0.026, 0.069), 10, 5)
	_part(thigh_bone + 2, 5, _boot.darkened(0.17))
	_rounded_box(Vector3(0.069, 0.014, 0.134), ankle + Vector3(0, -0.06, -0.032), 0.006)
	_part(thigh_bone + 2, 5, _boot.lightened(0.16))
	for row in range(3):
		_segment(ankle + Vector3(-0.018, -0.01 - float(row) * 0.011, -0.052 - float(row) * 0.006), ankle + Vector3(0.018, -0.01 - float(row) * 0.011, -0.052 - float(row) * 0.006), 0.002, 0.002, 4)


func _arm(shoulder : Vector3, elbow : Vector3, hand : Vector3) -> void:
	_part(8, 0, _uniform)
	_ellipsoid(shoulder, Vector3(0.044, 0.044, 0.046), 8, 5)
	_segment(shoulder, elbow, 0.042, 0.032, 8)
	_ellipsoid(elbow, Vector3(0.032, 0.033, 0.032), 8, 5)
	_segment(elbow, hand.lerp(elbow, 0.13), 0.031, 0.022, 8)
	_part(8, 0, _uniform.darkened(0.17))
	_segment(hand.lerp(elbow, 0.23), hand.lerp(elbow, 0.12), 0.024, 0.022, 8)
	_part(8, 1, _skin)
	_ellipsoid(hand, Vector3(0.025, 0.02, 0.03), 8, 5)
	_ellipsoid(hand + Vector3(-0.015, 0.007, -0.01), Vector3(0.01, 0.013, 0.016), 6, 4)


func _rifle(team : int) -> void:
	_part(8, 4, _metal)
	_box(Vector3(0.027, 0.042, 0.113), Vector3(0.035, 0.687, -0.174))
	_segment(Vector3(0.035, 0.695, -0.232), Vector3(0.035, 0.681, -0.439), 0.006, 0.005, 8)
	_segment(Vector3(0.035, 0.681, -0.434), Vector3(0.035, 0.68, -0.458), 0.009, 0.008, 8)
	_box(Vector3(0.008, 0.024, 0.009), Vector3(0.035, 0.7, -0.413))
	_box(Vector3(0.012, 0.015, 0.016), Vector3(0.035, 0.718, -0.168))

	_box(Vector3(0.02, 0.058, 0.03), Vector3(0.035, 0.636, -0.205), Vector3(-0.14, 0, 0))
	_box(Vector3(0.016, 0.035, 0.019), Vector3(0.035, 0.648, -0.143), Vector3(-0.25, 0, 0))
	_box(Vector3(0.02, 0.005, 0.03), Vector3(0.035, 0.659, -0.164))
	_part(8, 4, Color("4c4936") if team == 0 else Color("705438"))
	_box(Vector3(0.026, 0.03, 0.106), Vector3(0.035, 0.691, -0.278), Vector3(-0.055, 0, 0))
	_box(Vector3(0.029, 0.049, 0.1), Vector3(0.035, 0.701, -0.068), Vector3(-0.07, 0, 0))
	_part(8, 4, _metal.darkened(0.19))
	for ring in range(5):
		_box(Vector3(0.029, 0.031, 0.004), Vector3(0.035, 0.691, -0.241 - float(ring) * 0.018))
	_box(Vector3(0.032, 0.052, 0.009), Vector3(0.035, 0.705, -0.016))


func _torso() -> void:
	var rings : Array = [
		[0.484, 0.101, 0.062], [0.548, 0.105, 0.062],
		[0.69, 0.121, 0.068], [0.756, 0.111, 0.06],
		[0.806, 0.046, 0.041]
	]
	for index in range(rings.size() - 1):
		var a : Array = rings[index]
		var b : Array = rings[index + 1]
		var lower : Array[Vector3] = [Vector3(-a[1], a[0], -a[2]), Vector3(a[1], a[0], -a[2]), Vector3(a[1], a[0], a[2]), Vector3(-a[1], a[0], a[2])]
		var upper : Array[Vector3] = [Vector3(-b[1], b[0], -b[2]), Vector3(b[1], b[0], -b[2]), Vector3(b[1], b[0], b[2]), Vector3(-b[1], b[0], b[2])]
		for side in range(4) : _quad(lower[(side + 1) % 4], lower[side], upper[side], upper[(side + 1) % 4])

	_part(0, 0, _uniform.darkened(0.12))
	_segment(Vector3(-0.038, 0.798, -0.028), Vector3(0, 0.767, -0.063), 0.008, 0.006, 5)
	_segment(Vector3(0.038, 0.798, -0.028), Vector3(0, 0.767, -0.063), 0.008, 0.006, 5)
	_part(0, 0, _uniform.lightened(0.035))
	for side in [-1.0, 1.0]:
		_box(Vector3(0.055, 0.052, 0.009), Vector3(side * 0.061, 0.698, -0.069))
		_box(Vector3(0.06, 0.011, 0.013), Vector3(side * 0.061, 0.719, -0.071))


func _helmet() -> void:

	var rings : Array = [[0.923, 0.067, 0.068], [0.936, 0.069, 0.071], [0.966, 0.06, 0.061], [0.988, 0.039, 0.04], [1.0, 0.0, 0.0]]
	for ring in range(rings.size() - 1):
		for side in range(12):
			var a : float = TAU * float(side) / 12.0
			var b : float = TAU * float(side + 1) / 12.0
			var lo : Array = rings[ring]
			var hi : Array = rings[ring + 1]
			var p0 = Vector3(cos(a) * lo[1], lo[0], sin(a) * lo[2] - 0.002)
			var p1 = Vector3(cos(b) * lo[1], lo[0], sin(b) * lo[2] - 0.002)
			var p2 = Vector3(cos(b) * hi[1], hi[0], sin(b) * hi[2] - 0.002)
			var p3 = Vector3(cos(a) * hi[1], hi[0], sin(a) * hi[2] - 0.002)
			_quad(p1, p0, p3, p2)
	_part(1, 2, _uniform.darkened(0.24))
	_segment(Vector3(-0.066, 0.93, -0.002), Vector3(0.066, 0.93, -0.002), 0.003, 0.003, 6)


func _part(bone : int, fabric : int, color : Color) -> void:
	_bone = bone
	_fabric = fabric
	_color = color


func _clockwise_mesh(source : ArrayMesh) -> ArrayMesh:


	var arrays : Array = source.surface_get_arrays(0)
	var positions : PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals : PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors : PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var bones : PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	for index in range(0, positions.size(), 3):
		var cross : Vector3 = (positions[index + 1] - positions[index]).cross(positions[index + 2] - positions[index])
		if cross.dot(normals[index] + normals[index + 1] + normals[index + 2]) > 0:
			var p : Vector3 = positions[index + 1]
			positions[index + 1] = positions[index + 2]
			positions[index + 2] = p
			var n : Vector3 = normals[index + 1]
			normals[index + 1] = normals[index + 2]
			normals[index + 2] = n
			var c : Color = colors[index + 1]
			colors[index + 1] = colors[index + 2]
			colors[index + 2] = c
			var b : Vector2 = bones[index + 1]
			bones[index + 1] = bones[index + 2]
			bones[index + 2] = b
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = bones
	var result = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var indexed = SurfaceTool.new()
	indexed.create_from(result, 0)
	indexed.index()
	return indexed.commit()


func _vertex(position : Vector3, normal : Vector3) -> void:
	_builder.set_color(_color)
	_builder.set_uv2(Vector2(_bone, _fabric))
	_builder.set_normal(normal)
	_builder.add_vertex(position)


func _quad(a : Vector3, b : Vector3, c : Vector3, d : Vector3) -> void:
	var normal : Vector3 = (b - a).cross(c - a).normalized()
	for point in [a, b, c, a, c, d] : _vertex(point, normal)


func _box(size : Vector3, center : Vector3, rotation : Vector3 = Vector3.ZERO) -> void:
	var half : Vector3 = size * 0.5
	var basis = Basis.from_euler(rotation)
	var p : Array[Vector3] = []
	for corner in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		p.append(center + basis * (corner * half))
	for face in [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]:
		_quad(p[face[0]], p[face[1]], p[face[2]], p[face[3]])


func _rounded_box(size : Vector3, center : Vector3, bevel : float) -> void:

	var x : float = size.x * 0.5
	var z : float = size.z * 0.5
	var y : float = size.y * 0.5
	var outline : Array[Vector2] = [Vector2(-x + bevel, -z), Vector2(x - bevel, -z), Vector2(x, -z + bevel), Vector2(x, z - bevel), Vector2(x - bevel, z), Vector2(-x + bevel, z), Vector2(-x, z - bevel), Vector2(-x, -z + bevel)]
	for index in range(8):
		var a : Vector2 = outline[index]
		var b : Vector2 = outline[(index + 1) % 8]
		_quad(center + Vector3(a.x, -y, a.y), center + Vector3(a.x, y, a.y), center + Vector3(b.x, y, b.y), center + Vector3(b.x, -y, b.y))
		_vertex(center + Vector3(0, y, 0), Vector3.UP)
		_vertex(center + Vector3(b.x, y, b.y), Vector3.UP)
		_vertex(center + Vector3(a.x, y, a.y), Vector3.UP)
		_vertex(center + Vector3(0, -y, 0), Vector3.DOWN)
		_vertex(center + Vector3(a.x, -y, a.y), Vector3.DOWN)
		_vertex(center + Vector3(b.x, -y, b.y), Vector3.DOWN)


func _segment(a : Vector3, b : Vector3, radius_a : float, radius_b : float, sides : int = 8) -> void:
	var direction : Vector3 = (b - a).normalized()
	var tangent : Vector3 = direction.cross(Vector3.FORWARD).normalized()
	if tangent.length_squared() < 0.1 : tangent = direction.cross(Vector3.UP).normalized()
	var bitangent : Vector3 = direction.cross(tangent).normalized()
	for side in range(sides):
		var angle_a : float = TAU * float(side) / float(sides)
		var angle_b : float = TAU * float(side + 1) / float(sides)
		var normal_a : Vector3 = tangent * cos(angle_a) + bitangent * sin(angle_a)
		var normal_b : Vector3 = tangent * cos(angle_b) + bitangent * sin(angle_b)
		var p0 : Vector3 = a + normal_a * radius_a
		var p1 : Vector3 = a + normal_b * radius_a
		var p2 : Vector3 = b + normal_b * radius_b
		var p3 : Vector3 = b + normal_a * radius_b
		for vertex in [[p0, normal_a], [p1, normal_b], [p2, normal_b], [p0, normal_a], [p2, normal_b], [p3, normal_a]] : _vertex(vertex[0], vertex[1])
		for vertex in [a, p1, p0] : _vertex(vertex, -direction)
		for vertex in [b, p3, p2] : _vertex(vertex, direction)


func _ellipsoid(center : Vector3, radii : Vector3, sides : int = 10, rows : int = 6) -> void:
	for row in range(rows):
		for side in range(sides):
			var points : Array[Vector3] = []
			var normals : Array[Vector3] = []
			for pair in [[row, side], [row, side + 1], [row + 1, side + 1], [row + 1, side]]:
				var latitude : float = -PI * 0.5 + PI * float(pair[0]) / float(rows)
				var longitude : float = TAU * float(pair[1]) / float(sides)
				var direction = Vector3(cos(latitude) * cos(longitude), sin(latitude), cos(latitude) * sin(longitude))
				points.append(center + direction * radii)
				normals.append((direction / radii).normalized())
			for index in [0, 1, 2, 0, 2, 3] : _vertex(points[index], normals[index])
