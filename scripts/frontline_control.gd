extends RefCounted
class_name FrontlineControl







const GRID_SPACING : float = 36.0
const UPDATE_INTERVAL : float = 0.25
const BASE_PRESSURE : float = 0.18
const CONTEST_BAND : float = 0.08
const BLUE : int = 0
const RED : int = 1
const CONTESTED : int = 2

var world_size : Vector2 = Vector2.ZERO
var width : int = 0
var height : int = 0
var cell_size : Vector2 = Vector2.ONE
var generation : int = 0
var _terrain
var _blue_anchor : Vector2 = Vector2.ZERO
var _red_anchor : Vector2 = Vector2.ZERO
var _rear_axis : Vector2 = Vector2.RIGHT
var _split_projection : float = 0.0
var _projection_span : float = 1.0
var _owners : PackedByteArray = PackedByteArray()
var _candidate_owners : PackedByteArray = PackedByteArray()
var _previous_candidates : PackedByteArray = PackedByteArray()
var _base_owners : PackedByteArray = PackedByteArray()
var _land_mask : PackedByteArray = PackedByteArray()
var _isolated_mask : PackedByteArray = PackedByteArray()
var _base_bias : PackedFloat32Array = PackedFloat32Array()
var _blue_pressure : PackedFloat32Array = PackedFloat32Array()
var _red_pressure : PackedFloat32Array = PackedFloat32Array()
var _centres : PackedVector2Array = PackedVector2Array()
var _frontline_segments : PackedVector2Array = PackedVector2Array()
var _rear_seeds : Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _connected : PackedByteArray = PackedByteArray()
var _flood_queue : PackedInt32Array = PackedInt32Array()
var _summary : Dictionary = {}
var _update_clock : float = 0.0
var _land_count : int = 0


func setup(extent : Vector2, blue_anchor : Vector2, red_anchor : Vector2, terrain = null, prior_owners := PackedByteArray()) -> void:
	world_size = Vector2(maxf(1.0, extent.x), maxf(1.0, extent.y))
	_blue_anchor = blue_anchor
	_red_anchor = red_anchor
	_terrain = terrain
	width = maxi(1, ceili(world_size.x / GRID_SPACING))
	height = maxi(1, ceili(world_size.y / GRID_SPACING))
	cell_size = world_size / Vector2(width, height)
	_rear_axis = (_blue_anchor - _red_anchor).normalized()
	if _rear_axis.length_squared() < 0.5:
		_rear_axis = Vector2.RIGHT
	_projection_span = maxf(1.0, absf(_rear_axis.x) * world_size.x + absf(_rear_axis.y) * world_size.y)
	var size : int = width * height
	_owners.resize(size)
	_candidate_owners.resize(size)
	_previous_candidates = PackedByteArray()
	_base_owners.resize(size)
	_land_mask.resize(size)
	_isolated_mask.resize(size)
	_base_bias.resize(size)
	_blue_pressure.resize(size)
	_red_pressure.resize(size)
	_centres.resize(size)
	_connected.resize(size)
	_flood_queue.resize(size)
	var land_projections : Array[float] = []
	_land_count = 0
	for y in range(height):
		for x in range(width):
			var index : int = y * width + x
			var point : Vector2 = Vector2(x + 0.5, y + 0.5) * cell_size
			_centres[index] = point
			_land_mask[index] = 0 if _is_water(point) else 1
			if _land_mask[index] == 1:
				land_projections.append(point.dot(_rear_axis))
				_land_count += 1

	land_projections.sort()
	if land_projections.is_empty():
		_split_projection = (blue_anchor + red_anchor).dot(_rear_axis) * 0.5
	else :
		var middle : int = land_projections.size() / 2
		_split_projection = land_projections[middle] if _land_count % 2 == 1 else (land_projections[middle] + land_projections[maxi(0, middle - 1)]) * 0.5



	var greater_count : int = 0
	var split_cells : PackedInt32Array = PackedInt32Array()
	for index in range(size):
		if _land_mask[index] == 0:
			continue
		var offset : float = _centres[index].dot(_rear_axis) - _split_projection
		if is_zero_approx(offset):
			split_cells.append(index)
		elif offset > 0.0:
			greater_count += 1
	var split_blue_count : int = clampi(_land_count / 2 - greater_count, 0, split_cells.size())
	var split_blue_last : int = split_cells[split_blue_count - 1] if split_blue_count > 0 else -1


	var neutral_cell : int = split_cells[split_blue_count] if _land_count % 2 == 1 and split_blue_count < split_cells.size() else -1
	_rear_seeds = [PackedInt32Array(), PackedInt32Array()]
	for index in range(size):
		var offset : float = _centres[index].dot(_rear_axis) - _split_projection
		_base_owners[index] = BLUE if offset > 0.0 else RED
		if is_zero_approx(offset):
			_base_owners[index] = BLUE if index <= split_blue_last else RED
		if index == neutral_cell:
			_base_owners[index] = CONTESTED
		_base_bias[index] = clampf(offset / (_projection_span * 0.5), -1.0, 1.0) * BASE_PRESSURE
		if prior_owners.size() == size:
			var prior : int = prior_owners[index]
			_base_owners[index] = prior
			_base_bias[index] = maxf(0.03, absf(_base_bias[index])) * (1.0 if prior == BLUE else -1.0 if prior == RED else 0.0)
		var x : int = index % width
		var y : int = index / width
		if x == 0 or x == width - 1 or y == 0 or y == height - 1:
			if prior_owners.size() == size:
				if prior_owners[index] != CONTESTED:
					_rear_seeds[prior_owners[index]].append(index)
			elif offset > _projection_span * 0.16:
				_rear_seeds[BLUE].append(index)
			elif offset < -_projection_span * 0.16:
				_rear_seeds[RED].append(index)
	_update_clock = 0.0
	update([], 0.0, true)




