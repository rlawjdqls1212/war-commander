extends RefCounted




const CELL_SIZE : float = 80.0
const GAP : float = 2.0
const WORLD_SIZE = Vector2(2400, 1600)
const ANGLES : Array[float] = [0.0, 0.32, -0.32, 0.65, -0.65, 1.0, -1.0, 1.4, -1.4, 1.9, -1.9, 2.45, -2.45, PI]
var _bins : Dictionary = {}
var _cells : Dictionary = {}
var _directions : Dictionary = {}
var _neighbor_buffer : Array = []
var _units : Array = []
var _terrain
var _bridges : Array = []
var _bridge_flow : Dictionary = {}
var _bridge_waiters : Dictionary = {}
var _bridge_was_occupied : Dictionary = {}
var _replans_remaining : int = 1
var _replan_tick : int = 0
var _next_replan_tick : int = 0
var _last_replan_id : int = -1
var _replan_turn_id : int = -1
var _pending_replans : Dictionary = {}
var _static_passable_cache : Dictionary = {}
var _infantry_passable_cache : Dictionary = {}


static func radius(kind : String) -> float:
	match kind:
		"infantry" : return 19.0
		"light_infantry", "field_engineers" : return 16.0
		"recon_inf", "mg_team" : return 13.0
		"atgm", "towed_at" : return 12.0
		"tank", "k1", "support_tank", "reserve_tank", "xk1_trial", "heavy_transport", "artillery", "radar_aa" : return 16.0
		"towed_artillery" : return 19.0
		"recon" : return 12.0
		"fob" : return 23.0
	return 15.0


static func occupies_ground(unit : Dictionary) -> bool:
	return bool(unit.get("alive", false)) and not bool(unit.get("embarked", false)) and str(unit.get("domain", "ground")) == "ground" and int(unit.get("urban_id", -1)) < 0


func rebuild(units : Array, terrain = null) -> void:
	_bins.clear()
	_cells.clear()
	_directions.clear()
	_units = units
	if terrain != null and _terrain != terrain:
		_terrain = terrain
		_static_passable_cache.clear()
		_infantry_passable_cache.clear()
		_bridges.clear()
		_bridge_flow.clear()
		_bridge_waiters.clear()
		_bridge_was_occupied.clear()
		_pending_replans.clear()
		_replan_tick = 0
		_next_replan_tick = 0
		_last_replan_id = -1
		var bridges = terrain.get("bridges")
		if bridges is Array:
			for bridge in bridges:
				if bridge is Dictionary and bridge.has("from") and bridge.has("to") and bridge.has("width"):
					_bridges.append(bridge)
	_replan_tick += 1
	_replans_remaining = 1 if _replan_tick >= _next_replan_tick else 0
	_replan_turn_id = -1
	var next_id : int = 2147483647
	var first_id : int = 2147483647
	for id in _pending_replans.keys():
		if _replan_tick - int(_pending_replans[id]) > 20:
			_pending_replans.erase(id)
			continue
		first_id = mini(first_id, int(id))
		if int(id) > _last_replan_id : next_id = mini(next_id, int(id))
	if next_id < 2147483647 : _replan_turn_id = next_id
	elif first_id < 2147483647 : _replan_turn_id = first_id
	for unit in units:
		if occupies_ground(unit):
			update_unit(unit)
	_refresh_bridge_flow()


func claim_replan_slot(unit_id : int = -1) -> bool:
	if unit_id >= 0 : _pending_replans[unit_id] = _replan_tick
	if _replans_remaining <= 0 : return false
	if _replan_turn_id >= 0 and unit_id != _replan_turn_id : return false
	_replans_remaining -= 1
	_next_replan_tick = _replan_tick + 5
	_last_replan_id = unit_id
	_pending_replans.erase(unit_id)
	return true


func cancel_replan_request(unit_id : int) -> void:
	_pending_replans.erase(unit_id)
	if _replan_turn_id == unit_id : _replan_turn_id = -1


func update_unit(unit : Dictionary) -> void:
	var id : int = int(unit.id)
	var path : PackedVector2Array = unit.get("path", PackedVector2Array())
	_directions[id] = Vector2(unit.pos).direction_to(path[0]) if not path.is_empty() else Vector2.ZERO
	var cell : Vector2i = Vector2i(floori(unit.pos.x / CELL_SIZE), floori(unit.pos.y / CELL_SIZE))
	if _cells.has(id):
		var previous : Vector2i = _cells[id]
		if previous == cell : return
		_bins[previous].erase(unit)
	if not _bins.has(cell) : _bins[cell] = []
	_bins[cell].append(unit)
	_cells[id] = cell


