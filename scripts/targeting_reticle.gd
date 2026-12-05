extends RefCounted

const GameLocale = preload("res://scripts/game_locale.gd")

const BLUE = Color("74d6e5")
const GOLD = Color("edc682")
const RED = Color("f18a76")
var _confirmed : Dictionary = {}
var _confirmed_until : float = -1.0
var _status_key : Array = []
var _status_cache : Dictionary = {}
var _status_until : float = -1.0


func aiming_mode(artillery : bool, attack : bool, command : String) -> String:
	if artillery:
		return "artillery"
	if command == "fire":
		return "fire"
	if attack:
		return "attack"
	return ""


func clear() -> void:
	_confirmed.clear()
	_confirmed_until = -1.0
	invalidate_status()


func invalidate_status() -> void:
	_status_key.clear()
	_status_until = -1.0


func confirm(state : Dictionary, clock : float) -> void:
	if state.is_empty():
		return
	_confirmed = state.duplicate()
	_confirmed["confirmed"] = true
	_confirmed_until = clock + 0.85


func state(sim, pointer : Vector2, ground : Vector2, project : Callable, mode : String, clock : float) -> Dictionary:
	if sim == null:
		return {}
	var selected : Array = sim.get_selected()
	var hovered : Dictionary = _hovered_enemy(sim, pointer, project) if not selected.is_empty() or mode == "artillery" else {}
	if not mode.is_empty():
		return _preview(sim, ground, hovered, project, mode, clock)
	if (
		clock < _confirmed_until
		and (hovered.is_empty() or int(hovered.id) == int(_confirmed.get("target_id", -1)))
		and (not selected.is_empty() or _confirmed.get("mode") == "artillery")
		and _confirmed.get("selection", []) == sim.selected_ids
	):
		var target : Dictionary = _visible_enemy(sim, int(_confirmed.get("target_id", -1)))
		if int(_confirmed.get("target_id", -1)) < 0 or not target.is_empty():
			var result : Dictionary = _preview(sim, _confirmed.world_pos, target, project, str(_confirmed.mode), clock)
			if result.is_empty():
				return {}
			result["confirmed"] = true
			result["opacity"] = clampf((_confirmed_until - clock) / 0.35, 0.0, 1.0)
			return result
	if not hovered.is_empty():
		return _preview(sim, hovered.pos, hovered, project, "attack", clock)

	if selected.size() > 4:
		return {}
	for shooter in selected:
		if str(shooter.get("order", "")) != "attack":
			continue
		var target : Dictionary = _visible_enemy(sim, int(shooter.get("attack_target", -1)))
		if target.is_empty():
			continue
		var status : Dictionary = _target_status(sim, target.pos, target, "attack", clock)
		if not int(shooter.id) in status.get("capable_unit_ids", []):
			continue
		var result : Dictionary = _preview(sim, target.pos, target, project, "attack", clock)
		if result.is_empty():
			return {}
		result["engaged"] = true
		result["title"] = GameLocale.text("교전 대상 · ") + str(target.get("display_name", target.type))
		return result
	return {}


func _hovered_enemy(sim, pointer : Vector2, project : Callable) -> Dictionary:
	var nearest : Dictionary = {}
	var distance : float = 28.0 * 28.0
	for unit in sim.units:
		if not unit.alive or int(unit.team) != 1 or not sim.is_unit_visible(unit):
			continue
		var point : Vector2 = project.call(unit.pos, unit)
		if not point.is_finite():
			continue
		var amount : float = point.distance_squared_to(pointer)
		if amount < distance:
			distance = amount
			nearest = unit
	return nearest


func _visible_enemy(sim, id : int) -> Dictionary:
	if id < 0:
		return {}
	for unit in sim.units:
		if int(unit.id) == id and unit.alive and int(unit.team) == 1 and sim.is_unit_visible(unit):
			return unit
	return {}


