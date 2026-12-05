extends Control

const GameLocale = preload("res://scripts/game_locale.gd")
const GameFonts = preload("res://scripts/game_fonts.gd")
const Terrain = preload("res://scripts/terrain_rules.gd")
const FrontlineOverlay = preload("res://scripts/frontline_overlay.gd")
const TargetingReticle = preload("res://scripts/targeting_reticle.gd")
const DeploymentOverlay = preload("res://scripts/deployment_overlay.gd")
const SupplyAlerts = preload("res://scripts/unit_supply_alerts.gd")
const TacticalMapCommands = preload("res://scripts/tactical_map_commands.gd")
const MissionObjectiveOverlay = preload("res://scripts/mission_objective_overlay.gd")
const StrategicModels = preload("res://scripts/strategic_models_3d.gd")

signal sector_selected(id : String)
signal order_issued(text : String)
signal order_cancelled(text : String)
signal selection_changed
signal support_requested(world_pos : Vector2)
signal tactical_order_requested(kind : String, world_pos : Vector2, append : bool)
signal unit_placement_requested(kind : String, world_pos : Vector2, facing : float, repeat : bool, count : int)
signal aircraft_sortie_requested(unit_id : int, world_pos : Vector2)
signal transport_boarding_requested(carrier_id : int)
signal group_selected(id : String)
signal campaign_move_requested(id : String)
signal division_deployment_requested(kind : String, sector_id : String)
signal division_deployment_changed(kind : String)
signal sector_formations_requested(sector_id : String)
signal engagement_requested(sector_id : String)

var sim
var campaign
var tactical : bool = false
var artillery_targeting : bool = false
var attack_targeting : bool = false
var command_mode : String = ""
var _repeat_movement_target : bool = false
var show_optics : bool = false
var _contacts : Dictionary = {}
var _supply_hitboxes : Array[Dictionary] = []
var _frontline_overlay = FrontlineOverlay.new()
var _targeting_reticle = TargetingReticle.new()
var _deployment = DeploymentOverlay.new()
var _terrain_atlas : Texture2D
var _minimap_order_point := Vector2.ZERO
var _minimap_order_until : float = -1.0

const BLUE : Color = Color("58c9d3")
const RED : Color = Color("ef7866")
const GOLD : Color = Color("dfbc76")
const WHITE : Color = Color("d8e3e4")
const MUTED : Color = Color("81959e")
const WORLD_SIZE : Vector2 = Vector2(2400, 1600)
const STRATEGY_SIZE : Vector2 = Vector2(1600, 1200)
const STRATEGY_PERSPECTIVE := 0.34
const JSA_DETAIL_IDS : Array[String] = ["jsa", "cp3", "bridge_no_return"]
const STRATEGY_PANEL : Color = Color("101b24")
const STRATEGY_INK : Color = Color("f3f1df")
const STRATEGY_ALLIED : Color = Color("71bbf2")
const STRATEGY_HOSTILE : Color = Color("ef8e80")
const STRATEGY_AMBER : Color = Color("e5bd6c")
const STRATEGY_MAP_TINT : Color = Color("9da8ad")
static var _strategy_mist : GradientTexture2D
static var _strategy_relief_mesh : ArrayMesh
static var _contested_bands : ImageTexture

var _font : Font
var _font_bold : Font
var _camera : Vector2 = WORLD_SIZE * 0.5
var _zoom : float = 1.0
var _drag_start : Vector2 = Vector2.ZERO
var _drag_current : Vector2 = Vector2.ZERO
var _dragging : bool = false
var _panning : bool = false
var _hovered_sector : String = ""
var _mouse : Vector2 = Vector2(-1, -1)
var _clock : float = 0.0
var _patches : Array = []
var _forests : Array = []
var _buildings : Array = []
var _contours : Array = []
var _last_size : Vector2 = Vector2.ZERO
var _river : PackedVector2Array = PackedVector2Array(Terrain.RIVER)
var _strategy_center := Vector2.ZERO
var _strategy_zoom : float = 1.0
var _strategy_initialized : bool = false
var _strategy_drag_group : String = ""
var division_placement : String = ""
var _strategy_drag_start = Vector2.ZERO
var _strategy_group_dragging : bool = false
var _strategy_terrain
var _local_inset_bounds := Rect2()
var _strategy_regions : Dictionary = {}
var _strategy_region_key : String = ""
var _strategy_road_graph : AStar2D
var _strategy_routes : Dictionary = {}
var _marker_layout_key : Array = []
var _marker_layout : Array[Dictionary] = []
var _marker_first_group : Dictionary = {}
var _strategic_models : StrategicModels
var _group_transits : Dictionary = {}
var _contact_layout_key : Array = []
var _contact_badges : Dictionary = {}



func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_exited.connect(func():
		_deployment.pointer_on_map = false
		_mouse = Vector2(-1, -1)
		_hovered_sector = ""
		queue_redraw())
	_font = GameFonts.regular()
	_font_bold = GameFonts.bold()
	if not tactical:
		_ensure_strategic_models()
	if tactical and sim != null:
		_terrain_atlas = preload("res://scripts/tactical_terrain_atlas.gd").texture(str(sim.terrain_profile))
	_ensure_strategy_terrain()
	queue_redraw()


func set_mode(is_tactical : bool) -> void:
	tactical = is_tactical
	if not tactical and is_node_ready():
		_ensure_strategic_models()
	if tactical and sim != null:
		_terrain_atlas = preload("res://scripts/tactical_terrain_atlas.gd").texture(str(sim.terrain_profile))
	cancel_targeting()
	_contacts.clear()
	_dragging = false
	_panning = false
	reset_camera()
	queue_redraw()


func _ensure_strategic_models() -> void:
	if _strategic_models == null:
		_strategic_models = StrategicModels.new()
		_strategic_models.name = "StrategicModels"
		add_child(_strategic_models)


func reset_camera() -> void:
	_zoom = 1.0
	_camera = WORLD_SIZE * 0.5
	_strategy_zoom = 1.0
	_strategy_center = _strategy_bounds().get_center()
	_strategy_initialized = true
	queue_redraw()


func focus_selection() -> void:
	if not tactical:
		if campaign != null:
			var group : Dictionary = campaign.get_selected_group()
			if not group.is_empty():
				_strategy_center = _project_strategy_point(_sector_point(campaign.get_sector(str(group.sector))))
				_strategy_zoom = maxf(_strategy_zoom,4.0 if JSA_DETAIL_IDS.has(str(group.sector)) else 1.35)
				_clamp_strategy_camera()
				queue_redraw()
		return
	if sim == null : return
	var selected = sim.get_selected()
	if selected.is_empty() : return
	var center : Vector2 = Vector2.ZERO
	for unit in selected : center += unit.pos
	_camera = center / float(selected.size())
	_zoom = maxf(_zoom, 1.8)
	_clamp_camera()
	queue_redraw()


func focus_objective(point : Vector2) -> void:
	if not tactical:
		return
	_camera = point
	_zoom = maxf(_zoom, 1.8)
	_clamp_camera()
	queue_redraw()


func focus_sector(id : String) -> void:
	if tactical or campaign == null: return
	var sector : Dictionary = campaign.get_sector(id)
	if sector.is_empty(): return
	_strategy_center = _project_strategy_point(_sector_point(sector))
	_strategy_zoom = maxf(_strategy_zoom, 4.0 if JSA_DETAIL_IDS.has(id) else 2.0)
	_strategy_initialized = true
	_clamp_strategy_camera()
	queue_redraw()


func reveal_selected_group() -> void:
	if tactical or campaign == null : return
	var group : Dictionary = campaign.get_selected_group()
	if group.is_empty() : return
	var point : Vector2 = _sector_point(campaign.get_sector(str(group.sector)))
	if not Rect2(Vector2(45, 45), size - Vector2(90, 90)).has_point(_sector_screen_point(campaign.get_sector(str(group.sector)))):
		_strategy_center = _project_strategy_point(point)
		_clamp_strategy_camera()
	queue_redraw()


func _process(delta : float) -> void:
	if not tactical:
		if not _group_transits.is_empty():
			for group_id in _group_transits.keys():
				var movement : Dictionary = _group_transits[group_id]
				movement.elapsed += delta
				if movement.elapsed >= movement.duration:
					_group_transits.erase(group_id)
			queue_redraw()
		if size != _last_size:
			_last_size = size
			queue_redraw()
		return
	_clock += delta
	if tactical and sim != null:
		for unit in sim.units:
			if unit.team == 1 and unit.alive and sim.is_unit_visible(unit):
				_contacts[unit.id] = {"pos" : unit.pos, "type" : unit.type, "time" : _clock}
		for id in _contacts.keys():
			if _clock - float(_contacts[id].time) > 12.0:
				_contacts.erase(id)
	if tactical and get_viewport().gui_get_focus_owner() == self:
		var direction : Vector2 = Vector2.ZERO
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			direction.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			direction.y += 1.0
		if Input.is_physical_key_pressed(KEY_A):
			direction.x -= 1.0
		if Input.is_physical_key_pressed(KEY_LEFT):
			direction.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			direction.x += 1.0
		if direction != Vector2.ZERO:
			_camera += direction.normalized() * delta * 460.0 / _zoom
			_clamp_camera()
	if size != _last_size:
		_last_size = size
	queue_redraw()


func _fit_scale() -> float:
	return maxf(0.05, minf((size.x - 40.0) / WORLD_SIZE.x, (size.y - 65.0) / WORLD_SIZE.y))


func _world_scale() -> float:
	return _fit_scale() * _zoom


func _world_to_screen(point : Vector2) -> Vector2:
	return (point - _camera) * _world_scale() + size * 0.5


func _screen_to_world(point : Vector2) -> Vector2:
	return (point - size * 0.5) / _world_scale() + _camera


func _strategy_scale() -> float:
	return minf(_strategy_axis_scale().x,_strategy_axis_scale().y)


func _strategy_axis_scale() -> Vector2:
	return Vector2(maxf(0.05,size.x/STRATEGY_SIZE.x),maxf(0.05,size.y/STRATEGY_SIZE.y))*_strategy_zoom


func _strategy_bounds() -> Rect2:
	return Rect2(Vector2.ZERO,STRATEGY_SIZE)


func _clamp_strategy_camera() -> void:
	var bounds : Rect2 = _strategy_bounds()
	var half : Vector2 = size / (2.0 * _strategy_axis_scale())
	_strategy_center.y = clampf(_strategy_center.y, minf(bounds.position.y + half.y, bounds.get_center().y), maxf(bounds.end.y - half.y, bounds.get_center().y))
	var far_y := maxf(_strategy_center.y - half.y, 0.0)
	var overscan := STRATEGY_SIZE.x * 0.5 * STRATEGY_PERSPECTIVE * far_y / ((1.0 - STRATEGY_PERSPECTIVE) * STRATEGY_SIZE.y)
	_strategy_center.x = clampf(_strategy_center.x, half.x - overscan, STRATEGY_SIZE.x - half.x + overscan)


# Project the flat cartography onto a tilted table. Picking uses the inverse
# homography, so a sector, its counter and the road overlay stay registered.
func _project_strategy_point(point : Vector2) -> Vector2:
	var depth := 1.0 - STRATEGY_PERSPECTIVE * point.y / STRATEGY_SIZE.y
	var middle := STRATEGY_SIZE.x * 0.5
	return Vector2(middle + (point.x - middle) / depth, point.y * (1.0 - STRATEGY_PERSPECTIVE) / depth)


func _project_strategy_path(path : PackedVector2Array) -> PackedVector2Array:
	var projected := PackedVector2Array()
	projected.resize(path.size())
	for i in path.size():
		projected[i] = _project_strategy_point(path[i])
	return projected


func _strategy_to_screen(point : Vector2) -> Vector2:
	if not _strategy_initialized:
		_strategy_center = STRATEGY_SIZE*0.5
		_strategy_initialized = true
	return (_project_strategy_point(point)-_strategy_center)*_strategy_axis_scale()+size*0.5


func _strategy_screen_to_map(point : Vector2) -> Vector2:
	var projected := (point-size*0.5)/_strategy_axis_scale()+_strategy_center
	var y := projected.y / (1.0 - STRATEGY_PERSPECTIVE + STRATEGY_PERSPECTIVE * projected.y / STRATEGY_SIZE.y)
	var depth := 1.0 - STRATEGY_PERSPECTIVE * y / STRATEGY_SIZE.y
	var middle := STRATEGY_SIZE.x * 0.5
	return Vector2(middle + (projected.x - middle) * depth, y)


func _sector_point(sector : Dictionary) -> Vector2:
	_ensure_strategy_terrain()
	if _strategy_terrain != null:
		var positions : Dictionary = _strategy_terrain.get_sector_positions()
		if positions.has(str(sector.get("id",""))): return Vector2(positions[str(sector.id)])
	var fallback : Dictionary = {"kaesong":Vector2(536,444),"kaesong_depot":Vector2(740,450),"northern_approach":Vector2(872,449),"jsa":Vector2(872,494),"cp3":Vector2(862,500),"bridge_no_return":Vector2(858,491),"camp_kitty_hawk":Vector2(990,569),"imjin":Vector2(1051,724),"munsan":Vector2(1172,827),"paju":Vector2(1159,1162)}
	return Vector2(fallback.get(str(sector.get("id","")),STRATEGY_SIZE*0.5))


