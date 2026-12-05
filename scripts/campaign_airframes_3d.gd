extends RefCounted


# Airframe stations and planforms are drawn in game units, facing +X.
# All paint, glazing, intake and panel details are vertex colours.
const GREEN := Color("656c51")
const SHADE := Color("424f43")
const SAND := Color("928166")
const SILVER := Color("a3b1ad")
const BELLY := Color("a6ada4")
const IRON := Color("48504e")
const OPENING := Color("242c2b")
const CANOPY := Color("5b8791")

var _bodies : Dictionary = {}
var _material : StandardMaterial3D
var _surface : SurfaceTool


func build(kind : String, team : int) -> Node3D:
	var phantom := team == 0
	var model := "f4e" if phantom else "mig21"
	var key := model + ("_strike" if kind == "plane" else "_air")
	if not _bodies.has(key):
		_surface = SurfaceTool.new()
		_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		if phantom:
			_phantom()
		else:
			_mig()
		_stores(phantom, kind == "plane")
		_surface.index()
		_bodies[key] = _surface.commit()
		_surface = null
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.72
	var root := Node3D.new()
	root.name = "PhantomII" if phantom else "Fishbed"
	root.set_meta("kind", kind)
	root.set_meta("team", team)
	root.set_meta("model_id", model)
	root.set_meta("period_model", model)
	root.set_meta("scenario_year", 1976)
	root.set_meta("original_asset", false)
	root.set_meta("visual_length", 4.76 if phantom else 4.35)
	root.set_meta("visual_height", 1.26 if phantom else 1.17)
	var body := MeshInstance3D.new()
	body.name = "Airframe"
	body.mesh = _bodies[key]
	body.material_override = _material
	root.add_child(body)
	var muzzle := Marker3D.new()
	muzzle.position = Vector3(2.12, 0.28, 0) if phantom else Vector3(1.62, 0.18, 0.14)
	root.add_child(muzzle)
	root.set_meta("muzzle", muzzle)
	return root


func cache_size() -> int:
	return _bodies.size()


func _phantom() -> void:
	# Tandem cockpit, separate rectangular inlets, paired exhausts, raised outer wings.
	_loft([Vector4(-2.10,.43,.13,.15),Vector4(-1.54,.42,.22,.26),Vector4(-.78,.44,.30,.31),
			Vector4(.15,.48,.29,.33),Vector4(.88,.45,.22,.25),Vector4(1.58,.40,.17,.16)],GREEN,BELLY)
	_loft([Vector4(1.54,.40,.17,.16),Vector4(1.88,.38,.12,.11),Vector4(2.43,.33,.008,.008)],SHADE,SHADE)
	_loft([Vector4(1.23,.64,.035,.025),Vector4(.98,.69,.145,.13),Vector4(.70,.73,.177,.16),
			Vector4(.43,.73,.178,.14),Vector4(.13,.67,.139,.10),Vector4(-.01,.64,.052,.035)],CANOPY,CANOPY)
	for x in [.42,.77]:
		_loft([Vector4(x,.73,.181,.147),Vector4(x+.037,.73,.180,.150)],SHADE,SHADE)
	for side in [-1.0,1.0]:
		var mirror := Vector3(1,1,side)
		var panel := [Vector3(.68,.47,.31),Vector3(-.40,.48,1.21),Vector3(-1.08,.48,1.21),Vector3(-.96,.46,.20)]
		_wing(panel,mirror,.056,GREEN)
		_wing([panel[1],Vector3(-.78,.61,1.60),Vector3(-1.12,.61,1.60),panel[2]],mirror,.040,SHADE)
		_wing([Vector3(-.06,.510,.76),Vector3(-.48,.512,1.18),Vector3(-.81,.512,1.18),
				Vector3(-.53,.506,.81)],mirror,.003,SAND)
		_wing([Vector3(-1.26,.54,.20),Vector3(-1.93,.43,.86),Vector3(-2.23,.43,.87),
				Vector3(-1.98,.54,.15)],mirror,.048,BELLY)
		_loft([Vector4(-2.13,.32,.131,.12),Vector4(-1.53,.33,.152,.16),Vector4(-.66,.39,.14,.16),
				Vector4(.72,.46,.09,.18)],GREEN,BELLY,.218*side)
		_loft([Vector4(.73,.46,.10,.18),Vector4(.78,.46,.10,.18)],IRON,IRON,.258*side)
		_loft([Vector4(.785,.46,.077,.145),Vector4(.791,.46,.077,.145)],OPENING,OPENING,.26*side)
		_loft([Vector4(-2.15,.32,.13,.12),Vector4(-2.22,.32,.13,.115)],IRON,IRON,.219*side)
		_loft([Vector4(-2.224,.32,.099,.089),Vector4(-2.23,.32,.099,.089)],OPENING,OPENING,.219*side)
	_fin([Vector2(-1.01,.65),Vector2(-1.86,1.40),Vector2(-2.12,1.39),Vector2(-1.96,.60)], .030,GREEN)
	_fin([Vector2(-1.82,1.34),Vector2(-1.86,1.40),Vector2(-2.12,1.39),Vector2(-2.10,1.33)], .032,SHADE)


