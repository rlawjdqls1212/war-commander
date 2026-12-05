extends RefCounted



const Rules = preload("res://scripts/terrain_rules.gd")
const Height = preload("res://scripts/natural_valley_height.gd")
const Buildings = preload("res://scripts/environment_buildings_3d.gd")
const STREET_HALF_WIDTH : float = 12.0
const ROOF_GAP : float = 2.5
static var _buildings : Array[Dictionary] = []
static var _streets : Array[PackedVector2Array] = []
static var _spaces : Array[Dictionary] = []
static var _towns : Array[Dictionary] = []
static var _protected_spawns : Array[Vector2] = []
static var _initialized : bool = false


static func buildings() -> Array[Dictionary]:
	_ensure_layout()
	return _buildings.duplicate(true)


static func streets() -> Array[PackedVector2Array]:
	_ensure_layout()
	return _streets.duplicate()


static func street_records() -> Array[Dictionary]:
	_ensure_layout()
	var result : Array[Dictionary] = []
	for street in _streets : result.append({"points" : street, "width" : STREET_HALF_WIDTH * 2.0})
	return result


static func public_spaces() -> Array[Dictionary]:
	_ensure_layout()
	return _spaces.duplicate(true)


static func towns() -> Array[Dictionary]:
	_ensure_layout()
	return _towns.duplicate(true)


static func cities() -> Array[Rect2]:
	_ensure_layout()
	var grouped : Dictionary = {}
	for building in _buildings:
		var settlement : int = int(building.settlement)
		if not grouped.has(settlement) : grouped[settlement] = Rect2(building.pos, Vector2.ZERO)
		var bounds : Rect2 = grouped[settlement]
		for point in building.polygon : bounds = bounds.expand(point)
		grouped[settlement] = bounds
	var result : Array[Rect2] = []
	for settlement in grouped : result.append(Rect2(grouped[settlement]).grow(10.0))
	return result


static func _ensure_layout() -> void:
	if _initialized : return
	_initialized = true
	_protect_initial_spawns()

	_make_town_streets(Rules.ROAD_MAIN, Vector2(770, 493), 0)
	_make_town_streets(Rules.ROAD_MAIN, Vector2(1740, 1167), 1)
	_make_hamlet_street(Rules.ROAD_CROSS, Vector2(1980, 393), 2)
	_make_hamlet_street(Rules.ROAD_CROSS, Vector2(350, 1248), 3)
	for town in _towns:
		if int(town.settlement) < 2 : _fill_town(town)
		else : _fill_hamlet(town)
	_add_farms()


static func _make_town_streets(road : Array[Vector2], near : Vector2, settlement : int) -> void:
	var distance : float = _nearest_distance(road, near)
	var frame : Dictionary = _sample_road(road, distance)
	var center : Vector2 = frame.position
	var tangent : Vector2 = frame.tangent
	var normal : Vector2 = tangent.orthogonal()
	for side in [-1.0, 1.0]:
		var first : Vector2 = center - tangent * 220.0 + normal * side * 102.0
		var last : Vector2 = center + tangent * 220.0 + normal * side * 102.0
		_streets.append(PackedVector2Array([first, last]))
		_streets.append(PackedVector2Array([Vector2(_sample_road(road, distance - 220.0).position), first]))
		_streets.append(PackedVector2Array([Vector2(_sample_road(road, distance + 220.0).position), last]))
		var square : Vector2 = center + tangent * 32.0 + normal * side * 53.0
		_spaces.append({"pos" : square, "polygon" : _rectangle(square, tangent.angle(), Vector2(44, 46)), "kind" : "market_square", "settlement" : settlement})
	_streets.append(PackedVector2Array([center + normal * 102.0, center, center - normal * 102.0]))
	_towns.append({"pos" : center, "tangent" : tangent, "normal" : normal, "road_distance" : distance, "settlement" : settlement, "kind" : "market_town", "street_half_width" : STREET_HALF_WIDTH})