func _ensure_strategy_terrain() -> void:
	if not tactical and _strategy_mist == null:
		_strategy_relief_mesh = _build_strategy_relief_mesh()
		var bands := Image.create_empty(512, 1, false, Image.FORMAT_RGBA8)
		for x in bands.get_width():
			var tint := Color("347fc5") if x % 8 < 4 else Color("c15252")
			bands.set_pixel(x, 0, tint)
		_contested_bands = ImageTexture.create_from_image(bands)
		var mist := Gradient.new()
		mist.offsets = PackedFloat32Array([0.0, 0.34, 0.68, 1.0])
		mist.colors = PackedColorArray([Color("0e1a2c52"), Color("5c7a8b22"), Color("6f899738"), Color("0e1a2c49")])
		_strategy_mist = GradientTexture2D.new()
		_strategy_mist.gradient = mist
		_strategy_mist.width = 64
		_strategy_mist.height = 64
		_strategy_mist.fill_from = Vector2(0.20, 0.0)
		_strategy_mist.fill_to = Vector2(0.80, 1.0)
	if _strategy_terrain != null: return
	var path : String = "res://scripts/panmunjom_strategic_terrain.gd"
	if ResourceLoader.exists(path):
		var source = load(path)
		if source != null: _strategy_terrain = source.new()


func _build_strategy_relief_mesh() -> ArrayMesh:
	const BANDS := 32
	const COLUMNS := 8
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in range(BANDS + 1):
		for col in range(COLUMNS + 1):
			var uv := Vector2(float(col) / COLUMNS, float(row) / BANDS)
			var p := _project_strategy_point(uv * STRATEGY_SIZE)
			vertices.append(Vector3(p.x, p.y, 0))
			uvs.append(uv)
			if row > 0 and col > 0:
				var first := (row - 1) * (COLUMNS + 1) + col - 1
				var next := first + COLUMNS + 1
				indices.append_array([first, first + 1, next, first + 1, next + 1, next])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _jsa_inset_rect() -> Rect2:
	var width : float = clampf(size.x*0.31,260.0,340.0)
	return Rect2(Vector2(14,size.y-width*0.69-33),Vector2(width,width*0.69))


func _jsa_inset_bounds() -> Rect2:
	if not _local_inset_bounds.has_area() and _strategy_terrain != null:
		var data : Dictionary = _strategy_terrain.get_map_data()
		_local_inset_bounds = data.get("inset_bounds", Rect2(825,465,98,74))
	return _local_inset_bounds if _local_inset_bounds.has_area() else Rect2(825,465,98,74)


func _show_jsa_inset() -> bool:
	return not tactical and _strategy_zoom <= 2.0 and size.x >= 540 and size.y >= 420


func _jsa_view() -> Rect2:
	var view := _jsa_inset_rect().grow(-12)
	view.position.y += 14
	view.size.y -= 14
	return view


func _sector_screen_point(sector : Dictionary) -> Vector2:
	var point : Vector2 = _sector_point(sector)
	if _show_jsa_inset() and JSA_DETAIL_IDS.has(str(sector.get("id",""))):
		var region := _jsa_view()
		var bounds : Rect2 = _jsa_inset_bounds()
		return region.position+(point-bounds.position)/bounds.size*region.size
	return _strategy_to_screen(point)


func _strategy_city_title(id : String) -> String:
	var ko : Dictionary = {"kaesong":"개성","kaesong_depot":"개성 외곽","northern_approach":"북측 접근로","jsa":"판문점","cp3":"제3초소","bridge_no_return":"돌아오지 않는 다리","camp_kitty_hawk":"캠프 키티호크","imjin":"임진강 접근로","munsan":"문산","paju":"파주"}
	var en : Dictionary = {"kaesong":"KAESONG","kaesong_depot":"SUPPLY SITES","northern_approach":"NORTH APPROACH","jsa":"PANMUNJOM","cp3":"CP3","bridge_no_return":"BRIDGE OF NO RETURN","camp_kitty_hawk":"CAMP KITTY HAWK","imjin":"IMJIN CROSSING","munsan":"MUNSAN","paju":"PAJU"}
	return str(en.get(id,id)) if GameLocale.get_locale()=="en" else str(ko.get(id,id))


func _strategy_label_rect(sector : Dictionary) -> Rect2:
	var id : String = str(sector.id)
	var text : String = _strategy_city_title(id)
	var income_width := _income_badge_width(sector)
	var width : float = _font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _strategy_label_size(id)).x + 15 + income_width
	var position : Vector2 = _sector_screen_point(sector)
	var offsets : Dictionary = {"kaesong":Vector2(-width*0.5,-28),"kaesong_depot":Vector2(13,-19),"northern_approach":Vector2(12,-43),"jsa":Vector2(11,-23),"cp3":Vector2(8,13),"bridge_no_return":Vector2(-width-8,-22),"camp_kitty_hawk":Vector2(13,-25),"imjin":Vector2(12,-24),"munsan":Vector2(-width-12,12),"paju":Vector2(-width-12,-27)}
	var rect := Rect2(position+Vector2(offsets.get(id,Vector2(12,-24))),Vector2(width,22))
	var frame := Rect2(Vector2(6,24),size-Vector2(12,58))
	if _show_jsa_inset() and JSA_DETAIL_IDS.has(id):
		frame=_jsa_inset_rect().grow(-6)
		frame.position.y+=22
		frame.size.y-=22
	rect.position=rect.position.clamp(frame.position,frame.end-rect.size)
	return rect


func _income_badge_width(sector : Dictionary) -> float:
	return 24 if int(sector.get("income", 0)) > 0 else 0


func _strategy_label_size(id : String) -> int:
	return 15 if id in ["kaesong", "jsa", "munsan", "paju"] else 12


func _region_polygons() -> Dictionary:
	var key : String = ""
	for sector in _sectors(): key += str(sector.id)+str(_sector_point(sector))
	if key == _strategy_region_key: return _strategy_regions
	_strategy_region_key = key
	_strategy_regions.clear()
	if _strategy_terrain != null and _strategy_terrain.has_method("get_regions"):
		var provided : Dictionary = _strategy_terrain.get_regions()
		if not provided.is_empty():
			_strategy_regions=provided
			return _strategy_regions
	for sector in _sectors():
		var center : Vector2 = _sector_point(sector)
		var polygon := PackedVector2Array([Vector2.ZERO,Vector2(STRATEGY_SIZE.x,0),STRATEGY_SIZE,Vector2(0,STRATEGY_SIZE.y)])
		for other in _sectors():
			if str(other.id)==str(sector.id): continue
			var second : Vector2 = _sector_point(other)
			polygon = _clip_strategy_region(polygon,(center+second)*0.5,second-center)
			if polygon.size()<3: break
		_strategy_regions[str(sector.id)] = polygon
	return _strategy_regions


func _clip_strategy_region(polygon : PackedVector2Array, midpoint : Vector2, normal : Vector2) -> PackedVector2Array:
	var clipped := PackedVector2Array()
	if polygon.is_empty(): return clipped
	var previous : Vector2 = polygon[-1]
	var old_distance : float = (previous-midpoint).dot(normal)
	for point in polygon:
		var distance : float = (point-midpoint).dot(normal)
		if (distance<=0)!=(old_distance<=0):
			clipped.append(previous.lerp(point,old_distance/(old_distance-distance)))
		if distance<=0: clipped.append(point)
		previous=point
		old_distance=distance
	return clipped


func _strategic_route(from : String, to : String) -> PackedVector2Array:
	var key : String = from+":"+to
	if _strategy_routes.has(key): return _strategy_routes[key]
	var result := PackedVector2Array()
	if _strategy_terrain == null: return result
	if _strategy_terrain.has_method("get_route"):
		result = PackedVector2Array(_strategy_terrain.get_route(from,to))
	else:
		if _strategy_road_graph == null: _build_strategic_road_graph()
		if _strategy_road_graph != null and _strategy_road_graph.get_point_count()>0:
			var first : int = _strategy_road_graph.get_closest_point(_sector_point(campaign.get_sector(from)))
			var last : int = _strategy_road_graph.get_closest_point(_sector_point(campaign.get_sector(to)))
			result = _strategy_road_graph.get_point_path(first,last)
	_strategy_routes[key] = result
	return result


func animate_group_move(group_id : String, origin_sector : String, destination_sector : String, steps : Array[String] = []) -> void:
	if tactical or origin_sector == destination_sector:
		return
	var origin : Dictionary = campaign.get_sector(origin_sector)
	var destination : Dictionary = campaign.get_sector(destination_sector)
	if origin.is_empty() or destination.is_empty():
		return
	var route := Curve2D.new()
	route.add_point(_sector_point(origin))
	var last_sector := origin_sector
	var stops := steps.duplicate()
	if stops.is_empty():
		stops.append(destination_sector)
	for stop in stops:
		for point in _strategic_route(last_sector, stop):
			if point.distance_squared_to(route.get_point_position(route.point_count - 1)) > 0.01:
				route.add_point(point)
		var endpoint := _sector_point(campaign.get_sector(stop))
		if endpoint.distance_squared_to(route.get_point_position(route.point_count - 1)) > 0.01:
			route.add_point(endpoint)
		last_sector = stop
	var length := route.get_baked_length()
	_group_transits[group_id] = {"route":route, "length":length, "elapsed":0.0, "duration":clampf(length / 360.0, 0.55, 1.1 * stops.size())}
	queue_redraw()


func _build_strategic_road_graph() -> void:
	_strategy_road_graph = AStar2D.new()
	var nodes : Dictionary = {}
	var data : Dictionary = _strategy_terrain.get_map_data()
	for road in data.get("roads",[]):
		var points : PackedVector2Array = PackedVector2Array(road.get("points",[])) if road is Dictionary else PackedVector2Array(road)
		var previous : int = -1
		for point in points:
			var key := Vector2i((point/12.0).round())
			if not nodes.has(key):
				var next : int = nodes.size()
				nodes[key]=next
				_strategy_road_graph.add_point(next,point)
			var current : int = int(nodes[key])
			if previous>=0 and current!=previous and not _strategy_road_graph.are_points_connected(previous,current): _strategy_road_graph.connect_points(previous,current)
			previous=current


func _sectors() -> Array:
	if campaign == null:
		return []
	if campaign.sectors is Dictionary:
		return campaign.sectors.values()
	return campaign.sectors


func _clamp_camera() -> void:
	var half : Vector2 = size / (2.0 * _world_scale())
	_camera.x = clampf(_camera.x, minf(half.x, WORLD_SIZE.x * 0.5), maxf(WORLD_SIZE.x - half.x, WORLD_SIZE.x * 0.5))
	_camera.y = clampf(_camera.y, minf(half.y, WORLD_SIZE.y * 0.5), maxf(WORLD_SIZE.y - half.y, WORLD_SIZE.y * 0.5))