func move(unit : Dictionary, destination : Vector2, distance : float, terrain, infantry : bool) -> Vector2:
	var origin : Vector2 = unit.pos
	unit["navigation_waiting"] = false
	unit["navigation_yielding"] = false
	unit["navigation_escaping"] = false
	var yield_target : Vector2 = unit.get("navigation_yield_target", Vector2.INF)
	if yield_target.is_finite():
		if origin.distance_squared_to(yield_target) <= 16.0:
			unit.erase("navigation_yield_target")
		else:
			destination = yield_target
			unit["navigation_yielding"] = true
			var yield_waypoint : Vector2 = unit.get("navigation_yield_waypoint", Vector2.INF)
			if yield_waypoint.is_finite():
				if origin.distance_squared_to(yield_waypoint) <= 16.0:
					unit.erase("navigation_yield_waypoint")
				else:
					destination = yield_waypoint
	if origin.is_equal_approx(destination):
		return origin
	var direction : Vector2 = origin.direction_to(destination)
	distance = minf(distance, origin.distance_to(destination))
	var own_radius : float = radius(str(unit.type))
	var nearby : Array = _neighbors(origin, own_radius + 85.0)
	unit["navigation_waiting"] = not _bridge_allows(unit, direction, own_radius)
	if bool(unit.navigation_waiting):
		return origin
	var footprints : Array[Vector4] = []
	for other in nearby:
		if int(other.id) == int(unit.id) or not occupies_ground(other) or _shared_urban_entry(unit, other):
			continue
		var separation : float = own_radius + radius(str(other.type)) + GAP
		var offset : Vector2 = Vector2(other.pos) - origin
		footprints.append(Vector4(offset.x, offset.y, separation, offset.length_squared()))
	if not infantry and terrain.has_method("vehicle_blocked") and terrain.vehicle_blocked(origin):
		var escape : Vector2 = terrain.vehicle_escape_target(origin)
		if escape.is_finite() and escape.distance_squared_to(origin) > 0.01:
			direction = origin.direction_to(escape)
			destination = escape
			unit["navigation_escaping"] = true
			unit["navigation_steering_heading"] = direction.angle()
	var lookahead : float = minf(origin.distance_to(destination), minf(65.0, maxf(36.0, distance * 35.0)))
	var direct_probe : Vector2 = origin + direction * lookahead
	var straight : Vector2 = origin + _steered_heading(unit, direction) * distance
	if _passable(origin, direct_probe, terrain, infantry) and _steered_path_clear(origin, direct_probe, footprints):
		unit["navigation_steering_active"] = bool(unit.navigation_escaping)
		unit["navigation_desired_heading"] = direction.angle()
		if _passable(origin, straight, terrain, infantry) and _steered_path_clear(origin, straight, footprints):
			return straight
	if bool(unit.get("navigation_steering_active", false)):
		var retained : Vector2 = Vector2.from_angle(float(unit.navigation_steering_heading))
		var retained_probe : Vector2 = origin + retained * lookahead
		if retained.dot(direction) > -0.5 and _passable(origin, retained_probe, terrain, infantry) and _steered_path_clear(origin, retained_probe, footprints):
			unit["navigation_desired_heading"] = retained.angle()
			var retained_step : Vector2 = origin + _steered_heading(unit, retained) * distance
			if _passable(origin, retained_step, terrain, infantry) and _steered_path_clear(origin, retained_step, footprints):
				return retained_step
			return origin
	var best : Vector2 = origin
	var best_score : float = -INF
	var steering : Vector2 = direction
	var steering_score : float = -INF
	var previous_heading : float = float(unit.get("navigation_steering_heading", direction.angle()))
	var retaining : bool = bool(unit.get("navigation_steering_active", false))
	for angle in ANGLES:
		var requested : Vector2 = direction.rotated(angle)
		var probe : Vector2 = origin + requested * lookahead
		if not _passable(origin, probe, terrain, infantry) or not _steered_path_clear(origin, probe, footprints):
			continue
		var score : float = requested.dot(direction) * 3.0 - absf(angle) * 0.04
		# Both sides of an encounter keep right in their own direction of travel.
		if angle > 0.0:
			score += 0.4
		if retaining:
			score += cos(angle_difference(previous_heading, requested.angle())) * 0.45
		if score > steering_score:
			steering = requested
			steering_score = score
		var heading : Vector2 = _steered_heading(unit, requested)
		var candidate : Vector2 = origin + heading * distance
		if score > best_score and _passable(origin, candidate, terrain, infantry) and _steered_path_clear(origin, candidate, footprints):
			best = candidate
			best_score = score
			steering = requested
	if steering_score > -INF:
		unit["navigation_steering_active"] = true
		unit["navigation_steering_heading"] = steering.angle()
		unit["navigation_desired_heading"] = steering.angle()
	return best

