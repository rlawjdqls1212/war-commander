extends RefCounted

const Map = preload("res://scripts/panmunjom_map_data.gd")
const GameFonts = preload("res://scripts/game_fonts.gd")
var poplar : Node3D
var _fall : float = 0.0

func build(parent : Node3D, height : Callable, tree_mesh : Mesh) -> void:
	var blue := _material(Color("5d8190"))
	var roof := _material(Color("797f7b"))
	var dark := _material(Color("283932"))
	for building in Map.buildings():
		if building.building_kind != "jsa_hut": continue
		var point : Vector2 = building.pos
		var anchor := Vector3(point.x*0.1, height.call(point), point.y*0.1)
		_box(parent,Vector3(2.7,1.25,6.9),anchor+Vector3(0,0.625,0),blue)
		_box(parent,Vector3(3.15,0.22,7.4),anchor+Vector3(0,1.36,0),roof)
		for side in [-1.0,1.0]:
			for z in [-2.2,0.0,2.2]:
				_box(parent,Vector3(0.035,0.4,0.7),anchor+Vector3(side*1.37,0.82,z),dark)
		_box(parent,Vector3(0.68,1.05,0.04),anchor+Vector3(0,0.525,3.47),dark)
	poplar = Node3D.new()
	poplar.name = "PaulBunyanPoplar"
	var tree : Vector2 = Map.TREE
	poplar.position = Vector3(tree.x*0.1,height.call(tree),tree.y*0.1)
	parent.add_child(poplar)
	if tree_mesh != null:
		var bounds := tree_mesh.get_aabb()
		var size_factor : float = 7.6 / maxf(bounds.size.y, 0.01)
		var canopy := _mesh(poplar, tree_mesh, Vector3.ZERO, null)
		canopy.scale = Vector3(0.79, 1.0, 0.79) * size_factor
		canopy.position.y = -bounds.position.y * size_factor
		canopy.rotation.y = 0.52
	else:
		_build_basic_poplar()
	_sign(parent,Map.TREE+Vector2(-45,-40),"CP3 / POPLAR",height)
	_sign(parent,Vector2(850,650),"BRIDGE OF NO RETURN",height)
	_sign(parent,Map.EXTRACTION+Vector2(70,-50),"CAMP KITTY HAWK",height)
	_sign(parent,Vector2(1480,690),"JSA / 1976",height)


func _build_basic_poplar() -> void:
	var bark := _material(Color("716d54"))
	var leaves := _material(Color("496039"))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.24
	trunk.height = 5.1
	_mesh(poplar,trunk,Vector3(0,2.55,0),bark)
	for offset in [Vector3(0,5.7,0),Vector3(0.6,4.5,0.2),Vector3(-0.65,4.8,-0.2)]:
		var crown := SphereMesh.new()
		crown.radius = 1.15
		crown.height = 3.5
		crown.radial_segments = 12
		crown.rings = 8
		_mesh(poplar,crown,offset,leaves)

func update(status : Dictionary, delta : float) -> void:
	if poplar == null: return
	var removed : bool = bool(status.get("tree_removed",false)) or str(status.get("kind","")) not in ["","paul_bunyan"]
	_fall = move_toward(_fall,1.0 if removed else 0.0,delta*0.6)
	poplar.rotation.z = -smoothstep(0.0,1.0,_fall)*PI*0.48

func _sign(parent : Node3D, point : Vector2, text : String, height : Callable) -> void:
	var label := Label3D.new()
	label.font = GameFonts.regular()
	label.text = text
	label.font_size = 30
	label.pixel_size = 0.025
	label.outline_size = 7
	label.modulate = Color("e6dfbc")
	label.position = Vector3(point.x*0.1,height.call(point)+2.0,point.y*0.1)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	parent.add_child(label)

func _material(color : Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material

func _box(parent : Node3D, size : Vector3, point : Vector3, material : Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	_mesh(parent,box,point,material)

func _mesh(parent : Node3D, mesh : Mesh, point : Vector3, material : Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = point
	instance.material_override = material
	parent.add_child(instance)
	return instance
