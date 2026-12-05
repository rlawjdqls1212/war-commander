extends RefCounted





const CREW_HEIGHT : float = 0.50881
const EQUIPMENT_SHADER = preload("res://shaders/unit_equipment.gdshader")
var _meshes : Dictionary = {}
var _material : ShaderMaterial
var _surface : SurfaceTool
var _finish : float = 3.0
var _olive : Color
var _dark : Color
var _steel : Color = Color("343c36")
var _rubber : Color = Color("252b26")


func build(kind : String, team : int = 0) -> Node3D:
	var root = Node3D.new()
	var model : String = ("m101a1" if team == 0 else "d44") if kind == "towed_artillery" else ("m40a1" if team == 0 else "b10")
	root.name = model.to_upper() + "CrewServedGun"
	root.set_meta("kind", kind)
	root.set_meta("team", team)
	root.set_meta("towed_gun", true)
	root.set_meta("original_asset", false)
	root.set_meta("period_model", model)
	root.set_meta("model_id", model)
	root.set_meta("scenario_year", 1976)
	root.set_meta("crew_size", 6 if kind == "towed_artillery" else 3)
	root.set_meta("visual_height", 0.78 if kind == "towed_artillery" else CREW_HEIGHT)
	root.set_meta("visual_length", (2.1 if team == 0 else 2.55) if kind == "towed_artillery" else 1.12)
	_olive = Color("59684a") if team == 0 else Color("777451")
	_dark = _olive.darkened(0.24)
	if kind == "towed_artillery":
		_build_howitzer(root, team)
	else :
		_build_recoilless(root, team)
	_build_crew(root, kind, team)


	animate(root, {"type" : kind, "setup_progress" : 1.0, "moving" : false, "hp" : 1.0, "max_hp" : 1.0, "facing" : 0.0}, 0.0, 0.0)
	return root


func animate(root : Node3D, unit : Dictionary, clock : float, delta : float, interpolation : float = 1.0) -> void:
	var progress : float = clampf(float(unit.get("setup_progress", 1.0)), 0.0, 1.0)
	var moving : bool = bool(unit.get("moving", false))
	var kind : String = str(root.get_meta("kind"))
	var shot_life : float = float(root.get_meta("artillery_shot_pose_life", 0.0))
	if kind == "towed_artillery":
		if moving or (unit.has("artillery_pose_target") and not Vector2(unit.artillery_pose_target).is_finite()):
			shot_life = 0.0
			root.set_meta("artillery_shot_pose_life", 0.0)
			if root.has_meta("artillery_shot_pose_until"):
				root.remove_meta("artillery_shot_pose_until")
		elif root.has_meta("artillery_shot_pose_until"):
			shot_life = maxf(0.0, float(root.get_meta("artillery_shot_pose_until")) - clock)
			root.set_meta("artillery_shot_pose_life", shot_life)
	var legs : Array = root.get_meta("setup_legs", [])
	for index in range(legs.size()):
		var leg : Node3D = legs[index]
		var sign_value : float = -1.0 if index == 0 else 1.0
		leg.rotation.y = sign_value * lerpf(0.045, 0.57 if kind == "towed_artillery" else 0.83, progress)
		leg.rotation.z = lerpf(-0.06, 0.0, progress)
	var wheels : Array = root.get_meta("wheels", [])
	if moving:
		for wheel in wheels:
			wheel.rotation.z = clock * 3.0
	var turret : Node3D = root.get_meta("turret")
	var facing : float = -float(unit.get("turret_facing", unit.get("facing", 0.0))) + float(unit.get("facing", 0.0))
	if kind == "towed_artillery" and shot_life > 0.0:
		var shot_heading : float = float(root.get_meta("artillery_shot_heading", unit.get("turret_facing", unit.get("facing", 0.0))))
		turret.rotation.y = -shot_heading - root.rotation.y
	else:
		turret.rotation.y = lerp_angle(turret.rotation.y, facing, minf(1.0, delta * 7.0))
	var elevation : Node3D = root.get_meta("elevation")
	var pitch : float = lerpf(0.02, 0.19 if kind == "towed_artillery" else 0.015, progress)
	if kind == "towed_artillery":
		var current : float = float(unit.get("artillery_elevation", pitch))
		pitch = lerpf(float(unit.get("prev_artillery_elevation", current)), current, clampf(interpolation, 0.0, 1.0))
		if shot_life > 0.0:
			pitch = maxf(pitch, float(root.get_meta("artillery_shot_elevation", -1.0)))
			if not root.has_meta("artillery_shot_pose_until"):
				root.set_meta("artillery_shot_pose_life", maxf(0.0, shot_life - delta))
	elevation.rotation.z = pitch
	var gun : Node3D = root.get_meta("gun")
	var recoil : float = float(root.get_meta("recoil", 0.0))
	gun.position.x = -recoil
	root.set_meta("recoil", maxf(0.0, recoil - delta * (0.9 if kind == "towed_artillery" else 2.0)))
	_animate_crew(root, unit, clock, progress, moving)
	root.set_meta("setup_visual_progress", progress)