func _gui_input(event : InputEvent) -> void:
	if not tactical:
		_strategy_input(event)
		return
	if event is InputEventMouseMotion:
		_mouse = event.position
		_deployment.pointer_on_map = true
		if _panning:
			_camera -= event.relative / _world_scale()
			_clamp_camera()
		if _dragging : _drag_current = event.position
		mouse_default_cursor_shape = Control.CURSOR_CROSS if artillery_targeting or attack_targeting or not command_mode.is_empty() else Control.CURSOR_ARROW
		if _minimap_frame_rect().has_point(event.position):
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _minimap_rect().has_point(event.position) else Control.CURSOR_ARROW
		return
	if not event is InputEventMouseButton : return
	var click : InputEventMouseButton = event
	_mouse = click.position
	_deployment.pointer_on_map = true
	grab_focus()
	if click.button_index == MOUSE_BUTTON_MIDDLE:
		_panning = click.pressed
		accept_event()
		return
	if click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var anchor : Vector2 = _screen_to_world(click.position)
		_zoom = clampf(_zoom * (1.16 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.16), 1.0, 4.5)
		_camera += anchor - _screen_to_world(click.position)
		_clamp_camera()
		accept_event()
		return
	if sim == null : return
	var right_press := click.button_index == MOUSE_BUTTON_RIGHT and click.pressed
	if right_press and (artillery_targeting or attack_targeting or not command_mode.is_empty()):
		var repeating := _repeat_movement_target
		cancel_targeting()
		if not repeating:
			order_cancelled.emit(GameLocale.text("목표 지정 취소"))
			accept_event()
			return
	var minimap_target := Vector2.INF
	if click.pressed and _minimap_frame_rect().has_point(click.position):
		var minimap := _minimap_rect()
		if minimap.has_point(click.position):
			var normalized : Vector2 = (click.position - minimap.position) / minimap.size
			if click.button_index == MOUSE_BUTTON_LEFT and (attack_targeting or command_mode in ["fast", "reverse"]):
				minimap_target = normalized * WORLD_SIZE
			elif click.button_index == MOUSE_BUTTON_LEFT:
				_camera = normalized * WORLD_SIZE
				_clamp_camera()
			elif right_press:
				_minimap_order_until = -1.0
				if _move_to(normalized * WORLD_SIZE, click.shift_pressed):
					_minimap_order_point = normalized
					_minimap_order_until = _clock + TacticalMapCommands.MINIMAP_FEEDBACK_TIME
		if not minimap_target.is_finite():
			accept_event()
			return
	var world : Vector2 = minimap_target if minimap_target.is_finite() else _screen_to_world(click.position).clamp(Vector2.ZERO, WORLD_SIZE)
	var aim_state : Dictionary = get_targeting_reticle_state(true) if click.pressed and not minimap_target.is_finite() else {}
	var aimed_point : Vector2 = world
	var enemy_under_reticle : bool = not aim_state.is_empty() and int(aim_state.get("target_id", -1)) >= 0 and not bool(aim_state.get("confirmed", false)) and not bool(aim_state.get("engaged", false))
	if enemy_under_reticle : aimed_point = aim_state.world_pos
	if right_press:
		var carrier : int = -1 if enemy_under_reticle else _deployment.boarding_target_at(sim, click.position, _project_targeting_point)
		if carrier >= 0:
			transport_boarding_requested.emit(carrier)
			accept_event()
			return
		if sim.deployment_phase and _deployment.refund_nearest(sim, click.position, _world_to_screen):
			order_cancelled.emit(GameLocale.text("배치 취소 · 포인트 환불"))
			selection_changed.emit()
		else :
			var enemy_id : int = int(aim_state.target_id) if enemy_under_reticle else int(_targeting_reticle._hovered_enemy(sim, click.position, _project_targeting_point).get("id", -1))
			if enemy_id >= 0 and sim.order_attack_unit(enemy_id, click.shift_pressed) > 0:
				_targeting_reticle.confirm(aim_state, _clock)
				order_issued.emit(GameLocale.text("적 접촉 지점으로 공격 이동"))
			else :
				_move_to(world, click.shift_pressed)
		accept_event()
	elif click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			if artillery_targeting:
				_targeting_reticle.confirm(aim_state, _clock)
				support_requested.emit(aimed_point)
				artillery_targeting = false
				accept_event()
				return
			if command_mode == "place_unit" or command_mode == "sortie":
				var kind : String = _deployment.kind
				var count : int = _deployment.count
				var aircraft_id : int = _deployment.aircraft_id
				cancel_targeting()
				var placement : Vector2 = _screen_to_world(click.position)
				if aircraft_id >= 0:
					aircraft_sortie_requested.emit(aircraft_id, placement)
				else:
					unit_placement_requested.emit(kind, placement, NAN, click.shift_pressed, count)
				accept_event()
				return
			if not command_mode.is_empty():
				if command_mode == "fire" : _targeting_reticle.confirm(aim_state, _clock)
				else : _targeting_reticle.clear()
				var requested_mode : String = command_mode
				_repeat_movement_target = click.shift_pressed and requested_mode in ["fast", "reverse"]
				if not _repeat_movement_target:
					command_mode = ""
				tactical_order_requested.emit(requested_mode, aimed_point, click.shift_pressed)
				accept_event()
				return
			if attack_targeting:
				sim.order_attack(aimed_point, click.shift_pressed)
				_targeting_reticle.confirm(aim_state, _clock)
				attack_targeting = click.shift_pressed
				_repeat_movement_target = attack_targeting
				order_issued.emit(GameLocale.text("공격 이동 명령 · 접촉 시 교전"))
				accept_event()
				return
			_drag_start = click.position
			_drag_current = click.position
			_dragging = true
		elif _dragging:
			_dragging = false
			if _drag_start.distance_to(click.position) > 7.0:
				var first : Vector2 = _screen_to_world(_drag_start)
				var last : Vector2 = _screen_to_world(click.position)
				sim.select_rect(Rect2(first, last - first).abs(), click.shift_pressed)
			else :
				sim.select_at(world, click.shift_pressed)
			selection_changed.emit()
		accept_event()


func _move_to(point : Vector2, append : bool = false) -> bool:
	_targeting_reticle.clear()
	var feedback : Dictionary = TacticalMapCommands.move(sim, point, append)
	if feedback.accepted:
		order_issued.emit(feedback.text)
	else:
		order_cancelled.emit(feedback.text)
	return feedback.accepted


func _get_tooltip(at_position : Vector2) -> String:
	if tactical and _minimap_rect().has_point(at_position) and not (artillery_targeting or attack_targeting or not command_mode.is_empty()):
		return GameLocale.text("좌클릭으로 화면 이동 · 우클릭으로 선택 부대 이동")
	if tactical:
		for label in _supply_hitboxes:
			if Rect2(label.rect).has_point(at_position):
				return SupplyAlerts.description(label.alerts)
	return tooltip_text


func begin_division_deployment(kind : String) -> void:
	var changed : bool = division_placement != kind
	division_placement = kind
	_strategy_drag_group = ""
	_strategy_group_dragging = false
	_update_strategy_hover(_mouse)
	grab_focus()
	queue_redraw()
	if changed:
		division_deployment_changed.emit(kind)


func _strategy_input(event : InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not division_placement.is_empty():
		begin_division_deployment("")
		order_issued.emit(GameLocale.text("사단 배치를 취소했습니다."))
		accept_event()
		return
	if event is InputEventKey and event.pressed and event.keycode in [KEY_HOME, KEY_F]:
		if event.keycode == KEY_HOME:
			reset_camera()
		else:
			focus_selection()
		accept_event()
		return
	if event is InputEventMouseMotion:
		_mouse = event.position
		if _panning:
			_strategy_center -= event.relative / _strategy_axis_scale()
			_clamp_strategy_camera()
		if not _strategy_drag_group.is_empty():
			_strategy_group_dragging = _strategy_drag_start.distance_to(event.position) > 7.0
		_update_strategy_hover(event.position)
		queue_redraw()
		return
	if not event is InputEventMouseButton or campaign == null : return
	var click : InputEventMouseButton = event
	grab_focus()
	if click.button_index == MOUSE_BUTTON_MIDDLE:
		_panning = click.pressed
		accept_event()
		return
	if click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if _show_jsa_inset() and _jsa_inset_rect().has_point(click.position) and click.button_index==MOUSE_BUTTON_WHEEL_UP:
			_strategy_center=_project_strategy_point(_jsa_inset_bounds().get_center())
			_strategy_zoom=4.0
			_clamp_strategy_camera()
			_update_strategy_hover(click.position)
			queue_redraw()
			accept_event()
			return
		var anchor : Vector2 = _strategy_screen_to_map(click.position)
		_strategy_zoom = clampf(_strategy_zoom * (1.16 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.16), 1.0, 8.0)
		_strategy_center += _project_strategy_point(anchor) - _project_strategy_point(_strategy_screen_to_map(click.position))
		_clamp_strategy_camera()
		_update_strategy_hover(click.position)
		queue_redraw()
		accept_event()
		return
	if click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
		if not division_placement.is_empty():
			begin_division_deployment("")
			order_issued.emit(GameLocale.text("사단 배치를 취소했습니다."))
			accept_event()
			return
		var sector_id : String = _deployment_sector_at(click.position)
		if not sector_id.is_empty():
			sector_selected.emit(sector_id)
			if campaign.can_move_group(campaign.selected_group, sector_id) : campaign_move_requested.emit(sector_id)
			elif campaign.is_sector_contested(sector_id): engagement_requested.emit(sector_id)
			elif campaign.can_attack(sector_id) : order_issued.emit(GameLocale.text("지도 아래 금색 버튼을 눌러 임무를 시작하십시오."))
		accept_event()
		return
	if click.button_index != MOUSE_BUTTON_LEFT : return
	if click.pressed:
		if not division_placement.is_empty():
			division_deployment_requested.emit(division_placement, _deployment_sector_at(click.position))
			accept_event()
			return
		var contact := _engagement_at(click.position)
		if not contact.is_empty():
			engagement_requested.emit(contact)
			accept_event()
			return
		var markers : Array[Dictionary] = _visible_group_markers()
		for marker in markers:
			if marker.get("stack_rect", Rect2()).has_point(click.position):
				sector_formations_requested.emit(str(marker.group.sector))
				accept_event()
				return
		for marker in markers:
			if marker.rect.has_point(click.position):
				if int(marker.group.team) == 0:
					_strategy_drag_group = str(marker.group.id)
					_strategy_drag_start = click.position
					_strategy_group_dragging = false
					group_selected.emit(_strategy_drag_group)
				elif campaign.is_sector_contested(str(marker.group.sector)):
					engagement_requested.emit(str(marker.group.sector))
				else : sector_formations_requested.emit(str(marker.group.sector))
				accept_event()
				return
		var sector_id : String = _sector_under_mouse(click.position)
		if not sector_id.is_empty():
			sector_selected.emit(sector_id)
			if click.double_click:
				focus_sector(sector_id)
	else :
		if _strategy_group_dragging:
			var destination : String = _deployment_sector_at(click.position)
			if not destination.is_empty() and campaign.can_move_group(_strategy_drag_group, destination):
				sector_selected.emit(destination)
				campaign_move_requested.emit(destination)
		_strategy_drag_group = ""
		_strategy_group_dragging = false
	queue_redraw()
	accept_event()


func _deployment_sector_at(point : Vector2) -> String:
	var contact := _engagement_at(point)
	if not contact.is_empty(): return contact
	var markers := _visible_group_markers()
	for marker in markers:
		if marker.get("stack_rect", Rect2()).has_point(point):
			return str(marker.group.sector)
	for marker in markers:
		if marker.rect.has_point(point):
			return str(marker.group.sector)
	return _sector_under_mouse(point)


func _update_strategy_hover(point : Vector2) -> void:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		_hovered_sector = ""
		tooltip_text = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		return
	_hovered_sector = _sector_under_mouse(point) if division_placement.is_empty() else _deployment_sector_at(point)
	_update_strategy_tooltip(point)


func _update_strategy_tooltip(point : Vector2) -> void:
	tooltip_text = ""
	if not division_placement.is_empty():
		var eligible : bool = campaign.can_recruit_group(division_placement, _hovered_sector)
		mouse_default_cursor_shape = Control.CURSOR_CROSS if eligible else Control.CURSOR_FORBIDDEN
		if _hovered_sector.is_empty():
			tooltip_text = GameLocale.text("사단을 배치할 지역을 클릭하세요. 우클릭 또는 Esc로 취소합니다.")
		else:
			var status := GameLocale.text("배치 가능" if eligible else "배치 불가")
			tooltip_text = "%s · %s" % [_strategy_city_title(_hovered_sector), status]
		return
	var contact := _engagement_at(point)
	if not contact.is_empty():
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = _strategy_city_title(contact) + " · " + GameLocale.text("전투 참가 편성")
		return
	for marker in _visible_group_markers():
		if marker.get("stack_rect", Rect2()).has_point(point):
			tooltip_text = GameLocale.text("수량 표식을 누르면 지역의 모든 편성을 볼 수 있습니다.")
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			return
		if marker.rect.has_point(point):
			var group : Dictionary = marker.group
			tooltip_text = GameLocale.text("%s\n%s · 행동력 %d / %d · %d개 부대") % [group.name, campaign.get_sector(group.sector).name, group.action_points, group.get("max_action_points", 5), campaign.group_strength(group)]
			if marker.get("stack_size", 1) > 1:
				tooltip_text += "\n" + GameLocale.text("수량 표식을 누르면 지역의 모든 편성을 볼 수 있습니다.")
			tooltip_text = GameLocale.text(tooltip_text)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			return
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _hovered_sector.is_empty() else Control.CURSOR_ARROW
	if not _hovered_sector.is_empty():
		var sector : Dictionary = campaign.get_sector(_hovered_sector)
		var side := GameLocale.text("교전 지역" if campaign.is_sector_contested(_hovered_sector) else "연합군 통제" if int(sector.owner) == 0 else "북한군 통제" if int(sector.owner) == 1 else "공동 관리")
		tooltip_text = "%s · %s\n%s" % [_strategy_city_title(_hovered_sector), side, GameLocale.text("정치 수입 +%d PP / 일") % int(sector.income)]


func _sector_under_mouse(point : Vector2) -> String:
	var frame := Rect2(Vector2.ZERO, size)
	if not frame.has_point(point):
		return ""
	var show_inset := _show_jsa_inset()
	var local := show_inset and _jsa_inset_rect().has_point(point)
	if show_inset and not local and point.distance_to(_strategy_to_screen(_sector_point(campaign.get_sector("jsa")))) <= 10:
		return "jsa"
	var visible_sectors : Array[Dictionary] = []
	var closest : String = ""
	var distance : float = 24.0 * 24.0
	for sector in _sectors():
		var id : String = str(sector.id)
		if local != (show_inset and JSA_DETAIL_IDS.has(id)):
			continue
		var anchor : Vector2 = _sector_screen_point(sector)
		if not frame.has_point(anchor):
			continue
		visible_sectors.append(sector)
		var squared : float = point.distance_squared_to(anchor)
		if squared < distance:
			distance = squared
			closest = id
	if not closest.is_empty():
		return closest
	for sector in visible_sectors:
		if _shows_sector_name(str(sector.id)) and _strategy_label_rect(sector).has_point(point):
			return str(sector.id)
	var map_point : Vector2 = _strategy_screen_to_map(point)
	if local:
		var view := _jsa_view()
		if not view.has_point(point): return ""
		var bounds := _jsa_inset_bounds()
		map_point = bounds.position + (point - view.position) / view.size * bounds.size
	for id in _region_polygons():
		if local and id not in JSA_DETAIL_IDS: continue
		if Geometry2D.is_point_in_polygon(map_point, _strategy_regions[id]):
			return str(id)
	return ""


func get_sector_screen_rect(id : String) -> Rect2:
	var sector : Dictionary = campaign.get_sector(id) if campaign!=null else {}
	if sector.is_empty():return Rect2()
	return Rect2(_sector_screen_point(sector)-Vector2(12,12),Vector2(24,24))


func get_group_screen_rect(id : String) -> Rect2:
	for marker in _visible_group_markers():
		if str(marker.group.id) == id : return marker.rect
	return Rect2()


func get_strategy_map_metrics() -> Dictionary:
	_ensure_strategy_terrain()
	var texture : Texture2D = _strategy_terrain.get_texture() if _strategy_terrain != null else null
	var terrain_rect := Rect2(_strategy_to_screen(Vector2.ZERO), Vector2.ZERO)
	for point in [Vector2(STRATEGY_SIZE.x, 0), STRATEGY_SIZE, Vector2(0, STRATEGY_SIZE.y)]:
		terrain_rect = terrain_rect.expand(_strategy_to_screen(point))
	var frame := Rect2(Vector2.ZERO,size)
	var visible : Rect2 = terrain_rect.intersection(frame)
	var markers : Array[Dictionary] = []
	for marker in _group_markers():
		markers.append({"id":str(marker.group.id),"sector":str(marker.group.sector),"team":int(marker.group.team),"rect":marker.rect,"screen_anchor":marker.anchor,"map_anchor":_sector_point(campaign.get_sector(str(marker.group.sector)))})
	var positions : Dictionary = {}
	for sector in _sectors():positions[str(sector.id)]=_sector_point(sector)
	return {"terrain_ready":texture!=null,"terrain_extent":STRATEGY_SIZE,"terrain_screen_rect":terrain_rect,"terrain_coverage":visible.get_area()/maxf(1.0,frame.get_area()),"marker_count":markers.size(),"sector_count":_sectors().size(),"markers":markers,"sector_positions":positions,"zoom":_strategy_zoom,"inset_visible":_show_jsa_inset(),"inset_rect":_jsa_inset_rect() if _show_jsa_inset() else Rect2(),"inset_bounds":_jsa_inset_bounds(),"projection_scale":_strategy_axis_scale()}


func get_strategy_targets() -> Dictionary:
	var moves : Array[String] = []
	var attacks : Array[String] = []
	if campaign != null:
		for sector in _sectors():
			var id : String = str(sector.id)
			if campaign.can_move_group(campaign.selected_group, id) : moves.append(id)
			if campaign.can_attack(id) : attacks.append(id)
	return {"move" : moves, "attack" : attacks}


func _build_terrain() -> void:
	var rng : RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 19760821
	for index in range(110):
		var center : Vector2 = Vector2(rng.randf_range(20, 2380), rng.randf_range(20, 1580))
		var polygon : PackedVector2Array = PackedVector2Array()
		var radius : float = rng.randf_range(45, 150)
		for corner in range(7):
			var angle : float = float(corner) / 7.0 * TAU
			polygon.append(center + Vector2(cos(angle), sin(angle)) * radius * rng.randf_range(0.65, 1.3))
		_patches.append({"polygon" : polygon, "color" : Color.from_hsv(rng.randf_range(0.21, 0.28), rng.randf_range(0.15, 0.32), rng.randf_range(0.2, 0.3))})
	for forest in Terrain.FORESTS:
		var center : Vector2 = forest.pos
		var trees : Array = []
		for index in range(95):
			var angle : float = rng.randf() * TAU
			var radius : float = sqrt(rng.randf()) * float(forest.radius) * 0.93
			trees.append({"pos" : center + Vector2(cos(angle), sin(angle)) * radius, "radius" : rng.randf_range(7, 17), "shade" : rng.randf_range(0.0, 0.04)})
		_forests.append(trees)
	for center in [Vector2(705, 540), Vector2(1340, 910), Vector2(1780, 1240), Vector2(1920, 480), Vector2(400, 1180)]:
		for row in range(4):
			for col in range(6):
				if rng.randf() < 0.25:
					continue
				_buildings.append(Rect2(center + Vector2(col * 27 - 65, row * 31 - 40) + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4)), Vector2(rng.randf_range(12, 20), rng.randf_range(14, 24))))
	for index in range(18):
		var center : Vector2 = Vector2(rng.randf_range(30, 900), rng.randf_range(0, 780))
		var rings : Array = []
		for ring in range(4):
			var points : PackedVector2Array = PackedVector2Array()
			for step in range(45):
				var angle : float = float(step) / 44.0 * TAU
				var radius : float = 20.0 + ring * 18.0 + sin(angle * 3.0 + index) * 7.0
				points.append(center + Vector2(cos(angle) * radius * 1.5, sin(angle) * radius * 0.7))
			rings.append(points)
		_contours.append(rings)


