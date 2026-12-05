extends RefCounted

const SURFACE_SHADER = preload("res://shaders/unit_equipment.gdshader")
var _meshes : Dictionary = {}
var _material : ShaderMaterial
var _surface : SurfaceTool
var _olive : Color
var _dark : Color
const STEEL = Color("354039")
const RUBBER = Color("252b27")
const GLASS = Color("3e5658")
# Finish channels for painted transport models, consumed by the equipment and map shaders.
const TRANSPORT_PAINT := 6.0
const TRANSPORT_FINISH := {STEEL: 7.0, RUBBER: 8.0, GLASS: 9.0}
var _use_transport_finish := false


func build(kind : String, team : int) -> Node3D:
	var model : String = ""
	if team == 0:
		model = {"tank" : "m48a1", "transport" : "m113", "command" : "m113_command", "recon" : "m151", "supply" : "m35", "truck" : "m35", "helicopter" : "ah1g", "radar_aa" : "hawk_site"}.get(kind, "")
	else:
		model = {"transport" : "btr60", "radar_aa" : "s75", "helicopter" : "mi4", "supply" : "zil157", "truck" : "zil157"}.get(kind, "")
	if kind in ["heavy_transport", "scout_helicopter", "support_tank"]:
		model = kind
	elif kind == "reserve_tank":
		model = "m47" if team == 0 else "t34_85"
	elif kind == "xk1_trial" and team == 0:
		model = "xk1_trial"
	elif kind == "k1":
		model = "xk1_trial"
	elif kind == "tank" and team == 1:
		model = "t55"
	elif kind in ["command", "recon"] and team == 1:
		model = "brdm_command" if kind == "command" else "brdm2"
	elif kind == "artillery":
		model = "m109a1" if team == 0 else "bm21"
	elif kind == "aa":
		model = "m163" if team == 0 else "zsu57"
	if model.is_empty():
		return null
	var root := Node3D.new()
	root.name = model.to_upper() + "ReconstructedModel"
	root.set_meta("kind", kind)
	root.set_meta("team", team)
	root.set_meta("period_model", model)
	if kind == "support_tank":
		root.set_meta("period_model", "m48_support" if team == 0 else "t55_support")
	elif kind == "heavy_transport":
		root.set_meta("period_model", "m35_troop_carrier" if team == 0 else "zil157_troop_carrier")
	elif kind == "radar_aa":
		root.set_meta("period_model", "hawk_launcher" if team == 0 else "s75_launcher")
	root.set_meta("model_id", root.get_meta("period_model"))
	root.set_meta("scenario_year", 1976)
	root.set_meta("original_asset", false)
	root.set_meta("enhanced_vehicle", true)
	var body_part : String = "m113" if model == "m113_command" else model
	if model == "m163":
		body_part = "m113"
	elif model == "brdm_command":
		body_part = "brdm2"
	elif model == "zsu57":
		body_part = "t55"
	_add_mesh(root, "Hull", _mesh(body_part + "_body", team))
	var length : float = {"m48a1" : 2.65, "m113" : 1.45, "m113_command" : 1.45, "m151" : 1.06, "m35" : 2.18, "zil157" : 2.18, "btr60" : 2.15, "s75" : 3.0, "ah1g" : 3.12, "mi4" : 3.0}.get(model, 2.0)
	var height : float = {"m48a1" : 1.05, "m113" : 0.88, "m113_command" : 1.18, "m151" : 0.64, "m35" : 0.90, "zil157" : 0.90, "btr60" : 0.78, "s75" : 1.75, "ah1g" : 0.94, "mi4" : 1.1}.get(model, 1.0)
	if model == "heavy_transport":
		length = 2.35
		height = .90
	elif model == "scout_helicopter":
		length = 2.90
		height = .94
	elif model == "support_tank":
		length = 2.57
		height = .91
	elif kind == "radar_aa":
		length = 2.65
		height = 1.65
	elif kind in ["reserve_tank", "xk1_trial"]:
		length = 2.90 if kind == "xk1_trial" else 2.55
		height = .87 if kind == "xk1_trial" else .99
	elif model in ["t55", "m109a1", "bm21", "zsu57"]:
		length = 2.8
		height = 1.05
	elif model == "m163":
		length = 1.65
		height = 1.08
	elif model.begins_with("brdm"):
		length = 1.70
		height = .82
	root.set_meta("visual_length", length)
	root.set_meta("visual_height", height)
	match model:
		"m48a1":
			_add_gun(root, model, Vector3(-0.08, 0.57, 0), Vector3(0.36, 0.16, 0), 1.35, team)
		"m47", "t34_85", "xk1_trial":
			var turret_base := Vector3(.12, .52, 0) if model == "t34_85" else Vector3(0, .54, 0)
			_add_gun(root, model, turret_base, Vector3(.35, .15, 0), 1.48 if model == "xk1_trial" else 1.18, team)
		"t55", "m109a1", "bm21", "m163", "zsu57":
			var mounts := {
				"t55": [Vector3(.12,.54,0),Vector3(.31,.14,0),1.14],
				"m109a1": [Vector3(-.23,.63,0),Vector3(.40,.23,0),1.36],
				"bm21": [Vector3(-.41,.60,0),Vector3(.02,.20,0),.75],
				"m163": [Vector3(-.18,.65,0),Vector3(.12,.17,0),.52],
				"zsu57": [Vector3(.06,.54,0),Vector3(.22,.24,0),1.01],
			}
			var mount : Array = mounts[model]
			_add_gun(root, model, mount[0], mount[1], mount[2], team)
			if kind == "artillery":
				root.set_meta("elevation", root.get_meta("gun"))
				root.set_meta("elevation_axis", "z")
		"brdm2", "brdm_command":
			_add_gun(root, "brdm", Vector3(.02,.56,0), Vector3(.10,.10,0), .34, team)
			if model == "brdm_command":
				_add_mesh(root, "RadioAerials", _mesh("brdm_aerials", team))
		"btr60":
			_add_gun(root, model, Vector3(-0.02, 0.55, 0), Vector3(0.12, 0.09, 0), 0.38, team)
		"support_tank":
			_add_gun(root,model,Vector3(.12,.53,0),Vector3(.31,.16,0),.90,team)
		"scout_helicopter":
			_build_rotors(root, model, team)
		"m113":
			_add_mesh(root, "CupolaAndM2", _mesh("m113_weapon", team))
			_add_muzzle(root, root, Vector3(0.63, 0.79, 0))
		"m113_command":
			_add_mesh(root, "RadioAerials", _mesh("m113_command", team))
		"hawk_site", "s75":
			var hawk : bool = model == "hawk_site"
			_add_gun(root, model, Vector3(0.08, 0.68, 0), Vector3.ZERO, 0.96 if hawk else 1.31, team)
			root.get_meta("muzzle").position.y = 0.26 if hawk else 0.14
			var gun : Node3D = root.get_meta("gun")
			gun.rotation.z = deg_to_rad(29 if hawk else 40)
			var radar := Node3D.new()
			radar.position = Vector3(-0.81, 0.64, -0.42)
			root.add_child(radar)
			_add_mesh(radar, "SiteAntenna", _mesh("site_antenna", team))
			root.set_meta("radar", radar)
		"ah1g", "mi4":
			_build_rotors(root, model, team)
			_add_muzzle(root, root, Vector3(0.89, 0.30, 0) if model == "ah1g" else Vector3(0.82, 0.52, 0))
	return root


func cache_size() -> int:
	return _meshes.size()


func _add_gun(root : Node3D, model : String, position : Vector3, hinge : Vector3, muzzle_x : float, team : int) -> void:
	var turret := Node3D.new()
	turret.name = "TraversingTurret"
	turret.position = position
	root.add_child(turret)
	_add_mesh(turret, "CastTurret" if model == "m48a1" else "Mount", _mesh(model + "_turret", team))
	var gun := Node3D.new()
	gun.name = "RecoilingGun"
	gun.position = hinge
	gun.set_meta("rest_x", hinge.x)
	turret.add_child(gun)
	_add_mesh(gun, "90mmTubeAndMuzzleBrake" if model == "m48a1" else "Weapon", _mesh(model + "_gun", team))
	root.set_meta("turret", turret)
	root.set_meta("gun", gun)
	_add_muzzle(root, gun, Vector3(muzzle_x, 0, 0))


