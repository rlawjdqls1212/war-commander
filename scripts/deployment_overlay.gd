extends RefCounted

const GameLocale = preload("res://scripts/game_locale.gd")
const VALID := Color("86e8df")
const INVALID := Color("ff9a7e")
const INK := Color("10252a")
const STATUS_LABELS := {
	"unavailable": "배치 불가", "outside_map": "전장 밖", "outside_zone": "배치 구역 밖",
	"blocked": "배치 공간 부족", "no_entry": "진입로 없음", "setup_only": "배치 단계 전용"
}
var kind : String = ""
var count : int = 1
var aircraft_id : int = -1
var pointer_on_map : bool = false
var _checked_point := Vector2.INF
var _next_check : float = 0.0
var _status : String = ""
var _projected_zones : Dictionary = {}
var _sector_geometry : Dictionary = {}


func clear() -> void:
	kind = ""
	count = 1
	aircraft_id = -1
	_checked_point = Vector2.INF
	_status = ""


func preview(sim, point : Vector2, clock : float, dispatch : bool) -> Dictionary:
	if dispatch:
		var inside : bool = Rect2(Vector2.ZERO, sim.WORLD_SIZE).has_point(point)
		return {"ready": inside, "points": PackedVector2Array([point]), "title": GameLocale.text("출격 지점"), "status": "" if inside else GameLocale.text("전장 밖")}
	if kind.is_empty():
		return {}
	if _status.is_empty() or point.distance_squared_to(_checked_point) > 4.0 or clock >= _next_check:
		_status = sim.deployment_status(kind, point, count)
		_checked_point = point
		_next_check = clock + 0.12
	var definition : Dictionary = sim.get_unit_definition(kind)
	var title : String = GameLocale.text(str(definition.get("short_name", kind)))
	if count > 1:
		title += " ×%d" % count
	var ready : bool = _status == "ready"
	var label : String = "배치 지점" if sim.deployment_phase else "집결 지점"
	if not ready:
		label = str(STATUS_LABELS.get(_status, "배치 불가"))
	return {"ready": ready, "points": sim.deployment_positions(kind, point, count), "title": title, "status": GameLocale.text(label)}


func draw_zones(canvas : Control, sim, project : Callable, projection_key : Array, font : Font, miniature : bool = false, project_polygon : Callable = Callable()) -> void:
	if not sim.deployment_phase:
		return
	for team in [0, 1]:
		var zones : Array = sim.deployment_zones(team)
		var slot : int = team + (2 if miniature else 0)
		var cache : Dictionary = _projected_zones.get(slot, {})
		if cache.get("view", []) != projection_key or cache.get("zones", []) != zones:
			var shapes : Array[Dictionary] = []
			for zone in zones:
				var world : PackedVector2Array = zone.get("polygon", PackedVector2Array())
				if world.is_empty():
					for n in range(40):
						world.append(Vector2(zone.pos) + Vector2.from_angle(TAU * n / 40.0) * float(zone.radius))
				var projected := PackedVector2Array()
				if project_polygon.is_valid():
					projected = project_polygon.call(world)
				else:
					for corner in world:
						projected.append(project.call(corner))
				var outline := PackedVector2Array()
				for corner in projected:
					if corner.is_finite() and (outline.is_empty() or outline[-1].distance_squared_to(corner) > 0.01):
						outline.append(corner)
				if outline.size() > 2 and outline[0].distance_squared_to(outline[-1]) <= 0.01:
					outline.resize(outline.size() - 1)
				if outline.size() >= 3:
					var label_center : Vector2 = project.call(Vector2(zone.pos))
					var lower_corner : Vector2 = outline[0]
					for corner in outline:
						if corner.y - 0.65 * corner.x > lower_corner.y - 0.65 * lower_corner.x:
							lower_corner = corner
					label_center = label_center.lerp(lower_corner, 0.58)
					var fill : PackedVector2Array = outline if not Geometry2D.triangulate_polygon(outline).is_empty() else PackedVector2Array()
					var edge := outline + PackedVector2Array([outline[0]])
					shapes.append({"outline": edge, "center": label_center, "fill": fill})
			cache = {"view": projection_key, "zones": zones.duplicate(true), "shapes": shapes}
			_projected_zones[slot] = cache
		var color : Color = VALID if team == 0 else INVALID
		for shape in cache.shapes:
			var outline : PackedVector2Array = shape.outline
			var fill : PackedVector2Array = shape.fill
			if not fill.is_empty():
				canvas.draw_colored_polygon(fill, Color(color, 0.13 if team == 0 else 0.07))
			canvas.draw_polyline(outline, Color(INK, 0.55), 2.0 if miniature else 4.0, true)
			canvas.draw_polyline(outline, Color(color, 0.92), 1.0 if miniature else 1.8, true)
			if miniature or not Vector2(shape.center).is_finite():
				continue
			var label : String = GameLocale.text("아군 배치 구역" if team == 0 else "적 배치 구역")
			var width : float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var at : Vector2 = Vector2(shape.center) - Vector2(width * 0.5, 0.0)
			canvas.draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(INK, 0.86))
			canvas.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)