func _preview(sim, ground : Vector2, target : Dictionary, project : Callable, mode : String, clock : float) -> Dictionary:
	var point : Vector2 = target.pos if not target.is_empty() else ground
	var screen : Vector2 = project.call(point, target)
	if not screen.is_finite():
		return {}
	var status : Dictionary = _target_status(sim, point, target, mode, clock)
	var title : String = {"attack" : GameLocale.text("공격 이동 지점"), "fire" : GameLocale.text("지점 사격"), "artillery" : GameLocale.text("포격 목표 지정")}.get(mode, GameLocale.text("목표 지정"))
	if not target.is_empty():
		title = (GameLocale.text("포격 대상 · ") if mode == "artillery" else GameLocale.text("사격 대상 · ")) + str(target.get("display_name", target.type))
	var reason : String = str(status.get("status", "empty"))
	var detail : String = str(status.get("label", GameLocale.text("부대를 선택하십시오")))
	if reason == "setup":
		detail = GameLocale.text("이동 중 · 정지 후 방열") if detail == GameLocale.text("이동 중") else GameLocale.text("방열 중 · %.1f초 남음") % float(status.get("setup_remaining", 0.0))
	elif reason == "reload":
		detail = GameLocale.text("재장전 중 · %.1f초") % float(status.get("reload_remaining", 0.0))
	elif reason == "align":
		detail = GameLocale.text(detail)
	elif reason == "range" and mode == "attack":
		detail = GameLocale.text("공격 이동 · 사거리로 접근")
	elif reason == "ready":
		detail = GameLocale.text("사격 가능") if mode != "attack" or not target.is_empty() else GameLocale.text("공격 이동 · 접촉 시 교전")
		if float(status.get("aim_remaining", 0.0)) > 0.05 and (mode != "attack" or not target.is_empty()):
			detail = (GameLocale.text("조준 중 · %.1f초") if bool(status.get("aim_active", false)) else GameLocale.text("조준 필요 · %.1f초")) % float(status.aim_remaining)
	var distance : String = ""
	if float(status.get("range_m", 0.0)) > 0.0:
		distance = GameLocale.text("거리 %dm · 사거리 %dm") % [roundi(float(status.get("distance_m", 0.0))), roundi(float(status.range_m))]
	var armor_text : String = ""
	var armor_result : Dictionary = status.get("armor_result", {})
	if not armor_result.is_empty() and str(armor_result.get("face", "none")) != "none":
		var face : String = {"front" : GameLocale.text("정면"), "side" : GameLocale.text("측면"), "rear" : GameLocale.text("후면"), "top" : GameLocale.text("상부")}.get(str(armor_result.face), GameLocale.text("장갑"))
		if str(armor_result.get("family", "HE")) in ["KE", "HEAT"]:
			var outcome : String = GameLocale.text("관통") if bool(armor_result.get("penetrated", false)) else GameLocale.text("최소 피해") if bool(armor_result.get("chip_damage", false)) else GameLocale.text("관통 불가")
			armor_text = GameLocale.text("%s 장갑 %s · %s AP %s · %s") % [face, String.num(float(armor_result.get("armor", 0.0)), 1).trim_suffix(".0"), str(armor_result.family), String.num(float(armor_result.get("effective_ap", 0.0)), 1).trim_suffix(".0"), outcome]
	var color : Color = GOLD if mode in ["fire", "artillery"] else BLUE
	if not target.is_empty():
		color = RED
	if reason in ["range", "blocked", "setup", "reload", "align", "no_ammo", "no_weapon", "armor_stopped"]:
		color = GOLD if reason in ["range", "setup", "reload", "align"] else RED
	return {"world_pos" : point, "screen_pos" : screen, "target_id" : int(target.get("id", -1)), "mode" : mode, "title" : title, "detail" : detail, "distance" : distance, "armor" : armor_text, "status" : reason, "rocket_alignment_note" : str(status.get("rocket_alignment_note", "")), "color" : color, "opacity" : 1.0, "confirmed" : false, "engaged" : false, "selection" : sim.selected_ids.duplicate()}