func _add_muzzle(root : Node3D, parent : Node3D, position : Vector3) -> void:
	var muzzle := Node3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = position
	parent.add_child(muzzle)
	root.set_meta("muzzle", muzzle)
	root.set_meta("muzzle_axis", Vector3.RIGHT)


func _build_rotors(root : Node3D, model : String, team : int) -> void:
	var rotor := Node3D.new()
	rotor.name = "TwoBladeRotor" if model == "ah1g" else "FourBladeRotor"
	rotor.position = Vector3(-0.12, 0.91, 0) if model == "ah1g" else Vector3(-0.1, 1.04, 0)
	if model == "scout_helicopter":
		rotor.name = "ObservationRotor"
		rotor.position = Vector3(-.025,.87,0)
	root.add_child(rotor)
	_add_mesh(rotor, "RotorBlades", _mesh(model + "_rotor", team))
	root.set_meta("rotor", rotor)
	var tail := Node3D.new()
	tail.position = Vector3(-1.53, 0.62, 0.06)
	if model == "scout_helicopter":
		tail.position = Vector3(-1.12,.67,.045)
	root.add_child(tail)
	_add_mesh(tail, "TailRotor", _mesh("tail_rotor", team))
	root.set_meta("tail_rotor", tail)


func _mesh(part : String, team : int) -> ArrayMesh:
	var key := part + "_" + str(team)
	if _meshes.has(key):
		return _meshes[key]
	_olive = Color("596447") if team == 0 else Color("727047")
	if part.begins_with("xk1_trial"):
		_olive = Color("81896b")
	elif part.begins_with("m47"):
		_olive = Color("758265")
	elif part.begins_with("t34_85"):
		_olive = Color("79805d")
	_dark = _olive.darkened(0.27)
	_use_transport_finish = part.get_slice("_", 0) in ["m113", "btr60", "m35", "zil157"] or part == "heavy_transport_body"
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match part:
		"t55_body", "m109a1_body", "bm21_body", "brdm2_body":
			_build_support_hull(part.trim_suffix("_body"))
		"t55_turret","m109a1_turret","bm21_turret","m163_turret","zsu57_turret","brdm_turret":
			_build_support_mount(part.trim_suffix("_turret"))
		"t55_gun","m109a1_gun","bm21_gun","m163_gun","zsu57_gun","brdm_gun":
			_build_support_weapon(part.trim_suffix("_gun"))
		"brdm_aerials":
			for side in [-1.0,1.0]:
				_cylinder(Vector3(-.45,.51,side*.22),Vector3(-.50,.97,side*.24),.012,.003,STEEL,6)
		"m47_body", "t34_85_body", "xk1_trial_body":
			_build_trial_era_hull(part.trim_suffix("_body"))
		"m47_turret", "t34_85_turret", "xk1_trial_turret":
			_build_trial_era_turret(part.trim_suffix("_turret"))
		"m47_gun", "t34_85_gun", "xk1_trial_gun":
			var tip : float = 1.48 if part == "xk1_trial_gun" else 1.18
			_cylinder(Vector3.ZERO, Vector3(.18, 0, 0), .092, .070, _dark)
			_cylinder(Vector3(.13, 0, 0), Vector3(tip, 0, 0), .043, .026, _olive)
			if part == "m47_gun":
				_cylinder(Vector3(tip-.13, 0, 0), Vector3(tip, 0, 0), .059, .061, _dark)
				for side in [-1.0, 1.0]:
					_box(Vector3(.078,.044,.018), Vector3(tip-.069, 0, side*.052), RUBBER)
			elif part == "xk1_trial_gun":
				_cylinder(Vector3(.49, 0, 0), Vector3(.71, 0, 0), .060, .059, _olive.lightened(.05))
			_cylinder(Vector3(tip-.002,0,0), Vector3(tip+.002,0,0), .019, .019, RUBBER)
		"heavy_transport_body", "m35_body", "zil157_body":
			_build_cargo_truck(team == 1, part == "heavy_transport_body")
		"scout_helicopter_body":
			_build_observation_airframe(team)
		"scout_helicopter_rotor":
			_cylinder(Vector3(0,-.09,0),Vector3(0,.025,0),.018,.018,STEEL,8)
			var blades : int = 2 if team == 0 else 3
			for i in range(blades):
				var angle : float = i * TAU / blades
				var center := Vector3(cos(angle),0,-sin(angle)) * .68
				_box(Vector3(1.35,.012,.064),center,STEEL,Vector3(0,angle,0))
		"support_tank_body":
			_tracks(1.96,1.03,5 if team == 1 else 6)
			_box(Vector3(1.93,.25,.85),Vector3(-.01,.39,0),_olive)
			_box(Vector3(.36,.15,.82),Vector3(.85,.42,0),_olive,Vector3(0,0,-.22))
			for s in [-1.0,1.0]:
				_box(Vector3(1.97,.042,.18),Vector3(.01,.37,s*.49),_dark)
				_box(Vector3(.42,.13,.19),Vector3(-.58,.50,s*.42),_olive.lightened(.09))
				_sphere(Vector3(.89,.51,s*.34),Vector3(.042,.042,.042),Color("b6aa80"))
			for i in range(5):
				_box(Vector3(.028,.033,.45),Vector3(-.83+i*.075,.531,0),STEEL)
		"support_tank_turret":
			if team == 0:
				_sphere(Vector3(-.05,.12,0),Vector3(.46,.185,.35),_olive)
				_cylinder(Vector3(-.16,.22,.16),Vector3(-.16,.36,.16),.102,.091,_dark)
				_box(Vector3(.14,.16,.56),Vector3(.30,.13,0),_olive,Vector3(0,0,-.15))
				for s in [-1.0,1.0]:
					_box(Vector3(.35,.13,.105),Vector3(-.18,.14,s*.30),_dark)
			else:
				_sphere(Vector3(-.05,.11,0),Vector3(.46,.20,.35),_olive)
			_cylinder(Vector3(-.13,.24,-.13),Vector3(-.13,.29,-.13),.10,.092,_dark)
			_cylinder(Vector3(-.30,.18,.17),Vector3(-.33,.55,.17),.006,.002,STEEL,6)
			var marking := Color("e1d8b2") if team == 0 else Color("9d5840")
			_box(Vector3(.20,.013,.075),Vector3(.04,.30 if team == 0 else .31,0),marking)
		"support_tank_gun":
			_cylinder(Vector3.ZERO,Vector3(.19,0,0),.091,.070,_dark)
			_cylinder(Vector3(.15,0,0),Vector3(.86,0,0),.048,.028,_olive)
			_cylinder(Vector3(.72,0,0),Vector3(.90,0,0),.046,.044,_dark)
		"m48a1_body":
			_tracks(1.94, 1.06, 6)
			_box(Vector3(1.77, 0.26, 0.89), Vector3(-0.02, 0.41, 0), _olive)
			_sphere(Vector3(0.74, 0.44, 0), Vector3(0.24, 0.16, 0.445), _olive)
			_box(Vector3(0.54, 0.055, 0.72), Vector3(-0.60, 0.57, 0), _dark)
			for x in [-0.79, -0.69, -0.59, -0.49]:
				_box(Vector3(0.033, 0.025, 0.60), Vector3(x, 0.61, 0), STEEL)
			for side in [-1.0, 1.0]:
				_box(Vector3(1.91, 0.025, 0.21), Vector3(-0.02, 0.46, side * 0.49), _olive)
				_box(Vector3(0.16, 0.12, 0.12), Vector3(0.88, 0.50, side * 0.32), _dark)
				_sphere(Vector3(0.94, 0.52, side * 0.32), Vector3(0.027, 0.027, 0.027), Color("c8c4a1"))
		"m48a1_turret":
			_cylinder(Vector3.ZERO, Vector3(0, 0.06, 0), 0.37, 0.35, _dark)
			_sphere(Vector3(-0.07, 0.14, 0), Vector3(0.49, 0.235, 0.405), _olive)
			_sphere(Vector3(0.36, 0.16, 0), Vector3(0.14, 0.16, 0.20), _olive)
			_cylinder(Vector3(-0.17, 0.32, 0.20), Vector3(-0.17, 0.44, 0.20), 0.12, 0.105, _dark)
			_sphere(Vector3(-0.17, 0.44, 0.20), Vector3(0.11, 0.045, 0.105), _olive)
			_cylinder(Vector3(-0.1, 0.42, 0.20), Vector3(0.22, 0.42, 0.20), 0.012, 0.009, STEEL)
			_cylinder(Vector3(-0.12, 0.34, -0.19), Vector3(-0.12, 0.36, -0.19), 0.092, 0.092, _dark)
			_cylinder(Vector3(-0.37, 0.26, -0.28), Vector3(-0.37, 0.76, -0.28), 0.006, 0.002, STEEL, 5)
			_box(Vector3(0.10, 0.10, 0.43), Vector3(-0.51, 0.12, 0), _dark)
		"m48a1_gun":
			_cylinder(Vector3.ZERO, Vector3(1.24, 0, 0), 0.035, 0.019, _olive)
			_cylinder(Vector3(0.64, 0, 0), Vector3(0.82, 0, 0), 0.052, 0.052, _olive)
			for x in [1.23, 1.33]:
				_box(Vector3(0.018, 0.082, 0.115), Vector3(x, 0, 0), STEEL)
			for side in [-1.0, 1.0]:
				_box(Vector3(0.11, 0.016, 0.025), Vector3(1.28, side * 0.033, 0), _olive)
		"m113_body":
			_build_m113_hull()
		"m113_weapon":
			_cylinder(Vector3(0.24, 0.64, 0), Vector3(0.24, 0.70, 0), 0.14, 0.14, _dark)
			_box(Vector3(0.17, 0.07, 0.055), Vector3(0.32, 0.77, 0), STEEL)
			_cylinder(Vector3(0.39, 0.79, 0), Vector3(0.64, 0.79, 0), 0.012, 0.007, STEEL, 8)
			_box(Vector3(0.08, 0.09, 0.06), Vector3(0.28, 0.74, 0.07), _dark)
		"m113_command":
			for side in [-1.0, 1.0]:
				_cylinder(Vector3(-0.49, 0.65, side * 0.27), Vector3(-0.49, 1.18, side * 0.27), 0.005, 0.002, STEEL, 5)
			_box(Vector3(0.40, 0.22, 0.48), Vector3(-0.24, 0.77, 0), _olive)
		"m151_body":
			_wheels([-.36, .36], .49, .105)
			_box(Vector3(1.0, .10, .45), Vector3(0, .22, 0), _olive)
			_box(Vector3(.35, .14, .45), Vector3(.30, .33, 0), _olive)
			_box(Vector3(.018, .18, .44), Vector3(.12, .48, 0), _dark, Vector3(0, 0, .1))
			_box(Vector3(.020, .125, .37), Vector3(.125, .49, 0), GLASS, Vector3(0, 0, .1))
			for side in [-1.0, 1.0]:
				_box(Vector3(.20, .15, .18), Vector3(-.14, .33, side * .13), _dark)
				_box(Vector3(.035, .24, .18), Vector3(-.24, .41, side * .13), _olive)
			_box(Vector3(.21, .24, .46), Vector3(-.39, .34, 0), _olive)
			_cylinder(Vector3(-.53, .37, 0), Vector3(-.59, .37, 0), .11, .11, RUBBER)
			_cylinder(Vector3(-.36, .37, .20), Vector3(-.36, .91, .20), .004, .001, STEEL, 5)
		"btr60_body":
			_build_btr60_hull()
		"btr60_turret":
			_cylinder(Vector3.ZERO, Vector3(0, .15, 0), .17, .105, _olive)
			_sphere(Vector3(.03, .075, 0), Vector3(.14, .08, .10), _olive)
		"btr60_gun":
			_cylinder(Vector3.ZERO, Vector3(.38, 0, 0), .016, .009, STEEL, 8)
			_cylinder(Vector3(0, -.025, .035), Vector3(.25, -.025, .035), .008, .005, STEEL, 8)
		"hawk_site_body", "s75_body":
			_build_launcher_carriage(team)
		"hawk_site_turret", "s75_turret":
			_cylinder(Vector3(0, -.11, 0), Vector3(0, .07, 0), .19, .15, _olive)
		"hawk_site_gun":
			for offset in [Vector3(0, .06, -.17), Vector3(0, .06, .17), Vector3(0, .26, 0)]:
				_box(Vector3(1.26, .055, .065), offset + Vector3(-.08, -.07, 0), _dark)
				_cylinder(offset + Vector3(-.75, 0, 0), offset + Vector3(.69, 0, 0), .068, .063, Color("ced2bd"))
				_cylinder(offset + Vector3(.69, 0, 0), offset + Vector3(.96, 0, 0), .063, .001, Color("c5cbb5"))
				_cylinder(offset + Vector3(.49, 0, 0), offset + Vector3(.52, 0, 0), .066, .066, Color("919b89"))
				_box(Vector3(.29, .018, .29), offset + Vector3(-.49, 0, 0), _olive)
				_box(Vector3(.25, .19, .018), offset + Vector3(-.51, 0, 0), _olive)
		"s75_gun":
			_box(Vector3(2.16, .075, .10), Vector3(.1, 0, 0), _olive)
			_cylinder(Vector3(-1.05, .14, 0), Vector3(-.34, .14, 0), .12, .085, Color("b4b3a0"))
			_cylinder(Vector3(-.34, .14, 0), Vector3(1.13, .14, 0), .085, .065, Color("b4b3a0"))
			_cylinder(Vector3(1.13, .14, 0), Vector3(1.31, .14, 0), .065, .001, Color("b4b3a0"))
			_cylinder(Vector3(-.54, .14, 0), Vector3(-.49, .14, 0), .097, .097, _olive)
			for angle in [0.0, PI*.5, PI, PI*1.5]:
				_box(Vector3(.45, .025, .46), Vector3(-.75, .14, 0), _dark, Vector3(angle, 0, 0))
				_box(Vector3(.30, .018, .28), Vector3(.22, .14, 0), _dark, Vector3(angle, 0, 0))
		"site_antenna":
			_cylinder(Vector3.ZERO, Vector3(0, .17, 0), .018, .015, STEEL)
			if team == 0:
				_sphere(Vector3(0, .25, 0), Vector3(.064, .15, .23), Color("8b9677"))
			else:
				_box(Vector3(.045, .27, .46), Vector3(0, .25, 0), _olive.lightened(.18), Vector3(0, 0, -.12))
		"ah1g_body":
			_sphere(Vector3(.15, .48, 0), Vector3(.64, .26, .13), _olive)
			_sphere(Vector3(.61, .49, 0), Vector3(.34, .20, .125), GLASS)
			_box(Vector3(.055, .37, .27), Vector3(.37, .49, 0), _olive, Vector3(0, 0, -.3))
			_sphere(Vector3(-.17, .72, 0), Vector3(.43, .11, .14), _olive)
			_cylinder(Vector3(-.52, .62, 0), Vector3(-.77, .62, 0), .105, .08, STEEL)
			_cylinder(Vector3(-.45, .49, 0), Vector3(-1.55, .61, 0), .11, .025, _olive)
			_box(Vector3(.23, .45, .025), Vector3(-1.48, .73, 0), _olive, Vector3(0, 0, -.2))
			_box(Vector3(.32, .025, .82), Vector3(-.16, .40, 0), _olive)
			_sphere(Vector3(.72, .28, 0), Vector3(.10, .075, .09), STEEL)
			_cylinder(Vector3(.72, .28, 0), Vector3(.94, .28, 0), .012, .008, STEEL, 8)
			for side in [-1.0, 1.0]:
				_cylinder(Vector3(-.32, .07, side*.19), Vector3(.56, .07, side*.19), .017, .017, STEEL, 8)
				_cylinder(Vector3(-.14, .08, side*.19), Vector3(-.14, .35, side*.12), .012, .012, STEEL, 8)
				_cylinder(Vector3(.39, .08, side*.19), Vector3(.39, .32, side*.12), .012, .012, STEEL, 8)
				_cylinder(Vector3(-.28, .31, side*.37), Vector3(.13, .31, side*.37), .07, .07, _dark)
				for angle in range(6):
					var end := Vector3(.132, .31+sin(angle*TAU/6)*.039, side*.37+cos(angle*TAU/6)*.039)
					_cylinder(end, end+Vector3(.004,0,0), .009, .009, STEEL.darkened(.45), 6)
		"mi4_body":
			_sphere(Vector3(.11, .49, 0), Vector3(.65, .41, .30), _olive)
			_sphere(Vector3(.47, .69, 0), Vector3(.33, .18, .25), GLASS)
			_sphere(Vector3(.60, .38, 0), Vector3(.25, .23, .25), _dark)
			_cylinder(Vector3(-.44, .56, 0), Vector3(-1.53, .65, 0), .17, .035, _olive)
			_box(Vector3(.30, .43, .035), Vector3(-1.48, .77, 0), _olive)
			_wheels([-.33,.38], .62, .075)
			for side in [-1.0,1.0]:
				_box(Vector3(.23,.27,.025), Vector3(-.16,.52,side*.30), _dark)
		"ah1g_rotor", "mi4_rotor":
			_cylinder(Vector3(0,-.10,0), Vector3(0,.02,0), .016, .016, STEEL, 8)
			_box(Vector3(3.10,.015,.075), Vector3.ZERO, STEEL)
			if part == "mi4_rotor":
				_box(Vector3(.075,.015,3.10), Vector3.ZERO, STEEL)
		"tail_rotor":
			_box(Vector3(.015,.42,.04), Vector3.ZERO, STEEL)
			_box(Vector3(.015,.04,.42), Vector3.ZERO, STEEL)
	_surface.index()
	var result : ArrayMesh = _surface.commit()
	_surface = null
	_meshes[key] = result
	return result


