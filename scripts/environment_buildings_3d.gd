extends RefCounted









const DESIGN_COUNT : int = 8
const FLOOR_HEIGHT : float = 0.82
const DOOR_HEIGHT : float = 0.59
const FACADE_FIXTURE_FLAG : float = 16.0
const PALETTES : Array[Color] = [
	Color("b5b1a0"), Color("aca99c"), Color("b9b4a4"), Color("9b8171"),
	Color("aab0a2"), Color("987d6c"), Color("b4b4a9"), Color("969e94")
]
const ROOF_PALETTES : Array[Color] = [
	Color("4c5351"), Color("585b56"), Color("505653"), Color("59655e"),
	Color("586363"), Color("535b5b"), Color("797f75"), Color("5c6862")
]

static var _meshes : Dictionary = {}
static var _material : ShaderMaterial
var _surface : SurfaceTool


static func build(parent : Node3D, placements : Array, ground_height : Callable = Callable()) -> Array[MultiMeshInstance3D]:
	var grouped : Dictionary = {}
	var plan : Dictionary = plan_placements(placements, ground_height)
	var layouts : Dictionary = plan.layouts
	var modules : Array = []
	for layout in plan.houses:
		modules.append_array(layout.modules)
	for module in modules:
		var design : int = module.variant
		if not grouped.has(design) : grouped[design] = []
		grouped[design].append(module)
	parent.set_meta("building_layouts", layouts)
	parent.set_meta("building_aliases", plan.aliases)
	parent.set_meta("visible_building_count", plan.houses.size())
	var batches : Array[MultiMeshInstance3D] = []
	for design in grouped:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.use_custom_data = true
		multi.mesh = _mesh_for(design)
		multi.instance_count = grouped[design].size()
		for slot in range(multi.instance_count):
			var module : Dictionary = grouped[design][slot]
			var dimensions : Vector2 = module.dimensions
			var seed_value : int = int(module.seed)
			var scale_value := Vector3(dimensions.x, float(module.get("height_scale", 1.0)), dimensions.y)
			var basis := Basis(Vector3.UP, float(module.rotation)).scaled(scale_value)
			multi.set_instance_transform(slot, Transform3D(basis, module.position))
			multi.set_instance_custom_data(slot, Color(scale_value.x, scale_value.z, float(posmod(seed_value * 7, 17)) / 16.0, 0))
			var tint : float = 0.91 + float(posmod(seed_value * 13, 15)) * 0.01
			multi.set_instance_color(slot, Color(tint, tint * (0.98 + float(posmod(seed_value, 4)) * 0.01), tint * 0.97))
		var batch := MultiMeshInstance3D.new()
		batch.name = "RuralBuildings_%d" % design
		batch.multimesh = multi
		batch.set_meta("rural_building_design", design)
		parent.add_child(batch)
		batches.append(batch)
	var builder = load("res://scripts/environment_buildings_3d.gd").new()
	var foundation_mesh : ArrayMesh = builder._build_foundations(modules)
	if foundation_mesh != null:
		foundation_mesh.surface_set_material(0, _material)
		var foundation_node := MeshInstance3D.new()
		foundation_node.name = "RuralBuildingPlinths"
		foundation_node.mesh = foundation_mesh
		parent.add_child(foundation_node)
	var yard_mesh : ArrayMesh = builder._build_yards(plan.houses, ground_height)
	if yard_mesh != null:
		yard_mesh.surface_set_material(0, _material)
		var yard_node := MeshInstance3D.new()
		yard_node.name = "RuralYardsPathsAndGardens"
		yard_node.mesh = yard_mesh
		parent.add_child(yard_node)
	return batches


static func plan_placements(placements : Array, ground_height : Callable = Callable()) -> Dictionary:


	var candidates : Array = placements.duplicate()
	candidates.sort_custom(func (first : Dictionary, second : Dictionary) -> bool:
		var first_size : Vector2 = first.get("plot_dimensions", first.get("dimensions", Vector2(2, 1.6)))
		var second_size : Vector2 = second.get("plot_dimensions", second.get("dimensions", Vector2(2, 1.6)))
		var first_area : float = first_size.x * first_size.y
		var second_area : float = second_size.x * second_size.y
		if first_area != second_area : return first_area > second_area
		return int(first.get("id", first.get("seed", 0))) < int(second.get("id", second.get("seed", 0))))
	var houses : Array = []
	var pending : Array = []
	for placement in candidates:
		var fitted : Dictionary = _fit_house(placement, houses, ground_height)
		if fitted.is_empty():
			pending.append(placement)
		else :
			fitted["visual_id"] = fitted.id
			fitted["canonical_id"] = fitted.id
			fitted["alias_ids"] = [int(fitted.id)]
			houses.append(fitted)
	var layouts : Dictionary = {}
	var aliases : Dictionary = {}
	for house in houses:
		layouts[int(house.id)] = house
		aliases[int(house.id)] = int(house.id)
	for placement in pending:
		if houses.is_empty() : continue
		var source_position : Vector3 = placement.get("position", Vector3.ZERO)
		var closest : Dictionary = houses[0]
		var distance : float = INF
		for house in houses:
			var delta := Vector2(house.position.x - source_position.x, house.position.z - source_position.z)
			if delta.length_squared() < distance:
				distance = delta.length_squared()
				closest = house
		var source_id : int = int(placement.get("id", placement.get("seed", 0)))
		var alias : Dictionary = closest.duplicate()
		alias["id"] = source_id
		alias["source_position"] = source_position
		layouts[source_id] = alias
		aliases[source_id] = int(closest.id)
		closest.alias_ids.append(source_id)
	return {"layouts" : layouts, "houses" : houses, "aliases" : aliases}


