extends RefCounted


const WORLD_SIZE : Vector2 = Vector2(2400, 1600)
const UrbanBlocks = preload("res://scripts/urban_blocks.gd")
const CELL_SIZE : float = 40.0
const RIVER : Array[Vector2] = [Vector2(1510, -100), Vector2(1430, 100), Vector2(1450, 260), Vector2(1370, 350), Vector2(1260, 420), Vector2(1255, 550), Vector2(1110, 650), Vector2(1050, 820), Vector2(915, 960), Vector2(850, 1100), Vector2(650, 1230), Vector2(530, 1420), Vector2(340, 1700)]
const BRIDGES : Array[Vector2] = [Vector2(1095, 722), Vector2(1015, 925)]
const ROAD_MAIN : Array[Vector2] = [Vector2(210, 120), Vector2(510, 350), Vector2(700, 440), Vector2(940, 620), Vector2(1210, 800), Vector2(1450, 960), Vector2(1730, 1160), Vector2(2050, 1380), Vector2(2400, 1510)]
const ROAD_CROSS : Array[Vector2] = [Vector2(150, 1330), Vector2(490, 1190), Vector2(760, 1100), Vector2(1210, 800), Vector2(1470, 650), Vector2(1800, 530), Vector2(2220, 210)]
const FORESTS : Array[Dictionary] = [{"pos" : Vector2(460, 350), "radius" : 160.0}, {"pos" : Vector2(870, 300), "radius" : 160.0}, {"pos" : Vector2(1800, 280), "radius" : 160.0}, {"pos" : Vector2(880, 930), "radius" : 210.0}, {"pos" : Vector2(1500, 620), "radius" : 220.0}, {"pos" : Vector2(570, 1160), "radius" : 175.0}, {"pos" : Vector2(2030, 1000), "radius" : 150.0}, {"pos" : Vector2(1340, 1390), "radius" : 150.0}, {"pos" : Vector2(420, 1470), "radius" : 145.0}]
const CITIES : Array[Rect2] = [Rect2(620, 475, 190, 165), Rect2(1255, 845, 190, 165), Rect2(1695, 1175, 190, 165), Rect2(1835, 415, 190, 165), Rect2(315, 1115, 190, 165)]



const TERRAIN_BUCKET_SIZE : float = 80.0
const TERRAIN_BUCKET_COLUMNS : int = 30
const TERRAIN_BUCKET_ROWS : int = 20
static var _feature_buckets : Array[Dictionary] = []
const OCCLUSION_CELL : float = 10.0
const OCCLUSION_COLUMNS : int = 240
const OCCLUSION_ROWS : int = 160
static var _occlusion_cells : PackedByteArray = PackedByteArray()
static var urban_blocks = UrbanBlocks.new()

var _normal_grid : AStarGrid2D
var _road_grid : AStarGrid2D


func _init() -> void:
	_ensure_feature_buckets()
	_ensure_occlusion_cells()
	_ensure_urban_blocks()
	_normal_grid = _make_grid(false)
	_road_grid = _make_grid(true)


static func distance_to_polyline(point : Vector2, polyline : Array[Vector2]) -> float:
	var distance : float = INF
	for index in range(polyline.size() - 1):
		distance = minf(distance, point.distance_to(Geometry2D.get_closest_point_to_segment(point, polyline[index], polyline[index + 1])))
	return distance


static func is_bridge(point : Vector2) -> bool:
	for bridge in _bucket_at(point).bridges:
		if point.distance_squared_to(bridge) < 8464.0:
			return true
	return false


static func is_water(point : Vector2) -> bool:
	var bucket : Dictionary = _bucket_at(point)
	return not _bridge_in_bucket(point, bucket) and _near_segments(point, bucket.river, 2209.0)


static func is_road(point : Vector2) -> bool:
	var bucket : Dictionary = _bucket_at(point)
	return _bridge_in_bucket(point, bucket) or _near_segments(point, bucket.roads, 625.0)


static func terrain_at(point : Vector2) -> String:
	var bucket : Dictionary = _bucket_at(point)
	var bridge : bool = _bridge_in_bucket(point, bucket)
	if not bridge and _near_segments(point, bucket.river, 2209.0):
		return "water"
	if bridge:
		return "bridge"
	if _near_segments(point, bucket.roads, 625.0):
		return "road"
	for city in bucket.cities:
		if city.has_point(point):
			return "urban"
	for forest in bucket.forests:
		if point.distance_squared_to(forest.pos) < float(forest.radius) * float(forest.radius):
			return "forest"
	return "open"