func _build_howitzer(root : Node3D, team : int) -> void:
	_add_mesh(root, "Carriage", _mesh("field_gun_carriage", team))
	var legs : Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var leg = Node3D.new()
		leg.name = "SplitTrailLeft" if side < 0.0 else "SplitTrailRight"
		leg.position = Vector3(-0.12, 0.09, side * 0.07)
		root.add_child(leg)
		_add_mesh(leg, "TrailAndSpade", _mesh("field_gun_trail", team))
		legs.append(leg)
	root.set_meta("setup_legs", legs)
	var wheels : Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var wheel = Node3D.new()
		wheel.name = "PneumaticWheel"
		wheel.position = Vector3(0.0, 0.17, side * 0.36)
		root.add_child(wheel)
		_add_mesh(wheel, "TireRimAndBolts", _mesh("field_gun_wheel", team))
		wheels.append(wheel)
	root.set_meta("wheels", wheels)
	var turret = _add_aiming_nodes(root, Vector3(0.0, 0.43, 0.0))
	_add_mesh(turret, "CradleAndSights", _mesh("field_gun_cradle", team))
	var gun : Node3D = root.get_meta("gun")
	_add_mesh(gun, "105mmTubeAndBreech" if team == 0 else "85mmTubeAndBreech", _mesh("field_gun_barrel", team))
	var muzzle = Node3D.new()
	muzzle.name = "105mmMuzzle" if team == 0 else "85mmMuzzle"
	muzzle.position = Vector3(0.89 if team == 0 else 1.43, 0.0, 0.0)
	gun.add_child(muzzle)
	root.set_meta("muzzle", muzzle)


func _build_recoilless(root : Node3D, team : int) -> void:
	_add_mesh(root, "M79Pedestal", _mesh("m40_mount", team))
	var legs : Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var leg = Node3D.new()
		leg.name = "TripodLegLeft" if side < 0.0 else "TripodLegRight"
		leg.position = Vector3(-0.02, 0.07, side * 0.02)
		root.add_child(leg)
		_add_mesh(leg, "FoldingLeg", _mesh("m40_leg", team))
		legs.append(leg)
	root.set_meta("setup_legs", legs)
	var wheels : Array[Node3D] = []
	for side in ([0.0] if team == 0 else [-1.0, 1.0]):
		var wheel = Node3D.new()
		wheel.name = "M79TransportWheel" if team == 0 else "B10TransportWheel"
		wheel.position = Vector3(0.2, 0.08, side * 0.15)
		root.add_child(wheel)
		_add_mesh(wheel, "SmallWheel", _mesh("m40_wheel", team))
		wheels.append(wheel)
	root.set_meta("wheels", wheels)
	var turret = _add_aiming_nodes(root, Vector3(0.0, 0.33, 0.0))
	_add_mesh(turret, "TrunnionAndOpticalSight", _mesh("m40_cradle", team))
	var gun : Node3D = root.get_meta("gun")
	_add_mesh(gun, "106mmTubeAndVenturi" if team == 0 else "82mmTubeAndVenturi", _mesh("m40_barrel", team))
	var muzzle = Node3D.new()
	muzzle.name = "106mmMuzzle" if team == 0 else "82mmMuzzle"
	muzzle.position = Vector3(0.64 if team == 0 else 0.51, 0.0, 0.0)
	gun.add_child(muzzle)
	root.set_meta("muzzle", muzzle)