static func _steered_heading(unit : Dictionary, desired : Vector2) -> Vector2:
	var previous : float = float(unit.get("navigation_motion_heading", desired.angle()))
	var maximum_turn : float = float(unit.get("navigation_max_turn", PI))
	return Vector2.from_angle(previous + clampf(angle_difference(previous, desired.angle()), -maximum_turn, maximum_turn))


static func _steered_path_clear(origin : Vector2, endpoint : Vector2, footprints : Array[Vector4]) -> bool:
	var movement : Vector2 = endpoint - origin
	var distance : float = movement.length()
	var heading : Vector2 = movement.normalized()
	for footprint in footprints:
		var offset = Vector2(footprint.x, footprint.y)
		var closest : float = clampf(offset.dot(heading), 0.0, distance)
		var minimum_squared : float = (offset - heading * closest).length_squared()
		if footprint.w < footprint.z * footprint.z - 0.01:
			if (offset - movement).length_squared() <= footprint.w + 1e-05:
				return false
		elif minimum_squared < footprint.z * footprint.z:
			return false
	return true


func _neighbors(point : Vector2, distance : float) -> Array:
	_neighbor_buffer.clear()
	var squared : float = distance * distance
	var first = Vector2i(floori((point.x - distance) / CELL_SIZE), floori((point.y - distance) / CELL_SIZE))
	var last = Vector2i(floori((point.x + distance) / CELL_SIZE), floori((point.y + distance) / CELL_SIZE))
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var cell = Vector2i(x, y)
			if _bins.has(cell):
				for unit in _bins[cell]:
					if point.distance_squared_to(unit.pos) <= squared : _neighbor_buffer.append(unit)
	return _neighbor_buffer


func can_skip_waypoint(unit : Dictionary, point : Vector2, terrain, infantry : bool) -> bool:
	var origin : Vector2 = unit.pos
	if not _passable(origin, point, terrain, infantry):
		return false
	var path : PackedVector2Array = unit.get("path", PackedVector2Array())
	if str(unit.get("order", "")) == "fast" and not path.is_empty():
		var existing_cost : float = _route_segment_cost(origin, path[0], terrain, true) + _route_segment_cost(path[0], point, terrain, true)
		if _route_segment_cost(origin, point, terrain, true) > existing_cost + 0.5:
			return false
	var own_radius : float = radius(str(unit.type))
	for other in _neighbors(origin, origin.distance_to(point) + own_radius + 25.0):
		if int(other.id) == int(unit.id) or not occupies_ground(other) or _shared_urban_entry(unit, other):
			continue
		var separation : float = own_radius + radius(str(other.type)) + GAP
		if _segment_distance_squared(other.pos, origin, point) < separation * separation:
			return false
	return true


func plan_route(unit : Dictionary, terrain, infantry : bool, prefer_roads : bool = false, all_units : Array = []) -> PackedVector2Array:
	var origin : Vector2 = unit.pos
	var goal : Vector2 = unit.target
	unit["navigation_route_cost"] = INF
	var path : PackedVector2Array
	if not infantry and terrain.has_method("find_vehicle_path"):
		path = terrain.find_vehicle_path(origin, goal, prefer_roads)
	else:
		path = terrain.find_path(origin, goal, false, prefer_roads)
	if path.is_empty():
		return path
	var blockers : Array = _stationary_route_blockers(unit, path, all_units if not all_units.is_empty() else _units)
	var own_radius : float = radius(str(unit.type))
	var previous : Vector2 = origin
	var obstructed : bool = false
	for point in path:
		if not _route_segment_clear(previous, point, blockers, own_radius, terrain, infantry):
			obstructed = true
			break
		previous = point
	if obstructed and not blockers.is_empty():
		var alternate : PackedVector2Array = _route_around_stationary_units(unit, terrain, infantry, prefer_roads, blockers)
		if not alternate.is_empty():
			path = alternate
	var result : PackedVector2Array = smooth_route(unit, path, terrain, infantry, prefer_roads, blockers)
	unit["navigation_route_cost"] = route_cost(origin, result, terrain, prefer_roads)
	return result


