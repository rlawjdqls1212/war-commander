extends RefCounted

# Deliberately condensed operation-area schematic, not a surveyed 1976 map.
# Rendering, collision, pathfinding and mission landmarks share these coordinates.
const WATER_Y : float = 0.16
const RIVER_RADIUS : float = 29.0
const TREE := Vector2(1180, 620)
const EXTRACTION := Vector2(1980, 1320)
const ROAD_MAIN : Array[Vector2] = [Vector2(2150,1430), Vector2(1980,1320), Vector2(1880,1140), Vector2(1660,1000), Vector2(1490,850), Vector2(1350,740), TREE, Vector2(1000,600), Vector2(760,600), Vector2(500,570), Vector2(300,430)]
const ROAD_CROSS : Array[Vector2] = [Vector2(500,140), Vector2(820,280), Vector2(1000,450), TREE, Vector2(1450,610), Vector2(1650,550), Vector2(1950,550)]
const FORESTS : Array[Dictionary] = [
	{"pos":Vector2(350,280),"radius":150.0}, {"pos":Vector2(480,900),"radius":180.0},
	{"pos":Vector2(1090,1060),"radius":150.0}, {"pos":Vector2(1540,290),"radius":160.0},
	{"pos":Vector2(1940,830),"radius":190.0}, {"pos":Vector2(2240,1100),"radius":160.0},
	{"pos":Vector2(1330,1430),"radius":145.0}, {"pos":Vector2(1050,160),"radius":110.0}
]
static var _buildings : Array[Dictionary] = []
static var _river := PackedVector2Array([Vector2(660,-100),Vector2(680,100),Vector2(705,260),Vector2(790,450),Vector2(805,600),Vector2(780,700),Vector2(690,850),Vector2(600,1100),Vector2(550,1400),Vector2(520,1700)])

static func get_river() -> PackedVector2Array:
	return _river

static func river_distance(point : Vector2) -> float:
	var distance : float = INF
	for i in range(_river.size()-1):
		distance = minf(distance, point.distance_to(Geometry2D.get_closest_point_to_segment(point,_river[i],_river[i+1])))
	return distance

static func get_bridges() -> Array[Dictionary]:
	return [{"name":"돌아오지 않는 다리", "from":Vector2(750,600), "to":Vector2(860,600), "center":Vector2(805,600), "width":36.0, "height":1.05}]

static func raw_height(point : Vector2) -> float:
	var hill : float = 1.7 + 0.5*sin(point.x*0.002)+0.35*cos(point.y*0.004)
	for peak in [Vector3(1700,220,3.8), Vector3(380,1050,2.6), Vector3(2260,900,3.4)]:
		hill += peak.z * exp(-point.distance_squared_to(Vector2(peak.x,peak.y))/60000.0)
	# The worksite, camp and access roads remain gently graded.
	var distance : float = river_distance(point)
	var ground : float = lerpf(-0.6,0.14,smoothstep(0,RIVER_RADIUS,distance)) if distance<RIVER_RADIUS else lerpf(0.18,hill,smoothstep(RIVER_RADIUS,105.0,distance))
	if absf(point.y-600)<35 and point.x>715 and point.x<900:
		ground = lerpf(ground,1.05,1.0-smoothstep(18,35,absf(point.y-600)))
	return ground

static func buildings() -> Array[Dictionary]:
	if not _buildings.is_empty(): return _buildings.duplicate(true)
	# Conference huts and guardposts around the shared security area.
	for x in [1390.0,1450.0,1510.0]:
		_add(Vector2(x,565),Vector2(30,72),"jsa_hut",0,Vector2(x,610))
	_add(Vector2(1130,535),Vector2(26,25),"guardpost",0,Vector2(1130,600))
	_add(Vector2(995,680),Vector2(24,24),"guardpost",0,Vector2(1000,600))
	_add(Vector2(1100,405),Vector2(40,28),"barracks",1,Vector2(1035,480))
	_add(Vector2(1250,415),Vector2(54,28),"barracks",1,Vector2(1250,610))
	_add(Vector2(1665,690),Vector2(46,28),"barracks",0,Vector2(1600,580))
	# Camp Kitty Hawk rear area. Heavy equipment remains away from JSA.
	for x in [1830.0,1900.0,1970.0,2040.0]:
		_add(Vector2(x,1460),Vector2(42,26),"barracks",2,Vector2(x,1380))
	_add(Vector2(2100,1240),Vector2(52,32),"warehouse",2,Vector2(2050,1280))
	return _buildings.duplicate(true)

static func _add(point : Vector2, size : Vector2, kind : String, settlement : int, anchor : Vector2) -> void:
	var polygon := PackedVector2Array()
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		polygon.append(point+corner*size*0.5)
	_buildings.append({"pos":point,"angle":PI*0.5,"polygon":polygon,"roof_polygon":polygon,"road_anchor":anchor,"settlement":settlement,"source_name":"jsa_%s_%d"%[kind,_buildings.size()],"building_kind":kind,"style":"rural","density":"farm","storeys":1,"layout_seed":1976+_buildings.size()})

static func cities() -> Array[Rect2]:
	return [Rect2(980,390,740,340),Rect2(1780,1400,330,100)]

static func streets() -> Array[PackedVector2Array]:
	return [PackedVector2Array([Vector2(1780,1380),Vector2(2110,1380)]), PackedVector2Array([Vector2(1830,1380),Vector2(1880,1140)])]

static func street_records() -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	for street in streets(): result.append({"points":street,"width":24.0})
	return result

static func public_spaces() -> Array[Dictionary]:
	return [{"pos":TREE,"polygon":PackedVector2Array([Vector2(1140,580),Vector2(1220,580),Vector2(1220,660),Vector2(1140,660)]),"kind":"worksite","settlement":0}]