func _add_aiming_nodes(root : Node3D, position : Vector3) -> Node3D:
	var turret = Node3D.new()
	turret.name = "TraversingMount"
	turret.position = position
	root.add_child(turret)
	var elevation = Node3D.new()
	elevation.name = "ElevationPivot"
	turret.add_child(elevation)
	var gun = Node3D.new()
	gun.name = "RecoilingGun"
	elevation.add_child(gun)
	root.set_meta("turret", turret)
	root.set_meta("elevation", elevation)
	root.set_meta("gun", gun)
	return turret


func _build_crew(root : Node3D, kind : String, team : int) -> void:
	var deployed : Array[Vector3]
	var traveling : Array[Vector3]
	if kind == "towed_artillery":
		deployed = [Vector3(-0.30, 0.0, -0.62), Vector3(-0.32, 0.0, 0.62), Vector3(-0.75, 0.0, -0.59), Vector3(-0.85, 0.0, 0.57), Vector3(0.36, 0.0, -0.66), Vector3(-1.13, 0.0, 0.07)]
		traveling = [Vector3(-0.35, 0.0, -0.52), Vector3(-0.35, 0.0, 0.52), Vector3(-0.75, 0.0, -0.31), Vector3(-0.75, 0.0, 0.31), Vector3(0.36, 0.0, -0.49), Vector3(-1.10, 0.0, 0.0)]
	else :
		deployed = [Vector3(-0.18, 0.0, -0.35), Vector3(-0.36, 0.0, 0.39), Vector3(-0.79, 0.0, 0.31)]
		traveling = [Vector3(-0.2, 0.0, -0.27), Vector3(-0.2, 0.0, 0.27), Vector3(-0.76, 0.0, 0.0)]
	var multi = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _mesh("crew", team)
	multi.instance_count = deployed.size()
	for index in range(deployed.size()):
		multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, deployed[index]))
	var crew = MultiMeshInstance3D.new()
	crew.name = "GunCrew"
	crew.multimesh = multi
	crew.material_override = _get_material()
	crew.extra_cull_margin = 0.2
	root.add_child(crew)
	root.set_meta("crew_batch", crew)
	root.set_meta("crew_deployed", deployed)
	root.set_meta("crew_traveling", traveling)


func _animate_crew(root : Node3D, unit : Dictionary, clock : float, progress : float, moving : bool) -> void:
	var crew : MultiMeshInstance3D = root.get_meta("crew_batch")
	var deployed : Array = root.get_meta("crew_deployed")
	var traveling : Array = root.get_meta("crew_traveling")
	var health : float = clampf(float(unit.get("hp", 1.0)) / maxf(0.001, float(unit.get("max_hp", 1.0))), 0.0, 1.0)
	var living : int = clampi(ceili(deployed.size() * health), 0, deployed.size())
	crew.multimesh.visible_instance_count = living
	for index in range(living):
		var position : Vector3 = Vector3(traveling[index]).lerp(Vector3(deployed[index]), progress)
		var handling : float = sin(clock * 4.5 + index * 1.9) * 0.045 if moving or progress < 1.0 else sin(clock * 0.9 + index) * 0.008
		position.y += absf(sin(clock * 7.5 + index)) * 0.011 if moving else 0.0
		var operator : bool = index < 2
		var kneeling : float = 0.79 if str(root.get_meta("kind")) == "towed_at" and operator and not moving else 1.0
		var basis = Basis(Vector3.UP, -PI * 0.5 + (0.18 if index % 2 == 0 else -0.18))
		basis *= Basis(Vector3.RIGHT, handling - (0.1 if operator and progress < 1.0 else 0.0))
		basis = basis.scaled(Vector3(1.0, kneeling, 1.0))
		crew.multimesh.set_instance_transform(index, Transform3D(basis, position))


