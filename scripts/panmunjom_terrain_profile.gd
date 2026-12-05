extends RefCounted


const Rules = preload("res://scripts/panmunjom_map_data.gd")
const Height = preload("res://scripts/panmunjom_map_data.gd")
const UrbanBlocks = preload("res://scripts/urban_blocks.gd")
const Layout = preload("res://scripts/panmunjom_map_data.gd")
const WORLD_SIZE := Vector2(2400, 1600)
const CELL_SIZE : float = 20.0
const GRID_SIZE := Vector2i(120, 80)
const HEIGHT_GRID := Vector2i(301, 201)
const HEIGHT_CELL : float = 8.0
const BLUE_ENTRY := Vector2(2150, 1430)
const RED_ENTRY := Vector2(500, 140)
const WATER_Y : float = Height.WATER_Y

var profile_id : String = "jsa"
var native_profile : bool = true
var ready : bool = false
var blue_home_index : int = 2
var red_home_index : int = 0
var buildings : Array[Dictionary] = []
var cities : Array[Rect2] = []
var forests : Array[Dictionary] = Rules.FORESTS.duplicate(true)
var bridges : Array[Dictionary] = []
var roads : Array[PackedVector2Array] = [PackedVector2Array(Rules.ROAD_MAIN), PackedVector2Array(Rules.ROAD_CROSS)]
var road_records : Array[Dictionary] = []
var command_zones : Array[Dictionary] = []
var urban_blocks = UrbanBlocks.new()
var _ground_heights := PackedFloat32Array()
var _normal_grid : AStarGrid2D
var _road_grid : AStarGrid2D
var _vehicle_grid : AStarGrid2D
var _vehicle_road_grid : AStarGrid2D
var _forest_cells := PackedByteArray()
var _road_buckets : Dictionary = {}


func _init() -> void:
	bridges = Height.get_bridges()
	_ground_heights.resize(HEIGHT_GRID.x * HEIGHT_GRID.y)
	for y in range(HEIGHT_GRID.y):
		for x in range(HEIGHT_GRID.x):
			_ground_heights[y * HEIGHT_GRID.x + x] = Height.raw_height(Vector2(x, y) * HEIGHT_CELL)
	buildings = Layout.buildings()
	cities = Layout.cities()
	for road in roads:
		road_records.append({"points" : road, "width" : 32.0})
	road_records.append_array(Layout.street_records())
	roads.append_array(Layout.streets())
	_index_roads()
	urban_blocks.configure(buildings, cities, sample_ground_height, _district_barrier)
	_forest_cells.resize(240 * 160)
	for y in range(160):
		for x in range(240):
			var point := Vector2(x + 0.5, y + 0.5) * 10.0
			_forest_cells[y * 240 + x] = 1 if _in_forest(point) else 0
	_normal_grid = _make_grid(false)
	_road_grid = _make_grid(true)
	_vehicle_grid = _make_grid(false, true)
	_vehicle_road_grid = _make_grid(true, true)
	command_zones = zone_definitions()
	ready = not bridges.is_empty()


func sample_ground_height(point : Vector2) -> float:
	var coordinate : Vector2 = point.clamp(Vector2.ZERO, WORLD_SIZE) / HEIGHT_CELL
	var first := Vector2i(coordinate.floor()).clamp(Vector2i.ZERO, HEIGHT_GRID - Vector2i.ONE)
	var last := (first + Vector2i.ONE).clamp(Vector2i.ZERO, HEIGHT_GRID - Vector2i.ONE)
	var fraction : Vector2 = coordinate - Vector2(first)
	var top : float = lerpf(_ground_heights[first.y * HEIGHT_GRID.x + first.x], _ground_heights[first.y * HEIGHT_GRID.x + last.x], fraction.x)
	var bottom : float = lerpf(_ground_heights[last.y * HEIGHT_GRID.x + first.x], _ground_heights[last.y * HEIGHT_GRID.x + last.x], fraction.x)
	var ground : float = lerpf(top, bottom, fraction.y)


	for bridge in bridges:
		var along : Vector2 = Vector2(bridge.from).direction_to(bridge.to)
		var local : Vector2 = point - Vector2(bridge.from)
		var along_distance : float = local.dot(along)
		var length : float = Vector2(bridge.from).distance_to(bridge.to)
		if along_distance >= 0.0 and along_distance <= length:
			continue
		var distance : float = -along_distance if along_distance < 0.0 else along_distance - length
		var side : float = absf(local.cross(along))
		var width : float = float(bridge.width) * 0.5
		var weight : float = (1.0 - smoothstep(0.0, 12.0, distance)) * (1.0 - smoothstep(width, width + 8.0, side))
		ground = lerpf(ground, float(bridge.height), weight)
	return ground


