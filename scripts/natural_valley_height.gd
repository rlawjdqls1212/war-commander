extends RefCounted


const Rules = preload("res://scripts/terrain_rules.gd")
const WATER_Y : float = 0.16
const RIVER_RADIUS : float = 47.0
const HILLS : Array[Vector3] = [Vector3(400, 350, 5.2), Vector3(1900, 240, 8.0), Vector3(850, 1220, 3.1), Vector3(2180, 1050, 5.4), Vector3(850, 260, 3.8), Vector3(250, 1480, 2.8)]
static var _noise : FastNoiseLite
static var _bridges : Array[Dictionary] = []
static var _river := PackedVector2Array()
static var _river_buckets : Dictionary = {}


static func get_river() -> PackedVector2Array:
	if not _river.is_empty() : return _river
	var points : Array[Vector2] = Rules.RIVER
	for index in range(points.size() - 1):
		var first : Vector2 = points[maxi(0, index - 1)]
		var second : Vector2 = points[index]
		var third : Vector2 = points[index + 1]
		var fourth : Vector2 = points[mini(points.size() - 1, index + 2)]
		var steps : int = maxi(4, ceili(second.distance_to(third) / 24.0))
		for step in range(steps):
			var t : float = float(step) / steps
			_river.append((second * 2.0 + (third - first) * t + (first * 2.0 - second * 5.0 + third * 4.0 - fourth) * t * t + (-first + second * 3.0 - third * 3.0 + fourth) * t * t * t) * 0.5)
	_river.append(points[-1])
	for index in range(_river.size() - 1):
		var low := Vector2i(((_river[index].min(_river[index + 1]) - Vector2.ONE * 180.0) / 80.0).floor())
		var high := Vector2i(((_river[index].max(_river[index + 1]) + Vector2.ONE * 180.0) / 80.0).floor())
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var key := Vector2i(x, y)
				if not _river_buckets.has(key) : _river_buckets[key] = []
				_river_buckets[key].append(index)
	return _river


static func river_distance(point : Vector2) -> float:
	get_river()
	var distance : float = 180.0 * 180.0
	for index in _river_buckets.get(Vector2i((point / 80.0).floor()), []):
		distance = minf(distance, point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, _river[index], _river[index + 1])))
	return sqrt(distance)


static func get_bridges() -> Array[Dictionary]:
	if not _bridges.is_empty():
		return _bridges
	var river : PackedVector2Array = get_river()
	for road in [Rules.ROAD_MAIN, Rules.ROAD_CROSS]:
		for road_index in range(road.size() - 1):
			for river_index in range(river.size() - 1):
				var intersection = Geometry2D.segment_intersects_segment(road[road_index], road[road_index + 1], river[river_index], river[river_index + 1])
				if intersection == null:
					continue
				var center : Vector2 = intersection
				var along : Vector2 = Vector2(road[road_index]).direction_to(road[road_index + 1])
				var first : float = 8.0
				var last : float = 8.0
				# Oblique road crossings can follow the river for several hundred
				# map units before reaching a bank. The deck must reach dry ground.
				while river_distance(center - along * first) < 62.0 and first < Rules.WORLD_SIZE.length():
					first += 2.0
				while river_distance(center + along * last) < 62.0 and last < Rules.WORLD_SIZE.length():
					last += 2.0
				_bridges.append({"from" : center - along * (first + 8.0), "to" : center + along * (last + 8.0), "width" : 36.0, "height" : 1.05, "center" : center})
	return _bridges


static func is_bridge(point : Vector2) -> bool:
	for bridge in get_bridges():
		var direction : Vector2 = Vector2(bridge.from).direction_to(bridge.to)
		var offset : Vector2 = point - Vector2(bridge.from)
		var length : float = Vector2(bridge.from).distance_to(bridge.to)
		if offset.dot(direction) >= 0.0 and offset.dot(direction) <= length and absf(offset.cross(direction)) <= float(bridge.width) * 0.5:
			return true
	return false


static func raw_height(point : Vector2) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 19870601
		_noise.frequency = 0.014
		_noise.fractal_octaves = 4
	var distance : float = river_distance(point)
	var height : float = 1.15 + sin(point.x * 0.0031 + point.y * 0.0014) * 0.7 + cos(point.y * 0.0046 - point.x * 0.0008) * 0.45
	for hill in HILLS:
		height += hill.z * exp(-point.distance_squared_to(Vector2(hill.x, hill.y)) / 105000.0)
	height = maxf(0.6, height + _noise.get_noise_2d(point.x, point.y) * 0.35)
	var ground : float = lerpf(-0.65, 0.14, smoothstep(0.0, RIVER_RADIUS, distance)) if distance < RIVER_RADIUS else lerpf(0.18, height, smoothstep(RIVER_RADIUS, 170.0, distance))


	for bridge in get_bridges():
		var along : Vector2 = Vector2(bridge.from).direction_to(bridge.to)
		var local : Vector2 = point - Vector2(bridge.from)
		var length : float = Vector2(bridge.from).distance_to(bridge.to)
		var coordinate : float = local.dot(along)
		var lateral : float = absf(local.cross(along))
		var margin : float = float(bridge.width) * 0.5 + 10.0
		if lateral > margin or coordinate >= 0.0 and coordinate <= length:
			continue
		var approach : float = -coordinate if coordinate < 0.0 else coordinate - length
		var weight : float = (1.0 - smoothstep(0.0, 90.0, approach)) * (1.0 - smoothstep(float(bridge.width) * 0.5, margin, lateral))
		ground = lerpf(ground, float(bridge.height), weight)
	return ground
