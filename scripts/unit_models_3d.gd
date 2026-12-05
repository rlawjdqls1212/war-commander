extends RefCounted



const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const CampaignAirframes = preload("res://scripts/campaign_airframes_3d.gd")
const InfantryVisuals = preload("res://scripts/infantry_visuals_3d.gd")
const TowedGuns = preload("res://scripts/towed_guns_3d.gd")
const PeriodModels = preload("res://scripts/period_unit_models_3d.gd")
const SOLDIER_HEIGHT := 0.5

var _mesh_cache : Dictionary = {}
var _materials : Dictionary = {}
var _airframes = CampaignAirframes.new()
var _infantry_visuals = InfantryVisuals.new()
var _towed_guns = TowedGuns.new()
var _period_models = PeriodModels.new()
var _builder : SurfaceTool
var _base : Color
var _dark : Color
var _sand : Color
var _steel : Color = Color("30372e")
var _rubber : Color = Color("20251f")
var _glass : Color = Color("36545b")


func build(kind : String, team : int = 0) -> Node3D:
	if kind in ["towed_artillery", "towed_at"]:
		return _towed_guns.build(kind, team)
	if kind in ["plane", "fighter", "sead"]:
		return _airframes.build(kind, team)
	if UnitCatalog.squad_size(kind, team) > 0:
		return _build_squad(kind, team)
	var period : Node3D = _period_models.build(kind, team)
	if period != null:
		return period
	var root = Node3D.new()
	root.name = "UnitModel"
	root.set_meta("kind", kind)
	root.set_meta("team", team)
	root.set_meta("model_id", kind)
	root.set_meta("scenario_year", 1976)
	var visual_kind : String = "supply" if kind == "truck" else kind
	root.set_meta("original_asset", false)
	_base = Color("536448") if team == 0 else Color("706b4c")
	_dark = Color("354330") if team == 0 else Color("4e5136")
	_sand = Color("8a8760") if team == 0 else Color("90865c")
	var key : String = "%s_%d" % [kind, team]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = _build_body(visual_kind)
	var body = MeshInstance3D.new()
	body.mesh = _mesh_cache[key]
	body.material_override = _material("vehicle")
	root.add_child(body)
	root.set_meta("body_mesh", body)
	if kind in ["tank", "aa", "artillery", "helicopter", "radar_aa"]:
		_build_turret(root, kind, key)
	if kind == "helicopter":
		_build_rotors(root)
	if kind in ["plane", "fighter", "sead"]:
		var flame = MeshInstance3D.new()
		var exhaust = CylinderMesh.new()
		exhaust.top_radius = 0.08
		exhaust.bottom_radius = 0.2
		exhaust.height = 0.65
		exhaust.radial_segments = 8
		flame.mesh = exhaust
		flame.rotation.z = PI * 0.5
		flame.position = Vector3(-2.0, 0.1, 0)
		flame.material_override = _material("jet", Color("f2af4b"), true)
		root.add_child(flame)
		root.set_meta("exhaust", flame)
	_normalize_fallback(root, visual_kind, team)
	return root


func cache_size() -> int:
	return _mesh_cache.size() + _period_models.cache_size() + _airframes.cache_size()


func set_missile_trailer(truck : Node3D, coupled : bool) -> void:
	var hitch : Node3D = truck.get_node_or_null("TrailerHitch")
	if hitch == null and coupled:
		hitch = Node3D.new()
		hitch.name = "TrailerHitch"
		hitch.position = Vector3(-1.12, 0, 0)
		truck.add_child(hitch)
		var trailer : Node3D = _period_models.build("radar_aa", int(truck.get_meta("team", 0)))
		trailer.name = "MissileTrailer"
		trailer.position = Vector3(-1.54, 0, 0)
		var rail : Node3D = trailer.get_meta("gun")
		rail.rotation.z = 0.0
		var antenna : Node3D = trailer.get_meta("radar")
		antenna.visible = false
		hitch.add_child(trailer)
	if hitch != null:
		hitch.visible = coupled
		if not coupled:
			hitch.rotation.y = 0.0


func get_muzzle_position(root : Node3D) -> Vector3:
	var muzzle : Node3D = root.get_meta("muzzle") if root.has_meta("muzzle") else null
	if is_instance_valid(muzzle):
		return muzzle.global_position
	return root.global_position + Vector3(0, 0.55, 0)


func get_muzzle_direction(root : Node3D) -> Vector3:
	var muzzle : Node3D = root.get_meta("muzzle") if root.has_meta("muzzle") else null
	if is_instance_valid(muzzle):
		return (muzzle.global_basis * Vector3(root.get_meta("muzzle_axis", Vector3.RIGHT))).normalized()
	return root.global_basis.x.normalized()