func sample_height(point : Vector2) -> float:
	for bridge in bridges:
		if _inside_bridge(point, bridge):
			return float(bridge.height)
	return sample_ground_height(point)


func river_distance(point : Vector2) -> float:
	return Height.river_distance(point)


func _inside_bridge(point : Vector2, bridge : Dictionary) -> bool:
	var direction : Vector2 = Vector2(bridge.from).direction_to(bridge.to)
	var offset : Vector2 = point - Vector2(bridge.from)
	var length : float = Vector2(bridge.from).distance_to(bridge.to)
	return offset.dot(direction) >= 0.0 and offset.dot(direction) <= length and absf(offset.cross(direction)) <= float(bridge.width) * 0.5


func is_bridge(point : Vector2) -> bool:
	for bridge in bridges:
		if _inside_bridge(point, bridge):
			return true
	return false


func is_water(point : Vector2) -> bool:
	return Height.river_distance(point) < Height.RIVER_RADIUS and not is_bridge(point)


func is_road(point : Vector2) -> bool:
	if is_bridge(point) : return true
	for segment in _road_buckets.get(Vector2i((point / 80.0).floor()), []):
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])) < float(segment[2]):
			return true
	return false


func _index_roads() -> void:
	for record in road_records:
		var road : PackedVector2Array = record.points
		var radius : float = float(record.width) * 0.5
		for index in range(road.size() - 1):
			var first : Vector2 = road[index]
			var last : Vector2 = road[index + 1]
			var low := Vector2i(((first.min(last) - Vector2.ONE * radius) / 80.0).floor())
			var high := Vector2i(((first.max(last) + Vector2.ONE * radius) / 80.0).floor())
			for y in range(low.y, high.y + 1):
				for x in range(low.x, high.x + 1):
					var key := Vector2i(x, y)
					if not _road_buckets.has(key) : _road_buckets[key] = []
					_road_buckets[key].append([first, last, radius * radius])


func _in_forest(point : Vector2) -> bool:
	for forest in forests:
		if point.distance_squared_to(forest.pos) < float(forest.radius) * float(forest.radius):
			return true
	return false


func terrain_at(point : Vector2) -> String:
	if is_bridge(point) : return "bridge"
	if is_water(point) : return "water"
	if is_road(point) : return "road"
	if urban_blocks.block_at(point) >= 0 : return "urban"
	if _in_forest(point) : return "forest"
	return "open"


func cover_at(point : Vector2, infantry : bool = false) -> float:
	var surface : String = terrain_at(point)
	if surface == "urban" : return 0.4 if infantry else 0.85
	if surface == "forest" : return 0.55 if infantry else 0.8
	return 1.0


func line_of_sight(from : Vector2, to : Vector2, _elevated : bool = false, from_eye : float = 0.8, to_eye : float = 0.8) -> bool:
	var from_height : float = sample_height(from) + from_eye
	var to_height : float = sample_height(to) + to_eye
	if urban_blocks.blocks_line(from, to, from_height, to_height):
		return false
	var length : float = from.distance_to(to)
	var count : int = maxi(1, ceili(length / 20.0))
	var depth : float = 0.0
	for index in range(1, count):
		var fraction : float = float(index) / count
		var point : Vector2 = from.lerp(to, fraction)
		var ground : float = sample_height(point)
		var ray : float = lerpf(from_height, to_height, fraction)
		if ground > ray + 0.25:
			return false
		var cell := Vector2i(clampi(int(point.x / 10.0), 0, 239), clampi(int(point.y / 10.0), 0, 159))
		if _forest_cells[cell.y * 240 + cell.x] == 1 and ground + 2.3 > ray:
			depth += length / count
			if depth > 145.0:
				return false
	return true


func segment_passable(from : Vector2, to : Vector2) -> bool:
	var count : int = maxi(1, ceili(from.distance_to(to) / 3.0))
	for index in range(count + 1):
		if is_water(from.lerp(to, float(index) / count)):
			return false
	return true


func nearest_land(point : Vector2) -> Vector2:
	var inside : Vector2 = point.clamp(Vector2(22, 22), WORLD_SIZE - Vector2(22, 22))
	if not is_water(inside) : return inside
	for radius in range(8, 320, 8):
		for direction in range(24):
			var candidate : Vector2 = (inside + Vector2.from_angle(direction * TAU / 24.0) * radius).clamp(Vector2(22, 22), WORLD_SIZE - Vector2(22, 22))
			if not is_water(candidate) : return candidate
	return inside


