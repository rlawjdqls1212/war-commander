extends RefCounted

const Transport = preload("res://scripts/infantry_transport.gd")
const LINE_UNITS := ["infantry", "light_infantry", "tank", "support_tank", "reserve_tank"]
const SUPPORT_UNITS := ["mg_team", "recon", "recon_inf", "atgm", "aa", "artillery", "field_engineers"]
const STORY_DETACHMENTS := ["munsan_reserve", "depot_reserve", "add_trials"]


static func _direction(team : int, difficulty : String) -> int:
	match difficulty:
		"easy": return 1 if team == 0 else -1
		"hard": return -1 if team == 0 else 1
		_: return 0


static func reserve_count(kind : String, count : int, team : int, difficulty : String) -> int:
	if count < 2 or (kind not in LINE_UNITS and kind not in SUPPORT_UNITS):
		return count
	var delta : int = roundi(count / 3.0) * _direction(team, difficulty)
	return clampi(count + delta, 1, 50)


# A carrier and its passengers are one formation on the deployment map.
static func _ordinary_role(record : Dictionary) -> String:
	var kind : String = str(record.type)
	var cargo : Array = record.get("cargo", [])
	var role : String = kind
	if not cargo.is_empty():
		if kind not in ["transport", "heavy_transport"]:
			return ""
		role = str(cargo[0].type)
	for unit in Transport.flatten([record]):
		if not str(unit.get("mission_role", "")).is_empty() or unit.has("deployment_position") or unit.has("support_origin"):
			return ""
		if not is_same(unit, record) and unit.type not in LINE_UNITS and unit.type not in SUPPORT_UNITS:
			return ""
	return role


# Called once on a newly issued formation, before its supply and readiness are computed.
static func apply(group : Dictionary, difficulty : String) -> void:
	var direction : int = _direction(int(group.team), difficulty)
	if direction == 0 or group.id in STORY_DETACHMENTS:
		return
	for kind in group.stock:
		group.stock[kind] = reserve_count(kind, int(group.stock[kind]), int(group.team), difficulty)

	var roster : Array = group.roster
	var line_indices : Array[int] = []
	var support_indices : Array[int] = []
	for index in range(roster.size()):
		var role : String = _ordinary_role(roster[index])
		if role in LINE_UNITS:
			line_indices.append(index)
		elif role in SUPPORT_UNITS:
			support_indices.append(index)
	line_indices.append_array(support_indices)
	var eligible : int = line_indices.size()
	if eligible == 0:
		return
	var change : int = maxi(1, roundi(eligible / 3.0))
	if direction < 0:
		# Keep a guard in small detachments; remove whole packages back-to-front.
		change = mini(change, eligible - 1)
		var removed : Array[int] = line_indices.slice(0, change)
		removed.sort()
		removed.reverse()
		for index in removed:
			roster.remove_at(index)
	else:
		var used_ids : Dictionary = {}
		for unit in Transport.flatten(roster):
			used_ids[str(unit.uid)] = true
		var serial : int = 1
		for index in line_indices.slice(0, change):
			var extra : Dictionary = roster[index].duplicate(true)
			for unit in Transport.flatten([extra]):
				var uid : String = "%s_difficulty_%d" % [group.id, serial]
				while used_ids.has(uid):
					serial += 1
					uid = "%s_difficulty_%d" % [group.id, serial]
				unit.uid = uid
				used_ids[uid] = true
				serial += 1
			roster.append(extra)
	group.authorized_strength = Transport.strength(roster)