func draw_sector_map(canvas : Control, sim, project : Callable, view : Array, font : Font, miniature : bool = false, unit_labels : Array = []) -> void:
	var slot : String = "mini" if miniature else "map"
	var cached : Dictionary = _sector_geometry.get(slot,{})
	if cached.get("view",[]) != view or cached.get("terrain") != sim.terrain:
		var shapes : Array = []
		for index in sim.zones.size():
			var zone : Dictionary = sim.zones[index]
			var corners : PackedVector2Array = zone.get("polygon",PackedVector2Array())
			if corners.size() < 3:
				for i in range(32):
					corners.append(Vector2(zone.pos)+Vector2.from_angle(i*TAU/32.0)*float(zone.radius))
			var screen := PackedVector2Array()
			for point in corners:
				var p : Vector2 = project.call(point)
				if screen.is_empty() or screen[-1].distance_squared_to(p)>0.01:
					screen.append(p)
			if screen.size()>2 and screen[0].distance_squared_to(screen[-1])<0.01:
				screen.resize(screen.size()-1)
			if screen.size()<3:
				continue
			var top_left := screen[0]
			for p in screen:
				if p.y+0.75*p.x<top_left.y+0.75*top_left.x: top_left=p
			var center : Vector2 = project.call(Vector2(zone.pos))
			var candidates := PackedVector2Array([center.lerp(top_left,0.64)])
			for i in range(0,screen.size(),maxi(1,screen.size()/8)):
				candidates.append(center.lerp(screen[i],0.72))
			shapes.append({"index":index,"fill":screen,"edge":screen+PackedVector2Array([screen[0]]),"captions":candidates})
		var grid := PackedVector2Array()
		var ticks : Array = []
		if not miniature:
			for i in range(7):
				var top : Vector2 = project.call(Vector2(i*400,0))
				grid.append(top)
				grid.append(project.call(Vector2(i*400,1600)))
				if i<6: ticks.append([project.call(Vector2(i*400+200,24)),String.chr(65+i)])
			for i in range(5):
				grid.append(project.call(Vector2(0,i*400)))
				grid.append(project.call(Vector2(2400,i*400)))
				if i<4: ticks.append([project.call(Vector2(24,i*400+200)),str(i+1)])
		cached={"view":view,"terrain":sim.terrain,"shapes":shapes,"grid":grid,"ticks":ticks}
		_sector_geometry[slot]=cached
	if not miniature:
		canvas.draw_multiline(cached.grid,Color(0.84,0.89,0.76,0.15),1.0,true)
		for tick in cached.ticks:
			canvas.draw_string_outline(font,tick[0],tick[1],HORIZONTAL_ALIGNMENT_LEFT,-1,11,3,INK)
			canvas.draw_string(font,tick[0],tick[1],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("dcdec5"))
	for shape in cached.shapes:
		var zone : Dictionary = sim.zones[shape.index]
		var owner : int = int(zone.owner)
		var color : Color = VALID if owner==0 else INVALID if owner==1 else Color("e1d7a4")
		canvas.draw_colored_polygon(shape.fill,Color(color,0.14 if owner in [0,1] else 0.05))
		canvas.draw_polyline(shape.edge,Color(INK,0.75),2.2 if miniature else 4.0,true)
		canvas.draw_polyline(shape.edge,Color(color,0.94),1.0 if miniature else 2.1,true)
		if miniature: continue
		var title := GameLocale.text(str(zone.name))
		var subtitle := GameLocale.text("아군 통제" if owner == 0 else "적군 통제" if owner == 1 else "미점령")
		var approach := str(zone.get("approach_name", ""))
		if not approach.is_empty():
			subtitle = GameLocale.text(approach) + " · " + subtitle
		elif zone.id in ["alpha", "bravo", "charlie"]:
			subtitle = str(zone.id).to_upper() + " · " + subtitle
		var heading_width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		var width := maxf(heading_width,font.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x)
		var anchor : Vector2 = shape.captions[0]
		for caption : Vector2 in shape.captions:
			anchor = caption - Vector2(width*0.5,0)
			var bounds := Rect2(anchor-Vector2(3,18),Vector2(width+6,36))
			var free := true
			for unit_label in unit_labels:
				if bounds.intersects(unit_label.rect):
					free = false
					break
			if free: break
		canvas.draw_string_outline(font,anchor,title,HORIZONTAL_ALIGNMENT_LEFT,-1,17,5,Color(INK,0.92))
		canvas.draw_string(font,anchor,title,HORIZONTAL_ALIGNMENT_LEFT,-1,17,color)
		var sub_anchor := anchor + Vector2(0,14)
		canvas.draw_string_outline(font,sub_anchor,subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,10,3,INK)
		canvas.draw_string(font,sub_anchor,subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("e0e5d9"))