func _draw() -> void:
	if _font == null or size.x < 20.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("0b1821"))
	if tactical:
		_draw_tactical()
	else :
		_draw_strategy()
	_draw_map_frame()


func _draw_strategy() -> void:
	_ensure_strategy_terrain()
	var texture : Texture2D = _strategy_terrain.get_texture() if _strategy_terrain != null else null
	draw_rect(Rect2(Vector2.ZERO, size), Color("25353d"))
	draw_set_transform(_strategy_to_screen(Vector2.ZERO), 0.0, _strategy_axis_scale())
	if texture != null:
		draw_mesh(_strategy_relief_mesh, texture, Transform2D.IDENTITY, STRATEGY_MAP_TINT)
		draw_mesh(_strategy_relief_mesh, _strategy_mist)
	var placing : bool = not division_placement.is_empty()
	var eligible_sectors : Array[String] = []
	var sectors : Array = _sectors()
	var regions : Dictionary = _region_polygons()
	var contacts : Array = campaign.contested_sectors()
	for sector in sectors:
		var id : String = str(sector.id)
		var eligible : bool = placing and campaign.can_recruit_group(division_placement, id)
		if eligible:
			eligible_sectors.append(id)
		var polygon : PackedVector2Array = regions.get(id, PackedVector2Array())
		if polygon.size() < 3:
			continue
		var selected : bool = not placing and id == str(campaign.selected_sector)
		var hovered : bool = id == _hovered_sector
		var color : Color = _strategy_owner_color(int(sector.owner))
		var fill_color := Color("226eae") if int(sector.owner) == 0 else Color("a4353e") if int(sector.owner) == 1 else Color("afa282")
		var fill_alpha : float = 0.55 if selected else 0.48 if hovered else 0.36
		var edge_alpha : float = 0.96 if selected else 0.76
		if eligible:
			color = STRATEGY_AMBER
			fill_color = STRATEGY_AMBER
			fill_alpha = 0.42 if hovered else 0.31
			edge_alpha = 0.96 if hovered else 0.74
		var outline := _project_strategy_path(polygon)
		if id in contacts:
			_draw_contested_fill(outline, _strategy_axis_scale())
		else:
			draw_colored_polygon(outline, Color(fill_color, fill_alpha))
		outline.append(outline[0])
		var edge_width : float = 2.4 if selected or eligible else 1.35
		if selected or eligible:
			draw_polyline(outline, Color(STRATEGY_PANEL, edge_alpha), (edge_width + 2.0) / _strategy_scale(), true)
		draw_polyline(outline, Color(STRATEGY_INK if selected else color, edge_alpha), edge_width / _strategy_scale(), true)
	for x in range(160, int(STRATEGY_SIZE.x), 160):
		draw_line(_project_strategy_point(Vector2(x, 0)), _project_strategy_point(Vector2(x, STRATEGY_SIZE.y)), Color(STRATEGY_INK, 0.12), -1)
	for y in range(150, int(STRATEGY_SIZE.y), 150):
		draw_line(_project_strategy_point(Vector2(0, y)), _project_strategy_point(Vector2(STRATEGY_SIZE.x, y)), Color(STRATEGY_INK, 0.12), -1)
	if _strategy_terrain != null:
		for road in _strategy_terrain.get_roads():
			var points : PackedVector2Array = road.points
			if points.size() > 1 and road.kind == "primary":
				points = _project_strategy_path(points)
				draw_polyline(points, Color("2c3439c0"), 3.0 / _strategy_scale(), true)
				draw_polyline(points, Color("dfca9fc9"), 1.3 / _strategy_scale(), true)
	draw_set_transform(Vector2.ZERO)
	_draw_geography_names()
	if not placing:
		_draw_strategy_order_route()
	if _show_jsa_inset():
		_draw_jsa_inset(texture)
	for sector in sectors:
		_draw_sector(sector, placing, str(sector.id) in eligible_sectors)
	_draw_battlegroups()
	if not placing:
		_draw_engagement_badges()
	_draw_north(Vector2(size.x-27,38), STRATEGY_INK)
	var scale_point := _strategy_screen_to_map(size - Vector2(22, 24))
	var scale_width : float = _strategy_to_screen(scale_point).x - _strategy_to_screen(scale_point - Vector2(120, 0)).x
	draw_line(Vector2(size.x-scale_width-22,size.y-24),Vector2(size.x-22,size.y-24),Color(STRATEGY_INK,0.86),2.0,true)
	_label(Vector2(size.x-scale_width-22,size.y-30),"~4 km",10,STRATEGY_INK)
	_label(Vector2(size.x-53,18),"%d%%"%roundi(_strategy_zoom*100),10,STRATEGY_INK)
	if _strategy_group_dragging:
		var current : Dictionary = campaign.get_group(_strategy_drag_group)
		if not current.is_empty():
			var marker : Rect2 = get_group_screen_rect(str(current.id))
			draw_dashed_line(marker.get_center(),_mouse,STRATEGY_AMBER,2.0,8.0,true)
	_label(Vector2(12,size.y-10),"Mapzen / USGS elevation  |  © OpenStreetMap contributors (ODbL)",9,Color(STRATEGY_INK,0.75))


