extends RefCounted

# Alternate-history tactical schematics, not surveyed maps or historical deployments.
const WATER_Y : float = 0.16
const RIVER_RADIUS : float = 30.0
var city : bool = false
var profile_id : String = "kaesong_outskirts"
var display_name : String = "KAESONG APPROACH / 1976"
var blue_entry := Vector2(2170,1420)
var red_entry := Vector2(550,180)
var blue_home := Vector2(1920,1260)
var red_home := Vector2(650,350)
var camera_focus := Vector2(1510,1000)
var zone_points : Array[Vector2] = [Vector2(650,350),Vector2(1250,680),Vector2(1920,1260)]
var zone_names : Array[String] = ["북측 접근로","보급 교차로","남동 집결지"]
var forests : Array[Dictionary] = []
var road_main : Array[Vector2] = []
var road_cross : Array[Vector2] = []
var _buildings : Array[Dictionary] = []
var _streets : Array[PackedVector2Array] = []
var _river := PackedVector2Array([Vector2(400,-100),Vector2(430,280),Vector2(390,600),Vector2(430,900),Vector2(470,1050),Vector2(410,1300),Vector2(380,1700)])

func _init(urban : bool = false) -> void:
	city = urban
	profile_id = "kaesong_city" if city else "kaesong_outskirts"
	display_name = "KAESONG / FICTIONAL OPERATION" if city else "KAESONG APPROACH / FICTIONAL OPERATION"
	road_main = [blue_entry,Vector2(1980,1330),Vector2(1780,1160),Vector2(1540,950),Vector2(1250,680),Vector2(980,430),red_home,red_entry]
	road_cross = [Vector2(180,1050),Vector2(470,1050),Vector2(800,1050),Vector2(980,950),Vector2(1250,950),Vector2(1540,950),Vector2(1850,950),Vector2(2220,850)]
	forests = [{"pos":Vector2(280,450),"radius":140.0},{"pos":Vector2(740,1350),"radius":175.0},{"pos":Vector2(1150,1410),"radius":140.0},{"pos":Vector2(2000,410),"radius":185.0},{"pos":Vector2(2240,1050),"radius":120.0}]
	if not city:
		forests.append_array([{"pos":Vector2(820,780),"radius":120.0},{"pos":Vector2(1500,250),"radius":135.0},{"pos":Vector2(1670,650),"radius":150.0}])
		_streets = [PackedVector2Array([Vector2(800,650),Vector2(980,650),Vector2(1250,680),Vector2(1360,530),Vector2(1580,530)]),PackedVector2Array([Vector2(980,430),Vector2(980,650),Vector2(980,950)])]
	else:
		zone_names = ["개성 북문","개성 도심","개성 남부 진입로"]
		for y in [430.0,680.0,950.0]:
			_streets.append(PackedVector2Array([Vector2(700,y),Vector2(1850,y)]))
		for x in [800.0,980.0,1250.0,1540.0,1780.0]:
			_streets.append(PackedVector2Array([Vector2(x,300),Vector2(x,1160)]))
	_make_buildings()

func get_river() -> PackedVector2Array:
	return _river

func river_distance(point : Vector2) -> float:
	var distance : float = INF
	for i in range(_river.size()-1):
		distance = minf(distance,point.distance_to(Geometry2D.get_closest_point_to_segment(point,_river[i],_river[i+1])))
	return distance

func get_bridges() -> Array[Dictionary]:
	return [{"from":Vector2(410,1050),"to":Vector2(530,1050),"center":Vector2(470,1050),"width":38.0,"height":1.05}]