func _mesh(part : String, team : int) -> ArrayMesh:
	var key : String = "%s_%d" % [part, team]
	if _meshes.has(key):
		return _meshes[key]
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_finish = 2.0 if part == "crew" else 3.0
	match part:
		"field_gun_carriage":
			_box(Vector3(0.37, 0.12, 0.25), Vector3(0.0, 0.22, 0.0), _dark)
			_cylinder(Vector3(0.0, 0.17, -0.39), Vector3(0.0, 0.17, 0.39), 0.035, 0.035, _steel)
			_cylinder(Vector3(0.0, 0.25, 0.0), Vector3(0.0, 0.39, 0.0), 0.11, 0.075, _olive)
			_box(Vector3(0.18, 0.11, 0.27), Vector3(-0.07, 0.35, 0.0), _olive)
		"field_gun_trail":
			_box(Vector3(0.86, 0.075, 0.075), Vector3(-0.43, -0.015, 0.0), _olive)
			_box(Vector3(0.48, 0.04, 0.035), Vector3(-0.38, 0.035, 0.0), _dark)
			_box(Vector3(0.14, 0.11, 0.15), Vector3(-0.87, -0.025, 0.0), _dark)
			_box(Vector3(0.023, 0.12, 0.19), Vector3(-0.93, -0.025, 0.0), _steel)
			for x in [-0.22, -0.44, -0.66]:
				_box(Vector3(0.09, 0.021, 0.08), Vector3(x, 0.035, 0.0), _olive.lightened(0.1))
		"field_gun_wheel":
			_wheel(0.165, 0.13, 12)
		"field_gun_cradle":
			_box(Vector3(0.45, 0.085, 0.15), Vector3(0.02, -0.065, 0.0), _olive)
			for side in [-1.0, 1.0]:
				_cylinder(Vector3(-0.20, -0.025, side * 0.085), Vector3(0.35, -0.025, side * 0.085), 0.023, 0.023, _dark)
				# The split shield and short plain tube distinguish the M101 from
				# the modern long-barrel 155 mm howitzer previously used here.
				_box(Vector3(0.025, 0.39, 0.26), Vector3(0.14, -0.015, side * 0.235), _olive)
				_box(Vector3(0.055, 0.035, 0.26), Vector3(0.14, 0.19, side * 0.235), _dark)
			_box(Vector3(0.025, 0.14, 0.20), Vector3(0.14, -0.20, 0.0), _olive)
			_cylinder(Vector3(-0.11, -0.14, -0.19), Vector3(-0.11, 0.1, -0.19), 0.014, 0.014, _steel)
			_box(Vector3(0.065, 0.047, 0.04), Vector3(-0.11, 0.11, -0.19), _dark)
			_cylinder(Vector3(-0.15, -0.12, -0.23), Vector3(-0.15, -0.12, -0.25), 0.065, 0.065, _dark, 12)
			_box(Vector3(0.11, 0.018, 0.018), Vector3(-0.15, -0.12, -0.265), _steel)
		"field_gun_barrel":
			var muzzle_x : float = 0.89 if team == 0 else 1.43
			_cylinder(Vector3(-0.20, 0.0, 0.0), Vector3(0.23, 0.0, 0.0), 0.051, 0.037, _olive)
			_box(Vector3(0.16, 0.11, 0.14), Vector3(-0.25, 0.0, 0.0), _dark)
			_cylinder(Vector3(0.20, 0.0, 0.0), Vector3(muzzle_x, 0.0, 0.0), 0.032, 0.024 if team == 0 else 0.020, _olive)
			_cylinder(Vector3(-0.11, 0.075, 0.0), Vector3(0.61, 0.075, 0.0), 0.022, 0.018, _dark)
			if team == 1:
				for x in [1.33, 1.42]:
					_box(Vector3(0.018, 0.073, 0.088), Vector3(x, 0.0, 0.0), _dark)
				_box(Vector3(0.10, 0.012, 0.08), Vector3(1.375, 0.03, 0.0), _olive)
			_cylinder(Vector3(muzzle_x, 0.0, 0.0), Vector3(muzzle_x + 0.005, 0.0, 0.0), 0.018, 0.018, _steel.darkened(0.45))
		"m40_mount":
			_cylinder(Vector3(0.0, 0.04, 0.0), Vector3(0.0, 0.28, 0.0), 0.037, 0.026, _olive)
			_cylinder(Vector3(-0.02, 0.09, 0.0), Vector3(0.27, 0.075, 0.0), 0.022, 0.018, _dark)
			_box(Vector3(0.12, 0.025, 0.11), Vector3(0.28, 0.035, 0.0), _dark)
			_cylinder(Vector3(0.2, 0.08, -0.11), Vector3(0.2, 0.08, 0.11), 0.015, 0.015, _steel)
		"m40_leg":
			_cylinder(Vector3.ZERO, Vector3(-0.38, -0.04, 0.0), 0.023, 0.018, _olive)
			_box(Vector3(0.1, 0.026, 0.1), Vector3(-0.4, -0.046, 0.0), _dark)
		"m40_wheel":
			_wheel(0.078, 0.055, 8)
		"m40_cradle":
			_cylinder(Vector3(0.0, -0.035, -0.08), Vector3(0.0, -0.035, 0.08), 0.035, 0.035, _olive)
			_box(Vector3(0.14, 0.07, 0.12), Vector3(0.0, -0.035, 0.0), _dark)
			_cylinder(Vector3(-0.04, -0.01, -0.1), Vector3(0.11, -0.01, -0.1), 0.017, 0.017, _steel)
			_box(Vector3(0.035, 0.06, 0.025), Vector3(-0.02, 0.03, -0.1), _dark)
			_cylinder(Vector3(-0.04, -0.1, -0.13), Vector3(-0.04, -0.1, -0.155), 0.04, 0.04, _olive, 10)
		"m40_barrel":
			var muzzle_x : float = 0.64 if team == 0 else 0.51
			_cylinder(Vector3(-0.34, 0.0, 0.0), Vector3(muzzle_x, 0.0, 0.0), 0.035, 0.025, _olive)
			_cylinder(Vector3(-0.36, 0.0, 0.0), Vector3(-0.45, 0.0, 0.0), 0.038, 0.066, _dark)
			_cylinder(Vector3(-0.455, 0.0, 0.0), Vector3(-0.46, 0.0, 0.0), 0.053, 0.053, _steel.darkened(0.48))
			_cylinder(Vector3(muzzle_x - 0.005, 0.0, 0.0), Vector3(muzzle_x + 0.008, 0.0, 0.0), 0.021, 0.021, _steel.darkened(0.48))
			_box(Vector3(0.1, 0.055, 0.06), Vector3(-0.29, 0.0, 0.0), _dark)
			if team == 0:
				_cylinder(Vector3(-0.2, 0.068, -0.025), Vector3(0.36, 0.068, -0.025), 0.011, 0.009, _steel)
				_box(Vector3(0.11, 0.032, 0.043), Vector3(-0.16, 0.068, -0.025), _olive)
				_box(Vector3(0.04, 0.045, 0.02), Vector3(0.28, 0.071, -0.025), _dark)
			_box(Vector3(0.034, 0.04, 0.02), Vector3(-0.23, 0.042, 0.031), _olive)
		"crew":
			_crew_geometry(team)
	var result : ArrayMesh = _surface.commit()
	_surface = null
	_meshes[key] = result
	return result