func _draw_geography_names() -> void:
	var english := GameLocale.get_locale() == "en"
	var labels := [
		[Vector2(560, 220), "NORTH KOREA" if english else "북 한", 29],
		[Vector2(1285, 735), "SOUTH KOREA" if english else "대 한 민 국", 26],
		[Vector2(910, 786), "IMJIN RIVER" if english else "임 진 강", 14]
	]
	for entry in labels:
		var point := _strategy_to_screen(entry[0])
		var caption : String = entry[1]
		var font_size : int = entry[2]
		var width := _font_bold.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(_font_bold, point - Vector2(width * 0.5, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(STRATEGY_INK, 0.56))


func _strategy_owner_color(owner : int) -> Color:
	return STRATEGY_ALLIED if owner == 0 else STRATEGY_HOSTILE if owner == 1 else STRATEGY_INK


func _draw_contested_fill(polygon : PackedVector2Array, axis : Vector2) -> void:
	var low := INF
	var high := -INF
	var uvs := PackedVector2Array()
	for point in polygon:
		var diagonal := point.dot(axis)
		uvs.append(Vector2(diagonal, 0.5))
		low = minf(low, diagonal)
		high = maxf(high, diagonal)
	# The strip contains 64 blue/red pairs. Keep the bands legible as the board zooms.
	var width := maxf(64.0 * 23.0, high - low)
	for index in uvs.size():
		uvs[index].x = (uvs[index].x - low) / width
	draw_polygon(polygon, PackedColorArray([Color(1, 1, 1, 0.67)]), uvs, _contested_bands)


func _engagement_layout() -> Dictionary:
	var ids : Array = campaign.contested_sectors()
	var key := [size, _strategy_zoom, _strategy_center, GameLocale.get_locale(), ids]
	if key == _contact_layout_key: return _contact_badges
	_contact_layout_key = key
	_contact_badges = {}
	var occupied : Array[Rect2] = []
	var inset := _show_jsa_inset()
	for candidate in _sectors():
		if inset and JSA_DETAIL_IDS.has(str(candidate.id)): continue
		if _shows_sector_name(str(candidate.id)): occupied.append(_strategy_label_rect(candidate))
	var width := maxf(94, _font_bold.get_string_size(GameLocale.text("교전 지역"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 55)
	var extent := Vector2(width, 25)
	var frame := Rect2(Vector2(4, 4), size - Vector2(8, 28))
	for id in ids:
		var anchor := _strategy_to_screen(_sector_point(campaign.get_sector(id)))
		if not frame.has_point(anchor): continue
		var region := PackedVector2Array()
		for point in _region_polygons()[id]:
			region.append(_strategy_to_screen(point))
		var badge := Rect2(anchor - extent * 0.5, extent)
		var best := INF
		for offset in [Vector2(0,-46), Vector2(0,46), Vector2(-width*0.72,-38), Vector2(width*0.72,-38), Vector2(0,-78), Vector2(0,78), Vector2(width,32), Vector2(-width,32)]:
			var option := Rect2((anchor + offset - extent * 0.5).clamp(frame.position, frame.end - extent),extent)
			var cost : float = option.get_center().distance_squared_to(anchor)
			if inset and option.intersects(_jsa_inset_rect()): cost += 300000
			for other in occupied:
				if option.grow(3).intersects(other):
					cost += 10000 + option.grow(3).intersection(other).get_area() * 20.0
			var pad := option.grow(7)
			var area := PackedVector2Array([pad.position,Vector2(pad.end.x,pad.position.y), pad.end, Vector2(pad.position.x,pad.end.y)])
			if not Geometry2D.intersect_polygons(area,region).is_empty(): cost += 80000
			if cost < best:
				best = cost
				badge = option
		_contact_badges[id] = badge
		occupied.append(badge)
	return _contact_badges


func get_engagement_screen_rect(sector_id : String) -> Rect2:
	return _engagement_layout().get(sector_id, Rect2())


func _engagement_at(point : Vector2) -> String:
	for id in _engagement_layout():
		if _contact_badges[id].has_point(point):
			return str(id)
	if _show_jsa_inset() and _jsa_inset_rect().has_point(point):
		for id in JSA_DETAIL_IDS:
			if campaign.is_sector_contested(id) and _inset_force_rect(id).grow(2).has_point(point):
				return id
	return ""


func _draw_engagement_badges() -> void:
	for id in _engagement_layout():
		var box : Rect2 = _contact_badges[id]
		var anchor := _strategy_to_screen(_sector_point(campaign.get_sector(id)))
		var end := anchor.clamp(box.position, box.end)
		draw_line(anchor, end, STRATEGY_PANEL, 3, true)
		draw_line(anchor, end, STRATEGY_INK, 1, true)
		draw_circle(anchor, 4, STRATEGY_PANEL)
		draw_arc(anchor, 4, 0, PI, 8, STRATEGY_HOSTILE, 2, true)
		draw_arc(anchor, 4, PI, TAU, 8, STRATEGY_ALLIED, 2, true)
		draw_rect(box, STRATEGY_PANEL)
		draw_rect(box, STRATEGY_INK if box.has_point(_mouse) else Color("8c989d"), false, 1.0)
		var tab := Vector2(22, box.size.y - 2)
		draw_rect(Rect2(box.position + Vector2.ONE,tab), Color("316b9c"))
		draw_rect(Rect2(Vector2(box.end.x - tab.x - 1, box.position.y + 1),tab), Color("994a4b"))
		var baseline := box.position + Vector2(1, 17.5)
		draw_string(_font_bold, baseline, str(campaign.groups_in_sector(id, 0).size()), HORIZONTAL_ALIGNMENT_CENTER, tab.x, 14, Color.WHITE)
		draw_string(_font_bold, Vector2(box.end.x - tab.x - 1, baseline.y), str(campaign.groups_in_sector(id, 1).size()), HORIZONTAL_ALIGNMENT_CENTER, tab.x, 14, Color.WHITE)
		draw_string(_font_bold, baseline + Vector2(tab.x, 0), GameLocale.text("교전 지역"), HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 2 * (tab.x + 1), 13, STRATEGY_INK)


func _inset_force_rect(id : String) -> Rect2:
	var position := _sector_screen_point(campaign.get_sector(id))
	var view := _jsa_view()
	var box := Vector2(29, 14)
	var offset : Vector2 = {"cp3":Vector2(4,39), "bridge_no_return":Vector2(-35,-10), "jsa":Vector2(12,7)}[id]
	return Rect2((position + offset).clamp(view.position, view.end - box), box)


func _draw_strategy_order_route() -> void:
	var group : Dictionary = campaign.get_selected_group() if campaign != null else {}
	if group.is_empty():
		return
	var targets : Dictionary = get_strategy_targets()
	var destination : String = _hovered_sector if not _hovered_sector.is_empty() else str(campaign.selected_sector)
	if destination not in targets.move and destination not in targets.attack:
		return
	var route : PackedVector2Array = _strategic_route(str(group.sector), destination)
	if route.size() < 2:
		return
	var visible := PackedVector2Array()
	for point in route:
		visible.append(_strategy_to_screen(point))
	var color : Color = STRATEGY_HOSTILE if destination in targets.attack else STRATEGY_ALLIED
	draw_polyline(visible, Color(STRATEGY_PANEL, 0.9), 5.0, true)
	draw_polyline(visible, color, 2.4, true)
	draw_circle(visible[-1], 4.0, color)


func _draw_jsa_inset(texture : Texture2D) -> void:
	var rect : Rect2 = _jsa_inset_rect()
	var bounds : Rect2 = _jsa_inset_bounds()
	var corners := PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y), bounds.position])
	for i in corners.size():
		corners[i] = _strategy_to_screen(corners[i])
	draw_polyline(corners, Color(STRATEGY_INK, 0.65), 1.1, true)
	var corner := corners[3]
	var leader := PackedVector2Array([corner, Vector2(corner.x - 10, corner.y + 10), rect.position + Vector2(rect.size.x,0)])
	draw_polyline(leader, Color(STRATEGY_INK, 0.42), 1.0, true)
	draw_rect(rect.grow(3), Color(STRATEGY_PANEL, 0.8))
	draw_rect(rect, STRATEGY_PANEL)
	var view := _jsa_view()
	if texture != null:
		var source := Rect2(bounds.position/STRATEGY_SIZE*texture.get_size(),bounds.size/STRATEGY_SIZE*texture.get_size())
		draw_texture_rect_region(texture, view, source, STRATEGY_MAP_TINT.darkened(0.25))
		var mist_source := Rect2(bounds.position / STRATEGY_SIZE * _strategy_mist.get_size(), bounds.size / STRATEGY_SIZE * _strategy_mist.get_size())
		draw_texture_rect_region(_strategy_mist, view, mist_source)
	var inset_scale := view.size / bounds.size
	var clip := PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)])
	for id in JSA_DETAIL_IDS:
		var color := _strategy_owner_color(int(campaign.get_sector(id).owner))
		for polygon in Geometry2D.intersect_polygons(_strategy_regions.get(id, PackedVector2Array()), clip):
			var mapped := PackedVector2Array()
			for point in polygon:
				mapped.append(view.position + (point - bounds.position) * inset_scale)
			if campaign.is_sector_contested(id):
				_draw_contested_fill(mapped, Vector2.ONE)
			else:
				draw_colored_polygon(mapped, Color(color, 0.12))
			mapped.append(mapped[0])
			draw_polyline(mapped, Color(color, 0.5), 1.1, true)
	if _strategy_terrain != null:
		for road in _strategy_terrain.get_roads():
			for section in Geometry2D.intersect_polyline_with_polygon(road.points, clip):
				var path := PackedVector2Array()
				for point in section:
					path.append(view.position + (point - bounds.position) * inset_scale)
				draw_polyline(path, STRATEGY_PANEL, 4.0, true)
				draw_polyline(path, Color("d7c394"), 1.6, true)
	draw_rect(rect, Color("71858d"), false, 1.0)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 23)), STRATEGY_PANEL)
	var title : String = "JSA / LOCAL DEPLOYMENT" if GameLocale.get_locale()=="en" else "JSA / 현지 병력 배치"
	_label(rect.position + Vector2(9, 16), title, 11, STRATEGY_INK)
	var main : Vector2 = _strategy_to_screen(_sector_point(campaign.get_sector("jsa")))
	var mission_here : bool = not campaign.campaign_over and str(campaign.get_current_mission().sector) in JSA_DETAIL_IDS
	var ink := STRATEGY_AMBER if mission_here else STRATEGY_INK
	draw_circle(main, 6.0, STRATEGY_PANEL)
	draw_arc(main, 9.0, 0, TAU, 24, ink, 2.0, true)
	_label(main + Vector2(11, 4), "JSA", 11, ink)


func _draw_sector(sector : Dictionary, placing : bool, eligible : bool) -> void:
	var id : String = str(sector.id)
	var position : Vector2 = _sector_screen_point(sector)
	if not Rect2(Vector2.ZERO, size).has_point(position):
		return
	var selected : bool = not placing and str(campaign.selected_sector) == id
	var hovered : bool = _hovered_sector == id
	var color : Color = _strategy_owner_color(int(sector.owner))
	var objective : bool = not campaign.campaign_over and str(campaign.get_current_mission().sector) == id
	var status_color : Color = Color.TRANSPARENT
	if placing and (eligible or hovered):
		status_color = STRATEGY_AMBER if eligible else STRATEGY_HOSTILE
		_draw_deployment_marker(position, status_color, eligible, hovered)
	else:
		if not placing and objective:
			var diamond := PackedVector2Array([position + Vector2.UP * 12, position + Vector2.RIGHT * 12, position + Vector2.DOWN * 12, position + Vector2.LEFT * 12, position + Vector2.UP * 12])
			draw_polyline(diamond, STRATEGY_PANEL, 4.0, true)
			draw_polyline(diamond, STRATEGY_AMBER, 2.0, true)
		if selected or hovered:
			status_color = STRATEGY_INK
			draw_arc(position, 8.5, 0, TAU, 24, STRATEGY_PANEL, 3.5, true)
			draw_arc(position, 8.5, 0, TAU, 24, status_color, 1.6, true)
		draw_circle(position, 4.2, STRATEGY_PANEL)
		draw_circle(position, 2.5, color)
	if not _shows_sector_name(id):
		return
	var rect : Rect2 = _strategy_label_rect(sector)
	var emphasized : bool = status_color.a > 0.0
	draw_rect(rect, Color(STRATEGY_PANEL, 0.96 if emphasized else 0.85))
	draw_rect(Rect2(rect.position, Vector2(3, rect.size.y)), STRATEGY_AMBER if objective else color)
	if emphasized:
		draw_rect(rect, Color(status_color, 0.84), false, 1.0)
	var text_color : Color = status_color if emphasized else STRATEGY_INK
	var income_width := _income_badge_width(sector)
	draw_string(_font_bold, rect.position + Vector2(8, 16), _strategy_city_title(id), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 10 - income_width, _strategy_label_size(id), text_color)
	if income_width > 0:
		var badge := Rect2(Vector2(rect.end.x - income_width, rect.position.y), Vector2(income_width, rect.size.y))
		draw_rect(badge, Color(color, 0.24))
		draw_string(_font_bold, badge.position + Vector2(0, 16), "+%d" % int(sector.income), HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 12, STRATEGY_INK)
	if _show_jsa_inset() and id in JSA_DETAIL_IDS:
		var blue : int = campaign.groups_in_sector(id, 0).size()
		var red : int = campaign.groups_in_sector(id, 1).size()
		if blue + red > 0:
			var counts := _inset_force_rect(id)
			draw_line(position, position.clamp(counts.position, counts.end), STRATEGY_INK, 1, true)
			draw_rect(counts.grow(1), STRATEGY_PANEL)
			for team in [0, 1]:
				var chip := Rect2(counts.position + Vector2(team * counts.size.x * 0.5, 0), Vector2(counts.size.x * 0.5, counts.size.y))
				var count := blue if team == 0 else red
				draw_rect(chip, (Color("316b9c") if team == 0 else Color("994a4b")) if count > 0 else STRATEGY_PANEL)
				draw_string(_font_bold, chip.position + Vector2(0, 11), str(count), HORIZONTAL_ALIGNMENT_CENTER, chip.size.x, 11, STRATEGY_INK if count > 0 else MUTED)


func _shows_sector_name(id : String) -> bool:
	var selected := division_placement.is_empty() and str(campaign.selected_sector) == id
	return id not in ["cp3", "bridge_no_return"] or _show_jsa_inset() or _strategy_zoom >= 4.0 or id == _hovered_sector or selected


func _draw_deployment_marker(position : Vector2, color : Color, eligible : bool, hovered : bool) -> void:
	var extent : float = 12.0 if hovered else 10.0
	var bounds := Rect2(position - Vector2.ONE * extent, Vector2.ONE * extent * 2.0)
	draw_rect(bounds, Color(STRATEGY_PANEL, 0.95))
	draw_rect(bounds, color, false, 2.0 if hovered else 1.4)
	var arm : Vector2 = Vector2(4, 0) if eligible else Vector2(3, 3)
	var cross : Vector2 = arm.orthogonal()
	draw_line(position - arm, position + arm, color, 1.8, true)
	draw_line(position - cross, position + cross, color, 1.8, true)