static func _ensure_feature_buckets() -> void:
	if not _feature_buckets.is_empty():
		return
	for y in range(TERRAIN_BUCKET_ROWS):
		for x in range(TERRAIN_BUCKET_COLUMNS):
			var bounds = Rect2(Vector2(x, y) * TERRAIN_BUCKET_SIZE, Vector2.ONE * TERRAIN_BUCKET_SIZE)
			var bucket : Dictionary = {"river" : [], "roads" : [], "bridges" : [], "forests" : [], "cities" : []}
			for index in range(RIVER.size() - 1):
				if _segment_bounds(RIVER[index], RIVER[index + 1], 47.0).intersects(bounds, true):
					bucket.river.append([RIVER[index], RIVER[index + 1]])
			for road in [ROAD_MAIN, ROAD_CROSS]:
				for index in range(road.size() - 1):
					if _segment_bounds(road[index], road[index + 1], 25.0).intersects(bounds, true):
						bucket.roads.append([road[index], road[index + 1]])
			for bridge in BRIDGES:
				if Rect2(bridge - Vector2.ONE * 92.0, Vector2.ONE * 184.0).intersects(bounds, true):
					bucket.bridges.append(bridge)
			for forest in FORESTS:
				if Rect2(Vector2(forest.pos) - Vector2.ONE * float(forest.radius), Vector2.ONE * float(forest.radius) * 2.0).intersects(bounds, true):
					bucket.forests.append(forest)
			for city in CITIES:
				if city.intersects(bounds, true):
					bucket.cities.append(city)
			_feature_buckets.append(bucket)


static func _segment_bounds(from : Vector2, to : Vector2, margin : float) -> Rect2:
	return Rect2(from.min(to) - Vector2.ONE * margin, (to - from).abs() + Vector2.ONE * margin * 2.0)


static func _bucket_at(point : Vector2) -> Dictionary:
	_ensure_feature_buckets()


	if point.x < 0 or point.y < 0 or point.x >= WORLD_SIZE.x or point.y >= WORLD_SIZE.y:
		var all : Dictionary = {"river" : [], "roads" : [], "bridges" : BRIDGES, "forests" : FORESTS, "cities" : CITIES}
		for index in range(RIVER.size() - 1):
			all.river.append([RIVER[index], RIVER[index + 1]])
		for road in [ROAD_MAIN, ROAD_CROSS]:
			for index in range(road.size() - 1):
				all.roads.append([road[index], road[index + 1]])
		return all
	return _feature_buckets[int(point.y / TERRAIN_BUCKET_SIZE) * TERRAIN_BUCKET_COLUMNS + int(point.x / TERRAIN_BUCKET_SIZE)]


static func _bridge_in_bucket(point : Vector2, bucket : Dictionary) -> bool:
	for bridge in bucket.bridges:
		if point.distance_squared_to(bridge) < 8464.0:
			return true
	return false


static func _near_segments(point : Vector2, segments : Array, distance_squared : float) -> bool:
	for segment in segments:
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])) < distance_squared:
			return true
	return false


static func cover_at(point : Vector2, infantry : bool = false) -> float:
	var terrain : String = terrain_at(point)
	if terrain == "urban":
		return 0.4 if infantry else 0.85
	if terrain == "forest":
		return 0.55 if infantry else 0.8
	return 1.0


static func line_of_sight(from : Vector2, to : Vector2, elevated : bool = false, from_eye : float = 0.8, to_eye : float = 0.8) -> bool:
	_ensure_urban_blocks()
	if urban_blocks.blocks_line(from, to, from_eye, to_eye):
		return false
	var length : float = from.distance_to(to)
	var samples : int = maxi(1, ceili(length / 25.0))
	var intervening : float = 0.0
	for index in range(1, samples):
		var point : Vector2 = from.lerp(to, float(index) / samples)
		if _occludes(point) and lerpf(from_eye, to_eye, float(index) / samples) < 2.3:
			intervening += length / samples
			if intervening > 145.0:
				return false
	return true


