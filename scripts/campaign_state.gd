class_name CampaignState
extends RefCounted



const SAVE_PATH : String = "user://panmunjom_1976_campaign.json"
const SAVE_VERSION : int = 9
const Difficulty = preload("res://scripts/campaign_difficulty.gd")
const DIFFICULTY_LABELS : Dictionary = {"easy": "쉬움", "normal": "중간", "hard": "어려움"}
const BATTLE_COST : int = 0
const POINT_CAP : int = 100
const SUPPORT_DAY : int = 4
const Scenario = preload("res://scripts/scenario_panmunjom_1976.gd")
const MAX_GROUP_AP : int = 5
const UnitData = preload("res://scripts/unit_catalog.gd")
const InfantryTransport = preload("res://scripts/infantry_transport.gd")
const Divisions = preload("res://scripts/campaign_divisions.gd")
const UnitVeterancy = preload("res://scripts/unit_veterancy.gd")

const UNIT_TYPES : Array[String] = Scenario.PLAYABLE_TYPES
const NEW_RESERVES_V3 : Array[String] = ["light_infantry", "mg_team", "scout_helicopter", "heavy_transport", "support_tank"]
const AIR_DEFENSE_RESERVES : Array[String] = ["aa", "radar_aa"]
const LEGACY_COMMAND_TYPES : Array[String] = ["command", "command_inf"]
const FORMATION_KINDS : Array[String] = ["armor", "mechanized", "support", "aviation"]
const TOWED_RESERVES : Dictionary = {
	"armor" : {"towed_artillery" : 1, "towed_at" : 2},
	"mechanized" : {"towed_artillery" : 1, "towed_at" : 2},
	"support" : {"towed_artillery" : 2, "towed_at" : 2}
}

var day : int = 1
var difficulty : String = "normal"
var max_days : int = Scenario.MAX_CAMPAIGN_DAYS
var political_points : int = 30
var sectors : Array[Dictionary] = []
var selected_sector : String = Scenario.MISSION_SECTOR
var campaign_over : bool = false
var campaign_won : bool = false
var completed_battles : int = 0
var history : Array[String] = []
var battle_active : bool = false
var battlegroups : Array[Dictionary] = []
var selected_group : String = "engineer_task_force"
var pending_battle : Dictionary = {}
var days_until_support : int = 3
var phase : String = "orders"
var campaign_objective : String = Scenario.OBJECTIVE
var scenario_id : String = Scenario.ID
var scenario_escalated : bool = false
var mission_completed : bool = false
var campaign_stage : int = 0
var _unit_definitions : Dictionary = UnitData.build()
var _mission_cache_key : Array = []
var _mission_cache : Dictionary = {}
var mission_stage : int:
	get: return campaign_stage
	set(value): campaign_stage = clampi(value,0,3)
var completed_missions : Array[String] = []
var last_mission_report : Dictionary = {}
var recruitment_costs : Dictionary = {}
var refit_cost : int = 0
var move_ap_cost : int = 2
var battle_ap_cost : int = 1
var refit_ap_cost : int = 5
var rest_ap_cost : int = 2
var battle_pp_cost : int = 0
var original_rules : Dictionary = {"initial_political_points" : 30, "max_turn_count" : 4, "moral_points_to_reach" : 300, "ground_max_ap" : 5, "move_ap_cost" : 2, "attack_ap_cost" : 1, "rest_ap_cost" : 2, "refit_ap_cost" : 5}

var _active_sector : String = ""
var _active_group : String = ""
var _active_enemy : String = ""
var _participant_ids : Array = [[], []]
var _battle_origin : String = ""
var _battle_defending : bool = false
var _battle_cost_paid : int = 0
var _battle_ap_paid : int = 0
var _battle_ap_payer : String = ""
var _support_arrived : bool = false
var _enemy_action_day : int = 0


func _init() -> void:
	for id in Divisions.RECRUITABLE:
		recruitment_costs[id] = int(Divisions.RECRUITABLE[id].cost)
	reset()


func reset() -> void:
	reset_with_difficulty("normal")


func difficulty_label() -> String:
	return DIFFICULTY_LABELS[difficulty]


func reset_with_difficulty(level : String) -> void:
	difficulty = level if DIFFICULTY_LABELS.has(level) else "normal"
	day = 1
	max_days = Scenario.MAX_CAMPAIGN_DAYS
	political_points = 30
	selected_sector = Scenario.MISSION_SECTOR
	selected_group = "engineer_task_force"
	scenario_id = Scenario.ID
	scenario_escalated = false
	mission_completed = false
	campaign_stage = 0
	completed_missions.clear()
	last_mission_report.clear()
	campaign_objective = Scenario.OBJECTIVE
	campaign_over = false
	campaign_won = false
	completed_battles = 0
	battle_active = false
	pending_battle = {}
	phase = "orders"
	days_until_support = SUPPORT_DAY - day
	_support_arrived = false
	_enemy_action_day = 0
	_clear_battle()
	sectors = Scenario.sectors()
	battlegroups.clear()
	for specification in Scenario.group_specs():
		battlegroups.append(_make_group(str(specification.id), str(specification.name), int(specification.team), str(specification.sector), str(specification.kind), specification))
	history = [Scenario.OPENING_LOG]


func get_current_mission() -> Dictionary:
	var key : Array = [campaign_stage, last_mission_report.get("depot_records", -1), last_mission_report.get("mission_id", "")]
	if key != _mission_cache_key:
		_mission_cache_key = key
		_mission_cache = _build_current_mission()
	return _mission_cache.duplicate(true)


func _build_current_mission() -> Dictionary:
	var definition : Dictionary = Scenario.mission_at(campaign_stage)
	var records : int = int(last_mission_report.get("depot_records", -1))
	var evidence : String = Scenario.depot_evidence_note(records)
	if not evidence.is_empty():
		if definition.id == "kaesong_capture":
			definition.intelligence += "\n" + evidence
			definition["depot_records"] = records
		elif definition.id == "covert_supply" and last_mission_report.get("mission_id") == "covert_supply":
			definition.aftermath += "\n" + evidence
	definition["enemy_intel"] = definition.intelligence
	definition["stage"] = campaign_stage
	definition["total_stages"] = Scenario.missions().size()
	return definition


func get_campaign_briefing() -> Dictionary:
	return get_current_mission()


func get_current_briefing() -> Dictionary:
	return get_current_mission()


func opening_force_counts(level : String) -> Vector2i:
	var opening : Dictionary = Scenario.mission_at(0)
	var counts := Vector2i.ZERO
	for spec in Scenario.group_specs():
		if spec.id == (opening.group_id if spec.team == 0 else opening.enemy_id) or spec.sector == opening.sector:
			var group := _make_group(spec.id, spec.name, spec.team, spec.sector, spec.kind, spec, level)
			if spec.team == 0:
				_prepare_group_transport(group)
			counts[int(spec.team)] += roster_strength(group.roster)
	return counts


func _make_group(id : String, name_text : String, team : int, sector : String, kind : String, specification : Dictionary = {}, level : String = "") -> Dictionary:
	var template : Dictionary = Scenario.group_template(kind)
	var types : Array = specification.get("types", template.types)
	var stock : Dictionary = specification.get("stock", template.stock).duplicate(true)
	for type_name in stock.keys():
		var definition : Dictionary = _unit_definitions.get(type_name, {})
		if team == 1:
			definition = definition.get("red_variant", definition)
		if not UNIT_TYPES.has(str(type_name)) or not bool(definition.get("deployable", true)):
			stock.erase(type_name)
	var roster : Array[Dictionary] = []
	for index in range(types.size()):
		var type_name : String = str(types[index])
		var definition : Dictionary = _unit_definitions.get(type_name, {})
		if team == 1:
			definition = definition.get("red_variant", definition)
		if not UNIT_TYPES.has(type_name) or not bool(definition.get("deployable", true)):
			continue
		roster.append({"uid" : "%s_%d" % [id, index + 1], "type" : type_name, "hp_ratio" : 1.0, "ammo_ratio" : 1.0, "fuel_ratio" : 1.0, "veterancy" : 1})
	for extra in specification.get("records", []):
		var record : Dictionary = {"hp_ratio":1.0,"ammo_ratio":1.0,"fuel_ratio":1.0,"veterancy":1}
		record.merge(extra,true)
		roster.append(record)
	if bool(specification.get("covert_support",false)):
		var tank_index : int = 0
		for record in roster:
			var unit_type : String = str(record.type)
			if unit_type == "tank":
				record.equipment_variant = "chinese_type59" if tank_index % 2 == 0 else "soviet_t55"
				record.support_origin = "china" if tank_index % 2 == 0 else "ussr"
				tank_index += 1
			elif unit_type == "infantry":
				record.equipment_variant = "chinese_type56"
				record.support_origin = "china"
			elif unit_type in ["transport","artillery","plane","fighter","supply"]:
				record.equipment_variant = {"transport":"soviet_btr60","artillery":"soviet_bm21","plane":"soviet_mig21","fighter":"soviet_mig21","supply":"soviet_supply"}[unit_type]
				record.support_origin = "ussr"
	if bool(specification.get("engineer", false)):
		var engineer : Dictionary = {"uid" : Scenario.ENGINEER_UID, "type" : "infantry", "mission_role" : "engineer", "hp_ratio" : 1.0, "ammo_ratio" : 1.0, "fuel_ratio" : 1.0, "veterancy" : 1}
		for record in roster:
			if str(record.type) == "truck":
				record["cargo"] = [engineer]
				break
	if not bool(specification.get("foot", false)):
		roster = InfantryTransport.embark(roster, _unit_definitions, id).roster
	elif types.has("radar_aa"):
		roster = InfantryTransport.embark(roster, _unit_definitions, id, true, {}, {}, ["radar_aa"]).roster
	var group : Dictionary = {"id" : id, "name" : name_text, "team" : team, "sector" : sector, "kind" : kind, "action_points" : MAX_GROUP_AP, "max_action_points" : MAX_GROUP_AP, "initiative" : 4 if kind == "armor" else 3, "morale" : 85.0, "cohesion" : 90.0, "readiness" : 90.0, "roster" : roster, "authorized_strength" : roster_strength(roster), "stock" : stock, "destroyed" : false, "supply_stock" : 1800.0, "battles" : 0}
	Difficulty.apply(group, difficulty if level.is_empty() else level)
	_allocate_group_supply(group, 1800.0)
	_update_readiness(group)
	return group