func _draw_tactical() -> void:
	var scale : float = _world_scale()
	var mission_markers := MissionObjectiveOverlay.markers(sim.get_mission_status() if sim != null else {})
	draw_set_transform(_world_to_screen(Vector2.ZERO), 0.0, Vector2.ONE * scale)
	if _terrain_atlas != null:
		draw_texture_rect(_terrain_atlas, Rect2(Vector2.ZERO,WORLD_SIZE), false)
	else:
		_draw_legacy_tactical_ground(scale)
	if sim != null:
		_frontline_overlay.sync(sim.get_frontline_state())
		_frontline_overlay.draw_territory(self, Rect2(Vector2.ZERO, WORLD_SIZE))
		_frontline_overlay.draw_frontline(self, func (point : Vector2) -> Vector2 : return point, 1.55 / scale, ["tactical", scale])
	if sim != null:
		if show_optics:
			for source in sim.get_visibility_sources():
				draw_arc(source.pos, float(source.radius), 0, TAU, 64, Color(BLUE, 0.14), 1.0 / scale, true)
		for unit in sim.units:
			if unit.alive and unit.get("selected", false) and unit.team == 0:
				if unit.has("queued_orders"):
					TacticalMapCommands.draw_queued_route(self, unit, func(p : Vector2) -> Vector2: return p, BLUE, 1.0 / scale, sim.selected_ids.size() == 1)
				var weapon_range : float = float(unit.get("range", 0))
				if sim.get_selected().size() <= 3 and weapon_range > 0:
					draw_arc(unit.pos, weapon_range, 0, TAU, 64, Color(BLUE, 0.16), 1.0 / scale, true)
				if unit.pos.distance_to(unit.target) > 20.0:
					var previous : Vector2 = unit.pos
					var waypoints : PackedVector2Array = unit.get("path", PackedVector2Array())
					if waypoints.is_empty():
						waypoints.append(unit.target)
					for waypoint in waypoints:
						draw_dashed_line(previous, waypoint, Color(GOLD if unit.get("order", "") == "attack" else BLUE, 0.5), 1.2 / scale, 10.0 / scale, true)
						previous = waypoint
					draw_arc(unit.target, 7.0 / scale, 0, TAU, 20, Color(BLUE, 0.8), 1.0 / scale, true)
		_draw_effects()
		for smoke in sim.smokes:
			var smoke_pos : Vector2 = smoke.pos
			var smoke_radius : float = float(smoke.get("radius", 90))
			draw_circle(smoke_pos, smoke_radius, Color(0.53, 0.57, 0.55, 0.42))
			draw_arc(smoke_pos, smoke_radius, 0, TAU, 40, Color(0.75, 0.78, 0.72, 0.45), 1.5 / scale, true)

	var outside : Color = Color("0c1a23")
	draw_rect(Rect2(Vector2(-10000, -10000), Vector2(10000, 21600)), outside)
	draw_rect(Rect2(Vector2(2400, -10000), Vector2(10000, 21600)), outside)
	draw_rect(Rect2(Vector2(0, -10000), Vector2(2400, 10000)), outside)
	draw_rect(Rect2(Vector2(0, 1600), Vector2(2400, 10000)), outside)
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("7c8d79"), false, 1.0 / scale)
	draw_set_transform(Vector2.ZERO)
	if sim != null:
		if _zoom < 1.55:
			_deployment.draw_sector_map(self, sim, _world_to_screen, [_camera,_zoom,size], _font_bold)
		else:
			_deployment.draw_zones(self, sim, _world_to_screen, [_camera,_zoom,size], _font_bold)
		MissionObjectiveOverlay.draw_terrain(self, mission_markers, _world_to_screen, _font)
		_supply_hitboxes.clear()
		var low_supplies := PackedVector2Array()
		var empty_supplies := PackedVector2Array()
		for unit in sim.units:
			if unit.alive and sim.is_unit_visible(unit):
				_draw_unit(unit,low_supplies,empty_supplies)
		SupplyAlerts.draw_glyphs(self, low_supplies, empty_supplies)
		for id in _contacts:
			var contact : Dictionary = _contacts[id]
			var seen : bool = false
			for unit in sim.units:
				if unit.id == id and sim.is_unit_visible(unit):
					seen = true
					break
			if not seen and _clock - float(contact.time) > 0.5:
				var last_position : Vector2 = _world_to_screen(contact.pos)
				draw_arc(last_position, 10.0, 0, TAU, 20, Color(RED, 0.22), 1.0, true)
				_label(last_position + Vector2(-4, 4), "?", 12, Color(RED, 0.5))
	if sim != null:
		_deployment.draw_entries(self, sim, _world_to_screen, _font, Rect2(Vector2.ZERO, size))
	_draw_north(Vector2(size.x - 35, 45))
	_draw_minimap(mission_markers)
	_label(Vector2(18, 24), GameLocale.text("판문점 / PANMUNJOM 1976"), 10, Color(WHITE, 0.65))
	_label(Vector2(18, size.y - 24), "1 km", 10, MUTED)
	draw_line(Vector2(18, size.y - 35), Vector2(18 + 200.0 * scale, size.y - 35), MUTED, 1)
	draw_line(Vector2(18, size.y - 39), Vector2(18, size.y - 31), MUTED, 1)
	draw_line(Vector2(18 + 200.0 * scale, size.y - 39), Vector2(18 + 200.0 * scale, size.y - 31), MUTED, 1)
	if _dragging and _drag_start.distance_to(_drag_current) > 5:
		var rect : Rect2 = Rect2(_drag_start, _drag_current - _drag_start).abs()
		draw_rect(rect, Color(BLUE, 0.1))
		draw_rect(rect, Color(BLUE, 0.75), false, 1)
	var reticle : Dictionary = get_targeting_reticle_state()
	if command_mode in ["place_unit","sortie"]:
		if _pointer_has_preview():
			var preview : Dictionary = _deployment.preview(sim, _screen_to_world(_mouse), _clock, command_mode == "sortie")
			_deployment.draw_preview(self, preview, _mouse, _world_to_screen, _font_bold, _draw_unit_glyph.bind(1.0))
	elif not reticle.is_empty():
		_targeting_reticle.draw(self, reticle, _font, Rect2(Vector2.ZERO, size))
	elif _pointer_has_preview() and (artillery_targeting or attack_targeting or not command_mode.is_empty()):
		var color : Color = GOLD if artillery_targeting else RED
		draw_arc(_mouse, 34 if artillery_targeting else 18, 0, TAU, 48, color, 1.5, true)
		draw_line(_mouse - Vector2(45, 0), _mouse + Vector2(45, 0), Color(color, 0.6), 1)
		draw_line(_mouse - Vector2(0, 45), _mouse + Vector2(0, 45), Color(color, 0.6), 1)
		var caption : String = GameLocale.text("포격 목표 지정") if artillery_targeting else GameLocale.text("공격 이동 지점")
		if not command_mode.is_empty():
			caption = {"fast" : GameLocale.text("도로 이동"), "reverse" : GameLocale.text("후진"), "fire" : GameLocale.text("지점 사격"), "smoke" : GameLocale.text("연막"), "deployment" : GameLocale.text("증원 진입로"), "place_sam" : GameLocale.text("미사일 진지 배치")}.get(command_mode, command_mode)
		_label(_mouse + Vector2(18, -18), caption, 12, color)


func _pointer_has_preview() -> bool:
	return _deployment.pointer_on_map and not _panning and Rect2(Vector2.ZERO, size).has_point(_mouse) and not _minimap_frame_rect().has_point(_mouse)


func get_targeting_reticle_state(force : bool = false) -> Dictionary:
	if not tactical or sim == null or _dragging or _panning or _minimap_frame_rect().has_point(_mouse) : return {}
	if not command_mode.is_empty() and command_mode != "fire" : return {}
	if not Rect2(Vector2.ZERO, size).has_point(_mouse) : return {}
	if force : _targeting_reticle.invalidate_status()
	var mode : String = _targeting_reticle.aiming_mode(artillery_targeting, attack_targeting, command_mode)
	return _targeting_reticle.state(sim, _mouse, _screen_to_world(_mouse).clamp(Vector2.ZERO, WORLD_SIZE), _project_targeting_point, mode, _clock)


func cancel_targeting() -> void:
	_repeat_movement_target = false
	artillery_targeting = false
	attack_targeting = false
	command_mode = ""
	_targeting_reticle.clear()
	_deployment.clear()


func begin_unit_placement(kind : String, count : int = 1) -> void:
	cancel_targeting()
	command_mode = "place_unit"
	_deployment.kind = kind
	_deployment.count = count
	_dragging = false


func get_placement_kind() -> String:
	return _deployment.kind if command_mode == "place_unit" else ""


func get_placement_count() -> int:
	return _deployment.count if command_mode == "place_unit" else 0


func begin_aircraft_sortie(unit_id : int) -> void:
	cancel_targeting()
	command_mode = "sortie"
	_deployment.aircraft_id = unit_id
	_dragging = false


func _project_targeting_point(point : Vector2, _unit : Dictionary = {}) -> Vector2:
	return _world_to_screen(point)


func _draw_legacy_tactical_ground(scale : float) -> void:
	if _patches.is_empty():
		_build_terrain()
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("34403a"))
	for patch in _patches:
		draw_colored_polygon(patch.polygon, patch.color)
	for x in range(0, 2500, 200):
		draw_line(Vector2(x, 0), Vector2(x, 1600), Color(0.7, 0.8, 0.65, 0.06), 1.0 / scale)
	for y in range(0, 1700, 200):
		draw_line(Vector2(0, y), Vector2(2400, y), Color(0.7, 0.8, 0.65, 0.06), 1.0 / scale)
	for trees in _forests:
		for tree in trees:
			draw_circle(tree.pos + Vector2(4, 5), tree.radius + 2, Color(0.02, 0.06, 0.045, 0.25))
			draw_circle(tree.pos, tree.radius, Color(0.11 + tree.shade, 0.19 + tree.shade, 0.14 + tree.shade))
			draw_arc(tree.pos, tree.radius * 0.65, PI, TAU, 8, Color(0.3, 0.4, 0.25, 0.18), 1.5, true)
	draw_polyline(_river, Color("4b5b54"), 115, true)
	draw_polyline(_river, Color("233e47"), 99, true)
	draw_polyline(_river, Color(0.25, 0.42, 0.45, 0.25), 62, true)
	var road_main : PackedVector2Array = PackedVector2Array(Terrain.ROAD_MAIN)
	var road_cross : PackedVector2Array = PackedVector2Array(Terrain.ROAD_CROSS)
	_draw_road(road_main, 15)
	_draw_road(road_cross, 10)
	_draw_road(PackedVector2Array([Vector2(700, 440), Vector2(730, 565), Vector2(1050, 700), Vector2(1340, 910)]), 6)
	_draw_road(PackedVector2Array([Vector2(1730, 1160), Vector2(1800, 1240), Vector2(2160, 1230)]), 6)
	for bridge in Terrain.BRIDGES:
		draw_line(bridge + Vector2(-42, -28), bridge + Vector2(42, 28), Color("99998a"), 18, true)
		draw_line(bridge + Vector2(-42, -35), bridge + Vector2(42, 21), Color("3a4541"), 3, true)
		draw_line(bridge + Vector2(-42, -21), bridge + Vector2(42, 35), Color("3a4541"), 3, true)
	for rect in _buildings:
		draw_rect(Rect2(rect.position + Vector2(3, 4), rect.size), Color(0, 0, 0, 0.25))
		draw_rect(rect, Color("6c6b5d"))
		draw_line(rect.position + Vector2(0, rect.size.y * 0.5), rect.position + Vector2(rect.size.x, rect.size.y * 0.5), Color("8e8c78"), 2)


func _draw_road(points : PackedVector2Array, width : float) -> void:
	draw_polyline(points, Color("2b322d"), width + 6, true)
	draw_polyline(points, Color("888875"), width, true)
	draw_polyline(points, Color("aaa78b"), maxf(1.0, width * 0.12), true)


func _draw_unit(unit : Dictionary, low_supplies : PackedVector2Array, empty_supplies : PackedVector2Array) -> void:
	if int(unit.get("loaded_in", -1)) >= 0 or not sim.is_unit_visible(unit):
		return
	var pos : Vector2 = _world_to_screen(unit.pos)
	if pos.x < -70 or pos.y < -70 or pos.x > size.x + 70 or pos.y > size.y + 70:
		return
	var color : Color = BLUE if unit.team == 0 else RED
	var selected : bool = unit.get("selected", false)
	var type : String = str(unit.get("type", "infantry"))
	var glyph_size : float = clampf(0.77 + _zoom * 0.13, 0.85, 1.25)
	if selected:
		draw_circle(pos, 22 * glyph_size, Color(BLUE, 0.07))
		draw_arc(pos, 22 * glyph_size, 0, TAU, 36, Color(BLUE, 0.8), 1.2, true)
		draw_line(pos + Vector2(-23, -10), pos + Vector2(-23, 10), BLUE, 2)
		draw_line(pos + Vector2(23, -10), pos + Vector2(23, 10), BLUE, 2)
	var facing = unit.get("facing", 0.0)
	var heading : Vector2 = Vector2.RIGHT
	if facing is Vector2:
		heading = facing.normalized()
	else :
		heading = Vector2.from_angle(float(facing))
	draw_line(pos + heading * 15, pos + heading * 23, Color(color, 0.6), 2.0, true)
	draw_rect(Rect2(pos - Vector2(13, 10) * glyph_size, Vector2(26, 20) * glyph_size), Color("0c1920"))
	draw_rect(Rect2(pos - Vector2(13, 10) * glyph_size, Vector2(26, 20) * glyph_size), Color(color, 0.8), false, 1.1)
	_draw_unit_glyph(pos, type, color, glyph_size)
	var hp : float = clampf(float(unit.hp) / maxf(1.0, float(unit.max_hp)), 0, 1)
	draw_rect(Rect2(pos + Vector2(-14, 14) * glyph_size, Vector2(28, 3) * glyph_size), Color("0c1920"))
	draw_rect(Rect2(pos + Vector2(-14, 14) * glyph_size, Vector2(28 * hp, 3) * glyph_size), color if hp > 0.35 else GOLD)
	if float(unit.get("suppression", 0.0)) > 0.35:
		draw_circle(pos + Vector2(17, -12), 3.0, GOLD)
	if not unit.get("weapons_enabled", true):
		draw_line(pos + Vector2(-9, -15), pos + Vector2(9, 12), GOLD, 1.6)
	if unit.get("radar_enabled", false):
		draw_arc(pos, 26, PI * 1.1, PI * 1.9, 18, Color(BLUE if unit.team == 0 else RED, 0.5), 1.1, true)
	var name_text : String = str(unit.get("display_name", _unit_short_name(type, int(unit.team))))
	if _zoom < 1.5:
		name_text = _unit_short_name(type, int(unit.team))
	if int(unit.team) == 0 and unit.cargo.size() > 1:
		name_text += GameLocale.text(" · %d개 부대 탑승") % unit.cargo.size()
	elif int(unit.team) == 0 and bool(unit.transport) and not unit.cargo.is_empty():
		var passenger : Dictionary = unit.cargo[0]
		name_text += GameLocale.text(" · %s 탑승") % str(sim.get_unit_definition(str(passenger.get("type", "infantry"))).get("short_name", GameLocale.text("보병")))
	name_text = GameLocale.text(name_text)
	var text_width : float = _font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var alerts := SupplyAlerts.levels(unit)
	var width := text_width + 6 + SupplyAlerts.width(alerts)
	var plate := Rect2(pos + Vector2(-width * 0.5, 19), Vector2(width, 16))
	draw_rect(plate, Color(0.03, 0.08, 0.1, 0.8))
	_label(plate.position + Vector2(3, 11), name_text, 10, WHITE if selected else color.lightened(0.1))
	if alerts != Vector3i.ZERO:
		var first_icon := plate.position + Vector2(text_width + 10, 8)
		SupplyAlerts.append_glyphs(alerts, first_icon, low_supplies, empty_supplies)
		_supply_hitboxes.append({"rect": plate, "alerts": alerts})