static func _fit_house(placement : Dictionary, houses : Array, ground_height : Callable) -> Dictionary:
	var initial : Dictionary = describe_placement(placement)
	var plot : Vector2 = initial.plot_dimensions
	for factor in [1.0, 0.85]:
		var dimensions := Vector2(maxf(1.05, initial.dimensions.x * factor), maxf(0.9, initial.dimensions.y * factor))
		var trial_extents : Rect2 = roof_extents_for_dimensions(int(initial.variant), dimensions)
		var radius : Vector2 = trial_extents.position.abs().max(trial_extents.end.abs()) + Vector2.ONE * 0.05
		var limits := Vector2(clampf(plot.x * 0.5 - radius.x, 0.0, 0.35), clampf(plot.y * 0.5 - radius.y, 0.0, 0.35))
		for offset in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2.ONE]:
			var trial : Dictionary = placement.duplicate()
			trial["house_dimensions"] = dimensions
			trial["house_offset"] = offset * limits
			if factor < 1.0 and int(initial.variant) in [5, 6] and not placement.has("variant") and str(placement.get("style", "rural")) != "urban":
				trial["variant"] = posmod(int(initial.seed), 5)
			var candidate : Dictionary = describe_placement(trial)
			var blocked : bool = false
			for house in houses:
				if layouts_overlap(candidate, house):
					blocked = true
					break
			if blocked : continue
			var fitted : Dictionary = describe_placement(trial, ground_height)
			return fitted
	return {}


static func layouts_overlap(first : Dictionary, second : Dictionary) -> bool:
	var first_rotation : float = float(first.rotation)
	var second_rotation : float = float(second.rotation)
	var first_axes : Array[Vector2] = [Vector2(cos(first_rotation), -sin(first_rotation)), Vector2(sin(first_rotation), cos(first_rotation))]
	var second_axes : Array[Vector2] = [Vector2(cos(second_rotation), -sin(second_rotation)), Vector2(sin(second_rotation), cos(second_rotation))]
	var first_half : Vector2 = roof_half_extents(first) + Vector2.ONE * 0.05
	var second_half : Vector2 = roof_half_extents(second) + Vector2.ONE * 0.05
	var delta := Vector2(first.position.x - second.position.x, first.position.z - second.position.z)
	for axis in first_axes + second_axes:
		var first_radius : float = absf(first_axes[0].dot(axis)) * first_half.x + absf(first_axes[1].dot(axis)) * first_half.y
		var second_radius : float = absf(second_axes[0].dot(axis)) * second_half.x + absf(second_axes[1].dot(axis)) * second_half.y
		if absf(delta.dot(axis)) >= first_radius + second_radius : return false
	return true


static func describe_placement(placement : Dictionary, ground_height : Callable = Callable()) -> Dictionary:
	var plot : Vector2 = placement.get("plot_dimensions", placement.get("dimensions", Vector2(2.0, 1.6)))
	var seed_value : int = int(placement.get("seed", 0))
	var design : int = _placement_design(placement, plot, seed_value)
	var dimensions := Vector2(clampf(plot.x * 0.7, 1.05, 2.65), clampf(plot.y * 0.64, 0.9, 1.85))
	if design in [5, 6] : dimensions = Vector2(maxf(1.9, dimensions.x), maxf(1.4, dimensions.y))
	if design == 7 : dimensions = Vector2(clampf(plot.x * 0.75, 1.9, 3.2), clampf(plot.y * 0.65, 1.3, 2.0))
	dimensions = placement.get("house_dimensions", dimensions)
	var rotation : float = float(placement.get("rotation", 0.0))
	var basis := Basis(Vector3.UP, rotation)
	var plot_position : Vector3 = placement.get("position", Vector3.ZERO)
	var offset : Vector2 = placement.get("house_offset", Vector2.ZERO)
	var position : Vector3 = plot_position + basis * Vector3(offset.x, 0, offset.y)
	var main : Dictionary = {"position" : position, "dimensions" : dimensions, "rotation" : rotation, "variant" : design, "seed" : seed_value, "foundation_depth" : float(placement.get("foundation_depth", 0.0))}
	_ground_module(main, ground_height)
	var modules : Array = [main]
	position = main.position
	var windows : Array = []
	var floors : int = 2 if design in [5, 6] else 1
	for floor_index in range(floors):
		if dimensions.x >= 1.5 and design != 7:
			for side in [-1.0, 1.0]:
				for x in [-0.31, 0.28]:
					windows.append(_window_anchor(position, basis, Vector3(x * dimensions.x, 0.1 + floor_index * FLOOR_HEIGHT, side * dimensions.y * 0.48), Vector3(0, 0, side), floor_index, dimensions.y * 0.028 + 0.04))
		for side in [-1.0, 1.0]:
			windows.append(_window_anchor(position, basis, Vector3(side * dimensions.x * 0.48, 0.1 + floor_index * FLOOR_HEIGHT, dimensions.y * 0.16), Vector3(side, 0, 0), floor_index, dimensions.x * 0.028 + 0.05))
	var corners := PackedVector3Array()
	var roof_extents : Rect2 = roof_extents_for_dimensions(design, dimensions)
	for corner in [roof_extents.position, Vector2(roof_extents.end.x, roof_extents.position.y), roof_extents.end, Vector2(roof_extents.position.x, roof_extents.end.y)]:
		corners.append(position + basis * Vector3(corner.x, 0, corner.y))
	var bounds := AABB(corners[0], Vector3.ZERO)
	for corner in corners : bounds = bounds.expand(corner)
	bounds.size.y = roof_height_for_plot(plot, seed_value, design)
	var footprint := PackedVector2Array()
	for corner in [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]:
		var point : Vector3 = position + basis * Vector3(corner.x * dimensions.x, 0, corner.z * dimensions.y)
		footprint.append(Vector2(point.x, point.z))
	main["footprint"] = footprint
	main["roof_height"] = bounds.size.y
	var road_connection : Vector3 = placement.get("road_connection", position + basis * Vector3(0.13 * sin(seed_value), 0, -dimensions.y * 0.72 - 0.55))
	return {"id" : int(placement.get("id", seed_value)), "position" : position, "dimensions" : dimensions, "rotation" : rotation, "variant" : design, "seed" : seed_value, "building_kind" : placement.get("building_kind", "house"), "style" : placement.get("style", "rural"), "storeys" : floors, "plot_position" : plot_position, "plot_dimensions" : plot, "modules" : modules, "windows" : windows, "doors" : [position + basis * Vector3(-0.015 * dimensions.x, 0.12, -0.54 * dimensions.y)], "road_connection" : road_connection, "corners" : corners, "footprint" : footprint, "bounds" : bounds}