func get_sector(id : String) -> Dictionary:
	for sector in sectors:
		if str(sector.id) == id:
			return sector
	return {}


func get_group(id : String) -> Dictionary:
	for group in battlegroups:
		if str(group.id) == id:
			return group
	return {}


func get_selected_group() -> Dictionary:
	return get_group(selected_group)


func select_group(id : String) -> bool:
	var group : Dictionary = get_group(id)
	if group.is_empty() or group.team != 0 or group.destroyed or battle_active:
		return false
	selected_group = id
	return true


func groups_in_sector(id : String, team : int = -1) -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	for group in battlegroups:
		if not group.destroyed and not bool(group.get("withdrawn",false)) and group.sector == id and (team == -1 or group.team == team):
			result.append(group)
	return result


func _ground_force_at(id : String, team : int) -> Dictionary:
	for group in battlegroups:
		if group.sector == id and group.team == team and group.kind != "aviation" and not group.destroyed and not group.get("withdrawn", false):
			return group
	return {}


func is_sector_contested(id : String) -> bool:
	return not _ground_force_at(id, 0).is_empty() and not _ground_force_at(id, 1).is_empty()


func contested_sectors() -> Array[String]:
	var result : Array[String] = []
	for sector in sectors:
		if is_sector_contested(str(sector.id)):
			result.append(str(sector.id))
	return result


func contact_fought_today(id : String) -> bool:
	return int(get_sector(id).get("last_contact_day", 0)) == day


func _contact_field(value : Variant, sector_id : String) -> Dictionary:
	if not value is Dictionary or value.get("terrain_profile") != get_sector_terrain(sector_id) or not value.get("positions") is Dictionary or not value.get("zones") is Dictionary:
		return {}
	var positions := {}
	for formation in groups_in_sector(sector_id):
		for unit in InfantryTransport.flatten(formation.roster):
			var uid := str(unit.uid)
			var point : Variant = value.positions.get(uid)
			if point is Array and point.size() == 2 and _between(point[0], 0, 2400) and _between(point[1], 0, 1600):
				positions[uid] = [float(point[0]), float(point[1])]
	var zones := {}
	for zone_id in value.zones:
		var owner : Variant = value.zones[zone_id]
		if zone_id is String and zone_id.length() <= 128 and _between(owner, -1, 1) and float(owner) == int(owner):
			zones[zone_id] = int(owner)
	var field := {"terrain_profile":value.terrain_profile,"positions":positions,"zones":zones}
	if value.get("frontline") is String and value.frontline.length() <= 8192:
		field["frontline"] = value.frontline
	return field


func is_mission_battle(id : String) -> bool:
	return id == str(get_current_mission().sector)


func get_sector_terrain(id : String) -> String:
	match id:
		"kaesong": return "kaesong_city"
		"kaesong_depot": return "kaesong_outskirts"
	return "jsa"


func can_move_group(group_id : String, destination : String) -> bool:
	if campaign_over or battle_active or not pending_battle.is_empty():
		return false
	var group : Dictionary = get_group(group_id)
	var sector : Dictionary = get_sector(destination)
	if group.is_empty() or sector.is_empty() or group.team != 0 or group.destroyed or group.get("withdrawn", false) or group.action_points < move_ap_cost:
		return false
	if group.kind == "aviation" and not can_stage_division(destination):
		return false
	if not get_sector(str(group.sector)).connections.has(destination):
		return false
	if is_sector_contested(str(group.sector)):
		# A formation in contact can fall back, but cannot pass through the opposition.
		return _ground_force_at(destination, 1).is_empty() and (int(sector.owner) == 0 or destination == str(group.get("entry_sector", group.get("return_sector", ""))))
	return true


func move_group(group_id : String, destination : String) -> bool:
	if not can_move_group(group_id, destination):
		return false
	var group : Dictionary = get_group(group_id)
	var origin := str(group.sector)
	var leaving_contact := not is_mission_battle(origin) and is_sector_contested(origin)
	_march(group, destination)
	if leaving_contact and _ground_force_at(origin, 0).is_empty():
		get_sector(origin).owner = 1
	if group.kind != "aviation" and get_sector(destination).owner != 0 and _ground_force_at(destination, 1).is_empty():
		get_sector(destination).owner = 0
		_add_history("무방비 %s 확보 · 전투 없이 지역 통제권 인수" % get_sector(destination).name)
	selected_group = group_id
	selected_sector = destination
	_add_history("제%d일 · %s → %s 이동 / AP -2" % [day, group.name, get_sector(destination).name])
	_check_campaign_result()
	return true


func _march(group : Dictionary, destination : String) -> void:
	_station_at(group, destination)
	group.action_points -= move_ap_cost
	group.cohesion = maxf(0.0, float(group.cohesion) - 4.0)
	for unit in group.roster:
		unit.fuel_ratio = maxf(0.0, float(unit.fuel_ratio) - 0.04)
	_update_readiness(group)


func _station_at(group : Dictionary, destination : String) -> void:
	var origin := str(group.sector)
	if origin == destination:
		return
	var starts_contact : bool = group.kind != "aviation" and not is_sector_contested(destination) and not _ground_force_at(destination, 1 - int(group.team)).is_empty()
	group.erase("return_sector")
	if get_sector(destination).connections.has(origin):
		group.entry_sector = origin
	else:
		group.erase("entry_sector")
	group.sector = destination
	if starts_contact:
		_start_sector_contact(destination, int(group.team))
	_leave_contact(group, origin)


func _leave_contact(group : Dictionary, origin : String) -> void:
	var previous := get_sector(origin)
	if previous.has("contact_field"):
		if is_sector_contested(origin):
			for unit in InfantryTransport.flatten(group.roster):
				previous.contact_field.positions.erase(str(unit.uid))
		else:
			previous.erase("contact_field")
	if previous.has("last_contact_day") and not is_sector_contested(origin):
		previous.erase("last_contact_day")
	if previous.has("contact_attacker") and not is_sector_contested(origin):
		previous.erase("contact_attacker")


func _establish_garrison(group : Dictionary) -> void:
	if group.has("entry_sector"):
		group.return_sector = group.entry_sector
		group.erase("entry_sector")


func _start_sector_contact(sector_id : String, attacker : int) -> void:
	get_sector(sector_id).contact_attacker = attacker
	for defender in groups_in_sector(sector_id, 1 - attacker):
		_establish_garrison(defender)


func can_refit_group(group_id : String) -> bool:
	var group : Dictionary = get_group(group_id)
	return not campaign_over and not battle_active and pending_battle.is_empty() and not group.is_empty() and group.team == 0 and not group.destroyed and group.action_points >= refit_ap_cost and political_points >= refit_cost and _has_supply_line(str(group.sector))


func refit_group(group_id : String) -> bool:
	if not can_refit_group(group_id):
		return false
	var group : Dictionary = get_group(group_id)
	political_points -= refit_cost
	group.action_points = 0
	group.morale = minf(100.0, float(group.morale) + 15.0)
	group.cohesion = minf(100.0, float(group.cohesion) + 30.0)
	var restored_supply : float = float(group.supply_stock) + 1000.0
	for unit in InfantryTransport.flatten(group.roster):
		unit.hp_ratio = minf(1.0, float(unit.hp_ratio) + 0.35)
	for unit in group.roster:
		_restore_equipment_resources(unit)
	_allocate_group_supply(group, restored_supply)

	_update_readiness(group)
	_add_history("제%d일 · %s 재정비 / 5 AP / 잔존 장비 수리·탄약·연료 보충" % [day, group.name])
	return true


func can_rest_group(group_id : String) -> bool:
	var group : Dictionary = get_group(group_id)
	return not campaign_over and not battle_active and pending_battle.is_empty() and not group.is_empty() and group.team == 0 and not group.destroyed and group.action_points >= rest_ap_cost and _has_supply_line(str(group.sector))


func rest_group(group_id : String) -> bool:
	if not can_rest_group(group_id):
		return false
	var group : Dictionary = get_group(group_id)
	group.action_points -= rest_ap_cost

	group.cohesion = minf(100.0, float(group.cohesion) + 100.0 / 3.0)
	group.morale = minf(100.0, float(group.morale) + 8.0)
	var restored_supply : float = float(group.supply_stock) + 500.0
	for unit in group.roster:
		_restore_equipment_resources(unit)
	_allocate_group_supply(group, restored_supply)
	_update_readiness(group)
	_add_history("제%d일 · %s 휴식·보급 / 2 AP / 결속·잔여 탄약·연료 회복" % [day, group.name])
	return true


func _restore_equipment_resources(unit : Dictionary) -> void:
	unit.ammo_ratio = 1.0
	unit.fuel_ratio = 1.0
	var definition : Dictionary = _unit_definitions.get(str(unit.type), {})
	if not definition.is_empty():
		var ammo : Array[int] = []
		var keyed_ammo : Dictionary = {}
		for weapon in definition.get("weapons", []):
			var amount : int = int(weapon.get("max_ammo", weapon.get("ammo", 0)))
			ammo.append(amount)
			var key : String = str(weapon.source_ammo_id) if weapon.has("source_ammo_id") else "name:" + str(weapon.get("name", ""))
			keyed_ammo[key] = amount
		unit.weapon_ammo = ammo
		unit.weapon_ammo_by_source = keyed_ammo
		unit.supply = float(definition.get("supply", 0.0))
		unit.smoke_charges = int(definition.get("smoke_charges", 0))
	for passenger in unit.get("cargo", []):
		_restore_equipment_resources(passenger)