var _vehicle_grid : AStarGrid2D
var _vehicle_road_grid : AStarGrid2D


static func _ensure_urban_blocks() -> void:
	if urban_blocks.blocks.is_empty():
		urban_blocks.configure([], CITIES, Callable(), _district_barrier)


static func _district_barrier(a : Vector2, b : Vector2) -> bool:
	for step in range(1, 7):
		var pt : Vector2 = a.lerp(b, float(step) / 7.0)
		if is_water(pt) or is_road(pt) : return true
	return false


func _ensure_vehicle_grids() -> void:
	_ensure_urban_blocks()
	if _vehicle_grid == null and _normal_grid != null:
		_vehicle_grid = urban_blocks.clone_grid_with_buildings(_normal_grid)
	if _vehicle_road_grid == null and _road_grid != null:
		_vehicle_road_grid = urban_blocks.clone_grid_with_buildings(_road_grid)


static func vehicle_blocked(point : Vector2, clearance : float = 5.0) -> bool:
	_ensure_urban_blocks()
	return urban_blocks.vehicle_blocked(point, clearance)


static func vehicle_grid_blocked(point : Vector2, clearance : float = 5.0) -> bool:
	_ensure_urban_blocks()
	return urban_blocks.vehicle_grid_blocked(point, clearance)


static func vehicle_escape_target(point : Vector2, clearance : float = 5.0) -> Vector2:
	_ensure_urban_blocks()
	return urban_blocks.vehicle_escape_target(point, is_water, clearance)


static func vehicle_segment_passable(from : Vector2, to : Vector2, clearance : float = 5.0) -> bool:
	_ensure_urban_blocks()
	return segment_passable(from, to) and not urban_blocks.vehicle_segment_blocked(from, to, clearance)


static func nearest_vehicle_land(point : Vector2, clearance : float = 5.0) -> Vector2:
	_ensure_urban_blocks()
	return urban_blocks.nearest_clear_vehicle_point(point, is_water, WORLD_SIZE, 160.0, clearance)


func find_vehicle_path(from : Vector2, to : Vector2, prefer_roads : bool = false) -> PackedVector2Array:
	_ensure_vehicle_grids()
	var grid : AStarGrid2D = _vehicle_road_grid if prefer_roads and _vehicle_road_grid != null else _vehicle_grid
	return urban_blocks.find_vehicle_grid_path(from, to, grid, vehicle_segment_passable, is_water, prefer_roads)


static func get_urban_blocks() -> Array[Dictionary]:
	_ensure_urban_blocks()
	return urban_blocks.blocks


static func _ensure_occlusion_cells() -> void:
	if not _occlusion_cells.is_empty():
		return
	_occlusion_cells.resize(OCCLUSION_COLUMNS * OCCLUSION_ROWS)
	var half_diagonal : float = OCCLUSION_CELL * 0.707107
	for y in range(OCCLUSION_ROWS):
		for x in range(OCCLUSION_COLUMNS):
			var point = Vector2(x + 0.5, y + 0.5) * OCCLUSION_CELL
			var bucket : Dictionary = _bucket_at(point)
			var boundary : bool = false
			for bridge in bucket.bridges:
				if absf(point.distance_to(bridge) - 92.0) <= half_diagonal:
					boundary = true
			for river in bucket.river:
				if absf(point.distance_to(Geometry2D.get_closest_point_to_segment(point, river[0], river[1])) - 47.0) <= half_diagonal:
					boundary = true
			for road in bucket.roads:
				if absf(point.distance_to(Geometry2D.get_closest_point_to_segment(point, road[0], road[1])) - 25.0) <= half_diagonal:
					boundary = true
			for forest in bucket.forests:
				if absf(point.distance_to(forest.pos) - float(forest.radius)) <= half_diagonal:
					boundary = true
			for city in bucket.cities:
				var edge : float
				if city.has_point(point):
					edge = minf(minf(point.x - city.position.x, city.end.x - point.x), minf(point.y - city.position.y, city.end.y - point.y))
				else :
					edge = point.distance_to(point.clamp(city.position, city.end))
				if edge <= half_diagonal:
					boundary = true
			var surface : String = terrain_at(point)
			_occlusion_cells[y * OCCLUSION_COLUMNS + x] = 2 if boundary else 1 if surface == "forest" else 0