func set_artillery_firing_pose(root : Node3D, elevation : float, heading : float, clock : float = -INF) -> void:
	if str(root.get_meta("kind", "")) not in ["artillery", "towed_artillery"]:
		return
	root.set_meta("artillery_shot_elevation", clampf(elevation, 0.0, deg_to_rad(75.0)))
	root.set_meta("artillery_shot_heading", heading)
	root.set_meta("artillery_shot_pose_life", 1.15)
	if is_finite(clock):
		root.set_meta("artillery_shot_pose_until", clock + 1.15)
	elif root.has_meta("artillery_shot_pose_until"):
		root.remove_meta("artillery_shot_pose_until")
	_set_artillery_elevation(root, float(root.get_meta("artillery_shot_elevation")))
	var turret : Node3D = root.get_meta("turret") if root.has_meta("turret") else null
	if is_instance_valid(turret):
		turret.rotation.y = -heading - root.rotation.y


func _set_artillery_elevation(root : Node3D, pitch : float) -> void:
	var elevation : Node3D = root.get_meta("elevation") if root.has_meta("elevation") else null
	if not is_instance_valid(elevation):
		return
	if str(root.get_meta("elevation_axis", "z")) == "x":
		elevation.rotation.x = pitch
	else:
		elevation.rotation.z = pitch


func animate(root : Node3D, unit : Dictionary, clock : float, delta : float, interpolation : float = 1.0) -> void:
	if not is_instance_valid(root) : return
	if bool(root.get_meta("towed_gun", false)):
		_towed_guns.animate(root, unit, clock, delta, interpolation)
		return
	var kind : String = str(unit.type)
	if kind == "truck":
		var hitch : Node3D = root.get_node_or_null("TrailerHitch")
		if hitch != null and hitch.visible:
			var bend : float = clampf(float(unit.get("turn_rate", 0.0)) * 0.30, -0.48, 0.48) if bool(unit.get("moving", false)) else 0.0
			hitch.rotation.y = lerp_angle(hitch.rotation.y, bend, 1.0 - exp(-5.0 * delta))
	if bool(root.get_meta("enhanced_infantry", false)):
		_infantry_visuals.animate(root, unit, clock, delta)
	elif root.has_meta("infantry_batch"):
		var batch : MultiMeshInstance3D = root.get_meta("infantry_batch")
		var rest : Array = root.get_meta("infantry_rest")
		var maximum : int = rest.size()
		var health_ratio : float = clampf(float(unit.get("hp", maximum)) / maxf(0.001, float(unit.get("max_hp", maximum))), 0.0, 1.0)
		batch.multimesh.visible_instance_count = clampi(ceili(maximum * health_ratio), 0, maximum)
		var moving : bool = bool(unit.get("moving", false))
		if moving or bool(root.get_meta("infantry_was_moving", false)):
			for index in range(batch.multimesh.visible_instance_count):
				var transform : Transform3D = rest[index]
				if moving:
					transform.origin.y += absf(sin(clock * 7.5 + index * 1.7)) * 0.014
					transform.basis = Basis(Vector3.UP, sin(clock * 3.5 + index) * 0.035) * transform.basis
				batch.multimesh.set_instance_transform(index, transform)
		root.set_meta("infantry_was_moving", moving)
	var turret : Node3D = root.get_meta("turret") if root.has_meta("turret") else null
	var shot_pose_life : float = 0.0
	if kind == "artillery":
		shot_pose_life = float(root.get_meta("artillery_shot_pose_life", 0.0))
		if root.has_meta("artillery_shot_pose_until"):
			shot_pose_life = maxf(0.0, float(root.get_meta("artillery_shot_pose_until")) - clock)
		if bool(unit.get("moving", false)) or (unit.has("artillery_pose_target") and not Vector2(unit.artillery_pose_target).is_finite()):
			shot_pose_life = 0.0
			if root.has_meta("artillery_shot_pose_until"):
				root.remove_meta("artillery_shot_pose_until")
		root.set_meta("artillery_shot_pose_life", shot_pose_life)
	if is_instance_valid(turret):
		var relative : float = -float(unit.get("turret_facing", unit.facing)) + float(unit.facing)
		if kind == "artillery" and shot_pose_life > 0.0:
			relative = -float(root.get_meta("artillery_shot_heading", unit.get("turret_facing", unit.facing))) - root.rotation.y
		turret.rotation.y = lerp_angle(turret.rotation.y, relative, minf(1, delta * 6.0))
	if kind == "artillery":
		var pitch : float = lerpf(float(unit.get("prev_artillery_elevation", unit.get("artillery_elevation", 0.0))), float(unit.get("artillery_elevation", 0.0)), clampf(interpolation, 0.0, 1.0))
		if shot_pose_life > 0.0:
			pitch = maxf(pitch, float(root.get_meta("artillery_shot_elevation", 0.0)))
			root.set_meta("artillery_shot_pose_life", maxf(0.0, shot_pose_life - delta))
		_set_artillery_elevation(root, pitch)
	var gun : Node3D = root.get_meta("gun") if root.has_meta("gun") else null
	if is_instance_valid(gun):
		var original_x : float = float(gun.get_meta("rest_x", 0.0))
		var recoil : float = float(root.get_meta("recoil", 0.0))
		if gun.has_meta("source_recoil_scale"):
			gun.position.z = recoil * float(gun.get_meta("source_recoil_scale"))
		else :
			gun.position.x = original_x - recoil
		root.set_meta("recoil", maxf(0, recoil - delta * 1.8))
	var rotor : Node3D = root.get_meta("rotor") if root.has_meta("rotor") else null
	if is_instance_valid(rotor):
		rotor.rotation.y = clock * 45.0 + float(unit.id)
	var tail : Node3D = root.get_meta("tail_rotor") if root.has_meta("tail_rotor") else null
	if is_instance_valid(tail):
		tail.rotation.x = clock * 63.0
	var exhaust : MeshInstance3D = root.get_meta("exhaust") if root.has_meta("exhaust") else null
	if is_instance_valid(exhaust):
		exhaust.scale = Vector3(1.0 + sin(clock * 29 + unit.id) * 0.16, 1, 1)
	var radar : Node3D = root.get_meta("radar") if root.has_meta("radar") else null
	if is_instance_valid(radar) and bool(unit.get("radar_enabled", false)):
		radar.rotation.y = clock * 0.8