func _allocate_group_supply(group : Dictionary, requested_total : float) -> void:



	var providers : Array[Dictionary] = []
	var capacity : float = 0.0
	for unit in group.roster:
		var maximum : float = float(_unit_definitions.get(str(unit.type), {}).get("supply", 0.0))
		if maximum > 0.0:
			providers.append(unit)
			capacity += maximum
	var total : float = clampf(requested_total, 0.0, capacity)
	var allocated : float = 0.0
	for index in range(providers.size()):
		var unit : Dictionary = providers[index]
		var maximum : float = float(_unit_definitions[unit.type].supply)
		unit.supply = maxf(0.0, total - allocated) if index == providers.size() - 1 else total * maximum / maxf(1.0, capacity)
		allocated += float(unit.supply)
	group.supply_stock = allocated


func _sync_group_supply(group : Dictionary, reported_total : Variant = null) -> void:
	var total : float = 0.0
	var has_records : bool = false
	var providers : Array[Dictionary] = []
	for unit in group.roster:
		var maximum : float = float(_unit_definitions.get(str(unit.type), {}).get("supply", 0.0))
		if maximum <= 0.0:
			continue
		providers.append(unit)
		if unit.has("supply"):
			has_records = true
		unit.supply = clampf(float(unit.get("supply", 0.0)), 0.0, maximum)
		total += float(unit.supply)
	if not has_records and _is_number(reported_total):
		_allocate_group_supply(group, float(reported_total))
		return
	if _is_number(reported_total) and float(reported_total) < total - 1e-05 and total > 0.0:
		var factor : float = maxf(0.0, float(reported_total)) / total
		for unit in providers:
			unit.supply = float(unit.supply) * factor
		total = maxf(0.0, float(reported_total))
	group.supply_stock = total


func can_stage_division(sector_id : String) -> bool:
	var sector : Dictionary = get_sector(sector_id)
	if sector.is_empty() or campaign_over or battle_active or not pending_battle.is_empty():
		return false
	if sector.owner == 0 and _has_supply_line(sector_id):
		return true
	return sector_id == str(get_current_mission().sector)


func get_recruitable_formations() -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	for id in Divisions.RECRUITABLE:
		var formation : Dictionary = Divisions.RECRUITABLE[id].duplicate(true)
		formation["id"] = id
		formation["deployed"] = not get_group(id).is_empty()
		result.append(formation)
	return result


func can_recruit_group(id : String, destination : String = Scenario.HOME_SECTOR) -> bool:
	return recruitment_costs.has(id) and political_points >= int(recruitment_costs[id]) and get_group(id).is_empty() and can_stage_division(destination)


func recruit_group(id : String, destination : String = Scenario.HOME_SECTOR) -> bool:
	if not can_recruit_group(id, destination):
		return false
	var formation : Dictionary = Divisions.RECRUITABLE[id]
	var cost : int = int(recruitment_costs[id])
	var group : Dictionary = _make_group(id, str(formation.name), 0, destination, str(formation.kind), formation)
	group.action_points = 0
	group.morale = 70.0
	group.cohesion = 80.0
	_update_readiness(group)
	battlegroups.append(group)
	political_points -= cost
	selected_group = id
	selected_sector = destination
	_add_history("%s · %s 배치 · %d PP" % [group.name, get_sector(destination).name, cost])
	return true


func battle_formations(team : int, sector_id : String = "") -> Array[Dictionary]:
	var formations : Array[Dictionary] = []
	if battle_active:
		for id in _participant_ids[team]:
			formations.append(get_group(str(id)))
		return formations
	var destination := selected_sector if sector_id.is_empty() else sector_id
	var mission := get_current_mission()
	var preferred := str(mission.group_id if team == 0 else mission.enemy_id) if destination == mission.sector else selected_group
	for formation in groups_in_sector(destination, team):
		if formation.id == preferred:
			formations.push_front(formation)
		else:
			formations.append(formation)
	return formations


func mission_entry_route(id : String) -> Array[String]:
	var path : Array[String] = []
	var mission := get_current_mission()
	var lead := get_group(str(mission.group_id))
	if id != mission.sector or campaign_over or battle_active or not pending_battle.is_empty() or lead.is_empty() or lead.destroyed or lead.get("withdrawn", false):
		return path
	var origin := str(lead.sector)
	if origin == id or is_sector_contested(origin):
		return path
	var frontier : Array[String] = [origin]
	var previous := {origin: ""}
	while not frontier.is_empty():
		var here : String = frontier.pop_front()
		for neighbor in get_sector(here).connections:
			if previous.has(neighbor):
				continue
			if neighbor != id and (get_sector(str(neighbor)).owner == 1 or not _ground_force_at(str(neighbor), 1).is_empty()):
				continue
			previous[neighbor] = here
			if neighbor == id:
				var node := id
				while node != origin:
					path.push_front(node)
					node = str(previous[node])
				if path.size() * move_ap_cost > int(lead.action_points):
					path.clear()
				return path
			frontier.append(str(neighbor))
	return path


func can_prepare_mission_contact(id : String) -> bool:
	return not mission_entry_route(id).is_empty()


func prepare_mission_contact(id : String) -> bool:
	var path := mission_entry_route(id)
	if path.is_empty():
		return false
	var lead_id := str(get_current_mission().group_id)
	for sector in path:
		if not move_group(lead_id, sector):
			return false
	return true


func can_attack(id : String) -> bool:
	if campaign_over or battle_active or get_sector(id).is_empty():
		return false
	if not pending_battle.is_empty() and pending_battle.sector != id:
		return false
	var mission := get_current_mission()
	if id == mission.sector:
		var lead := get_group(str(mission.group_id))
		return not lead.is_empty() and not lead.destroyed and not lead.get("withdrawn", false) and (lead.sector == id or can_prepare_mission_contact(id))
	return is_sector_contested(id) and not contact_fought_today(id)


func begin_battle(id : String) -> bool:
	if not can_attack(id):
		return false
	var mission := get_current_mission()
	var story : bool = id == mission.sector
	if story and get_group(str(mission.group_id)).sector != id and not prepare_mission_contact(id):
		return false
	if story and day < int(mission.day):
		day = int(mission.day)
		days_until_support = maxi(0, SUPPORT_DAY - day)
		if day >= SUPPORT_DAY: _arrive_support()
	var allies := battle_formations(0, id)
	var group := get_group(str(mission.group_id)) if story else _ground_force_at(id, 0)
	var selected := get_selected_group()
	if not story and allies.has(selected) and selected.kind != "aviation":
		group = selected
	var sector := get_sector(id)
	_battle_defending = int(sector.get("contact_attacker", 1 if not pending_battle.is_empty() or int(sector.owner) == 0 else 0)) == 1
	var enemy := _ground_force_at(id, 1)
	var payer := enemy if not story and _battle_defending and not enemy.is_empty() else group
	_battle_ap_payer = str(payer.id)
	_battle_ap_paid = mini(int(payer.action_points), battle_ap_cost)
	payer.action_points -= _battle_ap_paid
	var continuing : Dictionary = get_sector(id).get("contact_field", {}).get("positions", {}) if not story else {}
	for team in [0, 1]:
		for formation in battle_formations(team, id):
			if team == 0 and (continuing.is_empty() or not InfantryTransport.flatten(formation.roster).any(func(unit : Dictionary) -> bool: return continuing.has(str(unit.uid)))):
				_prepare_group_transport(formation)
			_participant_ids[team].append(str(formation.id))
	_active_group = str(group.id)
	_active_enemy = str(enemy.get("id", ""))
	_active_sector = id
	_battle_origin = str(group.get("entry_sector", id))
	_battle_cost_paid = 0
	selected_group = _active_group
	selected_sector = id
	battle_active = true
	phase = "battle"
	if story:
		_add_history("%s · %s" % [str(mission.date),str(mission.title)])
		if bool(mission.fictional):
			_add_history(str(mission.us_plan))
		else:
			_add_history("폴 버니언 임무 · 공병 호송, 나무 제거와 철수 · 초기 사격 금지")
	else:
		_add_history("지역 교전 · %s" % str(get_sector(id).name))
	return true


func get_battle_roster() -> Array[Dictionary]:
	var roster := Divisions.roster(battle_formations(0))
	var sector_id := _active_sector if battle_active else selected_sector
	if campaign_stage == 0 and not is_mission_battle(sector_id):
		_withhold_engineers(roster)
	return roster


func _withhold_engineers(roster : Array) -> void:
	for i in range(roster.size() - 1, -1, -1):
		var unit : Dictionary = roster[i]
		if unit.get("mission_role") == "engineer":
			roster.remove_at(i)
		elif unit.has("cargo"):
			_withhold_engineers(unit.cargo)


func get_battle_stock() -> Dictionary:
	return Divisions.reserves(battle_formations(0))