static func _make_hamlet_street(road : Array[Vector2], near : Vector2, settlement : int) -> void:
	var distance : float = _nearest_distance(road, near)
	var frame : Dictionary = _sample_road(road, distance)
	var center : Vector2 = frame.position
	var tangent : Vector2 = frame.tangent
	var normal : Vector2 = tangent.orthogonal()
	var first : Vector2 = center - tangent * 114.0 + normal * 88.0
	var last : Vector2 = center + tangent * 114.0 + normal * 88.0
	_streets.append(PackedVector2Array([Vector2(_sample_road(road, distance - 114.0).position), first, last, Vector2(_sample_road(road, distance + 114.0).position)]))
	_towns.append({"pos" : center, "tangent" : tangent, "normal" : normal, "road_distance" : distance, "settlement" : settlement, "kind" : "hamlet", "street_half_width" : STREET_HALF_WIDTH})


static func _fill_town(town : Dictionary) -> void:
	var center : Vector2 = town.pos
	var tangent : Vector2 = town.tangent
	var normal : Vector2 = town.normal
	var settlement : int = int(town.settlement)
	for side in [-1.0, 1.0]:
		for row in range(4):
			for index in range(17):
				var offset : float = (index - 8) * 25.5
				var seed_value : int = settlement * 1000 + row * 100 + index * 7 + (0 if side < 0 else 50)
				var anchor : Vector2
				var position : Vector2
				if row == 0:
					var frame : Dictionary = _sample_road(Rules.ROAD_MAIN, float(town.road_distance) + offset)
					anchor = frame.position
					position = anchor + Vector2(frame.tangent).orthogonal() * side * 37.5
				else :
					anchor = center + tangent * offset + normal * side * 102.0
					var depth_offset : float = -30.0 if row == 1 else 30.0 if row == 2 else 58.5
					position = anchor + normal * side * depth_offset
				var kind : String = "shopfront" if row == 0 or (row == 1 and posmod(index, 3) == 0) else "townhouse"
				if row >= 2 and posmod(index + row, 3) == 1 : kind = "house"
				var dimensions := Vector2(19.5 + float(posmod(seed_value, 3)) * 1.3, 17.5 + float(posmod(seed_value, 2)) * 1.5)
				_add_plot(position, anchor, dimensions, seed_value, settlement, kind, "core" if row < 2 else "residential", "valley_town_%d_%d_%d_%02d" % [settlement, int(side), row, index])


static func _fill_hamlet(town : Dictionary) -> void:
	var center : Vector2 = town.pos
	var tangent : Vector2 = town.tangent
	var normal : Vector2 = town.normal
	var settlement : int = int(town.settlement)
	for side in [-1.0, 1.0]:
		for index in range(6):
			var offset : float = (index - 2.5) * 36.0
			var frame : Dictionary = _sample_road(Rules.ROAD_CROSS, float(town.road_distance) + offset)
			var anchor : Vector2 = frame.position
			var position : Vector2 = anchor + Vector2(frame.tangent).orthogonal() * side * 40.0
			var kind : String = "shopfront" if index == 2 else "house"
			_add_plot(position, anchor, Vector2(27, 24), settlement * 1000 + index * 11 + int(side) * 37, settlement, kind, "residential", "valley_hamlet_%d_%d_%02d" % [settlement, int(side), index])
	for index in range(6):
		var anchor : Vector2 = center + tangent * (index - 2.5) * 36.0 + normal * 88.0
		_add_plot(anchor + normal * 31.0, anchor, Vector2(28, 25), settlement * 1000 + index * 13 + 200, settlement, "townhouse" if index % 3 == 0 else "house", "residential", "valley_hamlet_%d_rear_%02d" % [settlement, index])


