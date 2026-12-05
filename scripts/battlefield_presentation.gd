extends Node3D


const SCORCH_LIMIT : int = 48
const LIGHT_LIMIT : int = 4
const SCORCH_SHADER = preload("res://shaders/battlefield_scorch.gdshader")
const PROJECTILE_SHADER = preload("res://shaders/battlefield_projectile.gdshader")
var _terrain : Node3D
var _visibility : Callable
var _scorches : MultiMeshInstance3D
var _marks : Array[Dictionary] = []
var _lights : Array[Dictionary] = []
var _mark_cursor : int = 0
var _mark_timer : float = 0.0
var _light_budget : int = 3
var _mark_budget : int = SCORCH_LIMIT


func setup(terrain : Node3D, visibility : Callable) -> void:
	_terrain = terrain
	_visibility = visibility
	var material := ShaderMaterial.new()
	material.shader = SCORCH_SHADER
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = material
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.use_custom_data = true
	instances.mesh = plane
	instances.instance_count = SCORCH_LIMIT
	instances.visible_instance_count = 0
	_scorches = MultiMeshInstance3D.new()
	_scorches.name = "BattlefieldScorchMarks"
	_scorches.multimesh = instances
	_scorches.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_scorches)
	for index in range(LIGHT_LIMIT):
		var light := OmniLight3D.new()
		light.name = "TransientBlastLight"
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_lights.append({"node" : light, "life" : 0.0, "duration" : 0.0, "energy" : 0.0, "priority" : 0.0, "muzzle" : false, "team" : 0, "point" : Vector2.ZERO})


func set_quality(mode : String) -> void:
	_light_budget = 0 if mode == "low" else LIGHT_LIMIT if mode == "high" else 3
	_mark_budget = 16 if mode == "low" else SCORCH_LIMIT if mode == "high" else 32
	for index in range(_light_budget, LIGHT_LIMIT):
		_lights[index].life = 0.0
		_lights[index].node.visible = false
	if _marks.size() > _mark_budget:
		_marks.resize(_mark_budget)
	_mark_cursor %= _mark_budget
	if is_instance_valid(_scorches):
		_scorches.multimesh.visible_instance_count = _marks.size()


func flash(position : Vector3, strength : float, team : int, muzzle : bool = false) -> void:
	if _light_budget == 0 or not position.is_finite() or not is_finite(strength) or strength <= 0.0:
		return
	var point := Vector2(position.x, position.z) * 10.0
	if not _visibility.call(team, point):
		return
	var power : float = clampf(strength, 0.15, 3.5)
	var priority : float = power * (0.2 if muzzle else 1.0)
	var slot : int = 0
	for index in range(_light_budget):
		if float(_lights[index].life) <= 0.0:
			slot = index
			break
		var current_priority : float = float(_lights[index].priority) * float(_lights[index].life) / maxf(0.001, float(_lights[index].duration))
		var weakest_priority : float = float(_lights[slot].priority) * float(_lights[slot].life) / maxf(0.001, float(_lights[slot].duration))
		if current_priority < weakest_priority:
			slot = index
	if muzzle and float(_lights[slot].life) > 0.0 and priority < float(_lights[slot].priority) * float(_lights[slot].life) / float(_lights[slot].duration):
		return
	var light : OmniLight3D = _lights[slot].node
	var duration : float = 0.065 if muzzle else 0.13 + 0.025 * sqrt(power)
	var energy : float = (1.25 if muzzle else 3.4) * sqrt(power)
	light.position = position + Vector3.UP * 0.15
	light.light_color = Color("ffe1a1") if muzzle else Color("fff1cb")
	light.omni_range = (1.8 if muzzle else 3.4) * sqrt(power)
	light.omni_attenuation = 1.8
	light.light_energy = energy * 0.45
	light.visible = true
	_lights[slot] = {"node" : light, "life" : duration, "duration" : duration, "energy" : energy, "priority" : priority, "muzzle" : muzzle, "team" : team, "point" : point}


