extends RefCounted








const METRES_PER_MAP_UNIT : float = 5.0
const KE_STEP_METRES : float = 175.0
const KE_AP_CAP : float = 30.0
const FACING_HALF_ANGLE : float = PI * 0.25


static func facing(target : Dictionary, origin : Vector2, top_attack : bool = false) -> String:
	if top_attack:
		return "top"
	var incoming : float = Vector2(target.pos).direction_to(origin).angle()
	var difference : float = absf(wrapf(incoming - float(target.get("facing", 0.0)), -PI, PI))
	if difference <= FACING_HALF_ANGLE + 1e-06:
		return "front"
	if difference >= PI - FACING_HALF_ANGLE - 1e-06:
		return "rear"
	return "side"


static func effective_ke_ap(base_ap : float, maximum_range : float, distance : float) -> float:
	var increments : float = floorf(maxf(0.0, maximum_range - distance) * METRES_PER_MAP_UNIT / KE_STEP_METRES + 1e-06)
	return clampf(base_ap + increments, 0.0, KE_AP_CAP)


static func ap_damage(family : String, penetration : float, armor : float) -> float:
	if penetration <= 0.0:
		return 0.0
	if armor <= 0.0:
		return penetration * 2.0
	if armor <= 1.0:
		return penetration
	var difference : float = penetration - armor
	if family == "KE":
		return 0.0 if difference < 0.0 else 1.0 + difference * 0.5
	if difference <= 0.0:
		return 1.0
	var damage : float = 1.0 + minf(difference, 10.0) * 0.5 + maxf(0.0, difference - 10.0)
	if armor >= 21.0 and difference > 5.0:
		damage += 0.5
	return damage


static func weapon_family(weapon : Dictionary) -> String:
	if float(weapon.get("ap", 0.0)) <= 0.0:
		return "HE"
	return "KE" if str(weapon.get("kind", "")) in ["ke", "autocannon", "small_arms"] else "HEAT"




static func can_damage(attacker : Dictionary, target : Dictionary, weapon : Dictionary, infantry : bool = false) -> bool:
	var domain : String = "ground" if bool(target.get("landed", false)) else str(target.get("domain", "ground"))
	if domain != "ground" or infantry:
		return true
	var kind : String = str(weapon.get("kind", ""))
	var penetration : float = maxf(0.0, float(weapon.get("ap", 0.0)))
	var kinetic : bool = kind == "ke" or kind == "autocannon" or kind == "small_arms"


	if penetration > 0.0 and not kinetic:
		return true
	if penetration <= 0.0:
		if float(weapon.get("he", 0.0)) <= 0.0:
			return false
		if kind == "artillery" or kind == "bomb":
			return true
	var source : Vector2 = attacker.get("pos", target.pos)
	var top_attack : bool = bool(weapon.get("top_attack", false)) or kind == "artillery" or kind == "bomb"
	var armor : float = maxf(0.0, float(target.get("armor", {}).get(facing(target, source, top_attack), 0.0)))
	if penetration <= 0.0:
		return armor < 2.0 if kind == "small_arms" else armor <= 2.0
	if armor <= 1.0 or minf(penetration, KE_AP_CAP) >= armor:
		return true
	if armor > KE_AP_CAP:
		return false
	return effective_ke_ap(penetration, float(weapon.get("range", 0.0)), source.distance_to(target.pos)) >= armor


static func evaluate(attacker : Dictionary, target : Dictionary, weapon : Dictionary, infantry : bool = false, cover : float = 1.0) -> Dictionary:
	var kind : String = str(weapon.get("kind", ""))
	var base_ap : float = maxf(0.0, float(weapon.get("ap", 0.0)))
	var family : String = weapon_family(weapon)
	var source : Vector2 = attacker.get("pos", target.pos)
	var distance : float = source.distance_to(target.pos)
	var penetration : float = effective_ke_ap(base_ap, float(weapon.get("range", 0.0)), distance) if family == "KE" else base_ap
	var top_attack : bool = bool(weapon.get("top_attack", false)) or kind in ["artillery", "bomb"]
	var face : String = facing(target, source, top_attack)
	var armor : float = maxf(0.0, float(target.get("armor", {}).get(face, 0.0)))
	var domain : String = "ground" if bool(target.get("landed", false)) else str(target.get("domain", "ground"))
	var result : Dictionary = {"family" : family, "face" : face, "armor" : armor, "base_ap" : base_ap, "effective_ap" : penetration, "range_bonus" : penetration - base_ap if family == "KE" else 0.0, "penetrated" : false, "chip_damage" : false, "effective" : false, "damage" : 0.0, "raw_damage" : 0.0, "reason" : "armor_stopped"}
	var damage : float = 0.0
	var high_explosive : float = maxf(0.0, float(weapon.get("he", 0.0)))
	if domain != "ground":
		damage = maxf(0.2, high_explosive)
		result.family = "HE"
		result.face = "none"
		result.armor = 0.0
		result.reason = "air_target"
	elif infantry:
		damage = maxf(0.15, high_explosive * 1.15)
		result.family = "HE"
		result.face = "none"
		result.armor = 0.0
		result.reason = "soft_target"
	elif family != "HE":
		damage = ap_damage(family, penetration, armor)
		result.penetrated = damage > 0.0 and penetration >= armor
		result.chip_damage = family == "HEAT" and penetration < armor and damage > 0.0
		result.reason = "heat_chip" if result.chip_damage else "penetration" if result.penetrated else "armor_stopped"
	else :
		damage = _he_damage(kind, high_explosive, armor)
		result.reason = "high_explosive" if damage > 0.0 else "armor_stopped"
	result.raw_damage = damage


	var apply_cover : bool = domain == "ground" and (infantry or family == "HE")
	result.damage = damage * (clampf(cover, 0.0, 1.0) if apply_cover else 1.0)
	result.effective = float(result.damage) > 0.0
	return result


static func _he_damage(kind : String, high_explosive : float, armor : float) -> float:
	if kind == "small_arms":
		if armor >= 2.0:
			return 0.0
		if armor >= 1.0:
			return high_explosive * (0.5 if high_explosive >= 0.75 else 0.1)
		return high_explosive
	if armor <= 1.0:
		return high_explosive
	if kind in ["artillery", "bomb"]:
		return high_explosive / maxf(1.0, armor * 1.8)
	return high_explosive * 0.6 if armor <= 2.0 else 0.0