func draw_entries(canvas : Control, sim, project : Callable, font : Font, bounds : Rect2, miniature : bool = false) -> void:
	var ground_marks := PackedVector2Array()
	for air in [false,true]:
		for zone in sim.entry_zones(0, air):
			var origin : Vector2 = zone.get("air_entry_pos" if air else "entry_pos", zone.pos)
			var at : Vector2 = project.call(origin)
			var forward : Vector2 = origin.direction_to(sim.WORLD_SIZE * 0.5)
			var on_screen : Vector2 = project.call(origin + forward * 45.0)
			var heading : Vector2 = at.direction_to(on_screen)
			var radius : float = 4.0 if miniature else (9.0 if air else 11.0)
			if miniature:
				at = at.clamp(bounds.position + Vector2.ONE * 5.0, bounds.end - Vector2.ONE * 5.0)
			elif not bounds.grow(15).has_point(at):
				continue
			if air:
				for ground in ground_marks:
					if at.distance_squared_to(ground) < radius * radius * 3.0:
						at += heading.orthogonal() * radius * 1.8
						break
			else:
				ground_marks.append(at)
			var color := Color("c8c6ff") if air else Color("85e4f3")
			var width : float = (1.0 if air else 2.2) * (1.0 if miniature else 1.4)
			var tip := at + heading * radius
			var tail := at - heading * radius
			var side := heading.orthogonal() * radius * (0.5 if air else 0.8)
			canvas.draw_line(tail, tip, Color(INK, 0.9), width + 1.8, true)
			canvas.draw_line(tail, tip, color, width, true)
			canvas.draw_polyline(PackedVector2Array([at + side,tip,at - side]), color, width, true)
			if not miniature:
				var label : String = GameLocale.text("항공 진입로" if air else "지상 진입로")
				var base := at + Vector2(radius + 4.0, 16.0 if air else -5.0)
				canvas.draw_string_outline(font,base,label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,3,INK)
				canvas.draw_string(font,base,label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,color)


func draw_preview(canvas : Control, data : Dictionary, pointer : Vector2, project : Callable, font : Font, glyph : Callable) -> void:
	if data.is_empty():
		return
	var color : Color = VALID if data.ready else INVALID
	var right : float = pointer.x
	var left : float = pointer.x
	for world in data.points:
		var at : Vector2 = project.call(world)
		right = maxf(right, at.x)
		left = minf(left, at.x)
		canvas.draw_arc(at, 13.0, 0, TAU, 32, Color(INK, 0.85), 3.0, true)
		canvas.draw_arc(at, 13.0, 0, TAU, 32, color, 1.5, true)
		if aircraft_id >= 0:
			canvas.draw_line(at - Vector2(6, 0), at + Vector2(6, 0), color, 1.3, true)
			canvas.draw_line(at - Vector2(0, 6), at + Vector2(0, 6), color, 1.3, true)
		elif glyph.is_valid():
			glyph.call(at, kind, color)
		if not data.ready:
			canvas.draw_line(at + Vector2(-9, 9), at + Vector2(9, -9), color, 2.0, true)
	var title : String = str(data.title)
	var subtitle : String = str(data.status)
	var width : float = maxf(font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x, font.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x) + 20
	var extent := Vector2(width, 26 if subtitle.is_empty() else 42)
	var label_x : float = right + 25.0 if right + 25.0 + width <= canvas.size.x else left - width - 25.0
	var at : Vector2 = Vector2(label_x, pointer.y - extent.y * 0.5).clamp(Vector2(2,2), (canvas.size-extent-Vector2(2,2)).max(Vector2(2,2)))
	canvas.draw_rect(Rect2(at, extent), Color("13272af2"))
	canvas.draw_rect(Rect2(at, Vector2(2.5,extent.y)), color)
	canvas.draw_string(font, at + Vector2(9,17), title, HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color.WHITE)
	if not subtitle.is_empty():
		canvas.draw_string(font, at + Vector2(9,33), subtitle, HORIZONTAL_ALIGNMENT_LEFT,-1,11,color)


func boarding_target_at(sim, pointer : Vector2, project : Callable, enemy_distance_squared : float = INF) -> int:
	if not sim.has_boarding_selection():
		return -1
	var closest : int = -1
	var best_distance : float = minf(25.0 * 25.0, enemy_distance_squared)
	for unit in sim.units:
		if not unit.alive or unit.team != 0 or not unit.transport:
			continue
		var position : Vector2 = project.call(unit.pos, unit)
		var distance : float = position.distance_squared_to(pointer)
		if distance < best_distance:
			best_distance = distance
			closest = int(unit.id)
	return closest


func refund_nearest(sim, pointer : Vector2, project : Callable) -> bool:
	var closest : int = -1
	var distance : float = 20.0 * 20.0
	for unit in sim.units:
		if not unit.alive or unit.team != 0:
			continue
		var pos : Vector2 = project.call(unit.pos)
		var d : float = pointer.distance_squared_to(pos)
		if d < distance:
			distance = d
			closest = int(unit.id)
	return closest >= 0 and sim.refund_deployment(closest)