static func _add_farms() -> void:
	var locations : Array[Dictionary] = [
		{"road" : Rules.ROAD_MAIN, "near" : Vector2(310, 197), "side" : -1.0},
		{"road" : Rules.ROAD_MAIN, "near" : Vector2(2220, 1443), "side" : 1.0},
		{"road" : Rules.ROAD_CROSS, "near" : Vector2(2140, 271), "side" : -1.0},
		{"road" : Rules.ROAD_CROSS, "near" : Vector2(1635, 590), "side" : 1.0}
	]
	for index in range(locations.size()):
		var farm : Dictionary = locations[index]
		var distance : float = _nearest_distance(farm.road, farm.near)
		for building in range(3):
			var frame : Dictionary = _sample_road(farm.road, distance + (building - 1) * 48.0)
			var anchor : Vector2 = frame.position
			var position : Vector2 = anchor + Vector2(frame.tangent).orthogonal() * float(farm.side) * (56.0 if building != 1 else 66.0)
			_add_plot(position, anchor, Vector2(31, 27), 4000 + index * 100 + building * 17, index + 4, "farm", "farm", "valley_farm_%d_%d" % [index, building])


static func _add_plot(position : Vector2, anchor : Vector2, dimensions : Vector2, seed_value : int, settlement : int, kind : String, density : String, source_name : String) -> void:
	var angle : float = position.direction_to(anchor).angle()
	var polygon : PackedVector2Array = _rectangle(position, angle, dimensions)
	var urban : bool = kind in ["shopfront", "townhouse"]
	var placement : Dictionary = {"id" : _buildings.size(), "seed" : seed_value, "position" : Vector3(position.x * 0.1, 0, position.y * 0.1), "dimensions" : dimensions * 0.1, "rotation" : -angle - PI * 0.5, "building_kind" : kind, "style" : "urban" if urban else "rural", "density" : density, "storeys" : 2 if urban else 1}
	var layout : Dictionary = Buildings.describe_placement(placement)
	var roof : PackedVector2Array = _roof_polygon(layout)
	if not _allowed(position, roof) : return
	var clearance : PackedVector2Array = _roof_polygon(layout, ROOF_GAP)
	for other in _buildings:
		if _polygons_overlap(clearance, other.roof_polygon) : return
	_buildings.append({"pos" : position, "angle" : angle, "polygon" : polygon, "roof_polygon" : roof, "road_anchor" : anchor, "settlement" : settlement, "source_name" : source_name, "building_kind" : kind, "style" : placement.style, "density" : density, "storeys" : placement.storeys, "layout_seed" : seed_value})


static func _rectangle(position : Vector2, angle : float, dimensions : Vector2) -> PackedVector2Array:
	var along := Vector2.from_angle(angle)
	var across := along.orthogonal()
	var polygon := PackedVector2Array()
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		polygon.append(position + across * corner.x * dimensions.x * 0.5 + along * corner.y * dimensions.y * 0.5)
	return polygon


static func _roof_polygon(layout : Dictionary, margin : float = 0.0) -> PackedVector2Array:
	var half : Vector2 = Buildings.roof_half_extents(layout) * 10.0 + Vector2.ONE * margin
	var rotation : float = float(layout.rotation)
	var across := Vector2(cos(rotation), -sin(rotation))
	var along := Vector2(sin(rotation), cos(rotation))
	var position := Vector2(layout.position.x, layout.position.z) * 10.0
	var polygon := PackedVector2Array()
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		polygon.append(position + across * corner.x * half.x + along * corner.y * half.y)
	return polygon