func trigger_recoil(root : Node3D, strength : float = 0.12) -> void:
	root.set_meta("recoil", strength)


func ground_infantry(root : Node3D, sample_world_height : Callable) -> void:
	if not root.has_meta("infantry_batch") or not sample_world_height.is_valid() : return
	var previous : Transform3D = root.get_meta("infantry_ground_transform", Transform3D(Basis.IDENTITY, Vector3.INF))
	if root.global_position.distance_squared_to(previous.origin) < 0.0004 and root.global_basis.is_equal_approx(previous.basis) : return
	var batch : MultiMeshInstance3D = root.get_meta("infantry_batch")
	var rest : Array = root.get_meta("infantry_rest")
	var inverse : Transform3D = root.global_transform.affine_inverse()
	for index in range(rest.size()):
		var transform : Transform3D = rest[index]
		var point : Vector3 = root.global_transform * Vector3(transform.origin.x, 0, transform.origin.z)
		point.y = float(sample_world_height.call(Vector2(point.x, point.z)))
		transform.origin.y = (inverse * point).y
		rest[index] = transform
		batch.multimesh.set_instance_transform(index, transform)
	if str(root.get_meta("kind", "")) != "atgm" and root.has_meta("muzzle"):
		var muzzle : Node3D = root.get_meta("muzzle")
		muzzle.position.y = rest[0].origin.y + float(root.get_meta("visual_height", 0.50881)) * (0.69 if bool(root.get_meta("enhanced_infantry", false)) else 0.65)
	root.set_meta("infantry_ground_transform", root.global_transform)


