extends RefCounted

const GameLocale = preload("res://scripts/game_locale.gd")
const MINIMAP_FEEDBACK_TIME : float = 0.9


static func move(sim, point : Vector2, append : bool = false) -> Dictionary:
	if sim.finished:
		return {"accepted": false, "text": GameLocale.text("지금은 이동 명령을 내릴 수 없습니다.")}
	var selected : Array[Dictionary] = sim.get_selected()
	if selected.is_empty():
		return {"accepted": false, "text": GameLocale.text("명령을 내릴 부대를 먼저 선택하십시오.")}
	var moved : int = sim.order_move(point, append)
	if moved == 0:
		var reason : String = "배치 구역 안의 빈 지점을 선택하세요." if sim.deployment_phase else "선택한 부대가 그 지점으로 이동할 수 없습니다."
		return {"accepted": false, "text": GameLocale.text(reason)}
	if append and not sim.deployment_phase and selected.any(func(unit : Dictionary) -> bool: return unit.has("queued_orders")):
		return {"accepted": true, "text": GameLocale.text("이동 경로 추가 · %d개 부대") % moved}
	if moved < selected.size():
		return {"accepted": true, "text": GameLocale.text("이동 명령 · %d/%d개 부대") % [moved, selected.size()]}
	if not sim.deployment_phase and selected.any(func(unit : Dictionary) -> bool: return unit.get("urban_state", "") in ["entering", "assaulting"]):
		return {"accepted": true, "text": GameLocale.text("보병 시가지 진입 명령")}
	return {"accepted": true, "text": GameLocale.text("이동 명령 · %d개 부대") % moved}


static func draw_queued_route(canvas : Control, unit : Dictionary, project : Callable, tint : Color, pixel : float = 1.0, numbered : bool = false, miniature : bool = false) -> void:
	var previous : Vector2 = project.call(unit.target)
	if miniature and previous.is_finite():
		canvas.draw_line(project.call(unit.pos), previous, Color(tint, 0.7), 1.0, true)
	var index : int = 1
	for leg in unit.queued_orders:
		var point : Vector2 = project.call(leg.position)
		if point.is_finite():
			var color := Color("efbb70") if leg.order == "attack" else tint
			if previous.is_finite():
				canvas.draw_line(previous, point, Color(color, 0.65), 1.2 * pixel, true)
			canvas.draw_arc(point, (2.0 if miniature else 4.0) * pixel, 0.0, TAU, 12, color, pixel, true)
			if numbered:
				canvas.draw_string(canvas.get_theme_default_font(), point + Vector2(6, -4) * pixel, str(index), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(6, roundi(12 * pixel)), color)
		previous = point
		index += 1


static func draw_minimap_destination(canvas : Control, map : Rect2, normalized : Vector2, remaining : float, tint : Color) -> void:
	if remaining <= 0.0:
		return
	var alpha : float = clampf(remaining / MINIMAP_FEEDBACK_TIME, 0.0, 1.0)
	var bounds : Rect2 = map.grow(-9.0)
	var marker : Vector2 = (map.position + normalized * map.size).clamp(bounds.position, bounds.end)
	var radius : float = lerpf(8.0, 5.0, alpha)
	canvas.draw_arc(marker, radius, 0.0, TAU, 20, Color(0.07, 0.10, 0.11, alpha), 3.0, true)
	canvas.draw_arc(marker, radius, 0.0, TAU, 20, Color(tint, alpha), 1.5, true)
	canvas.draw_circle(marker, 2.0, Color(tint, alpha), true, -1.0, true)