func _build_support_hull(model : String) -> void:
	if model == "bm21":
		_truck_wheels([-.89,-.50,.72],true)
		_box(Vector3(2.32,.12,.52),Vector3(0,.28,0),STEEL)
		_box(Vector3(1.22,.12,.81),Vector3(-.42,.50,0),_dark)
		_box(Vector3(.52,.43,.75),Vector3(.52,.58,0),_olive)
		_box(Vector3(.36,.20,.756),Vector3(.53,.73,0),GLASS)
		_box(Vector3(.54,.055,.78),Vector3(.51,.85,0),_olive)
		_box(Vector3(.39,.23,.65),Vector3(.95,.50,0),_olive)
		for n in 6:
			_box(Vector3(.016,.11,.033),Vector3(1.154,.51,-.17+n*.069),STEEL)
		return
	if model == "brdm2":
		_wheels([-.48,.46],.78,.18)
		var lower : Array[Vector3] = [Vector3(-.80,.28,.28),Vector3(.36,.23,.33),Vector3(.83,.29,.27)]
		var upper : Array[Vector3] = [Vector3(-.69,.49,.32),Vector3(.23,.57,.31),Vector3(.78,.35,.27)]
		_armour_shell(lower,upper,_olive)
		for side in [-1.0,1.0]:
			_box(Vector3(.19,.10,.21),Vector3(.25,.55,side*.16),GLASS,Vector3(0,0,-.18))
			_sphere(Vector3(.69,.39,side*.23),Vector3(.037,.034,.034),Color("c3bc95"))
			for support_x in [-.16,.06]:
				_cylinder(Vector3(support_x,.19,side*.28),Vector3(support_x,.19,side*.34),.075,.075,RUBBER,10)
		return
	var low : Array[Vector3] = [Vector3(-1.01,.24,.39),Vector3(.61,.23,.41),Vector3(1.03,.32,.38)]
	var top : Array[Vector3] = [Vector3(-.95,.57,.45),Vector3(.56,.58,.45),Vector3(1.01,.42,.37)]
	_trial_tracks(1.005,.51,5 if model == "t55" else 7)
	_armour_shell(low,top,_olive)
	for side in [-1.0,1.0]:
		_box(Vector3(2.01,.045,.20),Vector3(0,.45,side*.47),_dark)
		_sphere(Vector3(.84,.47,side*.34),Vector3(.052,.043,.043),Color("c4bf97"))
		if model == "t55":
			_cylinder(Vector3(-1.06,.40,side*.46),Vector3(-.59,.40,side*.46),.104,.104,_olive.lightened(.13))
	for i in 6:
		_box(Vector3(.031,.014,.48),Vector3(-.90+i*.072,.582,0),STEEL)