func _unit_short_name(type : String, team : int = 0) -> String:
	match type:
		"xk1_trial" : return "XK1"
		"k1" : return "K1"
		"reserve_tank" : return "M47" if team == 0 else "T-34-85"
		"field_engineers" : return GameLocale.text("야전공병")
		"light_infantry" : return GameLocale.text("경보병")
		"mg_team" : return GameLocale.text("기관총반")
		"scout_helicopter" : return GameLocale.text("관측헬기")
		"heavy_transport" : return GameLocale.text("병력수송 트럭")
		"support_tank" : return GameLocale.text("보병지원전차")
		"tank", "t72", "m48" : return GameLocale.text("전차")
		"recon", "recon_inf" : return GameLocale.text("정찰")
		"command", "cv" : return GameLocale.text("지휘")
		"supply", "logistics", "fob" : return GameLocale.text("보급")
		"artillery", "mortar", "towed_artillery" : return GameLocale.text("포병")
		"atgm", "at", "towed_at" : return GameLocale.text("대전차")
		"aa", "antiair" : return GameLocale.text("자주방공포")
		"radar_aa" : return GameLocale.text("지대공미사일")
		"ifv", "apc", "transport" : return GameLocale.text("수송")
		"helicopter" : return GameLocale.text("공격헬기")
		"plane" : return GameLocale.text("공격기")
		"fighter" : return GameLocale.text("제공기")
		"sead" : return GameLocale.text("대레이더")
		_ : return GameLocale.text("보병")


func _draw_unit_glyph(pos : Vector2, type : String, color : Color, glyph_scale : float) -> void:
	var sx : float = 9 * glyph_scale
	var sy : float = 6 * glyph_scale
	match type:
		"helicopter", "scout_helicopter":
			draw_arc(pos, 5 * glyph_scale, 0, TAU, 16, color, 1.2)
			draw_line(pos + Vector2(-sx, -sy), pos + Vector2(sx, sy), color, 1.5)
			draw_line(pos + Vector2(-sx, sy), pos + Vector2(sx, -sy), color, 1.5)
		"plane", "fighter", "sead":
			draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -sy * 1.5), pos + Vector2(sx, sy), pos, pos + Vector2(-sx, sy)]), color)
		"transport", "heavy_transport":
			draw_rect(Rect2(pos - Vector2(sx, sy), Vector2(sx * 2, sy * 2)), color, false, 1.5)
			draw_line(pos + Vector2(-sx, 0), pos + Vector2(sx, 0), color, 1.5)
		"tank", "k1", "t72", "m48", "support_tank", "reserve_tank", "xk1_trial":
			draw_arc(pos, 5.5 * glyph_scale, 0, TAU, 20, color, 1.3, true)
			draw_line(pos + Vector2(4, 0) * glyph_scale, pos + Vector2(12, 0) * glyph_scale, color, 1.5)
		"command", "cv":
			var star : PackedVector2Array = PackedVector2Array()
			for index in range(10):
				var angle : float = index * TAU / 10.0 - PI / 2.0
				var radius : float = (7.0 if index % 2 == 0 else 3.0) * glyph_scale
				star.append(pos + Vector2(cos(angle), sin(angle)) * radius)
			draw_colored_polygon(star, color)
		"supply", "logistics", "fob":
			draw_line(pos - Vector2(sx * 0.7, 0), pos + Vector2(sx * 0.7, 0), color, 2.2)
			draw_line(pos - Vector2(0, sy), pos + Vector2(0, sy), color, 2.2)
		"field_engineers":
			draw_polyline(PackedVector2Array([pos + Vector2(-sx, sy), pos + Vector2(-sx, -sy), pos + Vector2(sx, -sy), pos + Vector2(sx, sy)]), color, 1.5, true)
			draw_line(pos - Vector2(0, sy), pos + Vector2(0, sy), color, 1.5)
		"mg_team":
			draw_line(pos + Vector2(0, sy), pos + Vector2(0, -sy), color, 1.6)
			draw_polyline(PackedVector2Array([pos + Vector2(-sx * 0.65, -sy * 0.2), pos + Vector2(0, -sy), pos + Vector2(sx * 0.65, -sy * 0.2)]), color, 1.4, true)
		"recon", "recon_inf":
			draw_line(pos + Vector2(-sx, sy), pos + Vector2(sx, -sy), color, 1.3)
			draw_circle(pos, 2.3 * glyph_scale, color)
		"artillery", "mortar", "towed_artillery":
			draw_circle(pos, 4 * glyph_scale, color)
		"aa", "antiair":
			draw_arc(pos + Vector2(0, sy), sx * 0.8, PI, TAU, 20, color, 1.5, true)
		"radar_aa":
			draw_line(pos + Vector2(-sx * 0.6, sy), pos + Vector2(sx * 0.6, -sy), color, 1.8, true)
			draw_polyline(PackedVector2Array([pos + Vector2(0, -sy), pos + Vector2(sx * 0.6, -sy), pos + Vector2(sx * 0.6, 0)]), color, 1.5, true)
		"atgm", "at", "towed_at":
			draw_polyline(PackedVector2Array([pos + Vector2(-sx, sy), pos + Vector2(0, -sy), pos + Vector2(sx, sy)]), color, 1.4, true)
		_:
			draw_line(pos + Vector2(-sx, -sy), pos + Vector2(sx, sy), color, 1.3)
			draw_line(pos + Vector2(-sx, sy), pos + Vector2(sx, -sy), color, 1.3)


func _draw_effects() -> void:
	if sim.get("effects") == null:
		return
	var scale : float = _world_scale()
	for effect in sim.effects:
		var life : float = clampf(float(effect.get("life", 0.0)) / maxf(0.01, float(effect.get("max_life", 0.5))), 0.0, 1.0)
		var kind : String = str(effect.get("kind", "shot"))
		var pos : Vector2 = effect.get("pos", Vector2.ZERO)
		if int(effect.get("team", 0)) == 1 and not sim.is_position_visible(pos):
			continue
		if kind == "order":
			draw_arc(pos, (8.0 + (1.0 - life) * 18.0) / scale, 0, TAU, 32, Color(BLUE, life * 0.8), 1.3 / scale, true)
			draw_line(pos - Vector2(5, 0) / scale, pos + Vector2(5, 0) / scale, Color(BLUE, life), 1.2 / scale)
			draw_line(pos - Vector2(0, 5) / scale, pos + Vector2(0, 5) / scale, Color(BLUE, life), 1.2 / scale)
		elif kind == "artillery_target":
			draw_circle(pos, 230.0, Color(GOLD, 0.04))
			draw_arc(pos, 230.0, 0, TAU, 64, Color(GOLD, 0.6), 1.2 / scale, true)
			draw_arc(pos, 50.0 + life * 100.0, 0, TAU, 48, Color(GOLD, 0.8), 1.0 / scale, true)
		elif kind == "shot" or kind == "tracer":
			var target : Vector2 = effect.get("to", pos)
			draw_line(pos, target, Color(1.0, 0.81, 0.45, life * 0.8), 1.5 / scale, true)
			draw_circle(pos, 3.2 / scale, Color(1.0, 0.9, 0.65, life))
		else :
			var radius : float = (1.0 - life) * (95.0 if kind == "artillery" else 36.0) + 6.0
			draw_circle(pos, radius, Color(0.98, 0.6, 0.25, life * 0.27))
			draw_arc(pos, radius, 0, TAU, 32, Color(1.0, 0.72, 0.35, life * 0.7), 2.0 / scale, true)
			draw_circle(pos, radius * 0.3, Color(1.0, 0.92, 0.7, life * 0.8))


func _minimap_rect() -> Rect2:
	var width : float = minf(165.0, size.x * 0.22)
	return Rect2(Vector2(size.x - width - 16.0, size.y - width * 2.0 / 3.0 - 18), Vector2(width, width * 2.0 / 3.0))


func _minimap_frame_rect() -> Rect2:
	var rect := _minimap_rect()
	return Rect2(rect.position - Vector2(5, 18), rect.size + Vector2(10, 23))


func _draw_minimap(mission_markers : Array[Dictionary]) -> void:
	var rect : Rect2 = _minimap_rect()
	draw_rect(_minimap_frame_rect(), Color("0a151e"))
	if _terrain_atlas != null:
		draw_texture_rect(_terrain_atlas,rect,false)
	else:
		draw_rect(rect, Color("24342e"))
		var points := PackedVector2Array()
		for point in _river:
			points.append(rect.position + point / WORLD_SIZE * rect.size)
		draw_polyline(points, Color("42616a"), 3.0, true)
	_frontline_overlay.draw_territory(self, rect, 0.9)
	if sim != null:
		_deployment.draw_sector_map(self, sim, func(p : Vector2) -> Vector2: return rect.position + p / WORLD_SIZE * rect.size, [rect], _font, true)
	_frontline_overlay.draw_frontline(self, func (point : Vector2) -> Vector2 : return rect.position + point / WORLD_SIZE * rect.size, 0.8, ["minimap", rect])
	if sim != null:
		_deployment.draw_entries(self, sim, func(p : Vector2) -> Vector2: return rect.position + p / WORLD_SIZE * rect.size, _font, rect, true)
		for unit in sim.units:
			if unit.alive and sim.is_unit_visible(unit) and int(unit.get("loaded_in", -1)) < 0:
				if unit.selected and unit.has("queued_orders"):
					TacticalMapCommands.draw_queued_route(self, unit, func(p : Vector2) -> Vector2: return rect.position + p / WORLD_SIZE * rect.size, BLUE, 1.0, false, true)
				draw_circle(rect.position + Vector2(unit.pos) / WORLD_SIZE * rect.size, 2.0, BLUE if unit.team == 0 else RED)
	MissionObjectiveOverlay.draw_minimap(self, mission_markers, rect, WORLD_SIZE)
	var visible : Rect2 = Rect2(_screen_to_world(Vector2.ZERO) / WORLD_SIZE * rect.size + rect.position, size / _world_scale() / WORLD_SIZE * rect.size)
	visible = visible.intersection(rect)
	draw_rect(visible, Color(WHITE, 0.55), false, 1)
	TacticalMapCommands.draw_minimap_destination(self, rect, _minimap_order_point, _minimap_order_until - _clock, GOLD)
	draw_rect(rect, Color("526367"), false, 1)
	_label(rect.position + Vector2(0, -6), GameLocale.text("전술 개요"), 9, MUTED)


func _draw_north(pos : Vector2, ink : Color = WHITE) -> void:
	_label(pos + Vector2(-4, -12), "N", 10, ink.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -6), pos + Vector2(-5, 10), pos + Vector2(0, 6)]), ink.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -6), pos + Vector2(5, 10), pos + Vector2(0, 6)]), ink.darkened(0.65))


func _draw_map_frame() -> void:
	var tick : Color = Color("60777c") if tactical else Color("96927b")
	draw_rect(Rect2(Vector2.ZERO, size), Color("253844") if tactical else STRATEGY_PANEL, false, 1.0)
	for corner in [Vector2(0, 0), Vector2(size.x, 0), Vector2(0, size.y), size]:
		var direction : Vector2 = Vector2(1 if corner.x == 0 else -1, 1 if corner.y == 0 else -1)
		draw_line(corner, corner + Vector2(15 * direction.x, 0), tick, 1)
		draw_line(corner, corner + Vector2(0, 15 * direction.y), tick, 1)