static func roof_height_for_plot(plot : Vector2, seed_value : int, variant : int = -1) -> float:
	var design : int = _choose_design(plot, seed_value) if variant < 0 else clampi(variant, 0, DESIGN_COUNT - 1)
	var wall_top : float = FLOOR_HEIGHT * (2 if design in [5, 6] else 1) + 0.1
	if design == 6 : return wall_top + 0.2525
	if design == 3 : return wall_top + 0.33
	if design in [0, 4] : return wall_top + 0.355
	return wall_top + (0.2745 if design in [3, 7] else 0.3745)


static func roof_extents_for_design(design : int) -> Rect2:


	if design == 6 : return Rect2(Vector2(-0.54, -0.72), Vector2(1.08, 1.345))
	var front : float = -0.72 if design in [0, 2, 3, 4] else (-0.665 if design == 5 else -0.616)
	return Rect2(Vector2(-0.62, front), Vector2(1.24, 0.616 - front))


static func roof_half_extents(layout : Dictionary) -> Vector2:
	var rectangle : Rect2 = roof_extents_for_dimensions(int(layout.variant), Vector2(layout.dimensions))
	return rectangle.position.abs().max(rectangle.end.abs())


static func roof_extents_for_dimensions(design : int, dimensions : Vector2) -> Rect2:
	var normalised : Rect2 = roof_extents_for_design(design)
	var low : Vector2 = normalised.position * dimensions
	var high : Vector2 = normalised.end * dimensions

	if design != 7 : low.y = minf(low.y, -0.512 * dimensions.y - 0.2771)
	if design == 6:

		var side_extent : float = 0.508 * dimensions.x + 0.082
		low.x = minf(low.x, -side_extent)
		high.x = maxf(high.x, side_extent)
	return Rect2(low, high - low)


static func _placement_design(placement : Dictionary, plot : Vector2, seed_value : int) -> int:
	if placement.has("variant") : return clampi(int(placement.variant), 0, DESIGN_COUNT - 1)
	var kind : String = str(placement.get("building_kind", ""))
	var urban : bool = str(placement.get("style", "rural")) == "urban"
	if kind == "shopfront" : return 3 if int(placement.get("storeys", 2)) <= 1 else 6
	if kind == "townhouse" : return 5 if posmod(seed_value, 3) != 0 else 6
	if urban and int(placement.get("storeys", 1)) >= 2 : return 5 + posmod(seed_value, 2)
	if urban and kind == "house" : return 4 if posmod(seed_value, 3) == 0 else 1
	if kind == "workshop" : return 7
	return _choose_design(plot, seed_value)


static func _window_anchor(position : Vector3, basis : Basis, local : Vector3, normal : Vector3, floor_index : int, opening_offset : float) -> Dictionary:
	return {"position" : position + basis * local, "muzzle" : position + basis * (local + Vector3(0, 0.33, 0) + normal * opening_offset), "normal" : basis * normal, "floor" : floor_index}


static func occupancy_anchor(layout : Dictionary, towards : Vector3, slot : int = 0) -> Vector3:
	var position : Vector3 = layout.get("position", Vector3.ZERO)
	var direction : Vector3 = towards - position
	direction.y = 0.0
	direction = direction.normalized()
	var best : float = -INF
	var candidates : Array = []
	for window in layout.get("windows", []):
		var score : float = Vector3(window.normal).dot(direction)
		if score > best + 0.01:
			best = score
			candidates.clear()
		if score >= best - 0.01 : candidates.append(window)
	if candidates.is_empty() : return position + Vector3.UP * 0.43
	return candidates[posmod(slot, candidates.size())].muzzle


static func _ground_module(module : Dictionary, ground_height : Callable) -> void:
	if not ground_height.is_valid() : return
	var position : Vector3 = module.position
	var dimensions : Vector2 = module.dimensions
	var basis := Basis(Vector3.UP, float(module.rotation))
	var minimum : float = INF
	var maximum : float = -INF
	for x in [-0.53, 0.0, 0.53]:
		for z in [-0.53, 0.0, 0.53]:
			var point : Vector3 = position + basis * Vector3(x * dimensions.x, 0, z * dimensions.y)
			var height : float = float(ground_height.call(Vector2(point.x, point.z)))
			minimum = minf(minimum, height)
			maximum = maxf(maximum, height)
	position.y = maximum
	module.position = position
	module.foundation_depth = maximum - minimum


func _build_foundations(placements : Array) -> ArrayMesh:
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count : int = 0
	for placement in placements:
		var depth : float = maxf(0.0, float(placement.get("foundation_depth", 0.0)))
		if depth <= 0.08:
			continue
		var dimensions : Vector2 = placement.get("dimensions", Vector2(2.0, 1.6))
		var size_value := Vector3(maxf(0.65, dimensions.x) * 1.06, depth + 0.08, maxf(0.65, dimensions.y) * 1.06)
		var position : Vector3 = placement.get("position", Vector3.ZERO)
		var basis := Basis(Vector3.UP, float(placement.get("rotation", 0.0)))
		_box(size_value, position + Vector3(0, -depth * 0.5 + 0.015, 0), Color("88877b"), 4.0, basis)
		count += 1
	if count == 0:
		return null
	_surface.index()
	_surface.generate_tangents()
	return _surface.commit()