func get_battle_settings() -> Dictionary:
	var id := _active_sector if battle_active else selected_sector
	var story := is_mission_battle(id)
	var allies := battle_formations(0)
	var opponents := battle_formations(1)
	if allies.is_empty():
		return {}
	var group := get_group(_active_group) if battle_active else allies[0]
	var supply_total : float = 0.0
	var entries := {}
	for formation in allies + opponents:
		entries[str(formation.id)] = str(formation.get("entry_sector", ""))
		if int(formation.team) == 0:
			supply_total += float(formation.supply_stock)
	var settings := Scenario.tactical_settings(campaign_stage) if story else {"mission":"", "mode":"frontline"}
	var enemy_roster := Divisions.roster(opponents)
	if story and campaign_stage == 2:
		var present : Dictionary = {}
		for record in enemy_roster:
			present[str(record.uid)] = true
		# These two sites are fixed to this map even if their original guards have retreated.
		for specification in Scenario.group_specs():
			if specification.id == "kpa_depot":
				for site in specification.records:
					if not present.has(str(site.uid)):
						enemy_roster.append(site.duplicate(true))
				break
	settings.merge({"mode":str(get_current_mission().id) if story else "frontline", "campaign_stage":campaign_stage, "sector_id":id, "formation_entries":entries, "terrain_profile":get_sector_terrain(id), "preserve_transport_losses":true, "group_id":str(group.id), "morale":float(group.morale), "cohesion":float(group.cohesion), "starting_requisition":250.0 if story and campaign_stage == 0 else 450.0, "supply_stock":supply_total, "enemy_roster":enemy_roster, "enemy_stock":Divisions.reserves(opponents), "enemy_requisition":120.0 if story and campaign_stage == 0 else 180.0, "defending":_battle_defending}, true)
	settings["division_reserves"] = [Divisions.stock_by_division(allies), Divisions.stock_by_division(opponents)]
	settings["campaign_difficulty"] = difficulty
	if not story and get_sector(id).has("contact_field"):
		settings["contact_field"] = get_sector(id).contact_field.duplicate(true)
	return settings



func apply_battle_report(report : Dictionary) -> void:
	if not battle_active or campaign_over or not report.get("survivors") is Array or not report.get("victory") is bool:
		return
	if not _valid_roster(report.survivors):
		return
	if report.get("enemy_survivors") is Array and not _valid_roster(report.enemy_survivors):
		return
	_restore_divisions(0, report)
	if report.get("enemy_survivors") is Array:
		_restore_divisions(1, report)
	var grade : String = str(report.get("result_grade", report.get("grade", "total")))
	if not is_mission_battle(_active_sector):
		var field := _contact_field(report.get("contact_field"), _active_sector)
		if not field.is_empty():
			get_sector(_active_sector)["contact_field"] = field
		var retained := int(last_mission_report.get("depot_records",-1))
		last_mission_report = {"mission_id":"", "sector_id":_active_sector, "stage":campaign_stage, "victory":bool(report.victory), "result":str(report.get("result", "")), "result_grade":grade, "elapsed":float(report.get("elapsed",0.0)), "losses":report.get("losses",{}).duplicate(true), "enemy_losses":report.get("enemy_losses",{}).duplicate(true), "formations":_participant_ids.duplicate(true)}
		if retained >= 0:
			last_mission_report["depot_records"] = retained
		resolve_battle(bool(report.victory), -1, "draw" if report.get("result") == "draw" else grade)
		return
	if report.get("mission_status") is Dictionary:
		scenario_escalated = scenario_escalated or bool(report.mission_status.get("escalated", false))
	var depot_records : int = Scenario.report_depot_records(report, last_mission_report)
	last_mission_report = {"mission_id":str(get_current_mission().id),"stage":campaign_stage,"victory":bool(report.victory),"elapsed":float(report.get("elapsed",0.0)),"fictional":campaign_stage>0,"escalated":scenario_escalated,"losses":report.get("losses",{}).duplicate(true),"enemy_losses":report.get("enemy_losses",{}).duplicate(true),"formations":_participant_ids.duplicate(true)}
	if depot_records >= 0:
		last_mission_report["depot_records"] = depot_records
	if campaign_stage == 3:
		var counts : Dictionary = trial_vehicle_counts(report)
		last_mission_report["trial_vehicles"] = counts
		_add_history(Scenario.trial_receipt_text(counts, "", false))
	resolve_battle(bool(report.victory), -1, grade)


func trial_vehicle_counts(report : Dictionary) -> Dictionary:
	var returned := 0
	for unit in report.get("survivors", []):
		if unit.type == "xk1_trial":
			returned += 1
	returned = mini(returned, UnitData.XK1_TRIAL_COUNT)
	var deployed : int = int(report.get("deployed", {}).get("xk1_trial", 0))
	var casualties : int = int(report.get("losses", {}).get("xk1_trial", 0))
	var lost : int = clampi(maxi(casualties, deployed - returned), 0, UnitData.XK1_TRIAL_COUNT - returned)
	return {"returned": returned, "lost": lost, "unissued": UnitData.XK1_TRIAL_COUNT - returned - lost}


func _restore_divisions(team : int, report : Dictionary) -> void:
	var formations : Array[Dictionary] = battle_formations(team)
	var prefix : String = "" if team == 0 else "enemy_"
	var rosters : Dictionary = Divisions.surviving_rosters(formations, report[prefix + "survivors"])
	var stocks : Array = report.get("division_reserves", [])
	for group in formations:
		if team == 0 and campaign_stage == 0 and not is_mission_battle(_active_sector):
			for record in InfantryTransport.flatten(group.roster):
				if record.get("mission_role") == "engineer":
					rosters[group.id].append(record)
		group.roster = _normalise_roster(rosters[group.id], str(group.id))
		if stocks.size() == 2 and stocks[team].has(group.id):
			group.stock = _without_command_stock(stocks[team][group.id])
		elif formations.size() == 1:
			if report.get(prefix + "stock") is Dictionary and _valid_stock(report[prefix + "stock"]):
				group.stock = _without_command_stock(report[prefix + "stock"])
			elif team == 0:
				for kind in report.get("deployed", {}):
					if group.stock.has(kind):
						group.stock[kind] = maxi(0, int(group.stock[kind]) - maxi(0, int(report.deployed[kind])))
		_sync_group_supply(group, report.get(prefix + "supply_stock") if formations.size() == 1 else null)
		_update_readiness(group)


func resolve_battle(victory : bool, blue_survivors : int = -1, result_grade : String = "total") -> void:
	if not battle_active or campaign_over:
		return
	var group : Dictionary = get_group(_active_group)
	if blue_survivors >= 0 and blue_survivors < group.roster.size():
		group.roster.resize(blue_survivors)
	var friendly : Array[Dictionary] = battle_formations(0)
	var defenders : Array[Dictionary] = battle_formations(1)
	for formation in friendly + defenders:
		formation.battles = int(formation.get("battles", 0)) + 1
		_update_readiness(formation)
	completed_battles += 1
	var fought_in := _active_sector
	if not is_mission_battle(fought_in):
		var sector := get_sector(fought_in)
		if result_grade == "total":
			var winner := 0 if victory else 1
			for losing in defenders if victory else friendly:
				_retreat_group(losing, fought_in, str(losing.get("entry_sector", losing.get("return_sector", ""))), 1 - winner)
		var blue_remains := not _ground_force_at(fought_in,0).is_empty()
		var red_remains := not _ground_force_at(fought_in,1).is_empty()
		if blue_remains != red_remains:
			sector.owner = 0 if blue_remains else 1
		elif blue_remains:
			sector.last_contact_day = day
		if not blue_remains or not red_remains:
			sector.erase("contact_field")
			sector.erase("last_contact_day")
			sector.erase("contact_attacker")
			for present in groups_in_sector(fought_in):
				_establish_garrison(present)
		_add_history(("지역 교전 무승부 · %s" if result_grade == "draw" else "지역 교전 승리 · %s" if victory else "지역 교전 패배 · %s") % str(sector.name))
		battle_active = false
		pending_battle = {}
		_clear_battle()
		phase = "orders"
		_check_campaign_result()
		return
	var mission : Dictionary = get_current_mission()
	mission_completed = mission_completed or victory
	battle_active = false
	pending_battle = {}
	_clear_battle()
	if not victory:
		_end_campaign(false,str(mission.title)+" · 임무 미완료")
		return
	if not completed_missions.has(str(mission.id)):
		completed_missions.append(str(mission.id))
	if campaign_stage>0: get_sector(str(mission.sector)).owner = 0
	if campaign_stage==1:
		_release_jsa_reserve()
		# The fictional breakthrough secures the connected rear corridor as well.
		for corridor in ["jsa","cp3","bridge_no_return"]:
			if _ground_force_at(corridor, 1).is_empty():
				get_sector(corridor).owner = 0
	if campaign_stage == 0:
		for formation in friendly:
			if not formation.destroyed:
				_station_at(formation, Scenario.HOME_SECTOR)
	for opposing in defenders:
		if opposing.get("withdrawn", false):
			continue
		if campaign_stage == 0 and opposing.id == "kpa_jsa" and not scenario_escalated and not opposing.destroyed and get_sector("bridge_no_return").owner != 0 and _ground_force_at("bridge_no_return", 0).is_empty():
			_station_at(opposing, "bridge_no_return")
			_establish_garrison(opposing)
			opposing.reserve_order = "waiting"
		elif campaign_stage > 0 and campaign_stage < Scenario.missions().size() - 1 and not opposing.destroyed:
			_station_at(opposing, str(Scenario.mission_at(campaign_stage + 1).sector))
			_establish_garrison(opposing)
		else:
			opposing["withdrawn"] = true
	get_sector(fought_in).erase("contact_attacker")
	_add_history(str(mission.title)+" 완료")
	_add_history(str(mission.aftermath))
	if campaign_stage >= Scenario.missions().size()-1:
		_end_campaign(true,"개성 세 지구 확보 · 캠페인 완료")
		return
	campaign_stage += 1
	_prepare_next_mission()
	if campaign_stage == 1 and get_group("kpa_jsa").get("reserve_order") == "waiting":
		get_sector("bridge_no_return").owner = 1
		_add_history("가상 분기 · 북측 경비대가 돌아오지 않는 다리로 철수해 대기합니다.")


func _release_jsa_reserve() -> void:
	var guard := get_group("kpa_jsa")
	if not guard.has("reserve_order"):
		return
	guard.erase("reserve_order")
	if not guard.destroyed:
		guard.withdrawn = true
		_leave_contact(guard, str(guard.sector))
		_add_history("북부 진입로 확보 · 북측 경비대 생존 병력이 후방으로 철수했습니다.")