func _make_grid(prefer_roads : bool, avoid_buildings : bool = false) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	var cell_size : float = 10.0 if avoid_buildings else CELL_SIZE
	var dimensions := Vector2i(WORLD_SIZE / cell_size)
	grid.region = Rect2i(Vector2i.ZERO, dimensions)
	grid.cell_size = Vector2.ONE * cell_size
	grid.offset = Vector2.ONE * cell_size * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in range(dimensions.y):
		for x in range(dimensions.x):
			var cell := Vector2i(x, y)
			var point := (Vector2(cell) + Vector2.ONE * 0.5) * cell_size
			grid.set_point_solid(cell, is_water(point) or avoid_buildings and urban_blocks.vehicle_grid_blocked(point))
			if prefer_roads:
				grid.set_point_weight_scale(cell, 0.55 if is_road(point) else 1.0)
	return grid


func _nearest_cell(grid : AStarGrid2D, point : Vector2, avoid_buildings : bool = false) -> Vector2i:
	var dimensions : Vector2i = grid.region.size
	var center := Vector2i(point / grid.cell_size.x).clamp(Vector2i.ZERO, dimensions - Vector2i.ONE)
	for radius in range(7):
		var best := Vector2i(-1, -1)
		var distance : float = INF
		for y in range(maxi(0, center.y - radius), mini(dimensions.y - 1, center.y + radius) + 1):
			for x in range(maxi(0, center.x - radius), mini(dimensions.x - 1, center.x + radius) + 1):
				var cell := Vector2i(x, y)
				var position : Vector2 = grid.get_point_position(cell)
				if not grid.is_point_solid(cell) and point.distance_squared_to(position) < distance and _route_segment_passable(point, position, avoid_buildings):
					distance = point.distance_squared_to(position)
					best = cell
		if best.x >= 0 : return best
	return Vector2i(-1, -1)


func find_path(from : Vector2, to : Vector2, airborne : bool = false, prefer_roads : bool = false, avoid_buildings : bool = false) -> PackedVector2Array:
	var target : Vector2 = to.clamp(Vector2(22, 22), WORLD_SIZE - Vector2(22, 22))
	if airborne : return PackedVector2Array([target])
	target = nearest_vehicle_land(target) if avoid_buildings else nearest_land(target)
	if not prefer_roads and _route_segment_passable(from, target, avoid_buildings) : return PackedVector2Array([target])
	var grid : AStarGrid2D = (_vehicle_road_grid if prefer_roads else _vehicle_grid) if avoid_buildings else (_road_grid if prefer_roads else _normal_grid)
	var first : Vector2i = _nearest_cell(grid, from, avoid_buildings)
	var last : Vector2i = _nearest_cell(grid, target, avoid_buildings)
	if first.x < 0 or last.x < 0 : return PackedVector2Array()
	var raw : PackedVector2Array = grid.get_point_path(first, last)
	var path := PackedVector2Array()
	var previous : Vector2 = from
	for point in raw:
		if not _route_segment_passable(previous, point, avoid_buildings):
			var corner_found : bool = false
			if avoid_buildings:
				for corner in [Vector2(previous.x, point.y), Vector2(point.x, previous.y)]:
					if vehicle_segment_passable(previous, corner) and vehicle_segment_passable(corner, point):
						path.append(corner)
						corner_found = true
						break
			if not corner_found : return PackedVector2Array()
		path.append(point)
		previous = point
	if path.is_empty() or not _route_segment_passable(previous, target, avoid_buildings) : return PackedVector2Array()
	path.append(target)
	return path


func find_vehicle_path(from : Vector2, to : Vector2, prefer_roads : bool = false) -> PackedVector2Array:
	return find_path(from, to, false, prefer_roads, true)


func vehicle_segment_passable(from : Vector2, to : Vector2, clearance : float = 5.0) -> bool:
	return segment_passable(from, to) and not urban_blocks.vehicle_segment_blocked(from, to, clearance)


func _route_segment_passable(from : Vector2, to : Vector2, avoid_buildings : bool) -> bool:
	return vehicle_segment_passable(from, to) if avoid_buildings else segment_passable(from, to)


func vehicle_blocked(point : Vector2, clearance : float = 5.0) -> bool:
	return urban_blocks.vehicle_blocked(point, clearance)


func vehicle_grid_blocked(point : Vector2, clearance : float = 5.0) -> bool:
	return urban_blocks.vehicle_grid_blocked(point, clearance)