func _build_support_mount(model : String) -> void:
	match model:
		"t55":
			_sphere(Vector3(-.01,.08,0),Vector3(.45,.19,.35),_olive)
			_cylinder(Vector3(-.13,.23,.12),Vector3(-.13,.29,.12),.117,.104,_dark)
			_cylinder(Vector3(-.18,.23,-.21),Vector3(-.22,.57,-.23),.008,.002,STEEL,6)
		"m109a1":
			var lower : Array[Vector3] = [Vector3(-.54,.00,.39),Vector3(.28,.00,.39),Vector3(.42,.02,.28)]
			var top : Array[Vector3] = [Vector3(-.49,.41,.35),Vector3(.21,.41,.34),Vector3(.39,.27,.25)]
			_armour_shell(lower,top,_olive)
			_cylinder(Vector3(-.16,.40,.13),Vector3(-.16,.45,.13),.13,.12,_dark)
			_box(Vector3(.12,.12,.07),Vector3(.04,.44,-.18),GLASS)
		"bm21":
			_cylinder(Vector3(0,-.10,0),Vector3(0,.06,0),.26,.23,_dark)
			for side in [-1.0,1.0]:
				_box(Vector3(.33,.22,.046),Vector3(0,.13,side*.28),_olive)
		"m163", "zsu57":
			var width := .31 if model == "m163" else .61
			_box(Vector3(.52,.14,width),Vector3(-.05,.03,0),_dark)
			for side in [-1.0,1.0]:
				_box(Vector3(.48,.24,.048),Vector3(-.06,.17,side*width*.50),_olive)
			_box(Vector3(.052,.19,width),Vector3(-.29,.15,0),_olive)
			if model == "m163":
				_sphere(Vector3(-.13,.29,.19),Vector3(.026,.13,.13),Color("9c9e8a"))
		"brdm":
			_cylinder(Vector3(0,.00,0),Vector3(0,.16,0),.15,.10,_olive)


func _build_support_weapon(model : String) -> void:
	match model:
		"t55", "m109a1":
			var tip := 1.14 if model == "t55" else 1.36
			_cylinder(Vector3(-.06,0,0),Vector3(.22,0,0),.085,.07,_dark)
			_cylinder(Vector3(.13,0,0),Vector3(tip,0,0),.046,.027,_olive)
			var brake := tip-.14 if model == "t55" else tip-.20
			_cylinder(Vector3(brake,0,0),Vector3(brake+.13,0,0),.054,.053,STEEL)
			_cylinder(Vector3(tip-.002,0,0),Vector3(tip+.002,0,0),.018,.018,RUBBER)
		"bm21":
			_box(Vector3(1.28,.25,.54),Vector3(-.02,.08,0),_olive)
			for row in 4:
				for col in 10:
					var center := Vector3(.64,-.03+row*.065,-.245+col*.054)
					_cylinder(center,center+Vector3(.052,0,0),.028,.028,_dark,6)
					_cylinder(center+Vector3(.052,0,0),center+Vector3(.057,0,0),.018,.018,RUBBER,6)
		"zsu57":
			for side in [-1.0,1.0]:
				var offset := Vector3(0,0,side*.103)
				_cylinder(offset,offset+Vector3(.30,0,0),.063,.055,_dark)
				_cylinder(offset+Vector3(.21,0,0),offset+Vector3(1.01,0,0),.033,.022,STEEL)
		"m163":
			_cylinder(Vector3(-.08,0,0),Vector3(.15,0,0),.06,.058,_dark)
			for i in 6:
				var offset := Vector3(0,cos(i*TAU/6)*.035,sin(i*TAU/6)*.035)
				_cylinder(offset,offset+Vector3(.52,0,0),.012,.012,STEEL,6)
			_cylinder(Vector3(.40,0,0),Vector3(.44,0,0),.048,.048,STEEL)
		"brdm":
			_cylinder(Vector3.ZERO,Vector3(.34,0,0),.018,.012,STEEL,8)