func _prepare_next_mission() -> void:
	var mission : Dictionary = get_current_mission()
	campaign_over = false
	campaign_won = false
	phase = "orders"
	selected_sector = str(mission.sector)
	selected_group = str(mission.group_id)
	campaign_objective = str(mission.objective)
	var mission_day : int = int(mission.day)
	if day < mission_day:
		day = mission_day
		# The new chapter date grants a fresh day of orders to surviving formations.
		for formation in battlegroups:
			if int(formation.team) != 0 or bool(formation.destroyed) or bool(formation.get("withdrawn", false)):
				continue
			var disorganized : bool = float(formation.morale) < 20.0 or float(formation.cohesion) < 20.0
			formation.action_points = 1 if disorganized else int(formation.max_action_points)
	political_points = mini(POINT_CAP,political_points+15)
	var group : Dictionary = get_group(selected_group)
	var existing_supply : float = float(group.supply_stock)
	_station_at(group, "jsa" if campaign_stage==1 else "northern_approach" if campaign_stage==2 else "kaesong_depot")
	group.action_points = MAX_GROUP_AP
	group.morale = maxf(float(group.morale),80.0)
	group.cohesion = maxf(float(group.cohesion),85.0)
	# Replenish consumables while preserving survivors, losses and earned experience.
	for unit in group.roster:
		_restore_equipment_resources(unit)
	if campaign_stage>=2:
		var reinforcements : Array = ["tank", "mg_team", "supply", "scout_helicopter", "radar_aa"] if campaign_stage == 2 else ["support_tank", "infantry", "artillery", "supply", "aa"]
		for index in range(reinforcements.size()):
			var record : Dictionary = {"uid":"us_followup_%d_%d"%[campaign_stage,index],"type":reinforcements[index],"hp_ratio":1.0,"ammo_ratio":1.0,"fuel_ratio":1.0,"veterancy":1}
			if record.type == "radar_aa":
				group.roster.append_array(InfantryTransport.embark([record], _unit_definitions, str(group.id)).roster)
			else:
				group.roster.append(record)
		_prepare_group_transport(group)
		for kind in AIR_DEFENSE_RESERVES:
			group.stock[kind] = mini(4, int(group.stock.get(kind, 0)) + 1)
	for kind in ["tank","infantry","transport","supply","artillery","plane","fighter","helicopter"]:
		var issued : int = Difficulty.reserve_count(kind, 2, 0, difficulty)
		group.stock[kind] = mini(12,int(group.stock.get(kind,0)) + issued)
	group.stock["fob"] = maxi(1,int(group.stock.get("fob",0)))
	group.authorized_strength = maxi(int(group.authorized_strength),roster_strength(group.roster))
	_allocate_group_supply(group, maxf(existing_supply, 6000.0))
	_update_readiness(group)
	_add_history(str(mission.briefing))
	_add_history("다음 임무 · " + str(mission.title))
	_issue_chapter_detachments()
	_record_reinforcement_dispatch()


func _record_reinforcement_dispatch() -> void:
	var dispatch : Dictionary = Scenario.reinforcement_dispatch(campaign_stage)
	if not dispatch.is_empty():
		var message : String = str(dispatch.title) + "\n" + str(dispatch.body)
		if not history.has(message):
			_add_history(message)


func _issue_chapter_detachments() -> void:
	var sector : String = str(get_current_mission().sector)
	match campaign_stage:
		2:
			_add_detachment("munsan_reserve", "문산 예비전차대", 0, sector, ["reserve_tank", "field_engineers"], {"reserve_tank": 1, "field_engineers": 1})
			_add_detachment("depot_reserve", "개성 외곽 예비대", 1, sector, ["reserve_tank", "field_engineers"], {"reserve_tank": 1, "field_engineers": 1})
		3:
			_add_detachment("add_trials", "국과연 시험지원반", 0, sector, ["supply", "field_engineers"], {"xk1_trial": UnitData.XK1_TRIAL_COUNT})


func _add_detachment(id : String, title : String, team : int, sector : String, types : Array, stock : Dictionary) -> void:
	if get_group(id).is_empty():
		var starts_contact := not is_sector_contested(sector) and not _ground_force_at(sector, 1 - team).is_empty()
		battlegroups.append(_make_group(id, title, team, sector, "armor", {"types": types, "stock": stock}))
		if starts_contact:
			_start_sector_contact(sector, team)


func _retreat_group(group : Dictionary, lost_sector : String, preferred : String, team : int) -> void:
	if group.roster.is_empty():
		group.destroyed = true
		group.action_points = 0
		return
	var destination : String = ""
	var source : Dictionary = get_sector(lost_sector)
	if source.connections.has(preferred) and get_sector(preferred).owner != 1 - team and _ground_force_at(preferred, 1 - team).is_empty():
		destination = preferred
	else :
		for neighbor_id in source.connections:
			if get_sector(str(neighbor_id)).owner == team and _ground_force_at(str(neighbor_id), 1 - team).is_empty():
				destination = str(neighbor_id)
				break
	if destination.is_empty():
		group.destroyed = true
		group.roster = []
		group.action_points = 0
		_add_history("%s 포위 섬멸 · 퇴로가 없습니다." % group.name)
	else :
		_station_at(group, destination)
		group.action_points = 0


func daily_political_income() -> int:
	var income : int = 0
	for sector in sectors:
		if sector.owner == 0 and _has_supply_line(str(sector.id)):
			income += int(sector.income)
	return income


func can_advance_day() -> bool:
	if campaign_over or battle_active or not pending_battle.is_empty():
		return false
	var mission := get_current_mission()
	for id in contested_sectors():
		if contact_fought_today(id): continue
		if id != mission.sector or get_group(str(mission.group_id)).get("sector", "") == id:
			return false
	return true


func advance_day() -> void:
	if not can_advance_day(): return
	var income := daily_political_income()
	political_points = mini(POINT_CAP, political_points + income)
	day += 1
	days_until_support = maxi(0, SUPPORT_DAY - day)
	for group in battlegroups:
		if group.destroyed:
			continue
		group.action_points = int(group.get("max_action_points", MAX_GROUP_AP))
		if group.team == 0:
			var supplied : bool = _has_supply_line(str(group.sector))
			group.cohesion = clampf(float(group.cohesion) + (5.0 if supplied else -8.0), 0.0, 100.0)
			group.morale = clampf(float(group.morale) + (2.0 if supplied else -6.0), 0.0, 100.0)
			if float(group.morale) < 20.0 or float(group.cohesion) < 20.0:
				group.action_points = 1
			if not supplied:
				_add_history("%s 보급선 단절 · 결속·사기 하락" % group.name)
		_update_readiness(group)
	_add_history("제%d일 · 연결된 지역 수입 +%d PP / 전투단 행동력 회복" % [day, income])
	if day >= SUPPORT_DAY and not _support_arrived and get_sector(Scenario.HOME_SECTOR).owner == 0:
		_arrive_support()
	_check_campaign_result()
	if not campaign_over:
		_enemy_turn()


func _arrive_support() -> void:
	if _support_arrived:
		return
	_support_arrived = true
	_add_history("1976-08-21 · 경비 병력과 후방 지원이 준비됐습니다.")


func _enemy_turn() -> void:
	if _enemy_action_day == day:
		return
	_enemy_action_day = day
	if campaign_stage != 1 or campaign_over:
		return
	var guard := get_group("kpa_jsa")
	if guard.get("reserve_order") != "waiting":
		return
	# This chapter grants one movement decision, even if there is no target.
	guard.reserve_order = "held"
	if guard.destroyed or guard.get("withdrawn", false) or guard.sector != "bridge_no_return" or is_sector_contested(str(guard.sector)):
		return
	if guard.action_points < move_ap_cost + battle_ap_cost or guard.morale < 20.0 or guard.cohesion < 20.0 or _ground_force_at("jsa", 0).is_empty() or is_sector_contested("jsa"):
		_add_history("북측 경비대 · 공동경비구역으로 이동하지 않고 다리 진지를 유지합니다.")
		return
	guard.reserve_order = "committed"
	_march(guard, "jsa")
	_add_history("북측 경비대 · 돌아오지 않는 다리에서 공동경비구역으로 진입 / 2 AP")


func _distance_to_port(id : String) -> int:
	var queue : Array[String] = [id]
	var distances : Dictionary = {id : 0}
	while not queue.is_empty():
		var current : String = queue.pop_front()
		if current == Scenario.HOME_SECTOR:
			return int(distances[current])
		for neighbor in get_sector(current).connections:
			if not distances.has(neighbor):
				distances[neighbor] = int(distances[current]) + 1
				queue.append(str(neighbor))
	return 99


func _has_supply_line(id : String) -> bool:
	if get_sector(id).is_empty() or get_sector(id).owner != 0 or not _ground_force_at(id, 1).is_empty() or get_sector(Scenario.HOME_SECTOR).owner != 0:
		return false
	var queue : Array[String] = [id]
	var visited : Array[String] = []
	while not queue.is_empty():
		var current : String = queue.pop_front()
		if current in [Scenario.HOME_SECTOR, "munsan", "paju"]:
			return true
		if visited.has(current):
			continue
		visited.append(current)
		for neighbor in get_sector(current).connections:
			if get_sector(str(neighbor)).owner == 0 and not visited.has(str(neighbor)) and _ground_force_at(str(neighbor), 1).is_empty():
				queue.append(str(neighbor))
	return false


func _check_campaign_result() -> void:
	if campaign_over:
		return
	var group : Dictionary = get_group(str(get_current_mission().group_id))
	if group.is_empty() or group.destroyed:
		_end_campaign(false, "임무 전투단 손실 · 임무 수행 불가")
	elif get_sector(Scenario.HOME_SECTOR).owner != 0:
		_end_campaign(false, "캠프 키티호크 철수 거점 상실")
	elif day > max_days:
		_end_campaign(false, "작전 기한 경과 · 임무 미완료")