func _stationary_route_blockers(unit : Dictionary, path : PackedVector2Array, all_units : Array) -> Array:
	var lower : Vector2 = unit.pos
	var upper : Vector2 = unit.pos
	for point in path:
		lower = lower.min(point)
		upper = upper.max(point)
	var bounds := Rect2(lower, upper - lower).grow(110.0)
	var result : Array = []
	for other in all_units:
		if int(other.id) == int(unit.id) or not occupies_ground(other) or _shared_urban_entry(unit, other):
			continue
		if bool(unit.get("selected", false)) and bool(other.get("selected", false)) and int(other.team) == int(unit.team):
			continue
		if str(other.get("order", "hold")) != "hold" and not other.get("path", PackedVector2Array()).is_empty():
			continue
		if bounds.has_point(other.pos):
			result.append(other)
	return result


func _route_around_stationary_units(unit : Dictionary, terrain, infantry : bool, prefer_roads : bool, blockers : Array) -> PackedVector2Array:
	if not infantry and terrain.has_method("_ensure_vehicle_grids"):
		terrain._ensure_vehicle_grids()
	var key : String = "_road_grid" if prefer_roads else "_normal_grid"
	if not infantry:
		key = "_vehicle_road_grid" if prefer_roads else "_vehicle_grid"
	var grid = terrain.get(key)
	var geometry = terrain.get("urban_blocks")
	if not grid is AStarGrid2D or geometry == null or not geometry.has_method("find_grid_path"):
		return PackedVector2Array()
	var changed : Dictionary = {}
	var own_radius : float = radius(str(unit.type))
	var cell_size : Vector2 = grid.cell_size
	var padding : float = cell_size.length() * 0.5
	for other in blockers:
		var center : Vector2 = other.pos
		var separation : float = own_radius + radius(str(other.type)) + GAP + padding
		var first := Vector2i(((center - Vector2.ONE * separation - grid.offset) / cell_size).floor()).clamp(grid.region.position, grid.region.end - Vector2i.ONE)
		var last := Vector2i(((center + Vector2.ONE * separation - grid.offset) / cell_size).ceil()).clamp(grid.region.position, grid.region.end - Vector2i.ONE)
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var cell := Vector2i(x, y)
				if not grid.is_point_solid(cell) and grid.get_point_position(cell).distance_squared_to(center) < separation * separation:
					changed[cell] = true
					grid.set_point_solid(cell, true)
	var segment_ok : Callable = func (from : Vector2, to : Vector2) -> bool:
		return _route_segment_clear(from, to, blockers, own_radius, terrain, infantry)
	var result : PackedVector2Array = geometry.find_grid_path(unit.pos, unit.target, grid, segment_ok, true)
	for cell in changed:
		grid.set_point_solid(cell, false)
	return result


func smooth_route(unit : Dictionary, path : PackedVector2Array, terrain, infantry : bool, prefer_roads : bool = false, blockers : Array = []) -> PackedVector2Array:
	if path.size() <= 1:
		return path
	var points := PackedVector2Array([Vector2(unit.pos)])
	for point in path:
		if point.distance_squared_to(points[points.size() - 1]) > 0.01:
			points.append(point)
	var costs := PackedFloat64Array()
	costs.resize(points.size())
	if prefer_roads:
		for index in range(1, points.size()):
			costs[index] = costs[index - 1] + _route_segment_cost(points[index - 1], points[index], terrain, true)
	var result := PackedVector2Array()
	var anchor : int = 0
	var checks : int = 0
	var own_radius : float = radius(str(unit.type))
	while anchor < points.size() - 1:
		var farthest : int = mini(points.size() - 1, anchor + 40)
		var next : int = anchor + 1
		for candidate in range(farthest, anchor, -1):
			checks += 1
			if checks > 256:
				result.append_array(points.slice(anchor + 1))
				return result
			if not _route_segment_clear(points[anchor], points[candidate], blockers, own_radius, terrain, infantry):
				continue
			if prefer_roads and _route_segment_cost(points[anchor], points[candidate], terrain, true) > costs[candidate] - costs[anchor] + 0.5:
				continue
			next = candidate
			break
		result.append(points[next])
		anchor = next
	return result


func route_cost(origin : Vector2, path : PackedVector2Array, terrain, prefer_roads : bool = false) -> float:
	var result : float = 0.0
	var previous : Vector2 = origin
	for point in path:
		result += _route_segment_cost(previous, point, terrain, prefer_roads)
		previous = point
	return result