func _build_yards(layouts : Array, ground_height : Callable) -> ArrayMesh:
	if layouts.is_empty() : return null
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layout in layouts:
		var seed_value : int = int(layout.seed)
		var position : Vector3 = layout.position
		var dimensions : Vector2 = layout.dimensions
		var basis := Basis(Vector3.UP, float(layout.rotation))
		if str(layout.get("style", "rural")) == "urban":
			_urban_yard(layout, ground_height)
			continue
		if posmod(seed_value, 3) == 0:
			var center : Vector3 = position + basis * Vector3(0, 0, -dimensions.y * 0.3)
			var radius := Vector2(dimensions.x * 0.58 + 0.17, dimensions.y * 0.58 + 0.33)
			var inside : Array[Vector3] = []
			var outside : Array[Vector3] = []
			for index in range(11):
				var angle : float = float(index % 10) / 10.0 * TAU
				var wobble : float = 0.91 + sin(index * 7.13 + seed_value) * 0.09
				var offset := Vector3(cos(angle) * radius.x * wobble, 0, sin(angle) * radius.y * wobble)
				inside.append(_yard_ground(center + basis * (offset * 0.73), ground_height))
				outside.append(_yard_ground(center + basis * offset, ground_height))
			var ground_center : Vector3 = _yard_ground(center, ground_height)
			for index in range(10):
				_ground_triangle([ground_center, inside[index], inside[index + 1]], [Color("918466"), Color("887d60"), Color("8c8063")])
				_ground_triangle([inside[index], outside[index], outside[index + 1]], [Color("887d60"), Color("6c7354"), Color("6b7152")])
				_ground_triangle([inside[index], outside[index + 1], inside[index + 1]], [Color("887d60"), Color("6b7152"), Color("8c8063")])
		var door : Vector3 = layout.doors[0]
		var path_end : Vector3 = layout.road_connection
		var middle : Vector3 = door.lerp(path_end, 0.55) + basis * Vector3(sin(seed_value * 0.7) * 0.1, 0, 0)
		_yard_path(door, middle, ground_height)
		_yard_path(middle, path_end, ground_height)
		if posmod(seed_value, 4) == 1:
			var front_left : Vector3 = position + basis * Vector3(-dimensions.x * 0.63, 0, -dimensions.y * 0.68)
			var front_right : Vector3 = position + basis * Vector3(dimensions.x * 0.63, 0, -dimensions.y * 0.68)
			var gate_left : Vector3 = position + basis * Vector3(-0.43, 0, -dimensions.y * 0.68)
			var gate_right : Vector3 = position + basis * Vector3(0.43, 0, -dimensions.y * 0.68)
			_yard_fence(front_left, gate_left, ground_height)
			_yard_fence(gate_right, front_right, ground_height)
		for index in range(2):
			var local := Vector3((0.53 if index == 0 else -0.6) * dimensions.x, 0, dimensions.y * (0.27 if index == 0 else -0.19))
			var shrub_position : Vector3 = _yard_ground(position + basis * local, ground_height)
			_shrub(shrub_position, 0.12 + float(posmod(seed_value + index, 4)) * 0.017, seed_value + index)
		if posmod(seed_value, 9) == 0:
			for index in range(3):
				var jar_position : Vector3 = _yard_ground(position + basis * Vector3(dimensions.x * 0.57, 0, -0.12 + index * 0.12), ground_height)
				_jar(jar_position, 0.11 + index * 0.014)
	_surface.index()
	_surface.generate_tangents()
	return _surface.commit()


func _urban_yard(layout : Dictionary, ground_height : Callable) -> void:
	var position : Vector3 = layout.position
	var dimensions : Vector2 = layout.dimensions
	var basis := Basis(Vector3.UP, float(layout.rotation))
	var seed_value : int = int(layout.seed)

	var points : Array[Vector3] = []
	for local in [Vector3(-0.52, 0, -0.52), Vector3(0.52, 0, -0.52), Vector3(0.52, 0, -0.77), Vector3(-0.52, 0, -0.77)]:
		points.append(_yard_ground(position + basis * Vector3(local.x * dimensions.x, 0, local.z * dimensions.y), ground_height))
	_ground_triangle([points[0], points[1], points[2]], [Color("898b80"), Color("929487"), Color("85887d")])
	_ground_triangle([points[0], points[2], points[3]], [Color("898b80"), Color("85887d"), Color("8e9084")])
	_yard_path(layout.doors[0], layout.road_connection, ground_height, true)
	if posmod(seed_value, 3) != 0:
		var left : Vector3 = position + basis * Vector3(-dimensions.x * 0.53, 0, dimensions.y * 0.65)
		var right : Vector3 = position + basis * Vector3(dimensions.x * 0.53, 0, dimensions.y * 0.65)
		_yard_fence(left, right, ground_height)
		_yard_fence(left, position + basis * Vector3(-dimensions.x * 0.53, 0, dimensions.y * 0.35), ground_height)
		var shrub_position : Vector3 = _yard_ground(position + basis * Vector3(-dimensions.x * 0.45, 0, dimensions.y * 0.57), ground_height)
		_shrub(shrub_position, 0.12, seed_value)
	if posmod(seed_value, 7) == 0:
		_jar(_yard_ground(position + basis * Vector3(dimensions.x * 0.48, 0, dimensions.y * 0.56), ground_height), 0.13)


func _yard_ground(point : Vector3, ground_height : Callable) -> Vector3:
	if ground_height.is_valid() : point.y = float(ground_height.call(Vector2(point.x, point.z)))
	point.y += 0.012
	return point


func _ground_triangle(points : Array, colors : Array) -> void:
	for index in [0, 2, 1]:
		_surface.set_normal(Vector3.UP)
		_surface.set_color(colors[index])
		_surface.set_uv(Vector2(points[index].x, points[index].z) * 3.0)
		_surface.set_uv2(Vector2(7, 0))
		_surface.add_vertex(points[index])


func _yard_path(from : Vector3, to : Vector3, ground_height : Callable, paved : bool = false) -> void:
	var direction : Vector3 = (to - from).normalized()
	var across := Vector3(-direction.z, 0, direction.x) * 0.28
	var points : Array[Vector3] = []
	for point in [from - across, from + across, to + across, to - across]:
		points.append(_yard_ground(point, ground_height))
	var tones : Array = [Color("919387"), Color("8b8f83"), Color("82877b")] if paved else [Color("91866a"), Color("8e8468"), Color("867d61")]
	_ground_triangle([points[0], points[1], points[2]], [tones[0], tones[1], tones[2]])
	_ground_triangle([points[0], points[2], points[3]], [tones[0], tones[2], tones[1]])


