extends RefCounted

const GameLocale = preload("res://scripts/game_locale.gd")
const LOW_COLOR := Color("ffd173")
const EMPTY_COLOR := Color("ff8470")
const SLOT_WIDTH := 16
const LOW_RATIO := 0.25
# Fuel pump, cartridge and supply crate. Pairs of points are independent lines.
const GLYPHS := [
	[Vector2(-5,4),Vector2(2,4), Vector2(-4,4),Vector2(-4,-5), Vector2(-4,-5),Vector2(1,-5),
		Vector2(1,-5),Vector2(1,4), Vector2(-4,-1),Vector2(1,-1), Vector2(1,0),Vector2(3,0),
		Vector2(3,0),Vector2(3,3), Vector2(3,3),Vector2(5,3), Vector2(5,3),Vector2(5,-2),
		Vector2(5,-2),Vector2(3,-5)],
	[Vector2(-3,3),Vector2(-3,-2), Vector2(-3,-2),Vector2(0,-6), Vector2(0,-6),Vector2(3,-2),
		Vector2(3,-2),Vector2(3,3), Vector2(-4,4),Vector2(4,4), Vector2(-3,1),Vector2(3,1)],
	[Vector2(-5,-3),Vector2(4,-3), Vector2(4,-3),Vector2(4,4), Vector2(4,4),Vector2(-5,4),
		Vector2(-5,4),Vector2(-5,-3), Vector2(-5,-3),Vector2(4,4), Vector2(4,-3),Vector2(-5,4)]
]
const LOW_TEXT := ["연료 부족", "무장 탄약 부족", "보급품 부족"]
const EMPTY_TEXT := ["연료 고갈", "전 무장 탄약 고갈", "보급품 고갈"]


static func _level(remaining : float, capacity : float) -> int:
	if not is_finite(capacity) or not is_finite(remaining) or capacity <= 0.0 or remaining > capacity * LOW_RATIO:
		return 0
	return 2 if remaining <= 0.0 else 1


static func levels(unit : Dictionary) -> Vector3i:
	if int(unit.team) != 0:
		return Vector3i.ZERO
	var result := Vector3i.ZERO
	if float(unit.fuel_burn) > 0.0:
		result.x = _level(float(unit.fuel), float(unit.max_fuel))
	var critical_weapon := false
	var has_rounds := false
	for weapon in unit.weapons:
		if int(weapon.max_ammo) <= 0:
			continue
		critical_weapon = critical_weapon or _level(float(weapon.ammo), float(weapon.max_ammo)) > 0
		has_rounds = has_rounds or int(weapon.ammo) > 0
	if critical_weapon:
		result.y = 1 if has_rounds else 2
	if unit.type in ["supply", "fob"]:
		result.z = _level(float(unit.supply), float(unit.supply_capacity))
	return result


static func width(alerts : Vector3i) -> int:
	return SLOT_WIDTH * (int(alerts.x > 0) + int(alerts.y > 0) + int(alerts.z > 0))


static func description(alerts : Vector3i) -> String:
	var parts := PackedStringArray()
	for index in 3:
		if alerts[index] > 0:
			parts.append(GameLocale.text(EMPTY_TEXT[index] if alerts[index] == 2 else LOW_TEXT[index]))
	return " · ".join(parts)


static func append_glyphs(alerts : Vector3i, first : Vector2, low : PackedVector2Array, empty : PackedVector2Array) -> void:
	var position := first
	for index in 3:
		var level := alerts[index]
		if level == 0:
			continue
		var lines := empty if level == 2 else low
		for point : Vector2 in GLYPHS[index]:
			lines.append(position + point)
		if level == 2:
			lines.append(position + Vector2(-5,7))
			lines.append(position + Vector2(5,7))
		position.x += SLOT_WIDTH


static func draw_glyphs(canvas : Control, low : PackedVector2Array, empty : PackedVector2Array) -> void:
	if not low.is_empty():
		canvas.draw_multiline(low, LOW_COLOR, 1.6)
	if not empty.is_empty():
		canvas.draw_multiline(empty, EMPTY_COLOR, 1.8)
