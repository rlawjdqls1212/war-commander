extends RefCounted

const GameLocale = preload("res://scripts/game_locale.gd")
const OBJECTIVE := Color("e5c676")
const SECURED := Color("58c9d3")
const CONTESTED := Color("ef7866")
const VACANT := Color("b7b4a4")
const PANEL := Color("101b27ed")
const BADGE_OFFSETS : Array[Vector2] = [
	Vector2.ZERO, Vector2(0, -26), Vector2(0, 50), Vector2(0, -52),
	Vector2(-54, 0), Vector2(54, 0), Vector2(0, 76),
	Vector2(-54, -26), Vector2(54, -26), Vector2(-54, 50), Vector2(54, 50),
	Vector2(-92, 8), Vector2(92, 8)
]


static func markers(mission : Dictionary) -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	if mission.is_empty():
		return result
	if mission.get("objectives") is Array:
		var finale : bool = str(mission.get("kind", mission.get("mission_id", ""))) == "kaesong_capture"
		for objective in mission.objectives:
			if not objective is Dictionary or not objective.get("pos") is Vector2:
				continue
			var color := OBJECTIVE
			var progress : int = roundi(clampf(float(objective.get("progress", 0.0)), 0.0, 1.0) * 100.0)
			var status := "%d%%" % progress
			if bool(objective.get("contested", false)):
				color = CONTESTED
				status = GameLocale.text("경합 중")
			elif bool(objective.get("secured", false)):
				color = SECURED
				status = GameLocale.text("확보 완료")
				if finale and int(objective.get("blue_presence", 0)) == 0:
					color = VACANT
					status = GameLocale.text("주둔 필요")
			var name := GameLocale.text(str(objective.get("label", "목표")))
			result.append({"pos": objective.pos, "radius": float(objective.get("radius", 100.0)), "text": name + " · " + status, "color": color})
		return result
	var withdrawing : bool = bool(mission.get("tree_removed", false))
	var point : Variant = mission.get("extraction" if withdrawing else "target")
	if point is Vector2:
		result.append({"pos": point, "radius": 70.0 if withdrawing else 55.0, "text": GameLocale.text("공병 철수" if withdrawing else "나무 제거"), "color": OBJECTIVE})
	return result


static func draw_terrain(canvas : Control, objectives : Array[Dictionary], project : Callable, font : Font, blocked_rects : Array[Rect2] = []) -> void:
	var safe_area := Rect2(Vector2(20, 30), canvas.size - Vector2(40, 60))
	if not safe_area.has_area():
		return
	var occupied : Array[Rect2] = blocked_rects.duplicate()
	for objective in objectives:
		var destination : Vector2 = objective.pos
		var color : Color = objective.color
		var outline := PackedVector2Array()
		for step in range(49):
			var edge : Vector2 = project.call(destination + Vector2.from_angle(TAU * step / 48.0) * float(objective.radius))
			if edge.is_finite():
				outline.append(edge)
			elif not outline.is_empty():
				if outline.size() >= 2:
					canvas.draw_polyline(outline, color, 1.0, true)
				outline.clear()
		if outline.size() >= 2:
			canvas.draw_polyline(outline, color, 1.0, true)
		var point : Vector2 = project.call(destination)
		if not point.is_finite() or not safe_area.has_point(point):
			continue
		_draw_cross(canvas, point, color, 2.0)
		var caption : String = objective.text
		var width : float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
		var plate := badge_rect(point, width, canvas.size, occupied)
		occupied.append(plate.grow(3.0))
		if absf(plate.get_center().x - point.x) > 8.0 or absf(plate.position.y - (point.y - 35.0)) > 8.0:
			var nearest := point.clamp(plate.position, plate.end)
			canvas.draw_line(point, nearest, Color(color, 0.78), 1.0, true)
		canvas.draw_rect(plate, PANEL)
		canvas.draw_rect(plate, Color(color, 0.75), false, 1.0)
		canvas.draw_string(font, plate.position + Vector2(7, 15), caption, HORIZONTAL_ALIGNMENT_LEFT, width - 14.0, 12, color)


static func badge_rect(point : Vector2, width : float, view_size : Vector2, occupied : Array[Rect2]) -> Rect2:
	var extent := Vector2(width, 21.0)
	var inner_margin := Vector2(6, 6)
	var ideal := point - Vector2(width * 0.5, 35.0)
	var limit := (view_size - extent - inner_margin).max(inner_margin)
	var best := Rect2(ideal.clamp(inner_margin, limit), extent)
	var least_overlap : float = INF
	for offset in BADGE_OFFSETS:
		var candidate := Rect2((ideal + offset).clamp(inner_margin, limit), extent)
		var overlap : float = 0.0
		for blocker in occupied:
			overlap += candidate.intersection(blocker).get_area()
		if overlap == 0.0:
			return candidate
		if overlap < least_overlap:
			least_overlap = overlap
			best = candidate
	return best


static func draw_minimap(canvas : Control, objectives : Array[Dictionary], rect : Rect2, world_size : Vector2) -> void:
	for objective in objectives:
		var point : Vector2 = rect.position + Vector2(objective.pos) / world_size * rect.size
		var color : Color = objective.color
		canvas.draw_arc(point, 5.0, 0.0, TAU, 16, PANEL, 3.0, true)
		canvas.draw_arc(point, 5.0, 0.0, TAU, 16, color, 1.5, true)
		_draw_cross(canvas, point, color, 1.0)


static func _draw_cross(canvas : Control, point : Vector2, color : Color, width : float) -> void:
	canvas.draw_line(point - Vector2(7, 0), point + Vector2(7, 0), color, width, true)
	canvas.draw_line(point - Vector2(0, 7), point + Vector2(0, 7), color, width, true)