func _target_status(sim, point : Vector2, target : Dictionary, mode : String, clock : float) -> Dictionary:
	var key : Array = [point, int(target.get("id", -1)), mode, sim.selected_ids.duplicate(), sim.get("_visibility_generation")]
	if key != _status_key or clock >= _status_until:
		_status_key = key
		_status_cache = sim.get_targeting_status(point, target, mode) if sim.has_method("get_targeting_status") else {}
		_status_until = clock + 0.1
	return _status_cache


func draw(canvas : CanvasItem, data : Dictionary, font : Font, bounds : Rect2) -> void:
	if data.is_empty():
		return
	var center : Vector2 = data.screen_pos
	if not center.is_finite() or not bounds.grow(40.0).has_point(center):
		return
	var radius : float = 30.0 if data.mode == "artillery" else 23.0
	if bool(data.get("confirmed", false)) or bool(data.get("engaged", false)):
		radius = 19.0
	var lines = PackedVector2Array()
	for quarter in range(4):
		var start : float = quarter * PI * 0.5 + 0.13
		for index in range(7):
			var first : float = start + index * (PI * 0.5 - 0.26) / 7.0
			var last : float = start + (index + 1) * (PI * 0.5 - 0.26) / 7.0
			lines.append(center + Vector2.from_angle(first) * radius)
			lines.append(center + Vector2.from_angle(last) * radius)
	for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		lines.append(center + direction * 5.0)
		lines.append(center + direction * 13.0)
		lines.append(center + direction * (radius + 5.0))
		lines.append(center + direction * (radius + 16.0))
		var tick : Vector2 = direction.orthogonal() * 3.0
		lines.append(center + direction * (radius + 11.0) - tick)
		lines.append(center + direction * (radius + 11.0) + tick)
	for sign_x in [-1.0, 1.0]:
		for sign_y in [-1.0, 1.0]:
			var corner : Vector2 = center + Vector2(sign_x, sign_y) * (radius + 7.0)
			lines.append(corner - Vector2(sign_x * 8.0, 0))
			lines.append(corner)
			lines.append(corner)
			lines.append(corner - Vector2(0, sign_y * 8.0))
	var opacity : float = float(data.get("opacity", 1.0))
	var color : Color = data.color
	canvas.draw_multiline(lines, Color(0.015, 0.025, 0.025, 0.75 * opacity), 3.8, true)
	canvas.draw_multiline(lines, Color(color, opacity), 1.4, true)
	canvas.draw_circle(center, 1.8, Color(color, opacity))
	var rows : Array[String] = [str(data.title), str(data.detail)]
	if not str(data.get("rocket_alignment_note", "")).is_empty():
		rows.append(str(data.rocket_alignment_note))
	if not str(data.distance).is_empty():
		rows.append(str(data.distance))
	if not str(data.get("armor", "")).is_empty():
		rows.append(str(data.armor))
	for index in range(rows.size()):
		rows[index] = GameLocale.text(rows[index])
	var width : float = 0.0
	for row in rows:
		width = maxf(width, font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	var label_size : Vector2 = Vector2(width + 18.0, rows.size() * 18.0 + 12.0)
	var label_pos : Vector2 = center + Vector2(radius + 20.0, -radius - 22.0)
	if center.x > bounds.get_center().x:
		label_pos.x = center.x - radius - label_size.x - 20.0
	label_pos = label_pos.clamp(bounds.position + Vector2(6, 6), (bounds.end - label_size - Vector2(6, 6)).max(bounds.position + Vector2(6, 6)))
	canvas.draw_rect(Rect2(label_pos, label_size), Color(0.025, 0.045, 0.045, 0.9 * opacity))
	canvas.draw_rect(Rect2(label_pos, label_size), Color(color, 0.55 * opacity), false, 1.0)
	for index in range(rows.size()):
		canvas.draw_string(font, label_pos + Vector2(9, 19 + index * 18), rows[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(color if index == 0 else Color("eceddd"), opacity))