func _yard_fence(from : Vector3, to : Vector3, ground_height : Callable) -> void:
	var direction : Vector3 = to - from
	var count : int = maxi(1, ceili(direction.length() / 0.55))
	var basis := Basis(Vector3.UP, atan2(-direction.z, direction.x))
	for index in range(count):
		var center : Vector3 = _yard_ground(from.lerp(to, (index + 0.5) / count), ground_height)
		_box(Vector3(direction.length() / count + 0.01, 0.17, 0.045), center + Vector3.UP * 0.085, Color("7b7964"), 4.0, basis)
		_box(Vector3(0.055, 0.205, 0.06), center + basis.x * direction.length() / count * 0.5 + Vector3.UP * 0.1, Color("88836e"), 4.0, basis)


func _shrub(position : Vector3, radius : float, seed_value : int) -> void:
	var color := Color("526449") if posmod(seed_value, 2) == 0 else Color("61734c")
	for ring in range(3):
		for segment in range(7):
			var points : Array[Vector3] = []
			for step in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var latitude : float = ((ring + step.y) / 3.0) * PI * 0.5
				var longitude : float = (segment + step.x) / 7.0 * TAU
				var normal := Vector3(cos(longitude) * cos(latitude), sin(latitude), sin(longitude) * cos(latitude))
				points.append(position + normal * Vector3(radius, radius * 1.15, radius))
			_quad(points[3], points[2], points[1], points[0], color, 7.0, Vector2.ONE)


func _jar(position : Vector3, height : float) -> void:
	var rings : Array[Vector2] = [Vector2(0.033, 0), Vector2(0.057, height * 0.52), Vector2(0.041, height * 0.92), Vector2(0.045, height)]
	for ring in range(3):
		for segment in range(8):
			var points : Array[Vector3] = []
			for step in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var section : Vector2 = rings[ring + int(step.y)]
				var angle : float = (segment + step.x) / 8.0 * TAU
				points.append(position + Vector3(cos(angle) * section.x, section.y, sin(angle) * section.x))
			_quad(points[3], points[2], points[1], points[0], Color("635441"), 2.0, Vector2.ONE)
	for segment in range(8):
		var first : float = segment / 8.0 * TAU
		var last : float = (segment + 1) / 8.0 * TAU
		_triangle(position + Vector3.UP * height, position + Vector3(cos(last) * 0.046, height, sin(last) * 0.046), position + Vector3(cos(first) * 0.046, height, sin(first) * 0.046), Color("4c4438"), 2.0, false)


static func _choose_design(dimensions : Vector2, seed_value : int) -> int:
	var roll : int = posmod(seed_value * 37 + 11, 100)
	if roll < 12 and dimensions.x > 1.6 and dimensions.y > 1.6 : return 5 + posmod(seed_value, 2)
	if roll > 94 and dimensions.x > 3.0 : return 7
	return posmod(seed_value * 17 + int(dimensions.x * 19.0), 5)


static func _mesh_for(design : int) -> ArrayMesh:
	if _meshes.has(design):
		return _meshes[design]
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://shaders/rural_building.gdshader")
		for mapping in [["wall_albedo", "plastered_wall_02_diff_1k.jpg"], ["wall_normal", "plastered_wall_02_nor_gl_1k.jpg"], ["roof_albedo", "grey_roof_tiles_diff_1k.jpg"], ["roof_normal", "grey_roof_tiles_nor_gl_1k.jpg"]]:
			var texture := load("res://assets/environment/buildings/" + mapping[1]) as Texture2D
			var source : Image = texture.get_image()
			if source.is_compressed() : source.decompress()
			source.generate_mipmaps()
			_material.set_shader_parameter(mapping[0], ImageTexture.create_from_image(source))
	var builder = load("res://scripts/environment_buildings_3d.gd").new()
	var mesh : ArrayMesh = builder._build_design(design)
	mesh.surface_set_material(0, _material)
	_meshes[design] = mesh
	return mesh


func _build_design(design : int) -> ArrayMesh:
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var two_storeys : bool = design in [5, 6]
	var warehouse : bool = design == 7
	var floors : int = 2 if two_storeys else 1
	var wall_top : float = FLOOR_HEIGHT * floors + 0.1
	var wall_color : Color = PALETTES[design]
	var wall_role : float = 6.0 if design in [3, 5] else 0.0
	_box(Vector3(1.06, 0.14, 1.06), Vector3(0, 0.02, 0), Color("88877b"), 4.0)
	_beveled_walls(wall_top, wall_color, wall_role)
	_box(Vector3(1.02, 0.045, 1.02), Vector3(0, 0.18, 0), Color("a19c89"), 4.0)
	if warehouse:
		_warehouse_details(wall_top)
	else :
		_house_details(design, floors)
	if design == 6:
		_flat_roof(wall_top)
	else :
		var metal : bool = design in [3, 4, 7]
		var roof_color : Color = ROOF_PALETTES[design]
		if design in [0, 4]:
			_hipped_roof(wall_top, roof_color)
		else :
			_roof(wall_top, roof_color, 5.0 if metal else 1.0, not metal)
		if design in [0, 1, 2]:
			_timber_front(wall_top)
	if design in [0, 2, 4]:
		_porch(design)
	if design in [1, 3, 5]:
		_chimney(wall_top)
	if design in [3, 6]:
		_shopfront(design)
	if design == 5:
		_rowhouse_details(wall_top)
	_surface.index()
	_surface.generate_tangents()
	return _surface.commit()


func _beveled_walls(wall_top : float, color : Color, role : float) -> void:
	var corners : Array[Vector2] = [Vector2(-0.485, -0.5), Vector2(0.485, -0.5), Vector2(0.5, -0.485), Vector2(0.5, 0.485), Vector2(0.485, 0.5), Vector2(-0.485, 0.5), Vector2(-0.5, 0.485), Vector2(-0.5, -0.485)]
	for index in range(corners.size()):
		var first : Vector2 = corners[index]
		var last : Vector2 = corners[(index + 1) % corners.size()]
		_quad(Vector3(first.x, 0.09, first.y), Vector3(first.x, wall_top, first.y), Vector3(last.x, wall_top, last.y), Vector3(last.x, 0.09, last.y), color, role, Vector2((wall_top - 0.09) * 5.0, first.distance_to(last) * 5.0))