func update(units : Array, delta : float = 0.0, force : bool = false) -> bool:
	if width == 0:
		return false
	_update_clock += maxf(0.0, delta)
	if not force and _update_clock < UPDATE_INTERVAL:
		return false
	_update_clock = fmod(_update_clock, UPDATE_INTERVAL)
	_blue_pressure.fill(0.0)
	_red_pressure.fill(0.0)
	for value in units:
		if not value is Dictionary:
			continue
		var unit : Dictionary = value
		var radius : float = influence_radius(unit)
		var team : int = int(unit.get("team", -1))
		if radius <= 0.0 or team < BLUE or team > RED:
			continue
		var point : Vector2 = unit.get("pos", Vector2.ZERO)
		if _is_water(point) or point.x < 0.0 or point.y < 0.0 or point.x > world_size.x or point.y > world_size.y:
			continue
		_stamp_influence(point, radius, team)
	for index in range(_owners.size()):
		var blue : float = _blue_pressure[index]
		var red : float = _red_pressure[index]
		var pressure : float = _base_bias[index] + blue - red
		if blue > 0.02 and red > 0.02 and absf(pressure) <= CONTEST_BAND:
			_candidate_owners[index] = CONTESTED
		elif blue == 0.0 and red == 0.0:
			_candidate_owners[index] = _base_owners[index]
		else :
			_candidate_owners[index] = BLUE if pressure > 0.0 else RED



	if _candidate_owners == _previous_candidates:
		return false
	_previous_candidates = _candidate_owners.duplicate()
	_owners = _candidate_owners.duplicate()


	_isolated_mask.fill(0)
	_trace_connected_cells()
	for index in range(_owners.size()):
		if _owners[index] != CONTESTED and _connected[index] == 0:
			_isolated_mask[index] = 1
			_owners[index] = CONTESTED
	generation += 1
	_build_summary()
	return true





static func influence_radius(unit : Dictionary) -> float:
	if not bool(unit.get("alive", true)) or bool(unit.get("destroyed", false)) or bool(unit.get("embarked", false)) or bool(unit.get("evacuated", false)):
		return 0.0
	if float(unit.get("hp", 1.0)) <= 0.0 or str(unit.get("domain", "ground")) != "ground":
		return 0.0
	if bool(unit.get("pinned", false)) or bool(unit.get("routed", false)) or bool(unit.get("retreating", false)) or float(unit.get("suppression", 0.0)) >= 0.75:
		return 0.0
	if str(unit.get("order", "hold")) in ["rout", "retreat", "fallback", "fall_back", "evacuate"]:
		return 0.0
	if bool(unit.get("command", false)) or bool(unit.get("recon", false)):
		return 0.0
	match str(unit.get("type", "")):
		"infantry":
			return 180.0
		"tank":
			return 220.0
		"transport":

			return 160.0
	return 0.0


func owner_at(point : Vector2) -> int:
	var index : int = _index_at(point)
	if index < 0 or _owners[index] == CONTESTED:
		return -1
	return _owners[index]


func is_isolated_at(point : Vector2) -> bool:
	var index : int = _index_at(point)
	return index >= 0 and _isolated_mask[index] == 1


func summary() -> Dictionary:
	return _summary.duplicate()


func snapshot_grid() -> Dictionary:
	return {
		"width" : width, "height" : height, "cell_size" : cell_size, "world_size" : world_size,
		"owners" : _owners, "land_mask" : _land_mask, "isolated_mask" : _isolated_mask,
		"frontline_segments" : _frontline_segments, "generation" : generation,
		"update_interval" : UPDATE_INTERVAL
	}