func _route_segment_cost(from : Vector2, to : Vector2, terrain, prefer_roads : bool) -> float:
	var distance : float = from.distance_to(to)
	if not prefer_roads:
		return distance
	var samples : int = maxi(1, ceili(distance / 12.0))
	var weighted : float = 0.0
	for index in range(samples):
		var point : Vector2 = from.lerp(to, (float(index) + 0.5) / samples)
		var surface : String = terrain.terrain_at(point)
		weighted += 0.5 if surface in ["road", "bridge"] else 1.7 if surface == "forest" else 1.15 if surface == "urban" else 1.0
	return weighted * distance / samples

func detour_path(unit : Dictionary, terrain, infantry : bool) -> PackedVector2Array:
	unit["navigation_detour_reason"] = "no blockers"


	var blocked_by : Array = []
	for other in _neighbors(unit.pos, 250.0):
		if int(other.id) == int(unit.id) or not occupies_ground(other) : continue
		blocked_by.append(other)
	var origin : Vector2 = unit.pos
	var probe : Vector2 = origin.move_toward(Vector2(unit.target), minf(75.0, origin.distance_to(Vector2(unit.target))))
	if blocked_by.is_empty() and _passable(origin, probe, terrain, infantry) : return PackedVector2Array()
	var lookahead : Vector2 = unit.target
	for point in unit.path:
		lookahead = point
		if Vector2(unit.pos).distance_to(point) >= 135.0 : break
	if Vector2(unit.pos).distance_to(lookahead) > 160.0:
		lookahead = Vector2(unit.pos).move_toward(lookahead, 150.0)
	var cell_size : float = 10.0
	var first : Vector2 = (Vector2(unit.pos) / cell_size).floor() * cell_size + Vector2.ONE * 5.0 - Vector2.ONE * 200.0
	var own_radius : float = radius(str(unit.type))
	var start = Vector2i(-1, -1)
	var connectors : Array[Vector2i] = []
	var nearest_start : float = INF


	for y in range(19, 22):
		for x in range(19, 22):
			var point : Vector2 = first + Vector2(x, y) * cell_size
			if _route_segment_clear(unit.pos, point, blocked_by, own_radius, terrain, infantry):
				connectors.append(Vector2i(x, y))
				var distance : float = Vector2(unit.pos).distance_squared_to(point)
				if distance < nearest_start:
					start = Vector2i(x, y)
					nearest_start = distance
	if start.x < 0:
		unit["navigation_detour_reason"] = "no start connector"
		return PackedVector2Array()
	var grid = AStarGrid2D.new()
	grid.region = Rect2i(0, 0, 41, 41)
	grid.cell_size = Vector2.ONE * cell_size
	grid.offset = first
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	if not infantry and terrain.get("_vehicle_grid") == null and terrain.has_method("_ensure_vehicle_grids"):
		terrain._ensure_vehicle_grids()
	var terrain_grid = terrain.get("_vehicle_grid") if not infantry and terrain.has_method("find_vehicle_path") else null
	var passable_cache : Dictionary = _infantry_passable_cache if infantry else _static_passable_cache
	for y in range(41):
		for x in range(41):
			var point : Vector2 = first + Vector2(x, y) * cell_size
			var terrain_cell = Vector2i(point / cell_size)

			var clear : bool = point.x >= 25.0 and point.y >= 25.0 and point.x <= 2375.0 and point.y <= 1575.0
			if clear and terrain_grid is AStarGrid2D and is_equal_approx(terrain_grid.cell_size.x, cell_size):


				if not terrain_grid.region.has_point(terrain_cell):
					clear = false
				elif terrain_grid.is_point_solid(terrain_cell):
					if not passable_cache.has(terrain_cell) : passable_cache[terrain_cell] = _passable(point, point, terrain, infantry)
					clear = passable_cache[terrain_cell]
			elif clear:
				if not passable_cache.has(terrain_cell) : passable_cache[terrain_cell] = _passable(point, point, terrain, infantry)
				clear = passable_cache[terrain_cell]
			grid.set_point_solid(Vector2i(x, y), not clear)


	for other in blocked_by:
		var separation : float = own_radius + radius(str(other.type)) + GAP
		var lower = Vector2i(((Vector2(other.pos) - Vector2.ONE * separation - first) / cell_size).floor()).clamp(Vector2i.ZERO, Vector2i(40, 40))
		var upper = Vector2i(((Vector2(other.pos) + Vector2.ONE * separation - first) / cell_size).ceil()).clamp(Vector2i.ZERO, Vector2i(40, 40))
		for y in range(lower.y, upper.y + 1):
			for x in range(lower.x, upper.x + 1):
				var point : Vector2 = first + Vector2(x, y) * cell_size
				if point.distance_squared_to(other.pos) < separation * separation:
					grid.set_point_solid(Vector2i(x, y), true)
	var end = Vector2i(roundi((lookahead.x - first.x) / cell_size), roundi((lookahead.y - first.y) / cell_size)).clamp(Vector2i.ZERO, Vector2i(40, 40))


	for connector in connectors : grid.set_point_solid(connector, false)
	if grid.is_point_solid(end):
		var best_end : Vector2i = Vector2i(-1, -1)
		var best_distance : float = INF
		for y in range(maxi(0, end.y - 4), mini(41, end.y + 5)):
			for x in range(maxi(0, end.x - 4), mini(41, end.x + 5)):
				var candidate = Vector2i(x, y)
				if grid.is_point_solid(candidate) : continue
				var distance : float = (first + Vector2(candidate) * cell_size).distance_squared_to(lookahead)
				if distance < best_distance:
					best_end = candidate
					best_distance = distance
		if best_end.x < 0:
			unit["navigation_detour_reason"] = "solid end"
			return PackedVector2Array()
		end = best_end
	for attempt in range(5):
		var raw : PackedVector2Array = grid.get_point_path(start, end)
		if raw.is_empty():
			var global_alt : PackedVector2Array = _fallback_global_detour(unit, blocked_by, own_radius, terrain, infantry)
			if not global_alt.is_empty():
				unit["navigation_detour_reason"] = "global detour"
				return global_alt
			unit["navigation_detour_reason"] = "no grid route %s to %s" % [unit.pos, first + Vector2(end) * cell_size]
			return PackedVector2Array()
		var previous : Vector2 = unit.pos
		var clear : bool = true
		for index in range(raw.size()):
			var point : Vector2 = raw[index]
			if not _route_segment_clear(previous, point, blocked_by, own_radius, terrain, infantry):
				var blocked = Vector2i(roundi((point.x - first.x) / cell_size), roundi((point.y - first.y) / cell_size))
				grid.set_point_solid(blocked, true)
				clear = false
				break
			previous = point
		if not clear : continue
		var result : PackedVector2Array = raw
		var tail : PackedVector2Array
		if not infantry and terrain.has_method("find_vehicle_path"):
			tail = terrain.find_vehicle_path(previous, unit.target, unit.order == "fast")
		else :
			tail = terrain.find_path(previous, unit.target, false, unit.order == "fast")
		if tail.size() >= 2:
			var tail_probe : Vector2 = tail[mini(2, tail.size() - 1)]
			if (previous - Vector2(unit.pos)).normalized().dot((tail_probe - previous).normalized()) < -0.25:
				var direct_alt : PackedVector2Array = _fallback_global_detour(unit, blocked_by, own_radius, terrain, infantry)
				if not direct_alt.is_empty():
					unit["navigation_detour_reason"] = "global detour"
					return direct_alt
		result.append_array(tail)
		unit["navigation_detour_reason"] = "clear"
		return smooth_route(unit, result, terrain, infantry, str(unit.order) == "fast", blocked_by)
	var global_fail : PackedVector2Array = _fallback_global_detour(unit, blocked_by, own_radius, terrain, infantry)
	if not global_fail.is_empty():
		unit["navigation_detour_reason"] = "global detour"
		return global_fail
	unit["navigation_detour_reason"] = "invalid edges"
	return PackedVector2Array()