func _end_campaign(won : bool, reason : String) -> void:
	campaign_over = true
	campaign_won = won
	phase = "complete"
	_add_history(("작전 성공 · " if won else "작전 실패 · ") + reason)


func roster_strength(roster : Array) -> int:
	return InfantryTransport.strength(roster)


func group_strength(group : Dictionary) -> int:
	return roster_strength(group.get("roster", []))


func _prepare_group_transport(group : Dictionary) -> void:
	if bool(group.get("destroyed", false)):
		return
	var packaged : Dictionary = InfantryTransport.embark(group.roster, _unit_definitions, str(group.id), false, group.stock)
	group.roster = packaged.roster
	_update_readiness(group)


func _update_readiness(group : Dictionary) -> void:
	var equipment : float = 0.0
	var equipment_records : Array[Dictionary] = InfantryTransport.flatten(group.roster)
	for unit in equipment_records:
		equipment += (float(unit.hp_ratio) + float(unit.ammo_ratio) + float(unit.fuel_ratio)) / 3.0
	equipment = equipment / float(maxi(1, equipment_records.size()))
	var strength : float = minf(1.0, float(equipment_records.size()) / float(maxi(1, int(group.get("authorized_strength", equipment_records.size())))))
	group.readiness = clampf(equipment * strength * 60.0 + float(group.morale) * 0.2 + float(group.cohesion) * 0.2, 0.0, 100.0)
	group.destroyed = group.roster.is_empty()


func _clear_battle() -> void:
	_participant_ids = [[], []]
	_active_sector = ""
	_active_group = ""
	_active_enemy = ""
	_battle_origin = ""
	_battle_defending = false
	_battle_cost_paid = 0
	_battle_ap_paid = 0
	_battle_ap_payer = ""


func _add_history(entry : String) -> void:
	history.append(entry)
	while history.size() > 60:
		history.pop_front()


func _normalise_roster(source : Array, prefix : String) -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	for index in range(source.size()):
		var entry : Variant = source[index]
		if not entry is Dictionary or not _valid_unit(entry) or LEGACY_COMMAND_TYPES.has(str(entry.type)):
			continue
		var unit : Dictionary = {"uid" : str(entry.get("uid", "%s_%d" % [prefix, index])), "type" : str(entry.type), "hp_ratio" : float(entry.hp_ratio), "ammo_ratio" : float(entry.ammo_ratio), "fuel_ratio" : float(entry.fuel_ratio), "veterancy" : int(entry.veterancy)}
		if entry.has("weapon_ammo"):
			var ammo : Array[int] = []
			for amount in entry.weapon_ammo:
				ammo.append(int(amount))
			unit.weapon_ammo = ammo
		if entry.has("weapon_ammo_by_source"):
			var keyed_ammo : Dictionary = {}
			for key in entry.weapon_ammo_by_source:
				keyed_ammo[str(key)] = int(entry.weapon_ammo_by_source[key])
			unit.weapon_ammo_by_source = keyed_ammo
		if entry.has("smoke_charges"):
			unit.smoke_charges = int(entry.smoke_charges)
		if entry.has("supply"):
			unit.supply = float(entry.supply)
		unit.merge(UnitVeterancy.record_fields(entry), true)
		if entry.has("mission_role"):
			unit["mission_role"] = str(entry.mission_role)
		for field in ["equipment_variant","support_origin"]:
			if entry.has(field): unit[field] = str(entry[field])
		if entry.has("deployment_position"):
			unit.deployment_position = entry.deployment_position.duplicate()
		if entry.get("cargo") is Array:
			var cargo : Array[Dictionary] = _normalise_roster(entry.cargo, str(unit.uid) + "_cargo")
			unit.cargo = cargo
		result.append(unit)
	return result


func _valid_roster(source : Array) -> bool:
	for entry in source:
		if not entry is Dictionary or not _valid_unit(entry):
			return false
	return true


func _without_command_stock(source : Dictionary) -> Dictionary:
	var stock : Dictionary = source.duplicate(true)
	for type_name in LEGACY_COMMAND_TYPES:
		stock.erase(type_name)
	return stock