func advance_target(team : int, origin : Vector2) -> Vector2:
	var target : Vector2 = nearest_front_point(origin)
	var direction : Vector2 = -_rear_axis if team == BLUE else _rear_axis
	target = (target + direction * maxf(cell_size.x, cell_size.y) * 1.5).clamp(Vector2.ZERO, world_size)
	if _terrain != null and _terrain.has_method("nearest_land"):
		return _terrain.nearest_land(target)
	if _is_water(target):
		var nearest : Vector2 = origin
		var best : float = INF
		for index in range(_centres.size()):
			if _land_mask[index] == 0:
				continue
			var distance : float = _centres[index].distance_squared_to(target)
			if distance < best:
				best = distance
				nearest = _centres[index]
		return nearest
	return target


func nearest_front_point(origin : Vector2) -> Vector2:
	var best : float = INF
	var nearest : Vector2 = world_size * 0.5
	for index in range(0, _frontline_segments.size(), 2):
		var point : Vector2 = Geometry2D.get_closest_point_to_segment(origin, _frontline_segments[index], _frontline_segments[index + 1])
		var distance : float = origin.distance_squared_to(point)
		if distance < best:
			best = distance
			nearest = point
	return nearest


func _stamp_influence(point : Vector2, radius : float, team : int) -> void:
	var from_x : int = clampi(floori((point.x - radius) / cell_size.x), 0, width - 1)
	var to_x : int = clampi(floori((point.x + radius) / cell_size.x), 0, width - 1)
	var from_y : int = clampi(floori((point.y - radius) / cell_size.y), 0, height - 1)
	var to_y : int = clampi(floori((point.y + radius) / cell_size.y), 0, height - 1)
	var inverse_radius_squared : float = 1.0 / (radius * radius)
	var pressure_map : PackedFloat32Array = _blue_pressure if team == BLUE else _red_pressure
	for y in range(from_y, to_y + 1):
		for x in range(from_x, to_x + 1):
			var index : int = y * width + x
			var pressure : float = 1.0 - point.distance_squared_to(_centres[index]) * inverse_radius_squared
			if pressure > pressure_map[index]:
				pressure_map[index] = pressure


func _trace_connected_cells() -> void:



	_connected.fill(0)
	var tail : int = 0
	for team in range(2):
		for index in _rear_seeds[team]:
			if _owners[index] == team:
				_connected[index] = 1
				_flood_queue[tail] = index
				tail += 1
	var cursor : int = 0
	var size : int = _owners.size()
	while cursor < tail:
		var index : int = _flood_queue[cursor]
		cursor += 1
		var team : int = _owners[index]
		var x : int = index % width
		if x > 0:
			var left : int = index - 1
			if _connected[left] == 0 and _owners[left] == team:
				_connected[left] = 1
				_flood_queue[tail] = left
				tail += 1
		if x + 1 < width:
			var right : int = index + 1
			if _connected[right] == 0 and _owners[right] == team:
				_connected[right] = 1
				_flood_queue[tail] = right
				tail += 1
		if index >= width:
			var above : int = index - width
			if _connected[above] == 0 and _owners[above] == team:
				_connected[above] = 1
				_flood_queue[tail] = above
				tail += 1
		if index + width < size:
			var below : int = index + width
			if _connected[below] == 0 and _owners[below] == team:
				_connected[below] = 1
				_flood_queue[tail] = below
				tail += 1


func _build_summary() -> void:
	var blue_cells : int = 0
	var red_cells : int = 0
	var contested_cells : int = 0
	var isolated : int = 0
	_frontline_segments = PackedVector2Array()
	for y in range(height):
		for x in range(width):
			var index : int = y * width + x
			var owner : int = _owners[index]
			if _land_mask[index] == 1:
				if owner == BLUE:
					blue_cells += 1
				elif owner == RED:
					red_cells += 1
				else :
					contested_cells += 1
				isolated += int(_isolated_mask[index])
			if x + 1 < width and owner != _owners[index + 1]:
				_frontline_segments.append(Vector2(x + 1, y) * cell_size)
				_frontline_segments.append(Vector2(x + 1, y + 1) * cell_size)
			if y + 1 < height and owner != _owners[index + width]:
				_frontline_segments.append(Vector2(x, y + 1) * cell_size)
				_frontline_segments.append(Vector2(x + 1, y + 1) * cell_size)
	var denominator : float = maxf(1.0, float(_land_count))
	_summary = {
		"blue_share" : blue_cells / denominator, "red_share" : red_cells / denominator,
		"contested_share" : contested_cells / denominator, "isolated_share" : isolated / denominator,
		"land_cells" : _land_count, "frontline_segments" : _frontline_segments, "generation" : generation
	}


func _index_at(point : Vector2) -> int:
	if width == 0 or point.x < 0.0 or point.y < 0.0 or point.x > world_size.x or point.y > world_size.y:
		return -1
	var x : int = clampi(floori(point.x / cell_size.x), 0, width - 1)
	var y : int = clampi(floori(point.y / cell_size.y), 0, height - 1)
	return y * width + x


func _is_water(point : Vector2) -> bool:
	return _terrain != null and _terrain.has_method("is_water") and bool(_terrain.is_water(point))
