extends RefCounted


const VERSION : int = 1
const MAX_EXPERIENCE : float = 100000.0
const THRESHOLDS : Array[float] = [0.0, 20.0, 60.0, 120.0, 200.0]
const LABELS : Array[String] = ["신병", "훈련병", "숙련병", "베테랑", "정예"]
const ENGLISH_LABELS : Array[String] = ["Rookie", "Trained", "Hardened", "Veteran", "Elite"]
const CHEVRONS : Array[String] = ["·", "›", "»", "»›", "»»"]

# The original manual describes the affected abilities. These coefficients and
# combat XP thresholds are this project's balance values.
const ACCURACY : Array[float] = [0.90, 1.00, 1.10, 1.20, 1.30]
const RELOAD : Array[float] = [1.10, 1.00, 0.93, 0.86, 0.80]
const AIM : Array[float] = [1.12, 1.00, 0.90, 0.80, 0.70]
const OPTICS : Array[float] = [0.95, 1.00, 1.04, 1.08, 1.12]
const MORALE_RECOVERY : Array[float] = [0.025, 0.033, 0.041, 0.050, 0.060]
const SUPPRESSION : Array[float] = [1.10, 1.00, 0.90, 0.80, 0.70]
const ARTILLERY_DISPERSION : Array[float] = [1.12, 1.00, 0.92, 0.84, 0.76]


static func configure(unit : Dictionary, record : Dictionary = {}) -> void:
	var saved_level : int = clampi(int(record.get("veterancy", 1)), 0, 4)
	var experience : float = _experience(record.get("experience", 0.0))
	var base : int = saved_level
	var offset : float = experience
	if int(record.get("veterancy_version", 0)) == VERSION and record.has("base_veterancy") and record.has("veterancy_xp_offset"):
		base = clampi(int(record.base_veterancy), 0, 4)
		offset = clampf(_experience(record.veterancy_xp_offset), 0.0, experience)
	elif saved_level < 4:
		# Legacy ranks already include their full 25-XP promotions. Keep only the
		# unspent remainder so re-entering battle cannot award those ranks again.
		var remainder : float = fmod(experience, 25.0)
		var next_gap : float = THRESHOLDS[saved_level + 1] - THRESHOLDS[saved_level]
		if remainder < next_gap:
			offset = experience - remainder
	unit["base_veterancy"] = base
	unit["experience"] = experience
	unit["veterancy_xp_offset"] = offset
	unit["veterancy_version"] = VERSION
	unit["veterancy"] = _level_from_experience(base, experience - offset)


static func award_experience(unit : Dictionary, amount : float) -> bool:
	if not is_finite(amount) or amount <= 0.0:
		return false
	if int(unit.get("veterancy_version", 0)) != VERSION or not unit.has("base_veterancy") or not unit.has("veterancy_xp_offset"):
		configure(unit, unit)
	var previous : int = _level(unit)
	var earned : float = _experience(unit.get("experience", 0.0)) + amount
	var overflow : float = maxf(0.0, earned - MAX_EXPERIENCE)
	unit["experience"] = minf(MAX_EXPERIENCE, earned)
	# The saved lifetime counter is bounded, while new combat XP remains usable
	# for legacy soldiers whose already-spent XP reached that counter's limit.
	unit["veterancy_xp_offset"] = maxf(0.0, float(unit.veterancy_xp_offset) - overflow)
	unit["veterancy"] = _level_from_experience(int(unit.base_veterancy), float(unit.experience) - float(unit.veterancy_xp_offset))
	return int(unit.veterancy) > previous


static func record_fields(unit : Dictionary) -> Dictionary:
	var state : Dictionary = {}
	configure(state, unit)
	return state


static func get_status(unit : Dictionary) -> Dictionary:
	var state : Dictionary = record_fields(unit)
	var level : int = int(state.veterancy)
	var maximum : bool = level == 4
	var experience : float = float(state.experience)
	var current_threshold : float = float(state.veterancy_xp_offset) + THRESHOLDS[level] - THRESHOLDS[int(state.base_veterancy)]
	var next_threshold : float = current_threshold if maximum else float(state.veterancy_xp_offset) + THRESHOLDS[level + 1] - THRESHOLDS[int(state.base_veterancy)]
	var progress_max : float = maxf(0.0, next_threshold - current_threshold)
	var level_xp : float = maxf(0.0, experience - current_threshold)
	var effects : Dictionary = {"accuracy" : ACCURACY[level], "reload" : RELOAD[level], "aim" : AIM[level], "optics" : OPTICS[level], "morale_recovery" : MORALE_RECOVERY[level], "suppression" : SUPPRESSION[level], "artillery_dispersion" : ARTILLERY_DISPERSION[level]}
	var summary : String = "명중률 ×%.2f · 재장전 시간 ×%.2f · 조준 시간 ×%.2f\n탐지 거리 ×%.2f · 제압 피해 ×%.2f · 사기 회복 %.3f/초\n포격 분산 ×%.2f" % [ACCURACY[level], RELOAD[level], AIM[level], OPTICS[level], SUPPRESSION[level], MORALE_RECOVERY[level], ARTILLERY_DISPERSION[level]]
	return {"level" : level, "label" : LABELS[level], "english_label" : ENGLISH_LABELS[level], "chevrons" : CHEVRONS[level], "experience" : experience, "total_xp" : experience, "current_threshold" : current_threshold, "next_threshold" : next_threshold, "level_xp" : level_xp, "progress_max" : progress_max, "xp_remaining" : 0.0 if maximum else maxf(0.0, next_threshold - experience), "progress" : 1.0 if maximum else clampf(level_xp / maxf(1.0, progress_max), 0.0, 1.0), "at_max" : maximum, "next_label" : "" if maximum else LABELS[level + 1], "effects" : effects, "effect_summary" : summary}


static func accuracy_multiplier(unit : Dictionary) -> float:
	return ACCURACY[_level(unit)]


static func reload_multiplier(unit : Dictionary) -> float:
	return RELOAD[_level(unit)]


static func aim_multiplier(unit : Dictionary) -> float:
	return AIM[_level(unit)]


static func optics_multiplier(unit : Dictionary) -> float:
	return OPTICS[_level(unit)]


static func morale_recovery(unit : Dictionary) -> float:
	return MORALE_RECOVERY[_level(unit)]


static func suppression_multiplier(unit : Dictionary) -> float:
	return SUPPRESSION[_level(unit)]


static func artillery_dispersion_multiplier(unit : Dictionary) -> float:
	return ARTILLERY_DISPERSION[_level(unit)]


static func _level(unit : Dictionary) -> int:
	return clampi(int(unit.get("veterancy", 1)), 0, 4)


static func _level_from_experience(base : int, earned : float) -> int:
	var score : float = THRESHOLDS[base] + maxf(0.0, earned)
	var level : int = base
	while level < 4 and score >= THRESHOLDS[level + 1]:
		level += 1
	return level


static func _experience(value : Variant) -> float:
	var result : float = float(value)
	return clampf(result, 0.0, MAX_EXPERIENCE) if is_finite(result) else 0.0