func _build_m113_hull() -> void:
	var lower : Array[Vector3] = [Vector3(-.66,.245,.355), Vector3(.69,.30,.355)]
	var upper : Array[Vector3] = [Vector3(-.67,.655,.355), Vector3(.385,.655,.355)]
	_armour_shell(lower, upper, _olive)
	# The trim vane follows the slope of the front plate.
	var slope := Vector3(0, 0, -.855)
	_box(Vector3(.354,.017,.485), Vector3(.549,.483,0), _dark, slope)
	_box(Vector3(.334,.012,.467), Vector3(.560,.485,0), _olive.lightened(.06), slope)
	var track : Array[Vector2] = [
		Vector2(-.65,.265), Vector2(-.57,.329), Vector2(.558,.329), Vector2(.675,.258),
		Vector2(.651,.190), Vector2(.477,.047), Vector2(-.453,.047), Vector2(-.634,.189)
	]
	for side : float in [-1.0, 1.0]:
		_box(Vector3(1.19,.154,.038),Vector3(0,.248,side*.314),_dark)
		for i in track.size():
			var start := track[i]
			var end := track[(i + 1) % track.size()]
			var exterior := Vector3(start.y-end.y,end.x-start.x,0).normalized()
			var a := Vector3(start.x,start.y,side*.415)
			var b := Vector3(end.x,end.y,side*.415)
			var inset := Vector3(0,0,-side*.121)
			_armour_face(a,b,b+inset,a+inset,exterior,STEEL)
			_armour_face(a,b,b-exterior*.016,a-exterior*.016,Vector3.BACK*side,RUBBER)
		for i in 5:
			var hub := Vector3(-.448+i*.224,.161,side*.356)
			_cylinder(hub,hub+Vector3(0,0,side*.052),.111,.111,RUBBER,14)
			_cylinder(hub+Vector3(0,0,side*.052),hub+Vector3(0,0,side*.058),.090,.084,_olive,14)
			_cylinder(hub+Vector3(0,0,side*.058),hub+Vector3(0,0,side*.071),.035,.026,_dark,10)
		for x : float in [-.567, .582]:
			var hub := Vector3(x,.244,side*.339)
			_cylinder(hub,hub+Vector3(0,0,side*.074),.078,.078,_dark,12)
			_cylinder(hub+Vector3(0,0,side*.074),hub+Vector3(0,0,side*.080),.049,.042,_olive,10)
		_box(Vector3(1.28,.023,.123),Vector3(-.012,.338,side*.358),_olive)
		var lamp := Vector3(.405,.618,side*.276)
		_cylinder(lamp,lamp+Vector3(.036,0,0),.030,.030,_dark,10)
		_cylinder(lamp+Vector3(.036,0,0),lamp+Vector3(.038,0,0),.021,.021,Color("c2be9b"),10)
		for offset : float in [-.041,.041]:
			_cylinder(lamp+Vector3(.018,-.021,offset),lamp+Vector3(.014,.041,offset),.005,.005,_olive,6)
		_cylinder(lamp+Vector3(.014,.041,-.041),lamp+Vector3(.014,.041,.041),.005,.005,_olive,6)
	# Roof is asymmetric: driver on the left, louvred engine access on the right.
	_cylinder(Vector3(.269,.652,-.206),Vector3(.269,.673,-.206),.088,.083,_dark)
	_box(Vector3(.346,.012,.168),Vector3(.181,.660,.224),_dark)
	for i in 6:
		_box(Vector3(.025,.014,.152),Vector3(.037+i*.055,.670,.224),_olive)
	_box(Vector3(.497,.014,.460),Vector3(-.343,.662,0),_dark)
	_box(Vector3(.473,.012,.433),Vector3(-.343,.674,0),_olive.lightened(.03))
	_box(Vector3(.017,.354,.570),Vector3(-.674,.448,0),_dark)
	_box(Vector3(.016,.331,.545),Vector3(-.688,.449,0),_olive)
	_box(Vector3(.012,.252,.207),Vector3(-.698,.454,.101),_dark)
	_box(Vector3(.012,.230,.185),Vector3(-.708,.455,.101),_olive.lightened(.03))


func _build_btr60_hull() -> void:
	# A broad shoulder splits the sloping cabin sides from the narrower lower hull.
	var keel : Array[Vector3] = [Vector3(-.87,.283,.247),Vector3(-.55,.237,.253),Vector3(.34,.237,.253),Vector3(.69,.269,.238),Vector3(.860,.294,.196)]
	var shoulder : Array[Vector3] = [Vector3(-.963,.420,.321),Vector3(-.58,.437,.392),Vector3(.335,.437,.392),Vector3(.742,.438,.355),Vector3(1.026,.440,.270)]
	var deck : Array[Vector3] = [Vector3(-.918,.500,.256),Vector3(-.595,.544,.276),Vector3(.343,.585,.285),Vector3(.712,.476,.317),Vector3(1.017,.452,.262)]
	_armour_shell(keel, shoulder, _dark)
	_armour_shell(shoulder, deck, _olive)
	var bow_slope := Vector3(0,0,.72)
	_box(Vector3(.163,.018,.421),Vector3(.952,.359,0),_dark,bow_slope)
	_box(Vector3(.149,.010,.398),Vector3(.960,.355,0),_olive,bow_slope)
	for side : float in [-1.0, 1.0]:
		var outer := Vector3(0,0,side)
		for x : float in [-.687, -.276, .245, .661]:
			var hub := Vector3(x,.183,side*.344)
			_cylinder(hub-outer*.127+Vector3(-.043,.086,0),hub-outer*.019,.035,.037,STEEL,8)
			_cylinder(hub-outer*.027,hub+outer*.046,.168,.183,RUBBER,16)
			_cylinder(hub+outer*.046,hub+outer*.073,.183,.149,RUBBER,16)
			_cylinder(hub+outer*.073,hub+outer*.081,.104,.096,_olive,12)
			_cylinder(hub+outer*.081,hub+outer*.093,.053,.039,_dark,10)
			# Paired chevrons follow the crown of each tire.
			for i in 12:
				var angle := TAU*i/12.0
				for direction : float in [-1.0, 1.0]:
					var lug := hub + outer*.015
					var a := lug + Vector3(cos(angle)*.184,sin(angle)*.184,0)
					var b := lug + Vector3(cos(angle+.10)*.184,sin(angle+.10)*.184,0)
					var c := lug + Vector3(cos(angle-.04)*.182,sin(angle-.04)*.182,direction*.033)
					var d := lug + Vector3(cos(angle-.14)*.182,sin(angle-.14)*.182,direction*.033)
					_armour_face(a,b,c,d,Vector3(cos(angle),sin(angle),0),RUBBER.lightened(.035))
		_box(Vector3(.200,.018,.207),Vector3(.510,.546,side*.164),_dark,Vector3(0,0,-.291))
		_box(Vector3(.175,.012,.177),Vector3(.523,.553,side*.164),GLASS,Vector3(0,0,-.291))
		_box(Vector3(.025,.038,.185),Vector3(.420,.580,side*.164),_dark)
		_box(Vector3(.152,.016,.221),Vector3(.490,.593,side*.164),_olive.lightened(.06),Vector3(0,0,.04))
		var lamp := Vector3(.639,.530,side*.302)
		_cylinder(lamp,lamp+Vector3(.042,0,0),.034,.032,_dark,10)
		_cylinder(lamp+Vector3(.042,0,0),lamp+Vector3(.046,0,0),.023,.022,Color("c2be9b"),10)
		var hatch_tilt := Vector3(-side*.70,0,0)
		_box(Vector3(.263,.109,.012),Vector3(-.246,.503,side*.339),_dark,hatch_tilt)
		_box(Vector3(.238,.090,.012),Vector3(-.246,.507,side*.345),_olive,hatch_tilt)
		_box(Vector3(.058,.012,.014),Vector3(-.158,.513,side*.351),_dark)
		for x : float in [-.341,.043]:
			var rail := Vector3(x,.585,side*.280)
			_cylinder(rail,rail+Vector3(.157,0,0),.008,.008,_dark,6)
			for dx : float in [0.0,.157]:
				var post := rail+Vector3(dx,0,0)
				_cylinder(post,post+Vector3(0,-.043,side*.023),.007,.007,_dark,6)
		var grille := Vector3(-.692,.542,side*.143)
		_box(Vector3(.333,.011,.168),grille,_dark,Vector3(0,0,.125))
		for i in 5:
			var xoff := -.132+i*.066
			_box(Vector3(.027,.014,.153),grille+Vector3(xoff,.009+xoff*.125,0),_olive)