func _hipped_roof(wall_top : float, color : Color) -> void:
	var eave : float = wall_top + 0.015
	var ridge : float = wall_top + 0.32
	_quad(Vector3(-0.6, eave, -0.6), Vector3(-0.28, ridge, 0), Vector3(0.28, ridge, 0), Vector3(0.6, eave, -0.6), color, 1.0, Vector2(6, 18))
	_quad(Vector3(0.6, eave, 0.6), Vector3(0.28, ridge, 0), Vector3(-0.28, ridge, 0), Vector3(-0.6, eave, 0.6), color, 1.0, Vector2(6, 18))
	_triangle(Vector3(-0.6, eave, 0.6), Vector3(-0.28, ridge, 0), Vector3(-0.6, eave, -0.6), color, 1.0, false, Vector2(9, 6))
	_triangle(Vector3(0.6, eave, -0.6), Vector3(0.28, ridge, 0), Vector3(0.6, eave, 0.6), color, 1.0, false, Vector2(9, 6))
	for side in [-1.0, 1.0]:
		_box(Vector3(1.23, 0.035, 0.035), Vector3(0, eave - 0.015, side * 0.6), color.darkened(0.16), 1.0)
		_box(Vector3(0.035, 0.035, 1.23), Vector3(side * 0.6, eave - 0.015, 0), color.darkened(0.16), 1.0)
		for z in [-1.0, 1.0]:
			_beam(Vector3(side * 0.28, ridge + 0.01, 0), Vector3(side * 0.6, eave + 0.01, z * 0.6), 0.025, color.lightened(0.05), 1.0)
	_box(Vector3(0.66, 0.05, 0.055), Vector3(0, ridge + 0.01, 0), color.lightened(0.05), 1.0)


func _house_details(design : int, floors : int) -> void:
	var frame := Color("8c8c7f")
	var timber := Color("605546")
	var door_anchor := Vector3(-0.015, 0, -0.512)
	for floor_index in range(floors):
		var sill_height : float = 0.43 + floor_index * FLOOR_HEIGHT
		for x in [-0.31, 0.28]:
			if floor_index != 0 or design not in [3, 6]:
				_window(Vector3(x, sill_height, -0.508), Vector2(0.22, 0.27), frame, false)
			_window(Vector3(x, sill_height, 0.508), Vector2(0.19, 0.25), frame, true)
		for side in [-1.0, 1.0]:
			_side_window(Vector3(side * 0.508, sill_height, 0.16), Vector2(0.19, 0.25), side)
	_box(Vector3(0.19, DOOR_HEIGHT, 0.024), Vector3(-0.015, 0.12 + DOOR_HEIGHT * 0.5, -0.512), timber, 2.0, Basis.IDENTITY, door_anchor)
	_box(Vector3(0.16, 0.15, 0.008), Vector3(-0.015, 0.57, -0.528), Color("566667"), 3.0, Basis.IDENTITY, door_anchor)
	_box(Vector3(0.012, 0.025, 0.012), Vector3(0.048, 0.37, -0.534), Color("c1b99a"), 5.0, Basis.IDENTITY, door_anchor)
	_box(Vector3(0.27, 0.08, 0.14), Vector3(-0.015, 0.065, -0.56), Color("9d9a89"), 4.0, Basis.IDENTITY, door_anchor)
	_box(Vector3(0.34, 0.04, 0.17), Vector3(-0.015, 0.015, -0.59), Color("8c8b7d"), 4.0, Basis.IDENTITY, door_anchor)
	if floors == 2:
		_box(Vector3(1.04, 0.055, 1.04), Vector3(0, FLOOR_HEIGHT + 0.09, 0), Color("a9a393"), 4.0)
		_box(Vector3(0.76, 0.055, 0.18), Vector3(0, 0.91, -0.57), Color("b4b0a0"), 4.0)
		for x in [-0.35, -0.18, 0.0, 0.18, 0.35]:
			_box(Vector3(0.013, 0.19, 0.015), Vector3(x, 1.02, -0.65), Color("666f66"), 5.0)
		_box(Vector3(0.75, 0.016, 0.016), Vector3(0, 1.12, -0.65), Color("666f66"), 5.0)
	if design == 2:
		for x in [-0.475, -0.13, 0.13, 0.475]:
			_box(Vector3(0.025, 0.72, 0.024), Vector3(x, 0.51, -0.514), timber, 2.0)
		_box(Vector3(0.98, 0.026, 0.026), Vector3(0, 0.79, -0.516), timber, 2.0)


func _shopfront(design : int) -> void:
	var frame := Color("858b7e")
	var shutter := Color("727e73") if design == 6 else Color("7e8173")


	for x in [-0.31, 0.28]:
		var anchor := Vector3(x, 0.43, -0.512)
		_window(anchor, Vector2(0.29, 0.33), frame, false)
		_box(Vector3(0.3, 0.16, 0.027), Vector3(x, 0.25, -0.537), shutter, 5.0 + FACADE_FIXTURE_FLAG, Basis.IDENTITY, anchor)
		for slat in range(4):
			_box(Vector3(0.3, 0.008, 0.012), Vector3(x, 0.19 + slat * 0.036, -0.555), shutter.darkened(0.14), 5.0 + FACADE_FIXTURE_FLAG, Basis.IDENTITY, anchor)
	_box(Vector3(1.015, 0.095, 0.027), Vector3(0, 0.755, -0.519), Color("777f71"), 5.0)
	_box(Vector3(1.025, 0.017, 0.04), Vector3(0, 0.807, -0.527), Color("b4b5a5"), 4.0)
	for x in [-0.475, 0.475]:
		_box(Vector3(0.05, 0.59, 0.027), Vector3(x, 0.435, -0.519), Color("967965"), 6.0)
	var awning := Color("68766b") if design == 6 else Color("8c8b75")
	_quad(Vector3(-0.5, 0.73, -0.52), Vector3(0.5, 0.73, -0.52), Vector3(0.5, 0.65, -0.72), Vector3(-0.5, 0.65, -0.72), awning, 7.0, Vector2(4, 1))
	_box(Vector3(1.015, 0.035, 0.025), Vector3(0, 0.643, -0.705), awning.darkened(0.1), 7.0)
	for side in [-1.0, 1.0]:
		_beam(Vector3(side * 0.46, 0.57, -0.522), Vector3(side * 0.46, 0.65, -0.7), 0.014, Color("58645c"), 5.0)
	if design == 6:
		_box(Vector3(0.22, 0.2, 0.13), Vector3(0.32, 1.43, 0.545), Color("919c91"), 5.0)
		for slat in range(4):
			_box(Vector3(0.16, 0.012, 0.012), Vector3(0.32, 1.37 + slat * 0.035, 0.615), Color("69766e"), 5.0)