func vehicle_escape_target(point : Vector2, clearance : float = 5.0) -> Vector2:
	return urban_blocks.vehicle_escape_target(point, is_water, clearance)


func _district_barrier(a : Vector2, b : Vector2) -> bool:
	for step in range(1, 7):
		var pt : Vector2 = a.lerp(b, float(step) / 7.0)
		if is_water(pt) or is_road(pt) : return true
	return false


func nearest_vehicle_land(point : Vector2, clearance : float = 5.0) -> Vector2:
	return urban_blocks.nearest_clear_vehicle_point(point, is_water, WORLD_SIZE, 160.0, clearance)


func get_urban_blocks() -> Array[Dictionary]:
	return urban_blocks.blocks


func supports_ground_battle() -> bool:
	return ready


func zone_count() -> int:
	return 3


func zone_definitions() -> Array[Dictionary]:
	var definitions : Array[Dictionary] = []
	var points : Array[Vector2] = [Vector2(860, 390), Vector2(1180, 620), Vector2(1900, 1240)]
	for index in range(3):
		var polygon := PackedVector2Array()
		for corner in range(16):
			polygon.append(points[index] + Vector2.from_angle(corner * TAU / 16.0) * (210.0 if index == 1 else 190.0))
		if index != 1:
			var entry : Vector2 = entry_position(index)
			for offset in [Vector2(-30, -30), Vector2(30, -30), Vector2(30, 30), Vector2(-30, 30)]:
				polygon.append(entry + offset)
			polygon = Geometry2D.convex_hull(polygon)
		definitions.append({
			"id" : ["alpha", "bravo", "charlie"][index],
			"name" : ["북측 경비 구역", "제3초소 / 미루나무", "캠프 키티호크"][index],
			"pos" : points[index], "polygon" : polygon,
			"radius" : 210.0 if index == 1 else 190.0,
			"owner" : 1 if index == 0 else 0 if index == 2 else -1,
			"income" : [2, 3, 2][index],
			"ground_entry" : index != 1, "air_entry" : index != 1,
			"entry_pos" : entry_position(index),
			"air_entry_pos" : entry_position(index, true)
		})
	return definitions


func entry_position(zone_index : int, air : bool = false) -> Vector2:
	var point : Vector2 = RED_ENTRY if zone_index == 0 else BLUE_ENTRY if zone_index == 2 else Vector2(1180, 620)
	return point if air else nearest_land(point)


func spawn_position(kind : String, team : int, combat_index : int, command_index : int = 0) -> Vector2:
	var home := Vector2(1900, 1240) if team == 0 else Vector2(860, 390)
	var enemy := Vector2(860, 390) if team == 0 else Vector2(1900, 1240)
	var forward : Vector2 = home.direction_to(enemy)
	var side := Vector2(-forward.y, forward.x)
	if kind in ["command", "command_inf"] : return nearest_land(home + side * command_index * 55.0 - forward * command_index * 25.0)
	if kind in ["supply", "artillery", "fob", "tank", "towed_artillery", "towed_at", "aa", "radar_aa"] : return nearest_vehicle_land(entry_position(2 if team == 0 else 0) + side * (combat_index % 3 - 1) * 55.0 - forward * int(combat_index / 3) * 45.0)
	return nearest_land(home + forward * (110.0 - int(combat_index / 4) * 45.0) + side * (combat_index % 4 - 1.5) * 60.0)


func get_profile_data() -> Dictionary:
	return {
		"id" : "jsa", "display_name" : "JSA / PANMUNJOM 1976",
		"native_profile" : true, "procedural" : true, "ready" : ready,
		"water_y" : WATER_Y, "river" : Height.get_river(),
		"river_radius" : Height.RIVER_RADIUS,
		"roads" : roads, "road_records" : road_records, "bridges" : bridges, "forests" : forests,
		"cities" : cities, "buildings" : buildings, "command_zones" : command_zones,
		"public_spaces" : Layout.public_spaces(),
		"streets" : Layout.streets(),
		"blue_home_index" : blue_home_index, "red_home_index" : red_home_index,
		"blue_entry" : BLUE_ENTRY, "red_entry" : RED_ENTRY,
		"camera_focus" : Vector2(1560, 1000), "camera_zoom" : 2.1, "camera_pitch" : 0.65,
		"terrain_path" : "",
		"ground_albedo_path" : "",
		"water_mask_path" : "",
		"source_note" : "Condensed 1976 Panmunjom operation schematic; locations and distances are reconstructed for gameplay."
	}