func _crew_geometry(team : int) -> void:
	var cloth : Color = Color("697655") if team == 0 else Color("7a7651")
	var canvas : Color = Color("7b8058") if team == 0 else Color("938a61")
	var skin = Color("b08e70")
	for side in [-1.0, 1.0]:
		var hip = Vector3(side * 0.032, 0.235, 0.0)
		var knee = Vector3(side * 0.041, 0.13, -0.018 if side < 0.0 else 0.018)
		var ankle = Vector3(side * 0.039, 0.035, knee.z)
		_cylinder(hip, knee, 0.028, 0.022, cloth, 8)
		_cylinder(knee, ankle, 0.022, 0.017, cloth, 8)
		_box(Vector3(0.039, 0.035, 0.074), ankle + Vector3(0.0, -0.014, -0.015), _rubber)
	_sphere(Vector3(0.0, 0.312, 0.0), Vector3(0.055, 0.082, 0.039), cloth)
	_box(Vector3(0.078, 0.045, 0.056), Vector3(0.0, 0.244, 0.0), cloth)
	_box(Vector3(0.107, 0.017, 0.073), Vector3(0.0, 0.247, 0.0), _dark)
	_box(Vector3(0.074, 0.092, 0.035), Vector3(0.0, 0.319, 0.05), canvas)
	for side in [-1.0, 1.0]:
		_box(Vector3(0.012, 0.14, 0.013), Vector3(side * 0.032, 0.319, -0.038), _dark)
		_box(Vector3(0.035, 0.04, 0.023), Vector3(side * 0.037, 0.271, -0.05), canvas)
		var shoulder = Vector3(side * 0.057, 0.368, 0.0)
		var elbow = Vector3(side * 0.074, 0.303, -0.04)
		var hand = Vector3(side * 0.035, 0.31, -0.115)
		_sphere(shoulder, Vector3.ONE * 0.024, cloth)
		_cylinder(shoulder, elbow, 0.024, 0.018, cloth, 8)
		_sphere(elbow, Vector3.ONE * 0.018, cloth)
		_cylinder(elbow, hand, 0.018, 0.014, cloth, 8)
		_sphere(hand, Vector3(0.016, 0.016, 0.021), skin)
	_cylinder(Vector3(0.0, 0.385, 0.0), Vector3(0.0, 0.417, 0.0), 0.016, 0.016, skin, 8)
	_sphere(Vector3(0.0, 0.447, -0.005), Vector3(0.027, 0.036, 0.027), skin)
	_sphere(Vector3(0.0, 0.449, -0.032), Vector3(0.005, 0.008, 0.006), skin)
	_box(Vector3(0.019, 0.002, 0.003), Vector3(0.0, 0.456, -0.031), skin.darkened(0.35))
	_sphere(Vector3(0.0, 0.476, 0.0), Vector3(0.035, 0.029, 0.034), cloth.darkened(0.13))
	_cylinder(Vector3(0.0, 0.465, 0.0), Vector3(0.0, 0.471, 0.0), 0.039, 0.039, cloth.darkened(0.18), 12)