func _label(pos : Vector2, text : String, font_size : int, color : Color) -> void:
	draw_string(_font, pos, GameLocale.text(text), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _group_markers() -> Array[Dictionary]:
	if campaign == null or campaign.battlegroups.is_empty():
		return []
	var layout_key : Array = [size, _strategy_zoom, _strategy_center, GameLocale.get_locale(), campaign.selected_group]
	var grouped : Dictionary = {}
	for group in campaign.battlegroups:
		if bool(group.destroyed) or bool(group.get("withdrawn", false)):
			continue
		var id : String = str(group.sector)
		layout_key.append([group.id, id, group.team, group.get("entry_sector", "")])
		if not grouped.has(id):
			grouped[id] = []
		grouped[id].append(group)
	if layout_key == _marker_layout_key and is_same(_marker_first_group, campaign.battlegroups[0]):
		return _marker_layout
	_marker_layout_key = layout_key
	_marker_first_group = campaign.battlegroups[0]
	var markers : Array[Dictionary] = []
	var placed : Array[Rect2] = []
	var map_frame := Rect2(Vector2.ZERO, size)
	var map_labels : Array[Rect2] = []
	if _show_jsa_inset():
		var jsa_anchor := _strategy_to_screen(_sector_point(campaign.get_sector("jsa")))
		map_labels.append(Rect2(jsa_anchor - Vector2(12, 12), Vector2(48, 24)))
	for candidate in _sectors():
		if not (_show_jsa_inset() and JSA_DETAIL_IDS.has(str(candidate.id))) and map_frame.has_point(_sector_screen_point(candidate)):
			map_labels.append(_strategy_label_rect(candidate))
	var sector_order := _engagement_layout().keys()
	for badge in _contact_badges.values():
		map_labels.append(badge)
	for id in grouped:
		if not id in sector_order: sector_order.append(id)
	for id in sector_order:
		var sector : Dictionary = campaign.get_sector(id)
		var anchor := _strategy_to_screen(_sector_point(sector))
		if not grouped.has(id) or not map_frame.has_point(anchor):
			continue
		var groups : Array = grouped[id]
		var friendly_count : int = 0
		for group in groups:
			if group.team == 0:
				friendly_count += 1
		# Keep both factions and the selected division visible even in a large stack.
		var visible_groups : Array = []
		var shown_teams : Array = []
		for group in groups:
			if not shown_teams.has(group.team) or group.id == campaign.selected_group:
				visible_groups.append(group)
				if not shown_teams.has(group.team):
					shown_teams.append(group.team)
		for group in groups:
			if visible_groups.size() >= 6:
				break
			if not visible_groups.has(group):
				visible_groups.append(group)
		var contested : bool = campaign.is_sector_contested(id)
		var field := _sector_deployment_field(id, anchor)
		for slot in range(visible_groups.size()):
			var group : Dictionary = visible_groups[slot]
			var rect : Rect2
			if not field.is_empty():
				var direction := _contact_direction(group, groups, anchor) if contested else Vector2.ZERO
				rect = _field_counter_rect(field, direction, visible_groups.size(), placed, map_labels)
			else:
				rect = _strategy_counter_rect(sector, slot, placed, map_labels)
			var marker : Dictionary = {"group":group,"position":rect.get_center(),"anchor":anchor,"rect":rect,"stack_size":groups.size()}
			placed.append(rect)
			if slot == 0 and groups.size() > 1 and not _contact_badges.has(id):
				var label : String = "%d vs %d" % [friendly_count, groups.size() - friendly_count] if friendly_count > 0 and friendly_count < groups.size() else "×%d" % groups.size()
				var width : float = _font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 9.0
				var badge := Rect2(rect.position + Vector2(rect.size.x - width, -12), Vector2(width, 15))
				marker["stack_rect"] = badge
				marker["stack_label"] = label
				placed.append(badge)
			markers.append(marker)
	_marker_layout = markers
	return _marker_layout


func _sector_deployment_field(id : String, anchor : Vector2) -> Dictionary:
	var outline := PackedVector2Array()
	var region : PackedVector2Array = _region_polygons()[id]
	for point in region: outline.append(_strategy_to_screen(point))
	var box := Rect2(outline[0], Vector2.ZERO)
	for point in outline: box = box.expand(point)
	box = box.intersection(Rect2(anchor - Vector2(172, 120), Vector2(344, 240))).intersection(Rect2(Vector2.ZERO, size))
	if not box.has_area(): return {}
	var places := PackedVector2Array()
	var middle := Vector2.ZERO
	for row in 19:
		for column in 27:
			var point := box.position + Vector2((column + 0.5) / 27.0, (row + 0.5) / 19.0) * box.size
			if Geometry2D.is_point_in_polygon(point, outline):
				places.append(point)
				middle += point
	if places.is_empty(): return {}
	return {"candidates":places, "outline":outline, "center":middle / places.size(), "box":box,
		"area":box.get_area() * places.size() / (27.0 * 19.0)}


func _field_counter_rect(field : Dictionary, entry_direction : Vector2, count : int, placed : Array[Rect2], labels : Array[Rect2]) -> Rect2:
	# Small contested polygons need smaller pieces so both formations physically fit.
	var width := clampf(sqrt(float(field.area) / count * 0.54), 12, 90)
	var extent := Vector2(width, width * 0.58)
	var middle : Vector2 = field.center
	var target := middle + entry_direction * Vector2(field.box.size).limit_length(265) * 0.29
	var best := Rect2(middle - extent * 0.5, extent)
	var best_cost := INF
	for point in field.candidates:
		var p : Vector2 = point
		var rect := Rect2(p - extent * 0.5, extent)
		var cost := p.distance_squared_to(target)
		for offset in [Vector2(-0.43, 0.25), Vector2(0.43, 0.25), Vector2(-0.26, -0.25), Vector2(0.26, -0.25)]:
			if not Geometry2D.is_point_in_polygon(p + offset * extent, field.outline):
				cost += 22000
		for existing in placed:
			if rect.grow(2).intersects(existing):
				cost += 20000 + rect.grow(2).intersection(existing).get_area() * 70.0
		for label in labels:
			if rect.intersects(label):
				cost += 2500 + rect.intersection(label).get_area() * 8.0
		if cost < best_cost:
			best_cost = cost
			best = rect
	return best


func _contact_direction(group : Dictionary, groups : Array, anchor : Vector2) -> Vector2:
	var entry : Dictionary = campaign.get_sector(str(group.get("entry_sector", "")))
	if not entry.is_empty():
		return anchor.direction_to(_strategy_to_screen(_sector_point(entry)))
	for other in groups:
		if other.team == group.team: continue
		entry = campaign.get_sector(str(other.get("entry_sector", "")))
		if not entry.is_empty():
			return _strategy_to_screen(_sector_point(entry)).direction_to(anchor)
	return Vector2(0.74, 0.67) if int(group.team) == 0 else Vector2(-0.74, -0.67)


func _visible_group_markers() -> Array[Dictionary]:
	var layout := _group_markers()
	if _group_transits.is_empty(): return layout
	var moving : Array[Dictionary] = []
	for marker in layout:
		var id : String = marker.group.id
		if not _group_transits.has(id):
			moving.append(marker)
			continue
		var transit : Dictionary = _group_transits[id]
		var t := smoothstep(0.0, 1.0, transit.elapsed / transit.duration)
		var route : Curve2D = transit.route
		var path_point := _strategy_to_screen(route.sample_baked(transit.length * t))
		var counter : Dictionary = marker.duplicate()
		counter.anchor = path_point
		counter.position = path_point + (marker.position - marker.anchor) * smoothstep(0.72, 1.0, t)
		var delta : Vector2 = counter.position - marker.position
		counter.rect = Rect2(marker.rect.position + delta, marker.rect.size)
		if counter.has("stack_rect"): counter.erase("stack_rect")
		moving.append(counter)
	return moving


func _strategy_counter_rect(sector : Dictionary, slot : int, placed : Array[Rect2], labels : Array[Rect2]) -> Rect2:
	var anchor := _strategy_to_screen(_sector_point(sector))
	var frame := Rect2(Vector2(8,26),size-Vector2(16,62))
	var local_detail := _show_jsa_inset() and JSA_DETAIL_IDS.has(str(sector.id))
	var counter_size := Vector2(45, 26) if local_detail else (Vector2(68, 40) * clampf(1.0 + (_strategy_zoom - 1.0) * 0.20, 1.0, 1.5)).round()
	counter_size = (counter_size * lerpf(0.86, 1.1, _sector_point(sector).y / STRATEGY_SIZE.y)).round()
	var stride := counter_size + Vector2(6, 7)
	var offsets : Array[Vector2] = []
	for ring in range(5):
		for column in range(3):
			var shifted : int = posmod(column+slot,3)
			offsets.append(Vector2((shifted-1)*stride.x, 15 + counter_size.y*0.5 + ring*stride.y))
		for column in range(3): offsets.append(Vector2((column-1)*stride.x, -28 - counter_size.y*0.5 - ring*stride.y))
	for offset in offsets:
		var rect := Rect2(anchor + offset - counter_size * 0.5, counter_size)
		var bounds := rect.grow_side(SIDE_TOP, 13) if slot == 0 else rect
		if not frame.encloses(bounds):continue
		if _show_jsa_inset() and bounds.grow(4).intersects(_jsa_inset_rect()):continue
		var blocked : bool = false
		for existing in placed:
			if bounds.grow(3).intersects(existing):blocked=true;break
		if blocked:continue
		for label in labels:
			if bounds.grow(2).intersects(label):blocked=true;break
		if not blocked:return rect
	var fallback : Vector2 = (anchor+Vector2((slot%3-1)*stride.x, 16 + counter_size.y*0.5 + int(slot/3)*stride.y)-counter_size*0.5).clamp(frame.position,frame.end-counter_size)
	return Rect2(fallback,counter_size)


func _draw_battlegroups() -> void:
	if campaign==null:return
	var placing : bool = not division_placement.is_empty()
	var selected_marker : Dictionary = {}
	var hovered_marker : Dictionary = {}
	var markers := _visible_group_markers()
	# Put every leader below the pieces so stacks remain legible.
	for marker in markers:
		var color : Color = _strategy_owner_color(int(marker.group.team))
		draw_line(marker.anchor, marker.position, Color(STRATEGY_PANEL, 0.75), 2.4, true)
		draw_line(marker.anchor, marker.position, Color(color, 0.35 if placing else 0.65), 1.0, true)
	for marker in markers:
		var group : Dictionary = marker.group
		var rect : Rect2 = marker.rect
		var position : Vector2 = marker.position
		var color : Color = _strategy_owner_color(int(group.team))
		var selected : bool = not placing and str(group.id) == str(campaign.selected_group)
		var hovered : bool = not placing and rect.has_point(_mouse)
		var radius : float = rect.size.x * 0.43
		draw_set_transform(position + Vector2.DOWN * rect.size.y * 0.22, 0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, radius + 1.0, Color(STRATEGY_PANEL, 0.84))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 40, Color(color, 0.68 if placing else 1.0), 2.2, true)
		if selected or hovered:
			draw_arc(Vector2.ZERO, radius + 3.0, 0, TAU, 40, STRATEGY_INK, 1.5, true)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if selected: selected_marker = marker
		if hovered: hovered_marker = marker
	var focus_id : String = hovered_marker.group.id if not hovered_marker.is_empty() else campaign.selected_group
	var inspect_angle := 0.0
	if not hovered_marker.is_empty():
		var rect : Rect2 = hovered_marker.rect
		inspect_angle = deg_to_rad(snappedf(36.0 * (_mouse.x - rect.get_center().x) / rect.size.x, 3.0))
	_strategic_models.sync(size, markers, focus_id, inspect_angle)
	draw_texture_rect(_strategic_models.get_texture(), Rect2(Vector2.ZERO, size), false)
	for marker in markers:
		var point : Vector2 = marker.position + Vector2.DOWN * marker.rect.size.y * 0.44
		if int(marker.group.team) == 0:
			draw_rect(Rect2(point - Vector2(4, 2), Vector2(8, 4)), STRATEGY_ALLIED)
		else:
			draw_colored_polygon(PackedVector2Array([point+Vector2.UP*3.5,point+Vector2.RIGHT*4,point+Vector2.DOWN*3.5,point+Vector2.LEFT*4]), STRATEGY_HOSTILE)
		if marker.has("stack_rect"):
			var badge : Rect2 = marker.stack_rect
			draw_rect(badge, STRATEGY_PANEL)
			draw_rect(badge, Color(STRATEGY_INK, 0.7), false, 1)
			draw_string(_font_bold, badge.position + Vector2(4, 12), str(marker.stack_label), HORIZONTAL_ALIGNMENT_LEFT, badge.size.x - 5, 11, STRATEGY_INK)
	if not hovered_marker.is_empty():
		selected_marker = hovered_marker
	elif not selected_marker.is_empty() and _strategy_zoom < 2.0 and campaign.is_sector_contested(str(selected_marker.group.sector)):
		# The global JSA footprint can be smaller than one nameplate. Both forces
		# remain visible here, while the selected name is already in the dossier.
		return
	if not selected_marker.is_empty():
		var group : Dictionary = selected_marker.group
		var side := GameLocale.text("아군" if int(group.team) == 0 else "적군")
		var text : String = "%s · %s" % [side, GameLocale.text(str(group.name))]
		var width : float = minf(270.0,_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+18)
		var rect : Rect2 = selected_marker.rect
		var point : Vector2 = Vector2(rect.get_center().x-width*0.5,rect.end.y+5).clamp(Vector2(6,32),size-Vector2(width+6,62))
		var name_rect := Rect2(point,Vector2(width,24))
		draw_rect(name_rect, Color(STRATEGY_PANEL, 0.96))
		draw_rect(name_rect, Color(STRATEGY_INK, 0.7), false, 1.0)
		draw_string(_font, name_rect.position + Vector2(8, 17), text, HORIZONTAL_ALIGNMENT_LEFT, width-16, 12, STRATEGY_INK)