static func _occludes(point : Vector2) -> bool:
	_ensure_occlusion_cells()
	if point.x >= 0 and point.y >= 0 and point.x < WORLD_SIZE.x and point.y < WORLD_SIZE.y:
		var value : int = _occlusion_cells[int(point.y / OCCLUSION_CELL) * OCCLUSION_COLUMNS + int(point.x / OCCLUSION_CELL)]
		if value != 2:
			return value == 1
	var surface : String = terrain_at(point)
	return surface == "forest"


static func segment_passable(from : Vector2, to : Vector2) -> bool:
	var samples : int = maxi(1, ceili(from.distance_to(to) / 12.0))
	for index in range(samples + 1):
		if is_water(from.lerp(to, float(index) / samples)):
			return false
	return true


func _make_grid(prefer_roads : bool) -> AStarGrid2D:
	var grid = AStarGrid2D.new()
	grid.region = Rect2i(0, 0, 60, 40)
	grid.cell_size = Vector2.ONE * CELL_SIZE
	grid.offset = Vector2.ONE * CELL_SIZE * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for x in range(60):
		for y in range(40):
			var cell = Vector2i(x, y)
			var point : Vector2 = Vector2(cell) * CELL_SIZE + Vector2.ONE * CELL_SIZE * 0.5
			var blocked : bool = is_water(point)
			if not blocked and not is_bridge(point):
				for offset in [Vector2(-20, -20), Vector2(20, -20), Vector2(-20, 20), Vector2(20, 20), Vector2(-20, 0), Vector2(20, 0), Vector2(0, -20), Vector2(0, 20)]:
					if is_water(point + offset):
						blocked = true
						break
			grid.set_point_solid(cell, blocked)
			var terrain : String = terrain_at(point)
			grid.set_point_weight_scale(cell, 0.38 if prefer_roads and is_road(point) else 1.7 if terrain == "forest" else 1.15 if terrain == "urban" else 1.0)
	return grid


func nearest_land(point : Vector2) -> Vector2:
	var inside : Vector2 = point.clamp(Vector2(22, 22), WORLD_SIZE - Vector2(22, 22))
	if not is_water(inside):
		return inside
	for radius in range(30, 180, 15):
		for direction in range(16):
			var candidate : Vector2 = inside + Vector2.from_angle(direction * TAU / 16.0) * radius
			candidate = candidate.clamp(Vector2(22, 22), WORLD_SIZE - Vector2(22, 22))
			if not is_water(candidate):
				return candidate
	return inside


func _nearest_cell(grid : AStarGrid2D, point : Vector2) -> Vector2i:
	var center = Vector2i(clampi(int(point.x / CELL_SIZE), 0, 59), clampi(int(point.y / CELL_SIZE), 0, 39))
	if not grid.is_point_solid(center):
		return center
	for radius in range(1, 7):
		for x in range(maxi(0, center.x - radius), mini(59, center.x + radius) + 1):
			for y in range(maxi(0, center.y - radius), mini(39, center.y + radius) + 1):
				var cell = Vector2i(x, y)
				if not grid.is_point_solid(cell):
					return cell
	return center


func find_path(from : Vector2, to : Vector2, airborne : bool = false, prefer_roads : bool = false) -> PackedVector2Array:
	var target : Vector2 = to.clamp(Vector2(22, 22), WORLD_SIZE - Vector2(22, 22))
	if airborne:
		return PackedVector2Array([target])
	target = nearest_land(target)
	if not prefer_roads and segment_passable(from, target):
		return PackedVector2Array([target])
	var grid : AStarGrid2D = _road_grid if prefer_roads else _normal_grid
	var first : Vector2i = _nearest_cell(grid, from)
	var last : Vector2i = _nearest_cell(grid, target)
	var raw : PackedVector2Array = grid.get_point_path(first, last)
	if raw.is_empty():
		return PackedVector2Array()
	var path : PackedVector2Array = PackedVector2Array()
	var previous : Vector2 = from
	for index in range(1, raw.size()):
		var point : Vector2 = raw[index]
		if not segment_passable(previous, point):

			point = nearest_land(point)
		path.append(point)
		previous = point
	if segment_passable(previous, target):
		path.append(target)
	return path