func _wheel(radius : float, width : float, sides : int) -> void:
	_cylinder(Vector3(0.0, 0.0, -width * 0.5), Vector3(0.0, 0.0, width * 0.5), radius, radius, _rubber, sides)
	for side in [-1.0, 1.0]:
		var z : float = side * width * 0.51
		_cylinder(Vector3(0.0, 0.0, z - 0.005), Vector3(0.0, 0.0, z + 0.005), radius * 0.63, radius * 0.63, _olive, sides)
		_cylinder(Vector3(0.0, 0.0, z - 0.009), Vector3(0.0, 0.0, z + 0.009), radius * 0.23, radius * 0.23, _dark, sides)
		for index in range(6):
			var point = Vector3(cos(index * TAU / 6.0) * radius * 0.41, sin(index * TAU / 6.0) * radius * 0.41, z)
			_sphere(point, Vector3.ONE * radius * 0.055, _steel.lightened(0.3))
	for index in range(sides):
		var angle : float = index * TAU / sides
		var center = Vector3(cos(angle), sin(angle), 0.0) * radius
		_box(Vector3(radius * 0.13, radius * 0.16, width * 0.85), center, _rubber.lightened(0.055), Vector3(0.0, 0.0, angle))


func _add_mesh(parent : Node3D, node_name : String, mesh : Mesh) -> MeshInstance3D:
	var instance = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = _get_material()
	parent.add_child(instance)
	return instance


func _get_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = EQUIPMENT_SHADER
	return _material


func _box(size : Vector3, center : Vector3, color : Color, rotation : Vector3 = Vector3.ZERO) -> void:
	var mesh = BoxMesh.new()
	mesh.size = size
	_append(mesh, Transform3D(Basis.from_euler(rotation), center), color)


func _cylinder(first : Vector3, last : Vector3, bottom : float, top : float, color : Color, sides : int = 12) -> void:
	var direction : Vector3 = last - first
	if direction.length_squared() < 1e-08:
		return
	var mesh = CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = direction.length()
	mesh.radial_segments = sides
	mesh.rings = 1
	var y : Vector3 = direction.normalized()
	var axis : Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x : Vector3 = y.cross(axis).normalized()
	var z : Vector3 = x.cross(y).normalized()
	_append(mesh, Transform3D(Basis(x, y, z), (first + last) * 0.5), color)


func _sphere(center : Vector3, radii : Vector3, color : Color) -> void:
	var mesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	_append(mesh, Transform3D(Basis.IDENTITY.scaled(radii), center), color)


func _append(mesh : Mesh, transform : Transform3D, color : Color) -> void:
	var arrays : Array = mesh.surface_get_arrays(0)
	var vertices : PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals : PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices : PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis : Basis = transform.basis.inverse().transposed()
	for index in indices:
		_surface.set_color(color)
		_surface.set_uv2(Vector2(_finish, 0.0))
		_surface.set_normal((normal_basis * normals[index]).normalized())
		_surface.add_vertex(transform * vertices[index])
