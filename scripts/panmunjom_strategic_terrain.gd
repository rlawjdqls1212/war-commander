extends RefCounted

# Offline cartographic plate: real elevation and watercourses, with authored
# period road/settlement symbols and fictional operational control regions.
const EXTENT := Vector2(1600,1200)
const CATALOG_PATH := "res://assets/strategic_map/panmunjom_strategic_map.json"
const TEXTURE_PATH := "res://assets/strategic_map/panmunjom_relief.png"
static var _texture : Texture2D
static var _catalog : Dictionary = {}
static var _positions : Dictionary = {}
static var _regions : Dictionary = {}
static var _roads : Array[Dictionary] = []
static var _rivers : Array[Dictionary] = []


func _init() -> void:
	_load_catalog()


static func _load_catalog() -> void:
	if not _catalog.is_empty(): return
	var parsed : Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if not parsed is Dictionary: return
	_catalog = parsed
	for identifier in _catalog.get("sector_positions",{}):
		_positions[identifier] = _point(_catalog.sector_positions[identifier])
	for identifier in _catalog.get("regions",{}):
		_regions[identifier] = _polyline(_catalog.regions[identifier])
	for source in _catalog.get("roads",[]):
		var road : Dictionary = source.duplicate(true)
		road["points"] = _polyline(source.points)
		_roads.append(road)
	for source in _catalog.get("rivers",[]):
		var river : Dictionary = source.duplicate(true)
		river["points"] = _polyline(source.points)
		_rivers.append(river)


static func _point(value : Array) -> Vector2:
	return Vector2(float(value[0]),float(value[1]))


static func _polyline(values : Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for value in values: result.append(_point(value))
	return result


func get_texture() -> Texture2D:
	if _texture == null:
		if ResourceLoader.exists(TEXTURE_PATH):
			_texture = load(TEXTURE_PATH) as Texture2D
			if _texture != null:
				var plate : Image = _texture.get_image()
				if plate != null:
					if plate.is_compressed(): plate.decompress()
					if not plate.has_mipmaps(): plate.generate_mipmaps()
					_texture = ImageTexture.create_from_image(plate)
		if _texture == null and FileAccess.file_exists(TEXTURE_PATH):
			var image := Image.load_from_file(TEXTURE_PATH)
			if image != null:
				image.generate_mipmaps()
				_texture = ImageTexture.create_from_image(image)
	return _texture


func get_sector_positions() -> Dictionary:
	return _positions.duplicate()


func get_regions() -> Dictionary:
	return _regions.duplicate()


func get_roads() -> Array[Dictionary]:
	return _roads


func get_map_data() -> Dictionary:
	var result : Dictionary = _catalog.duplicate(true)
	result["extent"] = EXTENT
	result["sector_positions"] = _positions
	result["regions"] = _regions
	result["roads"] = _roads
	result["rivers"] = _rivers
	var bounds : Array = _catalog.get("inset_bounds",[825,465,98,74])
	result["inset_bounds"] = Rect2(float(bounds[0]),float(bounds[1]),float(bounds[2]),float(bounds[3]))
	for label in result.get("labels",[]): label["pos"] = _point(label.pos)
	return result


func get_route(from_id : String, to_id : String) -> PackedVector2Array:
	if not _positions.has(from_id) or not _positions.has(to_id): return PackedVector2Array()
	var start : Vector2 = _positions[from_id]
	var finish : Vector2 = _positions[to_id]
	if _roads.is_empty(): return PackedVector2Array([start,finish])
	var road : PackedVector2Array = _roads[0].points
	var first : Dictionary = _road_coordinate(road,start)
	var last : Dictionary = _road_coordinate(road,finish)
	var result := PackedVector2Array([start,first.point])
	var distance : float = 0.0
	var middle : Array[Vector2] = []
	for index in range(road.size()):
		if index > 0: distance += road[index-1].distance_to(road[index])
		if distance > minf(first.distance,last.distance) and distance < maxf(first.distance,last.distance):
			middle.append(road[index])
	if float(first.distance)>float(last.distance): middle.reverse()
	for point in middle: result.append(point)
	result.append(last.point)
	result.append(finish)
	return result


func _road_coordinate(road : PackedVector2Array, point : Vector2) -> Dictionary:
	var best : float = INF
	var distance : float = 0.0
	var result : Dictionary = {"point":point,"distance":0.0}
	for index in range(road.size()-1):
		var projected : Vector2 = Geometry2D.get_closest_point_to_segment(point,road[index],road[index+1])
		var square : float = point.distance_squared_to(projected)
		if square < best:
			best = square
			result = {"point":projected,"distance":distance+road[index].distance_to(projected)}
		distance += road[index].distance_to(road[index+1])
	return result