func _build_trial_era_hull(model : String) -> void:
	var prototype := model == "xk1_trial"
	var t34 := model == "t34_85"
	var half_length : float = 1.09 if prototype else .93
	var half_width : float = .53 if prototype else .47
	_trial_tracks(half_length, half_width, 5 if t34 else 6)
	var lower : Array[Vector3] = [Vector3(-half_length,.30,half_width*.78),Vector3(.40,.28,half_width*.83),Vector3(half_length-.04,.32,half_width*.78)]
	var upper : Array[Vector3] = [Vector3(-half_length+.09,.52,half_width*.86),Vector3(.39,.54,half_width*.9),Vector3(half_length+.04,.38,half_width*.78)]
	_armour_shell(lower, upper, _olive)
	for side in [-1.0, 1.0]:
		_box(Vector3(half_length*2,.027,.18), Vector3(0,.365,side*half_width*.95), _dark)
		if prototype:
			for i in range(5):
				_box(Vector3(.385,.18,.033), Vector3(-.85+i*.406,.307,side*(half_width+.006)), _olive.darkened(.09))
				_box(Vector3(.10,.016,.035), Vector3(-.85+i*.406,.38,side*(half_width+.015)), STEEL)
		elif t34:
			_cylinder(Vector3(-.88,.48,side*.436),Vector3(-.39,.48,side*.436),.09,.09,_dark)
			for x in [-.78,-.53]:
				_cylinder(Vector3(x,.48,side*.436),Vector3(x+.017,.48,side*.436),.093,.093,STEEL)
		else:
			for x in [-.69,-.34]:
				_box(Vector3(.28,.115,.16),Vector3(x,.44,side*.43),_olive.lightened(.08))
		var lamp := Vector3(half_length-.15,.439,side*.33)
		_sphere(lamp,Vector3(.051,.044,.043),_dark)
		_sphere(lamp+Vector3(.03,.004,0),Vector3(.028,.031,.03),Color("dad2a7"))
	for i in range(7):
		_box(Vector3(.026,.026,.46),Vector3(-half_length+.15+i*.052,.532,0),STEEL)
	_box(Vector3(.20,.04,.17), Vector3(.43,.523,-.18), _dark, Vector3(0,0,-.10))


func _trial_tracks(length : float, width : float, wheels : int) -> void:
	var outline : Array[Vector2] = [Vector2(-length,.25),Vector2(-length+.08,.34),Vector2(length-.08,.34),Vector2(length,.235),Vector2(length-.10,.13),Vector2(length-.25,.043),Vector2(-length+.21,.043),Vector2(-length+.07,.126)]
	var radius : float = .165 if wheels == 5 else .14
	for side in [-1.0,1.0]:
		var outer_z : float = side * (width+.027)
		var inner_z : float = side * (width-.15)
		for i in range(outline.size()):
			var a := outline[i]
			var b := outline[(i+1)%outline.size()]
			var outward := Vector3(-(b-a).y,(b-a).x,0).normalized()
			var p := Vector3(a.x,a.y,outer_z)
			var q := Vector3(b.x,b.y,outer_z)
			var inset := Vector3(0,0,inner_z-outer_z)
			_armour_face(p,q,q+inset,p+inset,outward,STEEL)
			_armour_face(p,q,q-outward*.023,p-outward*.023,Vector3.BACK*side,RUBBER)
			var links := maxi(1,roundi(a.distance_to(b)/.077))
			for j in range(links):
				var center := p.lerp(q,(j+.5)/links)+inset*.5+outward*.005
				_box(Vector3(.019,.013,absf(inset.z)),center,STEEL.lightened(.065),Vector3(0,0,(b-a).angle()))
		for i in range(wheels):
			var x := lerpf(-length+.25,length-.25,float(i)/(wheels-1))
			var axle := Vector3(x,.057+radius,outer_z-side*.012)
			_cylinder(axle-Vector3(0,0,side*.12),axle,radius,radius,RUBBER,16)
			var cap := axle+Vector3(0,0,side*.008)
			_cylinder(axle,cap,radius*.82,radius*.77,_olive,16)
			_cylinder(cap,cap+Vector3(0,0,side*.016),radius*.30,radius*.23,_dark)
			for n in range(6):
				var angle : float = float(n)*TAU/6
				var bolt := cap+Vector3(cos(angle),sin(angle),0)*radius*.51
				_cylinder(bolt,bolt+Vector3(0,0,side*.007),.010,.009,_dark,5)
		for x in [-length+.10,length-.10]:
			var axle := Vector3(x,.235,outer_z-side*.022)
			_cylinder(axle-Vector3(0,0,side*.08),axle,.081,.081,STEEL)
			_cylinder(axle,axle+Vector3(0,0,side*.011),.052,.043,_dark)


func _build_trial_era_turret(model : String) -> void:
	_cylinder(Vector3(0,-.04,0),Vector3(0,.04,0),.32,.33,_dark)
	if model == "xk1_trial":
		var lower : Array[Vector3] = [Vector3(-.68,.04,.30),Vector3(-.36,.015,.415),Vector3(.11,.02,.42),Vector3(.54,.077,.21)]
		var upper : Array[Vector3] = [Vector3(-.64,.24,.27),Vector3(-.37,.285,.345),Vector3(.10,.265,.34),Vector3(.44,.192,.20)]
		_armour_shell(lower,upper,_olive)
		_box(Vector3(.17,.15,.22),Vector3(.37,.14,0),_dark)
		_box(Vector3(.15,.085,.105),Vector3(.13,.29,.17),_dark)
		_box(Vector3(.013,.050,.079),Vector3(.209,.298,.17),GLASS.lightened(.30))
		_cylinder(Vector3(-.21,.26,-.13),Vector3(-.21,.305,-.13),.11,.105,_dark)
		for side in [-1.0,1.0]:
			var edge := Vector3(-.54,.145,side*.355)
			_box(Vector3(.245,.093,.076),edge,_dark)
			for strap in [-.075,.075]:
				_box(Vector3(.017,.102,.082),edge+Vector3(strap,0,0),STEEL)
			_cylinder(Vector3(-.04,.233,side*.368),Vector3(.077,.233,side*.368),.008,.008,STEEL,6)
		# Painted trial number 01 sits on the top plate, readable from the strategic camera.
		var paint := Color("eee6bf")
		for x in [-.55,-.42,-.32]:
			_box(Vector3(.024,.014,.14),Vector3(x,.292,.095),paint)
		for z in [.034,.155]:
			_box(Vector3(.126,.014,.022),Vector3(-.485,.292,z),paint)
	elif model == "m47":
		_sphere(Vector3(-.095,.145,0),Vector3(.51,.21,.345),_olive)
		_sphere(Vector3(-.38,.155,0),Vector3(.29,.115,.265),_olive)
		_sphere(Vector3(.32,.15,0),Vector3(.18,.145,.22),_dark)
		for side in [-1.0,1.0]:
			_sphere(Vector3(.13,.205,side*.315),Vector3(.084,.067,.07),_olive.lightened(.065))
		_cylinder(Vector3(-.16,.28,.11),Vector3(-.16,.375,.11),.112,.096,_dark)
	else:
		_cylinder(Vector3(-.07,.035,0),Vector3(-.075,.215,0),.38,.34,_olive,12)
		_sphere(Vector3(-.09,.22,0),Vector3(.42,.107,.32),_olive)
		_sphere(Vector3(.32,.15,0),Vector3(.18,.17,.22),_olive)
		_cylinder(Vector3(-.22,.27,.11),Vector3(-.22,.36,.11),.11,.101,_dark)
		for side in [-1.0,1.0]:
			_cylinder(Vector3(-.25,.17,side*.354),Vector3(.05,.17,side*.35),.012,.012,_dark,6)
	if model != "t34_85":
		_cylinder(Vector3(-.41,.22,-.22),Vector3(-.48,.64,-.24),.007,.002,STEEL,6)