func _build_squad(kind : String, team : int) -> Node3D:
	var name : String = "rok_rifleman" if team == 0 else "nk_rifleman"
	var height := SOLDIER_HEIGHT
	var offsets : Array[Vector3] = _infantry_formation(UnitCatalog.squad_size(kind, team))
	if kind == "light_infantry":
		# An open staggered file stays readable while crossing rough ground.
		for i in range(offsets.size()):
			offsets[i] = Vector3(0.83 - 0.30 * i, 0, (-0.43 if i % 2 == 0 else 0.43) + 0.11 * i)
	elif kind == "mg_team":
		for i in range(offsets.size()):
			offsets[i] = Vector3(0.32 - i * 0.27, 0, sin(i * 2.18) * 0.36)
	var root : Node3D = _infantry_visuals.build_squad(kind, team, height, offsets)
	root.set_meta("kind", kind)
	root.set_meta("team", team)
	root.set_meta("scenario_year", 1976)
	root.set_meta("original_asset", false)
	root.set_meta("period_model", name + "_" + kind)
	root.set_meta("model_id", root.get_meta("period_model"))
	var muzzle : Node3D = root.get_meta("muzzle")
	if kind == "atgm":
		var key : String = "atgm_launcher_%d" % team
		if not _mesh_cache.has(key):
			_begin()
			var paint := Color("596044") if team == 0 else Color("6b6748")
			var axis := Vector3(0, 0, -PI * 0.5)
			_cylinder(0.027, 0.34, Vector3(0, 0.27, 0), paint, axis)
			for side in [-1.0, 1.0]:
				_cylinder(0.031, 0.014, Vector3(side * 0.164, 0.27, 0), paint.darkened(0.12), axis)
				_cylinder(0.023, 0.002, Vector3(side * 0.172, 0.27, 0), Color("1d2520"), axis)
			_cylinder(0.034, 0.018, Vector3(-0.025, 0.27, 0), paint.darkened(0.16), axis)
			_box(Vector3(0.065, 0.038, 0.055), Vector3(-0.025, 0.228, 0), paint)
			_cylinder(0.02, 0.082, Vector3(-0.025, 0.22, 0), _steel, Vector3(PI * 0.5, 0, 0))
			_box(Vector3(0.075, 0.048, 0.04), Vector3(0.03, 0.272, -0.047), paint)
			_box(Vector3(0.003, 0.027, 0.028), Vector3(0.069, 0.276, -0.047), Color("263b3c"))
			_cylinder(0.012, 0.07, Vector3(0.025, 0.304, -0.047), paint.darkened(0.1), axis)
			for foot in [Vector3(0.095, 0.012, 0.105), Vector3(0.095, 0.012, -0.105), Vector3(-0.15, 0.012, 0)]:
				var top := Vector3(-0.025, 0.21, 0)
				var direction : Vector3 = foot - top
				_cylinder(0.007, direction.length(), (top + foot) * 0.5, paint, Quaternion(Vector3.UP, direction.normalized()).get_euler())
				_box(Vector3(0.033, 0.012, 0.025), foot, Color("353a32"))
			_mesh_cache[key] = _finish()
		var launcher = MeshInstance3D.new()
		launcher.mesh = _mesh_cache[key]
		launcher.material_override = _material("vehicle")
		root.add_child(launcher)
		muzzle.position = Vector3(0.174, 0.27, 0)
	return root


func _infantry_formation(count : int) -> Array[Vector3]:
	if count == 2:
		return [Vector3(-0.18, 0, -0.36), Vector3(-0.35, 0, 0.36)]


	var offsets : Array[Vector3] = [
		Vector3(0.65, 0, -0.84), Vector3(0.55, 0, 0.2),
		Vector3(-0.08, 0, -0.3), Vector3(-0.18, 0, 0.79), Vector3(-0.82, 0, 0.22),
		Vector3(0.8, 0, 1.3), Vector3(-0.02, 0, 1.85),
		Vector3(-0.91, 0, 1.3), Vector3(-0.85, 0, -0.84), Vector3(-1.58, 0, 0.73)
	]
	return offsets.slice(0, count)


func _normalize_fallback(root : Node3D, kind : String, team : int) -> void:
	var bounds : AABB = model_bounds(root)
	var length : float = maxf(bounds.size.x, bounds.size.z)
	var desired : float = length
	if kind == "recon" : desired = 1.6 if team == 1 else 1.12
	elif kind == "radar_aa" : desired = 2.18
	if length > 0.001:
		root.scale = Vector3.ONE * (desired / length)
	root.set_meta("visual_length", desired)
	root.set_meta("visual_height", bounds.size.y * root.scale.y)


func model_bounds(node : Node, transform : Transform3D = Transform3D.IDENTITY) -> AABB:
	var bounds = AABB()
	var local : Transform3D = transform
	if node is Node3D:
		local = transform * node.transform
	if node is MeshInstance3D and node.mesh != null:
		bounds = local * node.get_aabb()
	elif node is MultiMeshInstance3D and node.multimesh != null:
		var batch_bounds : AABB = node.multimesh.custom_aabb
		if not batch_bounds.has_volume():
			batch_bounds = node.multimesh.get_aabb()
		bounds = local * batch_bounds
	for child in node.get_children():
		var child_bounds : AABB = model_bounds(child, local)
		if child_bounds.size.length() > 0:
			bounds = child_bounds if bounds.size.length() == 0 else bounds.merge(child_bounds)
	return bounds