func scorch(point : Vector2, strength : float, team : int) -> void:
	if not point.is_finite() or not is_finite(strength) or strength <= 0.0 or not _visibility.call(team, point):
		return
	var power : float = clampf(strength, 0.15, 3.5)
	var seed : float = fposmod(sin(point.dot(Vector2(12.9898, 78.233))) * 43758.5453, 1.0)
	var radius : float = clampf(sqrt(power) * 0.58, 0.3, 1.2)
	var sample_step : float = clampf(radius * 5.0, 2.0, 6.0)
	var center : Vector3 = _terrain.sample_world(point, 0.018)
	var right : Vector3 = _terrain.sample_world(point + Vector2(sample_step, 0)) - _terrain.sample_world(point - Vector2(sample_step, 0))
	var forward : Vector3 = _terrain.sample_world(point + Vector2(0, sample_step)) - _terrain.sample_world(point - Vector2(0, sample_step))
	var normal : Vector3 = forward.cross(right).normalized()
	var tangent : Vector3 = right.normalized()
	var basis := Basis(tangent, normal, tangent.cross(normal).normalized()) * Basis(Vector3.UP, fposmod(point.x * 1.17 + point.y * 0.83, TAU))
	var duration : float = 140.0 + 15.0 * power
	var mark : Dictionary = {"point" : point, "life" : duration, "duration" : duration, "team" : team, "visible" : true}
	var slot : int = -1
	for index in range(_marks.size()):
		if float(_marks[index].life) <= 0.0:
			slot = index
			break
	if slot >= 0:
		_marks[slot] = mark
	elif _marks.size() < _mark_budget:
		slot = _marks.size()
		_marks.append(mark)
	else :
		slot = _mark_cursor
		_mark_cursor = (_mark_cursor + 1) % _mark_budget
		_marks[slot] = mark
	var width : float = radius * lerpf(1.7, 2.3, seed)
	var depth : float = radius * lerpf(1.95, 1.55, seed)
	_scorches.multimesh.set_instance_transform(slot, Transform3D(basis * Basis.from_scale(Vector3(width, 1.0, depth)), center))
	_scorches.multimesh.set_instance_color(slot, Color.WHITE)
	_scorches.multimesh.set_instance_custom_data(slot, Color(seed, clampf(power / 3.5, 0.0, 1.0), 0.0, 0.0))
	_scorches.multimesh.visible_instance_count = _marks.size()


func advance(delta : float) -> void:
	for light in _lights:
		light.life = maxf(0.0, float(light.life) - delta)
		var visible : bool = float(light.life) > 0.0 and _visibility.call(int(light.team), Vector2(light.point))
		light.node.visible = visible
		if visible:
			var age : float = float(light.duration) - float(light.life)
			var attack : float = 0.004 if bool(light.muzzle) else 0.008
			var decay : float = maxf(0.0, age - attack) / maxf(0.001, float(light.duration) - attack)
			var envelope : float = lerpf(0.45, 1.0, smoothstep(0.0, attack, age)) * exp(-decay * 4.5) * smoothstep(0.0, 0.02, float(light.life))
			light.node.light_energy = float(light.energy) * envelope
			light.node.light_color = Color("fff1cb").lerp(Color("ffad58"), clampf(decay * 1.5, 0.0, 1.0))
	_mark_timer += delta
	if _mark_timer < 0.2 : return
	for index in range(_marks.size()):
		var mark : Dictionary = _marks[index]
		mark.life = maxf(0.0, float(mark.life) - _mark_timer)
		mark.visible = float(mark.life) > 0.0 and _visibility.call(int(mark.team), Vector2(mark.point))
		var opacity : float = smoothstep(0.0, 35.0, float(mark.life)) if bool(mark.visible) else 0.0
		_scorches.multimesh.set_instance_color(index, Color(1, 1, 1, opacity))
	_mark_timer = 0.0


func metrics() -> Dictionary:
	var active : int = 0
	var marks : int = 0
	for light in _lights:
		if light.node.visible : active += 1
	for mark in _marks:
		if bool(mark.visible):
			marks += 1
	return {"scorches" : marks, "scorch_limit" : _mark_budget, "lights" : active, "light_limit" : _light_budget}


static func projectile_mesh(kind : String) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == "missile":
		_append_cylinder(tool, 0.034, 0.034, 0.42, Vector3.ZERO, Color("d2d3bd"), 0.0)
		_append_cylinder(tool, 0.0, 0.034, 0.14, Vector3(0, 0, -0.28), Color("5c665f"), 0.0)
		for angle in [0.0, PI * 0.5]:
			var fin := BoxMesh.new()
			fin.size = Vector3(0.19, 0.012, 0.12)
			_append(tool, fin, Transform3D(Basis(Vector3.FORWARD, angle), Vector3(0, 0, 0.13)), Color("8d9687"), 0.0)
		_append_cylinder(tool, 0.045, 0.0, 0.3, Vector3(0, 0, 0.34), Color("ffbd65"), 1.0)
	else :
		_append_cylinder(tool, 0.006, 0.022, 1.25 if kind == "tracer" else 0.48, Vector3.ZERO, Color("ffe4a0"), 1.0)
	tool.index()
	var mesh : ArrayMesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = PROJECTILE_SHADER
	mesh.surface_set_material(0, material)
	return mesh


static func _append_cylinder(tool : SurfaceTool, top : float, bottom : float, height : float, position : Vector3, colour : Color, hot : float) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 8
	_append(tool, cylinder, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), position), colour, hot)


static func _append(tool : SurfaceTool, mesh : Mesh, transform : Transform3D, colour : Color, hot : float) -> void:
	var arrays : Array = mesh.surface_get_arrays(0)
	var vertices : PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals : PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices : PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index in indices:
		tool.set_color(colour)
		tool.set_uv2(Vector2(hot, 0))
		tool.set_normal(transform.basis * normals[index])
		tool.add_vertex(transform * vertices[index])