func _rowhouse_details(wall_top : float) -> void:
	var concrete := Color("a5a497")
	var iron := Color("626e65")


	for step in range(8):
		var height : float = (step + 1) * (FLOOR_HEIGHT / 8.0)
		_box(Vector3(0.115, height, 0.105), Vector3(0.557, 0.1 + height * 0.5, 0.38 - step * 0.105), concrete, 4.0)
	_box(Vector3(0.15, 0.05, 0.17), Vector3(0.545, FLOOR_HEIGHT + 0.09, -0.39), concrete, 4.0)
	for z in [-0.43, -0.12, 0.2]:
		var y : float = 1.14 - (z + 0.43) * 0.97
		_box(Vector3(0.013, 0.2, 0.013), Vector3(0.612, y - 0.1, z), iron, 5.0)
	_beam(Vector3(0.612, 1.14, -0.43), Vector3(0.612, 0.49, 0.24), 0.016, iron, 5.0)

	for x in [-0.47, 0.47]:
		_box(Vector3(0.032, wall_top - 0.16, 0.024), Vector3(x, (wall_top + 0.16) * 0.5, -0.514), Color("a8a594"), 4.0)
	_box(Vector3(0.075, 0.15, 0.045), Vector3(-0.4, 0.49, -0.536), Color("676f65"), 5.0)


func _window(position : Vector3, size_value : Vector2, frame : Color, back : bool) -> void:
	var sign_value : float = 1.0 if back else -1.0
	_box(Vector3(size_value.x + 0.024, size_value.y + 0.026, 0.018), position, Color("5f655c"), 2.0 + FACADE_FIXTURE_FLAG, Basis.IDENTITY, position)
	_box(Vector3(size_value.x, size_value.y, 0.02), position + Vector3(0, 0, sign_value * 0.007), Color("445b60"), 3.0 + FACADE_FIXTURE_FLAG, Basis.IDENTITY, position)
	for offset in [-0.5, 0.5]:
		_box(Vector3(size_value.x + 0.026, 0.012, 0.024), position + Vector3(0, offset * size_value.y, sign_value * 0.018), frame, 5.0 + FACADE_FIXTURE_FLAG, Basis.IDENTITY, position)
		_box(Vector3(0.011, size_value.y, 0.024), position + Vector3(offset * size_value.x, 0, sign_value * 0.018), frame, 5.0 + FACADE_FIXTURE_FLAG, Basis.IDENTITY, position)
	_box(Vector3(0.009, size_value.y, 0.024), position + Vector3(0, 0, sign_value * 0.02), frame, 5.0 + FACADE_FIXTURE_FLAG, Basis.IDENTITY, position)
	_box(Vector3(size_value.x + 0.05, 0.025, 0.045), position + Vector3(0, -size_value.y * 0.53, sign_value * 0.015), Color("aea995"), 4.0 + FACADE_FIXTURE_FLAG, Basis.IDENTITY, position)


func _side_window(position : Vector3, size_value : Vector2, side : float) -> void:
	_box(Vector3(0.018, size_value.y + 0.026, size_value.x + 0.024), position, Color("787d70"), 2.0, Basis.IDENTITY, position)
	_box(Vector3(0.024, size_value.y, size_value.x), position + Vector3(side * 0.008, 0, 0), Color("445b60"), 3.0, Basis.IDENTITY, position)
	_box(Vector3(0.027, size_value.y, 0.012), position + Vector3(side * 0.016, 0, 0), Color("919185"), 5.0, Basis.IDENTITY, position)
	_box(Vector3(0.027, 0.012, size_value.x), position + Vector3(side * 0.016, 0, 0), Color("919185"), 5.0, Basis.IDENTITY, position)
	_box(Vector3(0.045, 0.025, size_value.x + 0.05), position + Vector3(side * 0.014, -size_value.y * 0.53, 0), Color("aea995"), 4.0, Basis.IDENTITY, position)


func _roof(wall_top : float, color : Color, role : float, curved : bool) -> void:
	var eave : float = wall_top + 0.015
	var ridge : float = wall_top + (0.34 if curved else 0.24)
	var half_width : float = 0.59
	var half_depth : float = 0.6

	var profile : Array[Vector2] = [Vector2(0, ridge), Vector2(0.42, eave + 0.04), Vector2(half_depth, eave + (0.025 if curved else -0.055))]
	for side in [-1.0, 1.0]:
		for strip in range(profile.size() - 1):
			var near : Vector2 = profile[strip]
			var far : Vector2 = profile[strip + 1]
			var a := Vector3(-half_width, near.y, side * near.x)
			var b := Vector3(half_width, near.y, side * near.x)
			var c := Vector3(half_width, far.y, side * far.x)
			var d := Vector3(-half_width, far.y, side * far.x)
			if side < 0:
				_quad(a, b, c, d, color, role, Vector2(18, (far.x - near.x) * 11))
			else :
				_quad(d, c, b, a, color, role, Vector2(18, (far.x - near.x) * 11))
		var last : Vector2 = profile[-1]
		_box(Vector3(1.2, 0.045, 0.032), Vector3(0, last.y - 0.02, side * half_depth), color.darkened(0.13), role)
	_box(Vector3(1.24, 0.055, 0.065), Vector3(0, ridge + 0.007, 0), color.lightened(0.09), role)
	for side in [-1.0, 1.0]:
		_triangle(Vector3(side * 0.501, wall_top, -0.5), Vector3(side * 0.501, wall_top, 0.5), Vector3(side * 0.501, ridge - 0.025, 0), PALETTES[0], 0.0, side > 0)
		for z_side in [-1.0, 1.0]:
			var start := Vector3(side * 0.585, ridge + 0.012, 0)
			var end := Vector3(side * 0.585, eave + 0.025, z_side * half_depth)
			_beam(start, end, 0.026, color.lightened(0.08), role)