func _material(key : String, color : Color = Color.WHITE, emissive : bool = false) -> StandardMaterial3D:
	if _materials.has(key) : return _materials[key]
	var material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = key == "vehicle"
	material.vertex_color_is_srgb = key == "vehicle"
	material.albedo_color = color
	material.roughness = 0.76
	material.metallic = 0.12 if key == "vehicle" else 0.0
	if emissive:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 2.0
	_materials[key] = material
	return material


func _begin() -> void:
	_builder = SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish() -> ArrayMesh:
	return _builder.commit()


func _append(mesh : Mesh, position : Vector3, color : Color, rotation : Vector3 = Vector3.ZERO) -> void:
	var arrays = mesh.surface_get_arrays(0)
	var vertices : PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals : PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices : PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var transform = Transform3D(Basis.from_euler(rotation), position)
	if indices.is_empty():
		indices = PackedInt32Array(range(vertices.size()))
	for index in indices:
		_builder.set_color(color)
		_builder.set_normal((transform.basis * normals[index]).normalized())
		_builder.add_vertex(transform * vertices[index])


func _box(size_value : Vector3, position : Vector3, color : Color, rotation : Vector3 = Vector3.ZERO) -> void:
	var mesh = BoxMesh.new()
	mesh.size = size_value
	_append(mesh, position, color, rotation)


func _cylinder(radius : float, height : float, position : Vector3, color : Color, rotation : Vector3 = Vector3.ZERO, top_radius : float = -1.0) -> void:
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	_append(mesh, position, color, rotation)


func _sphere(radius : float, height : float, position : Vector3, color : Color) -> void:
	var mesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 5
	_append(mesh, position, color)


func _wedge(size_value : Vector3, position : Vector3, color : Color, rotation : Vector3 = Vector3.ZERO) -> void:
	var mesh = PrismMesh.new()
	mesh.size = size_value
	_append(mesh, position, color, rotation)


func _tracks(length : float = 2.4, width : float = 1.35) -> void:
	for side in [-1.0, 1.0]:
		_box(Vector3(length, 0.32, 0.3), Vector3(0, 0.25, side * width * 0.46), _rubber)
		_box(Vector3(length * 0.97, 0.11, 0.34), Vector3(0, 0.45, side * width * 0.46), _dark)
		for wheel in range(6):
			_cylinder(0.17, 0.035, Vector3(-length * 0.4 + wheel * length * 0.16, 0.25, side * (width * 0.46 + 0.17)), _base, Vector3(PI * 0.5, 0, 0))
		for segment in range(14):
			_box(Vector3(0.075, 0.025, 0.35), Vector3(-length * 0.46 + segment * length * 0.071, 0.06, side * width * 0.46), Color("494d40"))


func _wheels(length : float = 2.5, width : float = 1.1, axles : int = 3) -> void:
	for axle in range(axles):
		for side in [-1.0, 1.0]:
			var x : float = lerpf(-length * 0.35, length * 0.36, float(axle) / maxi(1, axles - 1))
			_cylinder(0.23, 0.16, Vector3(x, 0.26, side * width * 0.5), _rubber, Vector3(PI * 0.5, 0, 0))
			_cylinder(0.11, 0.17, Vector3(x, 0.26, side * width * 0.5), _steel, Vector3(PI * 0.5, 0, 0))


func _camouflage(length : float, width : float, height : float) -> void:
	for index in range(7):
		var x : float = sin(index * 13.5) * length * 0.35
		var z : float = cos(index * 7.3) * width * 0.32
		_box(Vector3(length * 0.15, 0.018, width * 0.28), Vector3(x, height, z), _dark if index % 2 == 0 else _sand, Vector3(0, index * 0.71, 0))