func _fallback_global_detour(unit : Dictionary, blocked_by : Array, _own_radius : float, terrain, infantry : bool) -> PackedVector2Array:
	if blocked_by.is_empty():
		return PackedVector2Array()
	var route : PackedVector2Array = _route_around_stationary_units(unit, terrain, infantry, str(unit.order) == "fast", blocked_by)
	return smooth_route(unit, route, terrain, infantry, str(unit.order) == "fast", blocked_by)


static func _route_segment_clear(first : Vector2, last : Vector2, blockers : Array, own_radius : float, terrain, infantry : bool) -> bool:
	if not _passable(first, last, terrain, infantry) : return false
	for other in blockers:
		var separation : float = own_radius + radius(str(other.type)) + GAP
		if _segment_distance_squared(other.pos, first, last) < separation * separation : return false
	return true


static func _shared_urban_entry(first : Dictionary, second : Dictionary) -> bool:
	var block : int = int(first.get("urban_target_id", -1))
	return block >= 0 and block == int(second.get("urban_target_id", -1)) and Vector2(first.pos).distance_to(first.target) < 45.0 and Vector2(second.pos).distance_to(second.target) < 45.0


func _same_flow(unit : Dictionary, heading : Vector2) -> bool:
	return Vector2(_directions.get(int(unit.id), Vector2.ZERO)).dot(heading) > 0.9