func _flat_roof(wall_top : float) -> void:
	_box(Vector3(1.08, 0.085, 1.08), Vector3(0, wall_top + 0.025, 0), Color("5d6763"), 7.0)
	for side in [-1.0, 1.0]:
		_box(Vector3(1.04, 0.16, 0.04), Vector3(0, wall_top + 0.13, side * 0.51), Color("b3b4a7"), 7.0)
		_box(Vector3(0.04, 0.16, 1.04), Vector3(side * 0.51, wall_top + 0.13, 0), Color("b3b4a7"), 7.0)
	_box(Vector3(0.21, 0.18, 0.25), Vector3(0.29, wall_top + 0.14, 0.27), Color("8d9790"), 5.0)
	_box(Vector3(0.23, 0.025, 0.27), Vector3(0.29, wall_top + 0.24, 0.27), Color("65756e"), 5.0)


func _timber_front(wall_top : float) -> void:
	for side in [-1.0, 1.0]:
		_box(Vector3(1.05, 0.035, 0.035), Vector3(0, wall_top - 0.035, side * 0.51), Color("625d4d"), 2.0)
		for x in [-0.46, -0.22, 0.0, 0.22, 0.46]:
			_box(Vector3(0.019, 0.065, 0.11), Vector3(x, wall_top - 0.05, side * 0.52), Color("6b6350"), 2.0)


func _porch(design : int) -> void:
	var width_value : float = 0.8 if design == 2 else 0.4
	_box(Vector3(width_value, 0.035, 0.22), Vector3(0, 0.12, -0.6), Color("8c8066"), 2.0)
	_box(Vector3(width_value + 0.08, 0.025, 0.22), Vector3(0, 0.73, -0.6), Color("647062"), 5.0)
	for side in [-1.0, 1.0]:
		_box(Vector3(0.022, 0.61, 0.022), Vector3(side * width_value * 0.45, 0.425, -0.69), Color("716750"), 2.0)


func _chimney(wall_top : float) -> void:
	_box(Vector3(0.075, wall_top + 0.3, 0.09), Vector3(-0.39, (wall_top + 0.3) * 0.5, 0.41), Color("8f7865"), 6.0)
	_box(Vector3(0.11, 0.04, 0.12), Vector3(-0.39, wall_top + 0.31, 0.41), Color("747163"), 4.0)


func _warehouse_details(wall_top : float) -> void:
	_box(Vector3(0.54, wall_top * 0.7, 0.028), Vector3(0, wall_top * 0.4, -0.514), Color("6f7e78"), 5.0)
	_box(Vector3(0.015, wall_top * 0.7, 0.031), Vector3(0, wall_top * 0.4, -0.53), Color("4e605a"), 5.0)
	for side in [-1.0, 1.0]:
		_box(Vector3(0.025, wall_top * 0.8, 0.035), Vector3(side * 0.29, wall_top * 0.4, -0.528), Color("8d9287"), 5.0)
		_side_window(Vector3(side * 0.508, wall_top * 0.72, 0.18), Vector2(0.28, 0.18), side)
	_box(Vector3(0.6, 0.035, 0.035), Vector3(0, wall_top * 0.8, -0.53), Color("8d9287"), 5.0)


func _beam(start : Vector3, end : Vector3, width_value : float, color : Color, role : float) -> void:
	var direction : Vector3 = end - start
	var basis := Basis.looking_at(direction.normalized(), Vector3.RIGHT)
	_box(Vector3(width_value, width_value, direction.length()), (start + end) * 0.5, color, role, basis)


func _box(size_value : Vector3, center : Vector3, color : Color, role : float, basis : Basis = Basis.IDENTITY, detail_anchor : Vector3 = Vector3(INF, INF, INF)) -> void:
	var half := size_value * 0.5
	var vertex_color := color
	var anchor_z : float = 0.0
	if is_finite(detail_anchor.x):

		vertex_color.a = detail_anchor.x * 0.5 + 0.5
		anchor_z = detail_anchor.z
		role += 8.0
	var vertices : Array[Vector3] = []
	for point in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		vertices.append(center + basis * (point * half))
	for face in [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]:
		var a : Vector3 = vertices[face[0]]
		var b : Vector3 = vertices[face[1]]
		var c : Vector3 = vertices[face[2]]
		var d : Vector3 = vertices[face[3]]
		_quad(a, b, c, d, vertex_color, role, Vector2(a.distance_to(b), b.distance_to(c)) * 5.0, anchor_z)


func _quad(a : Vector3, b : Vector3, c : Vector3, d : Vector3, color : Color, role : float, uv_size : Vector2, anchor_z : float = 0.0) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var points : Array[Vector3] = [a, b, c, d]
	var uvs : Array[Vector2] = [Vector2.ZERO, Vector2(uv_size.x, 0), uv_size, Vector2(0, uv_size.y)]
	for index in [0, 2, 1, 0, 3, 2]:
		_surface.set_normal(normal)
		_surface.set_color(color)
		_surface.set_uv(uvs[index])
		_surface.set_uv2(Vector2(role, anchor_z))
		_surface.add_vertex(points[index])


func _triangle(a : Vector3, b : Vector3, c : Vector3, color : Color, role : float, reverse : bool, uv_size : Vector2 = Vector2.ONE) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var points : Array = [a, b, c] if reverse else [a, c, b]
	for index in range(3):
		_surface.set_normal(-normal if reverse else normal)
		_surface.set_color(color)
		_surface.set_uv(Vector2(float(index % 2), float(index / 2)) * uv_size)
		_surface.set_uv2(Vector2(role, 0))
		_surface.add_vertex(points[index])