func _build_body(kind : String) -> ArrayMesh:
	_begin()
	match kind:
		"tank":
			_tracks()
			_box(Vector3(2.3, 0.38, 1.17), Vector3(0, 0.62, 0), _base)
			_wedge(Vector3(0.65, 0.24, 1.15), Vector3(0.95, 0.79, 0), _base, Vector3(0, 0, -PI * 0.5))
			_box(Vector3(0.65, 0.06, 0.84), Vector3(-0.69, 0.85, 0), _dark)
			for grille in range(6):
				_box(Vector3(0.035, 0.025, 0.72), Vector3(-0.95 + grille * 0.09, 0.89, 0), _steel)
			_camouflage(2.0, 1.0, 0.83)
			for side in [-1.0, 1.0]:
				_box(Vector3(1.7, 0.32, 0.06), Vector3(-0.1, 0.49, side * 0.79), _base)
				_box(Vector3(0.22, 0.09, 0.1), Vector3(1.16, 0.72, side * 0.42), Color("c5b87b"))
		"artillery":
			_tracks(2.65, 1.5)
			_box(Vector3(2.55, 0.36, 1.27), Vector3(0, 0.62, 0), _base)
			_box(Vector3(0.9, 0.12, 0.8), Vector3(0.58, 0.86, 0), _dark)
			_camouflage(2.1, 1.1, 0.82)
		"aa", "command", "transport":
			_tracks(2.3, 1.3)
			_box(Vector3(2.15, 0.66, 1.08), Vector3(0, 0.78, 0), _base)
			_wedge(Vector3(0.5, 0.33, 1.1), Vector3(0.95, 0.74, 0), _base, Vector3(0, 0, -PI * 0.5))
			_box(Vector3(0.42, 0.06, 0.38), Vector3(0.4, 1.15, 0), _dark)
			_camouflage(1.7, 0.9, 1.12)
			if kind == "command":
				_cylinder(0.018, 1.6, Vector3(-0.65, 1.85, 0.37), _steel)
				_cylinder(0.015, 1.1, Vector3(-0.45, 1.55, -0.33), _steel)
				_box(Vector3(0.45, 0.3, 0.7), Vector3(-0.6, 1.3, 0), _base)
			elif kind == "transport":
				_box(Vector3(0.12, 0.08, 0.6), Vector3(-0.2, 1.22, 0), _steel)
				_cylinder(0.035, 0.65, Vector3(0.52, 1.36, 0), _steel, Vector3(0, 0, -PI * 0.5))
		"supply":
			_wheels(2.8, 1.0, 3)
			_box(Vector3(2.9, 0.16, 0.85), Vector3(0, 0.45, 0), _steel)
			_box(Vector3(0.9, 0.78, 1.0), Vector3(0.9, 0.94, 0), _base)
			_box(Vector3(0.52, 0.3, 1.01), Vector3(1.0, 1.12, 0), _glass)
			_box(Vector3(0.52, 0.34, 0.95), Vector3(1.29, 0.76, 0), _base)
			_box(Vector3(0.12, 0.08, 0.7), Vector3(1.58, 0.57, 0), _steel)
			_box(Vector3(1.74, 0.79, 1.04), Vector3(-0.53, 0.99, 0), _sand)
			for index in range(5):
				_box(Vector3(0.035, 0.8, 1.08), Vector3(-1.24 + index * 0.35, 1.0, 0), _dark)
			_box(Vector3(1.8, 0.12, 1.1), Vector3(-0.54, 0.55, 0), _base)
		"recon":
			_wheels(1.85, 0.96, 2)
			_box(Vector3(1.9, 0.23, 0.88), Vector3(0, 0.51, 0), _base)
			_box(Vector3(0.68, 0.47, 0.83), Vector3(0.15, 0.86, 0), _base)
			_box(Vector3(0.05, 0.28, 0.75), Vector3(0.5, 0.96, 0), _glass, Vector3(0, 0, 0.1))
			_box(Vector3(0.6, 0.16, 0.87), Vector3(0.76, 0.67, 0), _base)
			_box(Vector3(0.65, 0.5, 0.88), Vector3(-0.59, 0.8, 0), _dark)
			_cylinder(0.017, 1.3, Vector3(-0.62, 1.4, 0.4), _steel)
		"radar_aa":
			_tracks(2.6, 1.4)
			_box(Vector3(2.5, 0.4, 1.15), Vector3(0, 0.65, 0), _base)
			_box(Vector3(0.7, 0.6, 0.9), Vector3(-0.55, 1.02, 0), _base)
		"infantry", "recon_inf", "atgm":
			var count : int = 3 if kind == "atgm" else 5
			for index in range(count):
				var offset = Vector3(sin(index * 12.1) * 0.85, 0, cos(index * 7.4) * 0.67)
				_box(Vector3(0.15, 0.3, 0.22), offset + Vector3(0, 0.34, 0), _base)
				_sphere(0.1, 0.21, offset + Vector3(0, 0.59, 0), Color("b8a17b"))
				_sphere(0.115, 0.16, offset + Vector3(0, 0.68, 0), _dark)
				_box(Vector3(0.11, 0.25, 0.085), offset + Vector3(-0.03, 0.12, -0.07), _dark, Vector3(0, 0, -0.1))
				_box(Vector3(0.11, 0.25, 0.085), offset + Vector3(0.04, 0.12, 0.07), _dark, Vector3(0, 0, 0.12))
				_box(Vector3(0.34, 0.06, 0.06), offset + Vector3(0.18, 0.4, 0), _steel)
				_box(Vector3(0.12, 0.23, 0.24), offset + Vector3(-0.12, 0.4, 0), _sand)
			if kind == "atgm":
				_cylinder(0.09, 0.65, Vector3(0, 0.43, 0), _dark, Vector3(0, 0, -PI * 0.5))
				_box(Vector3(0.07, 0.42, 0.07), Vector3(0, 0.21, 0), _steel)
		"helicopter":
			_sphere(0.36, 0.62, Vector3(0.25, 0.58, 0), _base)
			_box(Vector3(1.5, 0.4, 0.4), Vector3(0.25, 0.55, 0), _base)
			_sphere(0.28, 0.49, Vector3(0.91, 0.56, 0), _glass)
			_cylinder(0.13, 2.0, Vector3(-1.36, 0.59, 0), _base, Vector3(0, 0, -PI * 0.5), 0.055)
			_box(Vector3(0.4, 0.74, 0.07), Vector3(-2.2, 0.94, 0), _base, Vector3(0, 0, -0.2))
			_box(Vector3(0.72, 0.08, 1.45), Vector3(-0.18, 0.45, 0), _base)
			for side in [-1.0, 1.0]:
				_box(Vector3(1.65, 0.07, 0.07), Vector3(0, 0.03, side * 0.4), _steel)
				_box(Vector3(0.06, 0.38, 0.06), Vector3(0.4, 0.21, side * 0.4), _steel)
				_cylinder(0.14, 0.62, Vector3(-0.05, 0.25, side * 0.7), _dark, Vector3(0, 0, -PI * 0.5))
			_box(Vector3(0.34, 0.35, 0.3), Vector3(0, 0.95, 0), _base)
		"plane", "fighter", "sead":
			_cylinder(0.22, 3.6, Vector3(0, 0.22, 0), _base, Vector3(0, 0, -PI * 0.5), 0.08)
			_sphere(0.2, 0.32, Vector3(0.72, 0.47, 0), _glass)
			_wedge(Vector3(1.5, 0.1, 3.35), Vector3(-0.1, 0.16, 0), _base, Vector3(0, 0, 0))
			_wedge(Vector3(0.8, 0.08, 1.9), Vector3(-1.3, 0.3, 0), _dark)
			_box(Vector3(0.75, 0.66, 0.08), Vector3(-1.3, 0.61, 0), _base, Vector3(0, 0, -0.3))
			for side in [-1.0, 1.0]:
				_cylinder(0.08, 0.75, Vector3(0.05, -0.08, side * 1.0), Color("b3b8ad"), Vector3(0, 0, -PI * 0.5), 0.01)
		"fob":
			_box(Vector3(3.0, 0.18, 2.8), Vector3(0, 0.09, 0), Color("6e7058"))
			_box(Vector3(2.3, 1.0, 1.7), Vector3(-0.1, 0.68, 0), _sand)
			_wedge(Vector3(2.6, 0.65, 1.9), Vector3(-0.1, 1.4, 0), _dark)
			for index in range(8):
				_box(Vector3(0.42, 0.4, 0.42), Vector3(-1.1 + (index % 4) * 0.55, 0.35, -1.2 + (index / 4) * 2.4), _base)
			_cylinder(0.03, 3.0, Vector3(1.3, 1.5, 1.1), _steel)
		_:
			_box(Vector3(1.8, 0.7, 0.9), Vector3(0, 0.6, 0), _base)
	return _finish()