func save_game() -> Error:
	for group in battlegroups:
		for unit in InfantryTransport.flatten(group.roster):
			unit.merge(UnitVeterancy.record_fields(unit), true)
		_sync_group_supply(group, group.get("supply_stock"))
		_update_readiness(group)
	var saved_sectors : Array[Dictionary] = []
	for sector in sectors:
		var saved := {"id" : str(sector.id), "owner" : int(sector.owner), "enemy_strength" : int(sector.enemy_strength), "difficulty" : int(sector.difficulty), "income" : int(sector.income), "last_contact_day":int(sector.get("last_contact_day",0))}
		if sector.has("contact_field"):
			saved["contact_field"] = sector.contact_field
		if sector.has("contact_attacker"):
			saved["contact_attacker"] = int(sector.contact_attacker)
		saved_sectors.append(saved)
	var data : Dictionary = {"version" : SAVE_VERSION, "scenario_id" : scenario_id, "scenario_escalated" : scenario_escalated, "mission_completed" : mission_completed, "campaign_stage":campaign_stage,"completed_missions":completed_missions,"last_mission_report":last_mission_report, "day" : day, "max_days" : max_days, "political_points" : political_points, "selected_sector" : selected_sector, "selected_group" : selected_group, "campaign_over" : campaign_over, "campaign_won" : campaign_won, "completed_battles" : completed_battles, "history" : history, "battle_active" : battle_active, "active_sector" : _active_sector, "active_group" : _active_group, "active_enemy" : _active_enemy, "battle_origin" : _battle_origin, "battle_defending" : _battle_defending, "battle_cost_paid" : _battle_cost_paid, "battle_ap_paid" : _battle_ap_paid, "pending_battle" : pending_battle, "phase" : phase, "support_arrived" : _support_arrived, "enemy_action_day" : _enemy_action_day, "sectors" : saved_sectors, "battlegroups" : battlegroups}
	data["difficulty"] = difficulty
	data["formation_postures"] = true
	if battle_active:
		data["battle_ap_payer"] = _battle_ap_payer
	var temporary_path := "%s.%d-%d.tmp" % [SAVE_PATH, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored := file.store_string(JSON.stringify(data, "\t", true, true))
	file.flush()
	var result := file.get_error()
	file.close()
	if not stored and result == OK:
		result = ERR_FILE_CANT_WRITE
	if result == OK:
		result = DirAccess.rename_absolute(temporary_path, SAVE_PATH)
	if result != OK:
		DirAccess.remove_absolute(temporary_path)
	return result


func _upgrade_save(source : Dictionary) -> Dictionary:
	var data : Dictionary = source.duplicate(true)
	var version : Variant = data.get("version")
	if version == 7 or version == 8:
		data.version = SAVE_VERSION
		return data
	if version == 2 or version == 3 or version == 4 or version == 5 or version == 6:
		data.version = SAVE_VERSION
		data["difficulty"] = "normal"
		return data
	if version != 1:
		return data
	if data.get("scenario_id") != Scenario.ID or not data.get("sectors") is Array or not data.get("battlegroups") is Array:
		return {}
	var expanded_sectors : Array[Dictionary] = []
	for sector in Scenario.sectors():
		expanded_sectors.append({"id":sector.id,"owner":sector.owner,"enemy_strength":sector.enemy_strength,"difficulty":sector.difficulty,"income":sector.income})
	var seen : Array[String] = []
	for old in data.sectors:
		if not old is Dictionary or not old.get("id") is String or seen.has(str(old.id)):
			return {}
		seen.append(str(old.id))
		var found : bool = false
		for sector in expanded_sectors:
			if str(sector.id)==str(old.id):
				sector.merge(old,true)
				found = true
				break
		if not found: return {}
	if seen.size()!=8: return {}
	data.sectors = expanded_sectors
	var known_groups : Array[String] = []
	for group in data.battlegroups:
		if not group is Dictionary or not group.get("id") is String: return {}
		known_groups.append(str(group.id))
	for specification in Scenario.group_specs():
		if not known_groups.has(str(specification.id)):
			data.battlegroups.append(_make_group(str(specification.id),str(specification.name),int(specification.team),str(specification.sector),str(specification.kind),specification,"normal"))
	var completed_intro : bool = bool(data.get("campaign_won",false)) and bool(data.get("mission_completed",false))
	data.campaign_stage = 1 if completed_intro else 0
	data.completed_missions = ["paul_bunyan"] if completed_intro else []
	data.last_mission_report = {"mission_id":"paul_bunyan","victory":true,"stage":0,"fictional":false} if completed_intro else {}
	data.max_days = Scenario.MAX_CAMPAIGN_DAYS
	data.version = SAVE_VERSION
	data["difficulty"] = "normal"
	if completed_intro:
		data.campaign_over = false
		data.campaign_won = false
		data.phase = "orders"
		data.day = maxi(5,int(data.day))
		data.selected_sector = "northern_approach"
		data.selected_group = "rear_reserve"
		for group in data.battlegroups:
			if str(group.id)=="kpa_jsa": group["withdrawn"] = true
	return data


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file : FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed : Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return false
	var data : Dictionary = _upgrade_save(parsed)
	if not _is_number(data.get("version")):
		return false
	if not _valid_save(data):
		return false
	reset_with_difficulty(str(data.difficulty))
	# Older rosters keep their survivors, cargo and ammunition. Issue only the
	# newly available reserve cards, using the current group's own allocation.
	if int(parsed.version) < 4:
		var issued_cards : Array[String] = AIR_DEFENSE_RESERVES.duplicate()
		if int(parsed.version) < 3:
			issued_cards.append_array(NEW_RESERVES_V3)
		for saved in data.battlegroups:
			if bool(saved.destroyed) or bool(saved.get("withdrawn", false)):
				continue
			var initial_group : Dictionary = get_group(str(saved.id))
			var allocation : Dictionary = initial_group.stock if not initial_group.is_empty() else Scenario.group_template(str(saved.kind)).stock
			for kind in issued_cards:
				if allocation.has(kind) and not saved.stock.has(kind):
					saved.stock[kind] = allocation[kind]
	scenario_escalated = bool(data.scenario_escalated)
	mission_completed = bool(data.mission_completed)
	campaign_stage = int(data.campaign_stage)
	completed_missions.clear()
	for mission_id in data.completed_missions: completed_missions.append(str(mission_id))
	last_mission_report = data.last_mission_report.duplicate(true)
	campaign_objective = str(get_current_mission().objective)
	day = int(data.day)
	max_days = int(data.max_days)
	political_points = int(data.political_points)
	selected_sector = str(data.selected_sector)
	selected_group = str(data.selected_group)
	campaign_over = bool(data.campaign_over)
	campaign_won = bool(data.campaign_won)
	completed_battles = int(data.completed_battles)
	_support_arrived = bool(data.support_arrived)
	_enemy_action_day = int(data.enemy_action_day)
	days_until_support = maxi(0, SUPPORT_DAY - day)
	history.clear()
	for entry in data.history:
		history.append(str(entry))
	for saved in data.sectors:
		var sector : Dictionary = get_sector(str(saved.id))
		for key in ["owner", "enemy_strength", "difficulty", "income"]:
			sector[key] = int(saved[key])
		sector.last_contact_day = int(saved.get("last_contact_day", 0))
		if saved.has("contact_attacker"):
			sector.contact_attacker = int(saved.contact_attacker)
	battlegroups.clear()
	for saved in data.battlegroups:
		var group : Dictionary = saved.duplicate(true)
		group.name = str(group.name).trim_suffix(" · 가상 편제")
		for key in ["team", "action_points", "max_action_points", "initiative", "battles"]:
			group[key] = int(saved[key])
		group.stock = _without_command_stock(saved.stock)
		for type_name in group.stock:
			group.stock[type_name] = int(group.stock[type_name])
		group.roster = _normalise_roster(saved.roster, str(saved.id))


		var removed_commands : int = saved.roster.size() - group.roster.size()
		group.authorized_strength = maxi(1, int(saved.get("authorized_strength", maxi(1, saved.roster.size()))) - removed_commands)
		if int(parsed.version) < 5 and group.roster.any(func(record : Dictionary): return record.type == "radar_aa"):
			var package : Dictionary = InfantryTransport.embark(group.roster, _unit_definitions, str(group.id), true, {}, {}, ["radar_aa"])
			group.roster = package.roster
			group.authorized_strength += int(package.added_carriers)
		_sync_group_supply(group, saved.get("supply_stock"))
		_update_readiness(group)
		battlegroups.append(group)
	if not data.get("formation_postures", false) and campaign_stage > 0:
		# Previously a retreat into the next chapter stayed marked as a new arrival.
		var objective := str(Scenario.mission_at(campaign_stage).sector)
		var previous := str(Scenario.mission_at(campaign_stage - 1).sector)
		for guard in groups_in_sector(objective, 1):
			if guard.id in ["kpa_reserve", "kpa_depot", "depot_reserve"] and guard.get("entry_sector") == previous:
				_establish_garrison(guard)
	pending_battle = data.pending_battle.duplicate(true)
	if not pending_battle.is_empty():
		pending_battle.day = int(pending_battle.day)
	phase = str(data.phase)
	if bool(data.battle_active):


		var group : Dictionary = get_group(str(data.get("battle_ap_payer", data.active_group)))
		political_points = mini(POINT_CAP, political_points + int(data.battle_cost_paid))
		group.action_points = mini(int(group.max_action_points), int(group.action_points) + int(data.battle_ap_paid))
		phase = "defend" if not pending_battle.is_empty() else "orders"
		_add_history("중단된 전투를 작전 명령 단계로 복원했습니다. 예약된 AP·정치 포인트를 반환합니다.")
	var retired_division : Dictionary = get_group("rok_capital_mechanized")
	if not retired_division.is_empty():
		battlegroups.erase(retired_division)
		political_points = mini(POINT_CAP, political_points + 15)
		if selected_group == "rok_capital_mechanized":
			selected_group = str(get_current_mission().group_id)
		if pending_battle.get("defender") == "rok_capital_mechanized" or pending_battle.get("attacker") == "rok_capital_mechanized":
			pending_battle = {}
			phase = "orders"
	if not pending_battle.is_empty() and (get_group(str(pending_battle.attacker)).destroyed or get_group(str(pending_battle.defender)).destroyed):

		pending_battle = {}
		phase = "orders"
	if not pending_battle.is_empty():
		# Early saves recorded the attack order while its counter was still on the approach.
		var incoming := get_group(str(pending_battle.attacker))
		var attack_sector := str(pending_battle.sector)
		var approach := str(incoming.get("entry_sector", "")) if incoming.sector == attack_sector else str(incoming.sector)
		_station_at(incoming, str(pending_battle.sector))
		_station_at(get_group(str(pending_battle.defender)), str(pending_battle.sector))
		if is_sector_contested(attack_sector):
			if get_sector(attack_sector).connections.has(approach):
				incoming.entry_sector = approach
				incoming.erase("return_sector")
			_start_sector_contact(attack_sector, 1)
		selected_sector = str(pending_battle.sector)
	battle_active = false
	_clear_battle()
	for saved in data.sectors:
		if saved.has("contact_field") and is_sector_contested(str(saved.id)):
			var field := _contact_field(saved.contact_field, str(saved.id))
			if not field.is_empty():
				get_sector(str(saved.id))["contact_field"] = field
	if int(parsed.version)==1:
		if campaign_stage==1 and not campaign_over: _prepare_next_mission()
		_add_history("저장 갱신 · 후속 작전 임무를 추가했습니다.")
	if not campaign_over and int(parsed.version) < SAVE_VERSION:
		if campaign_stage == 3 or int(parsed.version) < 6:
			_issue_chapter_detachments()
		if campaign_stage == 3:
			var trials : Dictionary = get_group("add_trials")
			if not trials.destroyed and not bool(trials.get("withdrawn", false)):
				var staged : int = trials.roster.filter(func(unit : Dictionary) -> bool: return unit.type == "xk1_trial").size()
				trials.stock["xk1_trial"] = maxi(0, UnitData.XK1_TRIAL_COUNT - staged)
			var dispatch : Dictionary = Scenario.reinforcement_dispatch(campaign_stage)
			var dispatch_heading : String = str(dispatch.title) + "\n"
			for index in range(history.size()):
				if history[index].begins_with(dispatch_heading):
					history[index] = dispatch_heading + str(dispatch.body)
				elif history[index].contains("문산 시험지원반의 XK1 시제차 한 대를 이 임무에 요청할 수 있습니다."):
					history[index] = str(get_current_mission().us_plan)
		if int(parsed.version) < 6:
			_record_reinforcement_dispatch()
	return true


func _add_towed_reserves(group : Dictionary) -> void:
	if int(group.team) != 0 or bool(group.destroyed):
		return


	var allocation : Dictionary = TOWED_RESERVES.get(str(group.kind), {})
	for type_name in allocation:
		if not group.stock.has(type_name):
			group.stock[type_name] = allocation[type_name]


func _load_legacy(data : Dictionary) -> bool:
	if not _valid_legacy(data):
		return false
	reset()
	day = int(data.day)
	political_points = mini(POINT_CAP, int(data.political_points) + (BATTLE_COST if data.battle_active else 0))
	selected_sector = str(data.selected_sector)
	completed_battles = int(data.completed_battles)
	for saved in data.sectors:
		var sector : Dictionary = get_sector(str(saved.id))
		for key in ["owner", "enemy_strength", "difficulty", "income"]:
			sector[key] = int(saved[key])

	for group in battlegroups:
		if get_sector(str(group.sector)).owner != group.team:
			var fallback : String = ""
			for sector in sectors:
				if sector.owner == group.team:
					fallback = str(sector.id)
					break
			if fallback.is_empty():
				group.roster = []
				group.destroyed = true
				group.action_points = 0
			else :
				group.sector = fallback
	history.clear()
	for entry in data.history:
		history.append(str(entry))
	_add_history("이전 저장을 전투단 시스템으로 변환했습니다. 기록되지 않았던 장비 편제를 초기 배치했습니다.")
	days_until_support = maxi(0, SUPPORT_DAY - day)
	if day >= SUPPORT_DAY and get_sector(Scenario.HOME_SECTOR).owner == 0:
		_arrive_support()
	if bool(data.campaign_over) and not bool(data.campaign_won):
		_end_campaign(false, "이전 저장의 작전 종료 상태를 유지했습니다.")
	else :
		_check_campaign_result()
	return true


func _is_number(value : Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


func _between(value : Variant, minimum : float, maximum : float) -> bool:
	return _is_number(value) and float(value) >= minimum and float(value) <= maximum


func _valid_unit(entry : Dictionary, depth : int = 0) -> bool:
	if depth > 2 or not entry.get("type") is String or not UNIT_TYPES.has(str(entry.type)):
		return false
	if entry.has("mission_role") and (not entry.mission_role is String or str(entry.mission_role) not in ["", "engineer", "arms_cache"]):
		return false
	if entry.has("equipment_variant") and (not entry.equipment_variant is String or str(entry.equipment_variant).length()>64):
		return false
	if entry.has("support_origin") and (not entry.support_origin is String or not ["","china","ussr","usa","rok","north_korea"].has(str(entry.support_origin))):
		return false
	if entry.has("deployment_position"):
		if not entry.deployment_position is Array or entry.deployment_position.size()!=2 or not _between(entry.deployment_position[0],0,2400) or not _between(entry.deployment_position[1],0,1600):
			return false
	for key in ["hp_ratio", "ammo_ratio", "fuel_ratio"]:
		if not _between(entry.get(key), 0.0, 1.0):
			return false
	if not _between(entry.get("veterancy"), 0, 4):
		return false
	if entry.has("weapon_ammo"):
		if not entry.weapon_ammo is Array or entry.weapon_ammo.size() > 8:
			return false
		for amount in entry.weapon_ammo:
			if not _between(amount, 0, 10000):
				return false
	if entry.has("weapon_ammo_by_source"):
		if not entry.weapon_ammo_by_source is Dictionary or entry.weapon_ammo_by_source.size() > 8:
			return false
		for key in entry.weapon_ammo_by_source:
			if not key is String or str(key).length() > 160 or not _between(entry.weapon_ammo_by_source[key], 0, 10000):
				return false
	if entry.has("smoke_charges") and not _between(entry.smoke_charges, 0, 10):
		return false
	if entry.has("supply") and not _between(entry.supply, 0, 100000):
		return false
	if entry.has("experience") and not _between(entry.experience, 0, 100000):
		return false
	if entry.has("base_veterancy") and (not _between(entry.base_veterancy, 0, 4) or float(entry.base_veterancy) != float(int(entry.base_veterancy))):
		return false
	if entry.has("veterancy_xp_offset") and not _between(entry.veterancy_xp_offset, 0, float(entry.get("experience", 0.0))):
		return false
	if entry.has("veterancy_version"):
		if not _between(entry.veterancy_version, 0, UnitVeterancy.VERSION) or float(entry.veterancy_version) != float(int(entry.veterancy_version)):
			return false
		if int(entry.veterancy_version) == UnitVeterancy.VERSION and (not entry.has("base_veterancy") or not entry.has("veterancy_xp_offset") or not entry.has("experience")):
			return false
	if entry.has("uid") and (not entry.uid is String or str(entry.uid).length() > 128):
		return false
	if entry.has("cargo"):
		if not entry.cargo is Array or entry.cargo.size() > 8:
			return false
		for passenger in entry.cargo:
			if not passenger is Dictionary or not _valid_unit(passenger, depth + 1):
				return false
	return true


func _valid_stock(stock : Dictionary) -> bool:
	if stock.size() > UNIT_TYPES.size():
		return false
	for type_name in stock:
		if not type_name is String or not UNIT_TYPES.has(str(type_name)) or not _between(stock[type_name], 0, 50):
			return false
	return true


func _valid_sectors(saved : Variant, legacy : bool = false) -> bool:
	if not saved is Array or saved.size() != (5 if legacy else sectors.size()):
		return false
	var ids : Array[String] = []
	for sector in saved:
		if not sector is Dictionary or not sector.get("id") is String or get_sector(str(sector.id)).is_empty() or ids.has(str(sector.id)):
			return false
		ids.append(str(sector.id))
		if legacy and str(sector.id) not in ["busan", "miryang", "nakdong", "daegu", "gimcheon"]:
			return false
		if not _between(sector.get("owner"), -1, 1) or not _between(sector.get("enemy_strength"), 0, 99) or not _between(sector.get("difficulty"), 0, 5) or not _between(sector.get("income"), 0, 10):
			return false
		if not _between(sector.get("last_contact_day", 0), 0, Scenario.MAX_CAMPAIGN_DAYS + 1):
			return false
		if sector.has("contact_attacker") and (not _between(sector.contact_attacker, 0, 1) or float(sector.contact_attacker) != int(sector.contact_attacker)):
			return false
	return true


func _valid_common(data : Dictionary, legacy : bool = false) -> bool:
	if not _between(data.get("day"), 1, Scenario.MAX_CAMPAIGN_DAYS + 1) or not _between(data.get("political_points"), 0, POINT_CAP) or not _between(data.get("completed_battles"), 0, 1000):
		return false
	if not data.get("campaign_over") is bool or not data.get("campaign_won") is bool or not data.get("battle_active") is bool:
		return false
	if not data.get("selected_sector") is String or get_sector(str(data.selected_sector)).is_empty():
		return false
	if not data.get("history") is Array or data.history.size() > 60:
		return false
	for entry in data.history:
		if not entry is String or entry.length() > 1000:
			return false
	return _valid_sectors(data.get("sectors"), legacy)


func _valid_legacy(data : Dictionary) -> bool:
	return _valid_common(data, true) and _between(data.get("max_days"), 7, 7) and _between(data.get("day"), 1, 8) and _between(data.get("idle_days"), 0, 1) and _between(data.get("consecutive_losses"), 0, 1)


func _valid_group_supply(group : Dictionary) -> bool:
	var recorded : Variant = group.get("supply_stock")
	if not _is_number(recorded) or float(recorded) < 0.0:
		return false
	# Older saves may store the group balance separately from vehicle stocks.
	if float(recorded) <= 10000.0:
		return true
	var capacity := 0.0
	for unit in group.roster:
		capacity += float(_unit_definitions.get(str(unit.type), {}).get("supply", 0.0))
	return float(recorded) <= capacity + 1e-05


func _valid_save(data : Dictionary) -> bool:
	if not DIFFICULTY_LABELS.has(data.get("difficulty")):
		return false
	if not _valid_common(data) or data.get("scenario_id") != Scenario.ID or data.get("version") != SAVE_VERSION or not _between(data.get("max_days"), Scenario.MAX_CAMPAIGN_DAYS, Scenario.MAX_CAMPAIGN_DAYS) or not data.get("scenario_escalated") is bool or not data.get("mission_completed") is bool:
		return false
	if not _between(data.get("campaign_stage"),0,3) or float(data.campaign_stage)!=float(int(data.campaign_stage)) or not data.get("completed_missions") is Array or not data.get("last_mission_report") is Dictionary:
		return false
	var completed : Array = data.completed_missions
	if completed.size()!=(4 if bool(data.campaign_won) else int(data.campaign_stage)):
		return false
	for index in range(completed.size()):
		if completed[index]!=str(Scenario.mission_at(index).id): return false
	if bool(data.campaign_won) and int(data.campaign_stage)!=3: return false
	for key in ["selected_group", "active_sector", "active_group", "active_enemy", "battle_origin", "phase"]:
		if not data.get(key) is String:
			return false
	if not ["orders", "defend", "battle", "complete"].has(data.phase) or not data.get("support_arrived") is bool or not data.get("battle_defending") is bool:
		return false
	if not _between(data.get("battle_cost_paid"), 0, BATTLE_COST) or not _between(data.get("battle_ap_paid"), 0, battle_ap_cost) or not _between(data.get("enemy_action_day"), 0, 21):
		return false
	if not data.get("battlegroups") is Array or data.battlegroups.is_empty() or data.battlegroups.size() > 100:
		return false
	var ids : Array[String] = []
	var blue_ids : Array[String] = []
	for group in data.battlegroups:
		if not group is Dictionary or not group.get("id") is String or str(group.id).is_empty() or ids.has(str(group.id)) or str(group.id).length() > 128:
			return false
		ids.append(str(group.id))
		if not group.get("name") is String or str(group.name).length() > 128 or not group.get("kind") is String or not FORMATION_KINDS.has(str(group.kind)):
			return false
		if not _between(group.get("team"), 0, 1) or not group.get("sector") is String or get_sector(str(group.sector)).is_empty():
			return false
		if group.has("entry_sector") and (not group.entry_sector is String or not get_sector(str(group.sector)).connections.has(group.entry_sector)):
			return false
		if group.has("return_sector") and (not group.return_sector is String or not get_sector(str(group.sector)).connections.has(group.return_sector)):
			return false
		if int(group.team) == 0:
			blue_ids.append(str(group.id))
		for key in ["morale", "cohesion", "readiness"]:
			if not _between(group.get(key), 0, 100):
				return false
		if not _between(group.get("action_points"), 0, 7) or not _between(group.get("max_action_points"), 5, 7) or not _between(group.get("initiative"), 0, 10) or not _between(group.get("battles"), 0, 1000) or not group.get("destroyed") is bool:
			return false
		if not group.get("roster") is Array or group.roster.size() > 120 or not group.get("stock") is Dictionary or not _valid_stock(group.stock):
			return false
		if group.has("authorized_strength") and not _between(group.authorized_strength, 1, 240 if int(data.version) >= 5 else 120):
			return false
		for unit in group.roster:
			if not unit is Dictionary or not _valid_unit(unit):
				return false
		if not _valid_group_supply(group):
			return false
		if bool(group.destroyed) != group.roster.is_empty():
			return false
	if not blue_ids.has(str(data.selected_group)):
		return false
	if data.has("battle_ap_payer") and not ids.has(str(data.battle_ap_payer)):
		return false
	if bool(data.battle_active) and (not blue_ids.has(str(data.active_group)) or get_sector(str(data.active_sector)).is_empty() or get_sector(str(data.battle_origin)).is_empty()):
		return false
	if str(data.active_enemy) != "" and not ids.has(str(data.active_enemy)):
		return false
	if not data.get("pending_battle") is Dictionary:
		return false
	if bool(data.campaign_won) and not bool(data.campaign_over):
		return false
	if bool(data.campaign_over) and (str(data.phase) != "complete" or bool(data.battle_active) or not data.pending_battle.is_empty()):
		return false
	if bool(data.battle_active) != (str(data.phase) == "battle"):
		return false
	var pending : Dictionary = data.pending_battle
	if not pending.is_empty():
		if not pending.get("sector") is String or get_sector(str(pending.sector)).is_empty() or not pending.get("attacker") is String or not ids.has(str(pending.attacker)) or not pending.get("defender") is String or not blue_ids.has(str(pending.defender)) or not pending.get("origin") is String or get_sector(str(pending.origin)).is_empty() or not _between(pending.get("day"), 1, 21):
			return false
	return true