# Each station is a cross-section along the hull: x, height and half-width.
func _armour_shell(lower : Array[Vector3], upper : Array[Vector3], paint : Color) -> void:
	var flip := Vector3(1,1,-1)
	for i in range(1, lower.size()):
		var a := lower[i-1]
		var b := lower[i]
		var c := upper[i]
		var d := upper[i-1]
		_armour_face(a,b,c,d,Vector3.BACK,paint)
		_armour_face(a*flip,b*flip,c*flip,d*flip,Vector3.FORWARD,paint)
		_armour_face(c,d,d*flip,c*flip,Vector3.UP,paint)
		_armour_face(a,b,b*flip,a*flip,Vector3.DOWN,paint)
	for i in [0,lower.size()-1]:
		var a := lower[i] as Vector3
		var b := upper[i] as Vector3
		_armour_face(a,b,b*flip,a*flip,Vector3.LEFT if i==0 else Vector3.RIGHT,paint)


func _armour_face(a : Vector3,b : Vector3,c : Vector3,d : Vector3, outward : Vector3, paint : Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	var vertices := [a,c,b,a,d,c]
	if normal.dot(outward) < 0:
		normal = -normal
		vertices = [a,b,c,a,c,d]
	var finish : float = TRANSPORT_FINISH.get(paint, TRANSPORT_PAINT) if _use_transport_finish else 0.0
	for point in vertices:
		_surface.set_color(paint)
		_surface.set_normal(normal)
		_surface.set_uv(Vector2(point.x,point.z))
		_surface.set_uv2(Vector2(finish, 0))
		_surface.add_vertex(point)


func _build_launcher_carriage(team : int) -> void:
	var body_length : float = 1.76 if team == 0 else 2.05
	_wheels([-.52,.51], .91, .205)
	_box(Vector3(body_length,.16,.72),Vector3(-.03,.35,0),_olive)
	_cylinder(Vector3(.08,.43,0),Vector3(.08,.63,0),.29,.21,_dark)
	for side in [-1.0,1.0]:
		_cylinder(Vector3(.63,.30,side*.29),Vector3(1.54,.24,0),.035,.034,STEEL,8)
		for axle in [-.52,.51]:
			_box(Vector3(.51,.046,.16),Vector3(axle,.448,side*.43),_olive)
	_box(Vector3(.44,.27,.28), Vector3(-.76,.51,-.27), _dark)
	_cylinder(Vector3(-.81,.56,-.42), Vector3(-.81,.67,-.42), .031,.027, STEEL, 8)


func _build_cargo_truck(zil : bool, troops : bool) -> void:
	var bed_back := -1.20 if troops else -1.03
	var bed_front := .075 if zil else .125
	var bed_length := bed_front - bed_back
	var bed_center := (bed_back + bed_front) * .5
	var rear_axle := bed_back + .32
	_box(Vector3(1.09 - bed_back,.075,.45), Vector3((1.09+bed_back)*.5,.259,0), STEEL)
	var rear_spacing := .408 if zil else .365
	_truck_wheels([rear_axle, rear_axle + rear_spacing, .815], zil)
	_truck_cab(zil)
	_box(Vector3(bed_length,.065,.68), Vector3(bed_center,.385,0), _dark)
	_box(Vector3(.035,.19,.68), Vector3(bed_back,.503,0), _olive)
	_box(Vector3(.034,.22,.67), Vector3(bed_front,.518,0), _olive)
	var canvas := Color("91886c") if zil else Color("788067")
	var canopy_rear := bed_back
	var canopy_front := bed_front
	if troops:
		if zil:
			canopy_front = bed_center
		else:
			canopy_rear = bed_center
	for side : float in [-1.0, 1.0]:
		for row in 3:
			_box(Vector3(bed_length,.054,.028), Vector3(bed_center,.444+row*.061,side*.331), _olive)
		for post in 4:
			var x := lerpf(bed_back+.04, bed_front-.04, post / 3.0)
			_box(Vector3(.025,.19,.019), Vector3(x,.501,side*.351), _dark)
		if troops:
			_box(Vector3(bed_length-.09,.033,.105), Vector3(bed_center,.480,side*.261), _dark)
			for x : float in [canopy_rear+.025,canopy_front-.025]:
				_box(Vector3(.018,.23,.018), Vector3(x,.686,side*.322), STEEL)
	var hem := .755 if troops else .562
	var cloth : Array[Vector2] = [Vector2(.347,hem),Vector2(.345,.802),Vector2(.288,.874),Vector2(.14,.897)]
	if zil:
		cloth = [Vector2(.348,hem),Vector2(.324,.779),Vector2(.20,.869),Vector2(.064,.894)]
	_truck_cover(canopy_rear, canopy_front, cloth, canvas, 2 if troops else 4, not troops)


func _truck_wheels(axles : Array, zil : bool) -> void:
	var radius := .181 if zil else .164
	for x : float in axles:
		for side : float in [-1.0,1.0]:
			var outer := side*.354
			var inner := side*(.224 if zil else .264)
			_cylinder(Vector3(x,radius,inner), Vector3(x,radius,outer), radius, radius, RUBBER, 16)
			_cylinder(Vector3(x,radius,outer), Vector3(x,radius,outer+side*.014), radius, radius*.84, RUBBER, 16)
			_cylinder(Vector3(x,radius,outer+side*.014), Vector3(x,radius,outer+side*.019), radius*.57,radius*.54,_dark,14)
			_cylinder(Vector3(x,radius,outer+side*.019), Vector3(x,radius,outer+side*.033), radius*.27,radius*.22,_olive,10)
			if not zil and x < 0.0:
				_cylinder(Vector3(x,radius,side*.165), Vector3(x,radius,side*.252), radius, radius, RUBBER, 14)


func _truck_cab(zil : bool) -> void:
	var rear := .12 if zil else .152
	var front := .535 if zil else .635
	var top_front := front-.038
	_armour_shell([Vector3(rear,.305,.272),Vector3(front,.305,.275)],
		[Vector3(rear-.012,.53,.295),Vector3(front,.53,.295)],_olive)
	_armour_shell([Vector3(rear-.012,.53,.295),Vector3(front,.53,.295)],
		[Vector3(rear+.01,.725,.278),Vector3(top_front,.725,.278)],_olive)
	for side : float in [-1.0,1.0]:
		_armour_face(Vector3(front+.004,.55,side*.013),Vector3(front+.004,.55,side*.265),
			Vector3(top_front+.014,.703,side*.244),Vector3(top_front+.014,.703,side*.013), Vector3.RIGHT, GLASS)
		_armour_face(Vector3(rear+.034,.551,side*.296),Vector3(front-.030,.551,side*.296),
			Vector3(top_front-.025,.697,side*.283),Vector3(rear+.036,.697,side*.283),Vector3(0,0,side),GLASS)
		_box(Vector3(.063,.013,.014), Vector3(rear+.077,.498,side*.298), _dark)
		_box(Vector3(.36,.027,.105), Vector3((rear+front)*.5,.288,side*.302), STEEL)
		_cylinder(Vector3(top_front,.63,side*.29),Vector3(top_front+.018,.735,side*.361),.007,.007,STEEL,6)
		_box(Vector3(.020,.054,.040),Vector3(top_front+.018,.749,side*.361),_dark)
		_box(Vector3(.27,.097,.108),Vector3(.025,.299,side*.251),_dark)
	var cab_roof : Array[Vector2] = [Vector2(.30,.721),Vector2(.295,.756),Vector2(.23,.783),Vector2(.112,.791)]
	if not zil:
		cab_roof = [Vector2(.306,.72),Vector2(.296,.756),Vector2(.22,.764)]
	_truck_cover(rear-.014,top_front+.021,cab_roof,_olive if zil else Color("767c62"))
	var hood : Array[Vector2] = [Vector2(.188,.323),Vector2(.187,.555),Vector2(.138,.59),Vector2(.077,.60)]
	if not zil:
		hood = [Vector2(.24,.332),Vector2(.240,.548),Vector2(.218,.564)]
	_truck_cover(front-.025,1.052,hood,_olive)
	_box(Vector3(.019,.214,.325 if zil else .362),Vector3(1.057,.427,0),RUBBER)
	for i in 9:
		var z := (i-4)*.036
		_box(Vector3(.014,.204,.013 if zil else .008),Vector3(1.073,.429,z),_olive)
	if not zil:
		for row in 4:
			_box(Vector3(.011,.010,.35),Vector3(1.08,.353+row*.049,0),_dark)
	_box(Vector3(.075,.061,.746),Vector3(1.095,.261,0),_dark)
	var fender : Array[Vector2] = [Vector2(.535,.282),Vector2(.588,.37),Vector2(.674,.422),Vector2(.812,.442),Vector2(.940,.421),Vector2(1.022,.395)]
	if not zil:
		fender = [Vector2(.554,.282),Vector2(.668,.433),Vector2(.931,.433),Vector2(1.029,.341)]
	for side : float in [-1.0,1.0]:
		for i in range(1,fender.size()):
			var a := Vector3(fender[i-1].x,fender[i-1].y,.364*side)
			var b := Vector3(fender[i].x,fender[i].y,.364*side)
			var inset := Vector3(0,0,-.163*side)
			_armour_face(a,b,b+inset,a+inset,Vector3.UP,_olive)
			_armour_face(a,b,b+Vector3.DOWN*.023,a+Vector3.DOWN*.023,Vector3(0,0,side),_dark)
		var lamp := Vector3(.968 if zil else 1.022,.489,side*(.232 if zil else .265))
		_cylinder(lamp-Vector3.RIGHT*.037,lamp+Vector3.RIGHT*.015,.051,.05,_dark,12)
		_cylinder(lamp+Vector3.RIGHT*.016,lamp+Vector3.RIGHT*.020,.037,.035,Color("c5c5ad"),12)
		if zil:
			for stripe in 3:
				_box(Vector3(.193,.010,.012),Vector3(.706,.448+stripe*.030,side*.19),_dark)
	if not zil:
		_cylinder(Vector3(front+.045,.339,.259),Vector3(front+.045,.83,.259),.017,.016,STEEL,8)


# Extrude a mirrored set of cross-sections. Canvas settles slightly between bows.
func _truck_cover(rear : float, front : float, profile : Array[Vector2], paint : Color, bows : int = 0, closed : bool = true) -> void:
	var strips := maxi(1,bows*2)
	for i in strips:
		var x0 := lerpf(rear,front,float(i)/strips)
		var x1 := lerpf(rear,front,float(i+1)/strips)
		var sag0 := .013 if bows > 0 and i % 2 == 1 else 0.0
		var sag1 := .013 if bows > 0 and (i+1) % 2 == 1 else 0.0
		for j in range(1,profile.size()):
			var p := profile[j-1]
			var q := profile[j]
			for side : float in [-1.0,1.0]:
				_armour_face(Vector3(x0,p.y-sag0,p.x*side),Vector3(x1,p.y-sag1,p.x*side),
					Vector3(x1,q.y-sag1,q.x*side),Vector3(x0,q.y-sag0,q.x*side),Vector3(0,1,side),paint)
			if closed and i == 0:
				for end_x : float in [rear,front]:
					_armour_face(Vector3(end_x,p.y,-p.x),Vector3(end_x,p.y,p.x),
						Vector3(end_x,q.y,q.x),Vector3(end_x,q.y,-q.x),Vector3.LEFT if end_x == rear else Vector3.RIGHT,paint)
		var top := profile[-1]
		_armour_face(Vector3(x0,top.y-sag0,-top.x),Vector3(x1,top.y-sag1,-top.x),
			Vector3(x1,top.y-sag1,top.x),Vector3(x0,top.y-sag0,top.x),Vector3.UP,paint)


func _build_observation_airframe(team : int) -> void:
	_sphere(Vector3(.15,.42,0),Vector3(.52,.29,.245),_olive)
	_sphere(Vector3(.41,.50,0),Vector3(.30,.22,.232),GLASS)
	_box(Vector3(.040,.38,.473),Vector3(.28,.49,0),_olive,Vector3(0,0,-.20))
	_cylinder(Vector3(.40,.519,.228),Vector3(.58,.49,.20),.008,.006,_olive,6)
	_cylinder(Vector3(.40,.519,-.228),Vector3(.58,.49,-.20),.008,.006,_olive,6)
	_sphere(Vector3(-.13,.64,0),Vector3(.26,.105,.155),_dark)
	_cylinder(Vector3(-.18,.48,0),Vector3(-1.12,.65,0),.10,.028,_olive)
	_box(Vector3(.17,.27,.023),Vector3(-1.07,.69,0),_olive,Vector3(0,0,-.26))
	_box(Vector3(.17,.027,.43),Vector3(-.88,.61,0),_olive)
	if team == 0:
		for side in [-1.0,1.0]:
			_cylinder(Vector3(-.40,.075,side*.24),Vector3(.51,.075,side*.24),.018,.018,STEEL,8)
			for x in [-.22,.32]:
				_cylinder(Vector3(x,.08,side*.23),Vector3(x,.27,side*.14),.013,.013,_olive,6)
	else:
		_wheels([-.21,.34],.40,.075)
		_box(Vector3(.23,.19,.025),Vector3(-.05,.44,.235),_dark)


func _tracks(length : float, width : float, wheels : int) -> void:
	for side in [-1.0, 1.0]:
		_box(Vector3(length, .25, .17), Vector3(0,.19,side*width*.43), RUBBER)
		_box(Vector3(length*.97,.035,.19), Vector3(0,.33,side*width*.43), _dark)
		for index in range(wheels):
			var x : float = lerpf(-length*.40,length*.40,float(index)/float(wheels-1))
			_cylinder(Vector3(x,.18,side*(width*.43+.08)), Vector3(x,.18,side*(width*.43+.095)), .115, .115, _olive)
			_cylinder(Vector3(x,.18,side*(width*.43+.095)), Vector3(x,.18,side*(width*.43+.10)), .043, .043, _dark)
		for index in range(16):
			_box(Vector3(.045,.014,.18), Vector3(-length*.46+index*length*.061,.058,side*width*.43), STEEL)


func _wheels(axles : Array, width : float, radius : float) -> void:
	for x in axles:
		for side in [-1.0,1.0]:
			_cylinder(Vector3(x,radius,side*(width*.5-.035)), Vector3(x,radius,side*(width*.5+.035)), radius, radius, RUBBER)
			_cylinder(Vector3(x,radius,side*(width*.5+.035)), Vector3(x,radius,side*(width*.5+.039)), radius*.52, radius*.52, _olive)


func _add_mesh(parent : Node3D, node_name : String, mesh : Mesh) -> MeshInstance3D:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SURFACE_SHADER
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = _material
	parent.add_child(node)
	return node


func _box(size_value : Vector3, position : Vector3, colour : Color, rotation : Vector3 = Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size_value
	_append(mesh, Transform3D(Basis.from_euler(rotation), position), colour)


func _cylinder(first : Vector3, last : Vector3, radius : float, top : float, colour : Color, sides : int = 12) -> void:
	var direction := last - first
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = top
	mesh.height = direction.length()
	mesh.radial_segments = sides
	mesh.rings = 1
	var y := direction.normalized()
	var axis := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < .9 else Vector3.RIGHT
	var x := y.cross(axis).normalized()
	_append(mesh, Transform3D(Basis(x,y,x.cross(y).normalized()), (first+last)*.5), colour)


func _sphere(position : Vector3, radii : Vector3, colour : Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1
	mesh.height = 2
	mesh.radial_segments = 16
	mesh.rings = 8
	_append(mesh, Transform3D(Basis.IDENTITY.scaled(radii), position), colour)


func _append(mesh : Mesh, transform : Transform3D, colour : Color) -> void:
	var arrays : Array = mesh.surface_get_arrays(0)
	var vertices : PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals : PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices : PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis := transform.basis.inverse().transposed()
	var finish : float = TRANSPORT_FINISH.get(colour, TRANSPORT_PAINT) if _use_transport_finish else 3.0
	for index in indices:
		var point : Vector3 = transform * vertices[index]
		_surface.set_color(colour)
		_surface.set_uv(Vector2(point.x, point.z))
		_surface.set_uv2(Vector2(finish, 0))
		_surface.set_normal((normal_basis * normals[index]).normalized())
		_surface.add_vertex(point)