static func _allowed(position : Vector2, roof : PackedVector2Array) -> bool:
	if position.x < 70 or position.y < 70 or position.x > 2330 or position.y > 1530 : return false
	for spawn in _protected_spawns:
		if _point_polygon_distance(spawn, roof) < 17.0 : return false
	for space in _spaces:
		if _polygons_overlap(roof, space.polygon) : return false
	for index in range(roof.size()):
		var first : Vector2 = roof[index]
		var last : Vector2 = roof[(index + 1) % roof.size()]
		var steps : int = maxi(1, ceili(first.distance_to(last) / 6.0))
		for step in range(steps + 1):
			var point : Vector2 = first.lerp(last, float(step) / steps)
			if Height.river_distance(point) < 65.0 : return false
			if Rules.distance_to_polyline(point, Rules.ROAD_MAIN) < 22.0 or Rules.distance_to_polyline(point, Rules.ROAD_CROSS) < 22.0 : return false
			for street in _streets:
				if _polyline_distance(point, street) < STREET_HALF_WIDTH + 5.0 : return false
	return true


static func _polygons_overlap(first : PackedVector2Array, second : PackedVector2Array) -> bool:

	for polygon in [first, second]:
		for index in range(polygon.size()):
			var axis : Vector2 = Vector2(polygon[(index + 1) % polygon.size()] - polygon[index]).orthogonal().normalized()
			var low_first : float = INF
			var high_first : float = -INF
			var low_second : float = INF
			var high_second : float = -INF
			for point in first:
				low_first = minf(low_first, point.dot(axis))
				high_first = maxf(high_first, point.dot(axis))
			for point in second:
				low_second = minf(low_second, point.dot(axis))
				high_second = maxf(high_second, point.dot(axis))
			if high_first <= low_second or high_second <= low_first : return false
	return true


static func _point_polygon_distance(point : Vector2, polygon : PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(point, polygon) : return 0.0
	var distance : float = INF
	for index in range(polygon.size()):
		distance = minf(distance, point.distance_to(Geometry2D.get_closest_point_to_segment(point, polygon[index], polygon[(index + 1) % polygon.size()])))
	return distance


static func _polyline_distance(point : Vector2, road : PackedVector2Array) -> float:
	var distance : float = INF
	for index in range(road.size() - 1):
		distance = minf(distance, point.distance_to(Geometry2D.get_closest_point_to_segment(point, road[index], road[index + 1])))
	return distance


static func _protect_initial_spawns() -> void:

	for team in range(2):
		var home := Vector2(1730, 1160) if team == 0 else Vector2(710, 440)
		var enemy := Vector2(710, 440) if team == 0 else Vector2(1730, 1160)
		var forward : Vector2 = home.direction_to(enemy)
		var side := Vector2(-forward.y, forward.x)
		var entry := Vector2(2020, 1330) if team == 0 else Vector2(360, 250)
		for index in range(2) : _protected_spawns.append(home + side * index * 55.0 - forward * index * 25.0)
		for index in range(3) : _protected_spawns.append(entry + side * (index - 1) * 45.0)
		for index in range(12):
			_protected_spawns.append(home + forward * (110.0 - int(index / 4) * 45.0) + side * (index % 4 - 1.5) * 60.0)


static func _nearest_distance(road : Array[Vector2], point : Vector2) -> float:
	var nearest : float = INF
	var distance : float = 0.0
	var total : float = 0.0
	for index in range(road.size() - 1):
		var first : Vector2 = road[index]
		var last : Vector2 = road[index + 1]
		var projected : Vector2 = Geometry2D.get_closest_point_to_segment(point, first, last)
		var separation : float = point.distance_squared_to(projected)
		if separation < nearest:
			nearest = separation
			distance = total + first.distance_to(projected)
		total += first.distance_to(last)
	return distance


static func _sample_road(road : Array[Vector2], distance : float) -> Dictionary:
	var remaining : float = maxf(0.0, distance)
	for index in range(road.size() - 1):
		var direction : Vector2 = road[index + 1] - road[index]
		var length : float = direction.length()
		if remaining <= length or index == road.size() - 2:
			return {"position" : road[index] + direction * clampf(remaining / length, 0.0, 1.0), "tangent" : direction / length}
		remaining -= length
	return {"position" : road.back(), "tangent" : Vector2.RIGHT}