func _build_turret(root : Node3D, kind : String, key : String) -> void:
	var turret = Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0.1, 0.85, 0)
	root.add_child(turret)
	root.set_meta("turret", turret)
	if not _mesh_cache.has(key + "_turret"):
		_begin()
		if kind == "tank":
			_box(Vector3(1.15, 0.36, 0.87), Vector3(-0.05, 0.18, 0), _base)
			_wedge(Vector3(0.55, 0.28, 0.87), Vector3(0.47, 0.18, 0), _base, Vector3(0, 0, -PI * 0.5))
			_cylinder(0.18, 0.07, Vector3(-0.2, 0.41, 0.2), _dark)
			_box(Vector3(0.4, 0.18, 0.1), Vector3(-0.2, 0.49, 0.25), _steel)
			_cylinder(0.016, 1.2, Vector3(-0.5, 0.9, -0.25), _steel)
			_camouflage(0.9, 0.7, 0.37)
		elif kind == "artillery":
			_box(Vector3(1.35, 0.78, 1.12), Vector3(-0.1, 0.36, 0), _base)
			_box(Vector3(0.8, 0.06, 0.86), Vector3(-0.1, 0.78, 0), _dark)
			_cylinder(0.2, 0.1, Vector3(-0.35, 0.86, 0.15), _base)
		elif kind == "aa":
			_cylinder(0.43, 0.28, Vector3(0, 0.25, 0), _base)
			_box(Vector3(0.65, 0.38, 0.55), Vector3(0.05, 0.48, 0), _base)
			_box(Vector3(0.12, 0.46, 0.42), Vector3(-0.22, 0.67, 0), _dark)
		elif kind == "radar_aa":
			for side in [-1.0, 0.0, 1.0]:
				_cylinder(0.11, 1.9, Vector3(0.1, 0.55, side * 0.4), Color("a4a98c"), Vector3(0, 0, -PI * 0.4), 0.015)
			_box(Vector3(0.75, 0.18, 1.2), Vector3(0, 0.18, 0), _dark)
		elif kind == "helicopter":
			_sphere(0.15, 0.24, Vector3(1.05, -0.53, 0), _steel)
		_mesh_cache[key + "_turret"] = _finish()
	var body = MeshInstance3D.new()
	body.mesh = _mesh_cache[key + "_turret"]
	body.material_override = _material("vehicle")
	turret.add_child(body)
	if kind == "radar_aa":
		var radar = Node3D.new()
		radar.position = Vector3(-0.75, 1.0, 0)
		root.add_child(radar)
		root.set_meta("radar", radar)
		var antenna = MeshInstance3D.new()
		var plate = BoxMesh.new()
		plate.size = Vector3(0.08, 0.5, 0.85)
		antenna.mesh = plate
		antenna.material_override = _material("radar", Color("798069"))
		radar.add_child(antenna)
		return
	var gun = Node3D.new()
	gun.position = Vector3(0.55, 0.24, 0)
	if kind == "artillery":
		var elevation := Node3D.new()
		elevation.name = "GunElevationPivot"
		elevation.position = gun.position
		turret.add_child(elevation)
		gun.position = Vector3.ZERO
		elevation.add_child(gun)
		root.set_meta("elevation", elevation)
		root.set_meta("elevation_axis", "z")
	else:
		turret.add_child(gun)
	gun.set_meta("rest_x", gun.position.x)
	root.set_meta("gun", gun)
	if not _mesh_cache.has(key + "_gun"):
		_begin()
		var barrel_length : float = 1.8 if kind == "artillery" else 1.4 if kind == "tank" else 0.75
		var radius : float = 0.065 if kind == "artillery" else 0.045
		_cylinder(radius, barrel_length, Vector3(barrel_length * 0.5, 0, 0), _steel, Vector3(0, 0, -PI * 0.5))
		if kind == "tank":
			_cylinder(0.08, 0.24, Vector3(0.65, 0, 0), _base, Vector3(0, 0, -PI * 0.5))
		elif kind == "artillery":
			_box(Vector3(0.2, 0.16, 0.16), Vector3(barrel_length, 0, 0), _steel)
		elif kind == "aa":
			for offset in [-0.055, 0.055]:
				_cylinder(0.018, barrel_length, Vector3(barrel_length * 0.5, offset, 0.065), _steel, Vector3(0, 0, -PI * 0.5))
		_mesh_cache[key + "_gun"] = _finish()
	var mesh = MeshInstance3D.new()
	mesh.mesh = _mesh_cache[key + "_gun"]
	mesh.material_override = _material("vehicle")
	gun.add_child(mesh)
	var muzzle = Node3D.new()
	muzzle.position = Vector3(1.8 if kind == "artillery" else 1.4 if kind == "tank" else 0.75, 0, 0)
	gun.add_child(muzzle)
	root.set_meta("muzzle", muzzle)


func _build_rotors(root : Node3D) -> void:
	var rotor = Node3D.new()
	rotor.position = Vector3(0, 1.35, 0)
	root.add_child(rotor)
	root.set_meta("rotor", rotor)
	var blade_material = _material("rotor", Color("28352a"))
	for angle in [0.0, PI * 0.5]:
		var mesh = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(4.1, 0.025, 0.13)
		mesh.mesh = box
		mesh.rotation.y = angle
		mesh.material_override = blade_material
		rotor.add_child(mesh)
	var tail = Node3D.new()
	tail.position = Vector3(-2.25, 0.95, 0.12)
	root.add_child(tail)
	root.set_meta("tail_rotor", tail)
	for angle in [0.0, PI * 0.5]:
		var mesh = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(0.025, 0.7, 0.055)
		mesh.mesh = box
		mesh.rotation.x = angle
		mesh.material_override = blade_material
		tail.add_child(mesh)