static func _segment_distance_squared(point : Vector2, first : Vector2, last : Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(point, first, last).distance_squared_to(point)


static func _passable(first : Vector2, last : Vector2, terrain, infantry : bool) -> bool:
	if last.x < 25.0 or last.y < 25.0 or last.x > WORLD_SIZE.x - 25.0 or last.y > WORLD_SIZE.y - 25.0 or terrain.is_water(last) : return false
	if not infantry and terrain.has_method("vehicle_segment_passable"):
		return terrain.vehicle_segment_passable(first, last)
	return terrain.segment_passable(first, last)


static func find_free_position(point : Vector2, units : Array, kind : String, terrain, infantry : bool = false, ignored_id : int = -1) -> Vector2:
	var center : Vector2 = terrain.nearest_land(point)
	if not infantry and terrain.has_method("nearest_vehicle_land"):
		center = terrain.nearest_vehicle_land(center)
	var own_radius : float = radius(kind)
	var occupied_cells : Dictionary = {}
	for other in units:
		if int(other.get("id", -1)) == ignored_id or not occupies_ground(other) : continue
		var cell = Vector2i((Vector2(other.pos) / CELL_SIZE).floor())
		if not occupied_cells.has(cell) : occupied_cells[cell] = []
		occupied_cells[cell].append(Vector3(other.pos.x, other.pos.y, radius(str(other.type))))
	for ring in range(15):
		var count : int = 1 if ring == 0 else maxi(12, ring * 10)
		for index in range(count):
			var candidate : Vector2 = center + Vector2.from_angle(float(index) * TAU / count) * float(ring) * 18.0
			if _indexed_position_clear(candidate, occupied_cells, own_radius, terrain, infantry) : return candidate



	var best : Vector2 = Vector2.INF
	var best_distance : float = INF
	for y in range(25, 1576, 36):
		for x in range(25, 2376, 36):
			var candidate = Vector2(x, y)
			var distance : float = candidate.distance_squared_to(center)
			if distance >= best_distance : continue
			if _indexed_position_clear(candidate, occupied_cells, own_radius, terrain, infantry):
				best = candidate
				best_distance = distance
	return best


static func _indexed_position_clear(point : Vector2, occupied_cells : Dictionary, own_radius : float, terrain, infantry : bool) -> bool:
	var center = Vector2i((point / CELL_SIZE).floor())
	for y in range(center.y - 1, center.y + 2):
		for x in range(center.x - 1, center.x + 2):
			var cell = Vector2i(x, y)
			if not occupied_cells.has(cell) : continue
			for body : Vector3 in occupied_cells[cell]:
				var separation : float = own_radius + body.z + GAP
				if point.distance_squared_to(Vector2(body.x, body.y)) < separation * separation : return false
	return _passable(point, point, terrain, infantry)


static func position_clear(point : Vector2, units : Array, own_radius : float, terrain, infantry : bool = false, ignored_id : int = -1) -> bool:
	for other in units:
		if int(other.get("id", -1)) == ignored_id or not occupies_ground(other) : continue
		var separation : float = own_radius + radius(str(other.type)) + GAP
		if point.distance_squared_to(other.pos) < separation * separation : return false
	return _passable(point, point, terrain, infantry)


func _refresh_bridge_flow() -> void:
	var present_waiters : Dictionary = {}
	for index in range(_bridges.size()):
		var bridge : Dictionary = _bridges[index]
		var direction : Vector2 = Vector2(bridge.from).direction_to(bridge.to)
		var length : float = Vector2(bridge.from).distance_to(bridge.to)
		var requests : Array = []
		var occupants : Array = []
		for unit in _units:
			if not occupies_ground(unit):
				continue
			var offset : Vector2 = Vector2(unit.pos) - Vector2(bridge.from)
			var along : float = offset.dot(direction)
			if absf(offset.cross(direction)) > float(bridge.width) * 0.5 + radius(str(unit.type)) + 15.0:
				continue
			if along > 0.0 and along < length:
				occupants.append(unit)
			if along < -115.0 or along > length + 115.0 or unit.path.is_empty() or Vector2(unit.pos).distance_squared_to(unit.target) <= 64.0:
				continue
			var sign_value : int = 1 if (Vector2(unit.target) - Vector2(unit.pos)).dot(direction) >= 0.0 else -1
			if (along < 0.0 and sign_value < 0) or (along > length and sign_value > 0):
				continue
			var key = Vector2i(index, int(unit.id))
			present_waiters[key] = true
			if not _bridge_waiters.has(key):
				_bridge_waiters[key] = _replan_tick
			requests.append({"sign" : sign_value, "tick" : int(_bridge_waiters[key]), "id" : int(unit.id), "team" : int(unit.team)})
		if not occupants.is_empty():
			_bridge_was_occupied[index] = true
			if not _bridge_flow.has(index):
				var first : Dictionary = occupants[0]
				_bridge_flow[index] = int(requests[0].sign) if not requests.is_empty() else (1 if (Vector2(first.target) - Vector2(first.pos)).dot(direction) >= 0.0 else -1)
			for occupant in occupants:
				if str(occupant.type) in ["fob", "radar_aa"] or not occupant.path.is_empty() or occupant.has("navigation_yield_target"):
					continue
				for request in requests:
					if int(request.team) == int(occupant.team) and int(request.id) != int(occupant.id):
						_yield_off_bridge(occupant, bridge, -int(_bridge_flow[index]), radius(str(occupant.type)))
						break
			continue
		if requests.is_empty():
			_bridge_flow.erase(index)
			_bridge_was_occupied.erase(index)
			continue
		var previous : int = int(_bridge_flow.get(index, 0))
		var just_cleared : bool = bool(_bridge_was_occupied.get(index, false))
		_bridge_was_occupied[index] = false
		if previous != 0 and not just_cleared:
			var approaching : bool = false
			for request in requests:
				if int(request.sign) == previous:
					approaching = true
			if approaching:
				continue
		var next_sign : int = 0
		var oldest : int = 2147483647
		var earliest_id : int = 2147483647
		for request in requests:
			var wait_tick : int = int(request.tick)
			# Once the deck clears, an already waiting opposite queue gets its turn.
			if int(request.sign) == -previous:
				wait_tick -= 1000000
			if wait_tick < oldest or (wait_tick == oldest and int(request.id) < earliest_id):
				oldest = wait_tick
				earliest_id = int(request.id)
				next_sign = int(request.sign)
		_bridge_flow[index] = next_sign
	for key in _bridge_waiters.keys():
		if not present_waiters.has(key):
			_bridge_waiters.erase(key)


func _bridge_allows(unit : Dictionary, heading : Vector2, own_radius : float) -> bool:
	if bool(unit.get("navigation_yielding", false)):
		return true
	for index in range(_bridges.size()):
		var bridge : Dictionary = _bridges[index]
		if float(bridge.width) >= 4.0 * own_radius + GAP:
			continue
		var direction : Vector2 = Vector2(bridge.from).direction_to(bridge.to)
		var offset : Vector2 = Vector2(unit.pos) - Vector2(bridge.from)
		var length : float = Vector2(bridge.from).distance_to(bridge.to)
		var along : float = offset.dot(direction)
		if along < -110.0 or along > length + 110.0 or absf(offset.cross(direction)) > float(bridge.width) * 0.5 + own_radius:
			continue
		var sign_value : int = 1 if heading.dot(direction) > 0.0 else -1
		if absf(heading.dot(direction)) < 0.65:
			continue
		if (along < 0.0 and sign_value < 0) or (along > length and sign_value > 0):
			continue
		if not _bridge_flow.has(index):
			_bridge_flow[index] = sign_value
		if int(_bridge_flow[index]) == sign_value:
			continue
		# Give the exiting column room beyond the deck instead of stopping on its exit.
		_yield_off_bridge(unit, bridge, sign_value, own_radius)
		return false
	return true


func _yield_off_bridge(unit : Dictionary, bridge : Dictionary, entrance_sign : int, own_radius : float) -> bool:
	var direction : Vector2 = Vector2(bridge.from).direction_to(bridge.to)
	var entrance : Vector2 = bridge.from if entrance_sign > 0 else bridge.to
	var outward : Vector2 = direction * float(-entrance_sign)
	var lateral : Vector2 = outward.orthogonal()
	var bay : Vector2 = entrance + outward * (65.0 + own_radius * 2.0) + lateral * (float(bridge.width) * 0.5 + own_radius + 8.0)
	var infantry : bool = bool(unit.get("motion_infantry", false))
	if not _passable(unit.pos, bay, _terrain, infantry):
		var exit_point : Vector2 = entrance + outward * (own_radius + 10.0)
		if not _passable(unit.pos, exit_point, _terrain, infantry) or not _passable(exit_point, bay, _terrain, infantry):
			return false
		unit["navigation_yield_waypoint"] = exit_point
	unit["navigation_yield_target"] = bay
	unit["navigation_steering_active"] = false
	unit["navigation_yielding"] = true
	return true