func _mig() -> void:
	# Annular nose intake, dorsal spine, delta wing and one circular exhaust.
	_loft([Vector4(-2.00,.40,.14,.15),Vector4(-1.64,.40,.20,.21),Vector4(-.78,.42,.24,.24),
			Vector4(.20,.43,.244,.25),Vector4(1.02,.43,.22,.22),Vector4(1.58,.43,.20,.20)],SILVER,BELLY)
	_loft([Vector4(1.589,.43,.165,.165),Vector4(1.60,.43,.165,.165)],OPENING,OPENING)
	_loft([Vector4(1.605,.43,.10,.10),Vector4(1.97,.43,.006,.006)],SHADE,SHADE)
	_loft([Vector4(-1.61,.63,.047,.03),Vector4(-.69,.68,.105,.08),Vector4(.37,.67,.135,.09)],IRON,SILVER)
	_loft([Vector4(.19,.67,.065,.043),Vector4(.39,.71,.13,.13),Vector4(.65,.72,.13,.12),
			Vector4(.90,.65,.045,.025)],CANOPY,CANOPY)
	_loft([Vector4(.37,.71,.135,.135),Vector4(.41,.71,.135,.135)],IRON,IRON)
	for side in [-1.0,1.0]:
		var mirror := Vector3(1,1,side)
		_wing([Vector3(.58,.39,.16),Vector3(-.83,.38,1.33),Vector3(-1.02,.38,1.34),
				Vector3(-.91,.39,.17)],mirror,.045,SILVER)
		_wing([Vector3(-.69,.42,1.19),Vector3(-.83,.409,1.33),Vector3(-.99,.409,1.33),
				Vector3(-.99,.42,1.19)],mirror,.003,Color("897769"))
		_wing([Vector3(-1.16,.44,.14),Vector3(-1.85,.40,.68),Vector3(-2.04,.40,.65),
				Vector3(-1.83,.44,.13)],mirror,.030,SILVER)
	_fin([Vector2(-.77,.64),Vector2(-1.66,1.39),Vector2(-1.89,1.38),Vector2(-1.74,.58)],.029,SILVER)
	_loft([Vector4(-2.06,.40,.145,.15),Vector4(-1.85,.40,.16,.16)],IRON,IRON)
	_loft([Vector4(-2.07,.40,.114,.114),Vector4(-2.075,.40,.114,.114)],OPENING,OPENING)


func _stores(phantom : bool, strike : bool) -> void:
	for side in [-1.0,1.0]:
		var z : float = side * (.70 if phantom else .61)
		_fin([Vector2(.06,.37),Vector2(-.10,.22),Vector2(-.37,.22),Vector2(-.35,.40)],.026,IRON,z)
		var paint := SHADE if strike else BELLY
		var radius := .090 if strike else .039
		_loft([Vector4(-.62,.20,.035,.035),Vector4(-.39,.20,radius,radius),
				Vector4(.08,.20,radius,radius),Vector4(.30,.20,.003,.003)],paint,paint,z)


# A station stores longitudinal position, centre height, horizontal radius and vertical radius.
func _loft(stations : Array, top : Color, underside : Color, offset_z : float = 0.0) -> void:
	const SIDES := 12
	for row in range(stations.size()-1):
		var first : Vector4 = stations[row]
		var second : Vector4 = stations[row+1]
		for i in SIDES:
			var a := TAU*i/SIDES
			var b := TAU*(i+1)/SIDES
			var out := Vector3(0,cos((a+b)*.5),sin((a+b)*.5))
			var paint := underside if out.y < -.3 else top
			var p := _station(first,a,offset_z)
			var r := _station(second,b,offset_z)
			_tri(p,_station(second,a,offset_z),r,out,paint)
			_tri(p,r,_station(first,b,offset_z),out,paint)
			if row == 0 or row == stations.size()-2:
				for end_index in [row,row+1]:
					if end_index != 0 and end_index != stations.size()-1:
						continue
					var end : Vector4 = stations[end_index]
					var xnormal := Vector3.RIGHT if end.x > (second.x if end_index == row else first.x) else Vector3.LEFT
					_tri(Vector3(end.x,end.y,offset_z),_station(end,a,offset_z),_station(end,b,offset_z),xnormal,paint)


func _station(section : Vector4, angle : float, z : float) -> Vector3:
	return Vector3(section.x,section.y+cos(angle)*section.w,z+sin(angle)*section.z)


func _wing(points : Array, mirror : Vector3, thickness : float, paint : Color) -> void:
	var top : Array[Vector3] = []
	var base : Array[Vector3] = []
	for point : Vector3 in points:
		top.append(point*mirror + Vector3.UP*thickness*.5)
		base.append(point*mirror - Vector3.UP*thickness*.5)
	_plate(top,base,Vector3.UP,paint,BELLY)


func _fin(points : Array, half_width : float, paint : Color, z : float = 0.0) -> void:
	var left : Array[Vector3] = []
	var right : Array[Vector3] = []
	for point : Vector2 in points:
		left.append(Vector3(point.x,point.y,z+half_width))
		right.append(Vector3(point.x,point.y,z-half_width))
	_plate(left,right,Vector3.BACK,paint,paint)


func _plate(front : Array[Vector3], back : Array[Vector3], outward : Vector3, paint : Color, back_paint : Color) -> void:
	var center := Vector3.ZERO
	for point in front:
		center += point / front.size()
	for i in range(1,front.size()-1):
		_tri(front[0],front[i],front[i+1],outward,paint)
		_tri(back[0],back[i],back[i+1],-outward,back_paint)
	for i in front.size():
		var j := (i+1) % front.size()
		var side := (front[i]+front[j])*.5-center
		_tri(front[i],back[i],back[j],side,back_paint)
		_tri(front[i],back[j],front[j],side,back_paint)


func _tri(a : Vector3,b : Vector3,c : Vector3,outward : Vector3,paint : Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	var verts := [a,c,b]
	if n.dot(outward) < 0:
		verts = [a,b,c]
		n = -n
	for v in verts:
		_surface.set_color(paint)
		_surface.set_normal(n)
		_surface.add_vertex(v)