func raw_height(point : Vector2) -> float:
	var height : float = 1.7+0.22*sin(point.x*0.003)+0.18*cos(point.y*0.004)
	for hill in [Vector3(1900,150,4.2),Vector3(750,70,3.4),Vector3(2240,700,2.5)]:
		height += hill.z*exp(-point.distance_squared_to(Vector2(hill.x,hill.y))/50000.0)
	var distance : float = river_distance(point)
	var ground : float = lerpf(-0.6,0.14,smoothstep(0,RIVER_RADIUS,distance)) if distance<RIVER_RADIUS else lerpf(0.18,height,smoothstep(RIVER_RADIUS,105,distance))
	if point.x>375 and point.x<565 and absf(point.y-1050)<35:
		ground = lerpf(ground,1.05,1.0-smoothstep(18,35,absf(point.y-1050)))
	return ground

func buildings() -> Array[Dictionary]: return _buildings.duplicate(true)
func streets() -> Array[PackedVector2Array]: return _streets.duplicate()
func street_records() -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	for street in _streets: result.append({"points":street,"width":30.0})
	return result
func cities() -> Array[Rect2]:
	return [Rect2(720,320,1100,760)] if city else [Rect2(1040,720,420,180),Rect2(820,350,320,140)]
func public_spaces() -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	var points : Array = [Vector2(980,950),Vector2(1250,680),Vector2(1540,430)] if city else [Vector2(980,650),Vector2(1360,530)]
	for point in points:
		result.append({"pos":point,"polygon":_rectangle(point,Vector2(70,70)),"kind":"operation_objective","settlement":0})
	return result

func _make_buildings() -> void:
	if city:
		# Blocks between broad streets; all capture points are open intersections.
		for x_bounds in [Vector2(820,960),Vector2(1000,1230),Vector2(1270,1520),Vector2(1560,1760)]:
			for y_bounds in [Vector2(450,660),Vector2(700,930)]:
				for row in range(3):
					for column in range(3):
						var point := Vector2(lerpf(x_bounds.x,x_bounds.y,(column+0.5)/3.0),lerpf(y_bounds.x,y_bounds.y,(row+0.5)/3.0))
						_add(point,Vector2(28,30),"townhouse",0,Vector2(point.x,430 if row<2 and y_bounds.x<600 else 680 if y_bounds.x<600 else 950))
		for x in [870.0,1100.0,1390.0,1660.0]:
			_add(Vector2(x,350),Vector2(45,32),"warehouse",1,Vector2(x,430))
	else:
		for row in range(2):
			for column in range(7):
				var point := Vector2(1080+column*52,760+row*78)
				_add(point,Vector2(30,28),"house",0,Vector2(1250,950))
		for point in [Vector2(880,530),Vector2(1120,450),Vector2(1430,420),Vector2(1450,630)]:
			_add(point,Vector2(52,35),"warehouse",1,Vector2(point.x,530))
	# Rear bivouac and supply buildings, outside initial vehicle pads.
	for x in [1820.0,1890.0,1960.0]:
		_add(Vector2(x,1460),Vector2(42,28),"barracks",2,Vector2(x,1370))

func _add(point : Vector2, size : Vector2, kind : String, settlement : int, anchor : Vector2) -> void:
	# Keep every road and objective physically clear, including visible roof eaves.
	var polygon : PackedVector2Array = _rectangle(point,size)
	for road in [PackedVector2Array(road_main),PackedVector2Array(road_cross)] + _streets:
		for index in range(road.size()-1):
			if point.distance_to(Geometry2D.get_closest_point_to_segment(point,road[index],road[index+1])) < size.length()*0.5+22: return
	_buildings.append({"pos":point,"angle":PI*0.5,"polygon":polygon,"roof_polygon":_rectangle(point,size+Vector2(5,5)),"road_anchor":anchor,"settlement":settlement,"source_name":"kaesong_%s_%d"%[kind,_buildings.size()],"building_kind":kind,"style":"urban" if city else "rural","density":"residential" if city else "farm","storeys":2 if city else 1,"layout_seed":1976+_buildings.size()})

func _rectangle(point : Vector2, size : Vector2) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]: polygon.append(point+corner*size*0.5)
	return polygon
