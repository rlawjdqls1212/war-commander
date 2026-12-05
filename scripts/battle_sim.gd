extends RefCounted
class_name BattleSim

const Scenario = preload("res://scripts/scenario_panmunjom_1976.gd")
const Escalation = preload("res://scripts/escalation_missions_1976.gd")
const PanmunjomTerrain = preload("res://scripts/panmunjom_terrain_profile.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const ArmorRules = preload("res://scripts/armor_rules.gd")
const InfantryTransport = preload("res://scripts/infantry_transport.gd")
const TerrainRules = preload("res://scripts/terrain_rules.gd")
const CampaignDeployment = preload("res://scripts/campaign_battle_deployment.gd")
const ValleyTerrain = preload("res://scripts/natural_valley_profile.gd")
const FrontlineField = preload("res://scripts/frontline_control.gd")
const UnitNavigation = preload("res://scripts/unit_navigation.gd")
const UnitMotion = preload("res://scripts/unit_motion.gd")
const UnitVeterancy = preload("res://scripts/unit_veterancy.gd")
const WORLD_SIZE = Vector2(2400, 1600)
const BLUE_DEPLOYMENT = Vector2(2020, 1330)
const RED_DEPLOYMENT = Vector2(360, 250)
const REAL_METERS_PER_MAP_UNIT : float = 5.0
const FIXED_STEP : float = 0.05
const MAX_STEPS_PER_FRAME : int = 4
const SPATIAL_CELL : float = 240.0
const FRONTLINE_SCORE_RATE : float = 4.0
const GROUND_MOVEMENT_SCALE : float = 2.4
const HELICOPTER_MOVEMENT_SCALE : float = 3.2
const PLANE_MOVEMENT_SCALE : float = 3.4
const PROJECTILE_SPEEDS := {
	"small_arms" : 900.0, "autocannon" : 800.0, "ke" : 600.0, "bomb" : 160.0,
	"heat" : 450.0, "atgm" : 300.0, "sam" : 560.0, "aam" : 700.0, "sead" : 700.0
}
const AIRCRAFT_PREPARATION_TIME : float = 20.0
const BOARDING_RANGE : float = 110.0

var terrain = PanmunjomTerrain.new()
var terrain_profile : String = "jsa"
var _terrain_options : Dictionary = {}
var _blue_home_index : int = 2
var _red_home_index : int = 0
var _formation_zones : Dictionary = {}
var _contact_field : Dictionary = {}
var _contact_frontline := PackedByteArray()
var catalog : Dictionary = UnitCatalog.build()
var units : Array[Dictionary] = []
var effects : Array[Dictionary] = []
var visual_events : Array[Dictionary] = []
var event_seq : int = 0
var projectiles : Array[Dictionary] = []
var interpolation_fraction : float = 0.0
var smokes : Array[Dictionary] = []
var zones : Array[Dictionary] = []
var frontline = FrontlineField.new()
var navigation = UnitNavigation.new()
var selected_ids : Array[int] = []
var messages : Array[String] = []
var stock : Dictionary = {}
var deployed : Dictionary = {}
var losses : Dictionary = {}
var enemy_stock : Dictionary = {}
var enemy_losses : Dictionary = {}
var requisition : float = 300.0
var enemy_requisition : float = 180.0
var blue_score : float = 0.0
var red_score : float = 0.0
var elapsed : float = 0.0
var time_limit : float = 1200.0
var victory_score : float = 100.0
var battle_mode : String = "frontline"
var blue_victory_target : float = 100.0
var red_victory_target : float = 100.0
var result : String = "ongoing"
var victory_grade : String = ""
var _cohesion_income : float = 1.0
var paused : bool = false
var speed : float = 1.0
var finished : bool = false
var victory : bool = false
var deployment_phase : bool = false
var reinforcement_cooldown : float = 0.0
var artillery_cooldown : float = 0.0
var income_rate : float = 4.0
var blue_casualties : int = 0
var red_casualties : int = 0
var sector_id : String = "jsa"
var battle_settings : Dictionary = {}
var _next_id : int = 1
var _wave_timer : float = 40.0
var _enemy_wave_cursor : int = 0
var _difficulty : int = 0
var _ai_timer : float = 0.0
var _enemy_order_queue : Array[Dictionary] = []
var _enemy_order_head : int = 0
var _vision_timer : float = 0.0
var _pending_strikes : Array[Dictionary] = []
var _rng = RandomNumberGenerator.new()
var _deploy_position : Vector2 = BLUE_DEPLOYMENT
var _staged_by_uid : Dictionary = {}
var _division_reserves : Array = [{}, {}]
var _platoon_by_uid : Dictionary = {}
const AIRPORT_CAPACITY : int = 9
var _los_cache : Dictionary = {}
var _infantry_los_caches : Array[Dictionary] = [{}, {}, {}]
var _accumulator : float = 0.0
var _unit_lookup : Dictionary = {}
var _unit_uids : Dictionary = {}
var _spatial_bins : Dictionary = {}
var _units_by_team : Array[Array] = [[], []]
var _spatial_dirty : bool = true
var _in_step : bool = false
var _visibility_generation : int = 0
var _urban_members : Dictionary = {}
var _aircraft_sortie_serial : int = 0
var _mission_state : Dictionary = {}


func get_mission_status() -> Dictionary:
	if Escalation.supports(str(_mission_state.get("kind", ""))):
		return Escalation.mission_status(_mission_state)
	var status : Dictionary = Scenario.mission_status(_mission_state, units)
	if not status.is_empty():
		status["kind"] = "paul_bunyan"
		status["mission_id"] = "paul_bunyan"
	return status


func _configure_scenario_unit(unit : Dictionary) -> void:
	if str(unit.get("mission_role", "")) == "engineer":
		unit["name"] = "공병 작업반"
		unit["display_name"] = "공병 작업반"
		unit["short_name"] = "공병"
	elif str(unit.get("mission_role", "")) == "arms_cache" and str(unit.get("record_display_name", "")).is_empty():
		unit["display_name"] = "소련 지원 장비 집적소" if str(unit.get("support_origin", "")) == "ussr" else "중국 지원 장비 집적소"
		unit["name"] = unit.display_name
		unit["short_name"] = "소련 지원 창고" if str(unit.get("support_origin", "")) == "ussr" else "중국 지원 창고"
	if not _mission_state.is_empty() and not bool(_mission_state.escalated):
		unit["weapons_enabled"] = false
		unit["mission_forced_hold"] = true
		unit["mission_attack_authorized"] = false


func _scenario_can_engage(unit : Dictionary) -> bool:
	return _mission_state.is_empty() or bool(_mission_state.escalated) or (int(unit.team) == 0 and bool(unit.get("mission_attack_authorized", false)))


func _authorize_scenario_attack(unit : Dictionary) -> void:
	if deployment_phase or int(unit.team) != 0 or not bool(unit.get("mission_forced_hold", false)):
		return
	unit["mission_attack_authorized"] = true
	unit["mission_forced_hold"] = false
	unit["weapons_enabled"] = true
	unit["target_cache"] = {}


func _mark_scenario_hostility(unit : Dictionary) -> void:
	if _mission_state.is_empty() or bool(_mission_state.escalated) or int(unit.team) != 0:
		return
	_mission_state.escalated = true
	for participant in units:
		if bool(participant.get("mission_forced_hold", false)):
			participant["weapons_enabled"] = true
			participant["mission_forced_hold"] = false
		participant["target_cache"] = {}
	_log("교전 발생 · 무장 대응을 시작합니다.")
	_ai_timer = 0.0


func start_battle(new_sector_id : String = "jsa", difficulty : int = 0) -> void:
	_formation_zones.clear()
	_contact_field = {}
	_contact_frontline.clear()
	_division_reserves = [{}, {}]
	_staged_by_uid.clear()
	_platoon_by_uid.clear()
	sector_id = new_sector_id
	elapsed = 0.0
	set_terrain_profile("jsa")
	_difficulty = clampi(difficulty, 0, 5)
	_rng.seed = 19760821 + _difficulty * 773 + sector_id.hash()
	units.clear()
	effects.clear()
	visual_events.clear()
	projectiles.clear()
	event_seq = 0
	_aircraft_sortie_serial = 0
	_clear_los_caches()
	_urban_members.clear()
	_accumulator = 0.0
	interpolation_fraction = 0.0
	_unit_lookup.clear()
	_unit_uids.clear()
	_spatial_bins.clear()
	_spatial_dirty = true
	smokes.clear()
	zones.clear()
	selected_ids.clear()
	messages.clear()
	stock.clear()
	deployed.clear()
	losses.clear()
	enemy_stock.clear()
	enemy_losses.clear()
	_pending_strikes.clear()
	battle_settings = Scenario.mission_settings()
	_mission_state = Scenario.new_mission(battle_settings)
	_next_id = 1
	requisition = 300.0
	enemy_requisition = 180.0
	blue_score = 0.0
	red_score = 0.0
	elapsed = 0.0
	time_limit = 1200.0
	victory_score = 100.0
	battle_mode = "paul_bunyan"
	blue_victory_target = 100.0
	red_victory_target = 100.0
	result = "ongoing"
	victory_grade = ""
	_cohesion_income = 1.0
	paused = false
	speed = 1.0
	finished = false
	victory = false
	deployment_phase = false
	reinforcement_cooldown = 0.0
	artillery_cooldown = 0.0
	blue_casualties = 0
	red_casualties = 0
	_wave_timer = 40.0
	_enemy_wave_cursor = 0
	_ai_timer = 0.0
	_enemy_order_queue.clear()
	_enemy_order_head = 0
	_vision_timer = 0.0
	income_rate = 4.0
	_apply_profile_zones()
	_deploy_position = _base_deployment(0)
	_spawn_roster(Scenario.initial_roster(0, catalog), 0, false)
	_spawn_roster(Scenario.initial_roster(1, catalog), 1, false)
	stock = _playable_stock(Scenario.initial_stock(0))
	enemy_stock = _playable_stock(Scenario.initial_stock(1), 1)
	_reset_frontline()
	_update_visibility()
	_tick_zones(0.0)
	_log(Scenario.OBJECTIVE)


func configure_roster(roster : Array[Dictionary], new_stock : Dictionary = {}, settings : Dictionary = {}) -> void:
	_staged_by_uid.clear()
	_platoon_by_uid.clear()
	battle_settings = settings.duplicate(true)
	_division_reserves = settings.get("division_reserves", [{}, {}]).duplicate(true)
	_enemy_wave_cursor = 0
	_ai_timer = 0.0
	_enemy_order_queue.clear()
	_enemy_order_head = 0
	var mission_id : String = str(settings.get("mission", ""))
	_mission_state = Scenario.new_mission(settings) if mission_id == "paul_bunyan" else Escalation.new_mission(settings)


	_reserve_unit_uids(roster)
	if settings.get("enemy_roster") is Array:
		_reserve_unit_uids(settings.enemy_roster)
	var reset_approaches := not _formation_zones.is_empty() or not _contact_field.is_empty()
	_formation_zones.clear()
	_contact_field = {}
	_contact_frontline.clear()
	if settings.has("terrain_profile"):
		set_terrain_profile(str(settings.terrain_profile), settings.get("terrain_profile_options", {}))
	var origins : Dictionary = settings.get("formation_entries", {})
	if reset_approaches or not origins.is_empty() or settings.has("contact_field"):
		_apply_profile_zones()
		_formation_zones = CampaignDeployment.configure(str(settings.get("sector_id", sector_id)), origins,
			[roster, settings.get("enemy_roster", [])], terrain, zones,
			[_blue_home_index, _red_home_index], not _mission_state.is_empty())
		_deploy_position = _base_deployment(0)
	var field : Dictionary = settings.get("contact_field", {})
	if _mission_state.is_empty() and settings.has("sector_id") and str(field.get("terrain_profile", "")) == terrain_profile:
		_contact_field = field
		var saved_control : String = str(field.get("frontline", ""))
		var grid_size := ceili(WORLD_SIZE.x / FrontlineField.GRID_SPACING) * ceili(WORLD_SIZE.y / FrontlineField.GRID_SPACING)
		if saved_control.length() == 4 * ceili(float(grid_size) / 3.0):
			_contact_frontline = Marshalls.base64_to_raw(saved_control)
			if _contact_frontline.size() != grid_size or _contact_frontline.count(0) + _contact_frontline.count(1) + _contact_frontline.count(2) != grid_size:
				_contact_frontline.clear()
		for zone in zones:
			if field.get("zones", {}).has(zone.id):
				zone.entry_team = int(field.zones[zone.id])
	if settings.has("sector_id"):
		messages.clear()
		_log(str(settings.get("mission_objective", Scenario.OBJECTIVE if mission_id == "paul_bunyan" else "전선 우세를 확보하십시오.")))
	_remove_team(0)
	if settings.has("enemy_roster"):
		_remove_team(1)
	clear_selection()
	_spawn_roster(roster, 0, not bool(settings.get("preserve_transport_losses", false)))
	if settings.has("enemy_roster"):
		var opposing : Array[Dictionary] = []
		for item in settings.enemy_roster:
			if item is Dictionary:
				opposing.append(item)
		_spawn_roster(opposing, 1, not bool(settings.get("preserve_transport_losses", false)))
	stock = _playable_stock(new_stock)
	if settings.has("enemy_stock"):
		enemy_stock = _playable_stock(settings.enemy_stock, 1)
	requisition = maxf(0.0, float(settings.get("starting_requisition", 300.0)))
	enemy_requisition = maxf(0.0, float(settings.get("enemy_requisition", 180.0)))
	if settings.has("time_limit"):
		time_limit = maxf(30.0, float(settings.time_limit))
	if settings.has("victory_score"):
		victory_score = maxf(20.0, float(settings.victory_score))
	var supply_total : float = maxf(0.0, float(settings.get("supply_stock", 8000.0)))
	var providers : Array[Dictionary] = []
	for unit in units:
		if unit.team == 0:
			unit["suppression"] = clampf((100.0 - float(settings.get("morale", 100.0))) / 300.0, 0.0, 0.3)
			if float(unit.supply) > 0.0:
				providers.append(unit)
	var current_supply : float = 0.0
	for provider in providers:
		current_supply += float(provider.supply)
	var supply_scale : float = minf(1.0, supply_total / maxf(1.0, current_supply))
	for provider in providers:
		provider["supply"] *= supply_scale
	deployed.clear()
	losses.clear()
	enemy_losses.clear()
	deployment_phase = bool(settings.get("deployment_phase", false))
	if deployment_phase:
		for aircraft in units:
			if aircraft.team == 0 and aircraft.domain == "plane":
				_ready_at_airport(aircraft)
	battle_mode = mission_id if not _mission_state.is_empty() else "destruction" if str(settings.get("mode", "frontline")) == "destruction" else "frontline"
	blue_victory_target = victory_score
	red_victory_target = victory_score
	if battle_mode == "destruction":
		time_limit = maxf(30.0, float(settings.get("time_limit", 1200.0)))
		var blue_morale : float = clampf(float(settings.get("battlegroup_morale", settings.get("strategic_morale", 4.0))), 1.0, 6.0)
		var red_morale : float = clampf(float(settings.get("enemy_battlegroup_morale", settings.get("enemy_strategic_morale", 4.0))), 1.0, 6.0)
		blue_victory_target = maxf(20.0, _force_value(1, enemy_stock) * 0.1 * red_morale)
		red_victory_target = maxf(20.0, _force_value(0, stock) * 0.1 * blue_morale)
		victory_score = blue_victory_target
	var cohesion : float = float(settings.get("cohesion", 4.0))
	if cohesion > 10.0:
		cohesion = cohesion / 100.0 * 6.0
	_cohesion_income = clampf(cohesion, 0.0, 6.0) / 4.0
	_reset_frontline()
	_update_visibility()
	_tick_zones(0.0)


func set_terrain_profile(profile_id : String, options : Dictionary = {}) -> bool:
	if elapsed > 0.0:
		return false
	var next_profile : String = profile_id if profile_id in ["jsa", "kaesong_outskirts", "kaesong_city", "valley"] else "legacy"
	if terrain_profile == next_profile and _terrain_options == options:
		return true
	var old_anchors : Array[Vector2] = [_home_anchor(0), _home_anchor(1)]
	var next_terrain
	if next_profile == "jsa":
		next_terrain = PanmunjomTerrain.new()
	elif next_profile in ["kaesong_outskirts", "kaesong_city"]:
		var profile_script : Script = load("res://scripts/%s_profile.gd" % next_profile)
		if profile_script == null: return false
		next_terrain = profile_script.new()
	elif next_profile == "valley":
		next_terrain = ValleyTerrain.new()
	else :
		next_terrain = TerrainRules.new()
	if next_profile != "legacy" and not next_terrain.ready:
		return false
	if next_profile != "legacy" and next_terrain.has_method("supports_ground_battle") and not next_terrain.supports_ground_battle():
		return false
	terrain = next_terrain
	terrain_profile = next_profile
	_terrain_options = options.duplicate(true)
	_clear_los_caches()
	_urban_members.clear()
	_apply_profile_zones()
	_deploy_position = _base_deployment(0)
	for unit in units:
		_clear_urban_state(unit)
		var position : Vector2 = Vector2(unit.pos) + _home_anchor(int(unit.team)) - old_anchors[int(unit.team)]
		unit["pos"] = _nearest_domain_point(unit, position) if unit.domain == "ground" else position
		unit["prev_pos"] = unit.pos
		unit["target"] = unit.pos
		unit["path"] = PackedVector2Array()
		unit["order"] = "hold"
	_spatial_dirty = true
	_reset_frontline()
	return true


func _home_anchor(team : int) -> Vector2:
	var index : int = _blue_home_index if team == 0 else _red_home_index
	if index >= 0 and index < zones.size():
		return zones[index].pos
	return Vector2(1730, 1160) if team == 0 else Vector2(710, 440)


func _base_deployment(team : int) -> Vector2:
	var index : int = _blue_home_index if team == 0 else _red_home_index
	if index >= 0 and index < zones.size():
		return zones[index].entry_pos
	return BLUE_DEPLOYMENT if team == 0 else RED_DEPLOYMENT


func get_campaign_deployment_focus() -> Vector2:
	if not _contact_field.is_empty():
		for unit in units:
			if unit.team == 0 and _contact_field.get("positions", {}).has(unit.uid):
				return unit.pos
	return _home_anchor(0) if not _formation_zones.is_empty() else Vector2.INF


func _apply_profile_zones() -> void:
	zones.clear()
	if terrain_profile != "legacy":
		_blue_home_index = int(terrain.blue_home_index)
		_red_home_index = int(terrain.red_home_index)
		var definitions : Array = terrain.zone_definitions()
		for index in range(definitions.size()):
			var source : Dictionary = definitions[index]
			var owner : int = int(source.get("owner", -1))
			var position : Vector2 = source.pos
			var zone : Dictionary = {
				"id" : str(source.get("id", ["alpha", "bravo", "charlie"][index] if index < 3 else "zone_%d" % index)),
				"name" : str(source.get("name", "구역 %d" % (index + 1))),
				"pos" : position, "radius" : float(source.get("radius", 190.0)),
				"entry_team" : owner, "owner" : owner, "capture" : 1.0 if owner == 0 else -1.0 if owner == 1 else 0.0,
				"income" : float(source.get("income", 0)), "command_ids" : [],
				"ground_entry" : bool(source.get("ground_entry", true)), "air_entry" : bool(source.get("air_entry", true)),
				"entry_pos" : source.get("entry_pos", source.get("entry", position)),
				"air_entry_pos" : source.get("air_entry_pos", source.get("entry_air", position)),
				"source_id" : source.get("source_id", -1), "ownership_is_inferred" : true}
			if source.has("polygon"):
				zone["polygon"] = source.polygon
			if source.has("entry_links"):
				zone["entry_links"] = source.entry_links
			zones.append(zone)
		return
	_blue_home_index = 2
	_red_home_index = 0
	var positions : Array[Vector2] = [Vector2(710, 440), Vector2(1210, 800), Vector2(1730, 1160)]
	for index in range(3):
		zones.append({"id" : ["alpha", "bravo", "charlie"][index],
			"name" : ["북부 교두보", "낙동강 도하점", "남부 보급로"][index],
			"pos" : positions[index], "radius" : 210.0 if index == 1 else 190.0,
			"entry_team" : 1 if index == 0 else 0 if index == 2 else -1,
			"owner" : 1 if index == 0 else 0 if index == 2 else -1,
			"capture" : -1.0 if index == 0 else 1.0 if index == 2 else 0.0,
			"income" : [2, 3, 2][index], "command_ids" : [],
			"ground_entry" : index != 1, "air_entry" : index != 1,
			"entry_pos" : RED_DEPLOYMENT if index == 0 else BLUE_DEPLOYMENT if index == 2 else positions[index]})


func _remove_team(team : int) -> void:
	for index in range(units.size() - 1, -1, -1):
		if int(units[index].team) == team:
			_unit_lookup.erase(int(units[index].id))
			units.remove_at(index)
	_spatial_dirty = true


func _spawn_roster(roster : Array[Dictionary], team : int, package_infantry : bool = true) -> void:
	var combat_index : int = 0
	var zone_counts : Dictionary = {}
	var records : Array[Dictionary] = roster
	_reserve_unit_uids(units)
	_reserve_unit_uids(roster)
	if package_infantry:
		records = InfantryTransport.embark(roster, catalog, "battle_%d_%d" % [team, _next_id], true, {}, _unit_uids).roster
	_reserve_unit_uids(records)
	for entry in records:
		if str(entry.get("mission_role", "")) == "arms_cache" and str(_mission_state.get("kind", "")) != "covert_supply":
			continue
		var kind : String = str(entry.get("type", "infantry"))
		if not _playable_kind(kind, team):
			continue
		var placement_kind : String = "artillery" if is_artillery(catalog[kind]) else kind
		for cargo in entry.get("cargo", []):
			if cargo is Dictionary and is_artillery(catalog.get(str(cargo.get("type", "")), {})):
				placement_kind = "artillery"
				break
		var position : Vector2
		var zone : Dictionary = _formation_zones.get(str(entry.get("division_id", "")), {})
		if not zone.is_empty():
			var index : int = int(zone_counts.get(zone.id, 0))
			position = CampaignDeployment.position(zone, index)
			zone_counts[zone.id] = index + 1
		elif terrain_profile != "legacy":
			position = terrain.spawn_position(placement_kind, team, combat_index, 0)
		elif kind == "fob":
			position = BLUE_DEPLOYMENT + Vector2(120, 100) if team == 0 else RED_DEPLOYMENT + Vector2(-100, -100)
		elif kind == "supply" or placement_kind == "artillery":
			position = BLUE_DEPLOYMENT + Vector2((combat_index % 3) * 60 - 80, (combat_index % 2) * 70 - 100) if team == 0 else RED_DEPLOYMENT + Vector2(60 * (combat_index % 3), -30)
		else :
			position = Vector2(1540 + (combat_index % 4) * 100, 1010 + int(combat_index / 4) * 120) if team == 0 else Vector2(610 + (combat_index % 4) * 100, 450 + int(combat_index / 4) * 100)
		var assigned_position : Variant = _contact_field.get("positions", {}).get(str(entry.get("uid", "")), entry.get("deployment_position"))
		if assigned_position is Vector2 and assigned_position.is_finite():
			position = assigned_position
		elif assigned_position is Array and assigned_position.size() == 2 and (assigned_position[0] is int or assigned_position[0] is float) and (assigned_position[1] is int or assigned_position[1] is float):
			var fixed_position := Vector2(float(assigned_position[0]),float(assigned_position[1]))
			if fixed_position.is_finite(): position = fixed_position
		_spawn_available_unit(kind, team, position, entry)
		combat_index += 1


func begin_combat() -> void:
	_staged_by_uid.clear()
	deployment_phase = false
	paused = false
	for unit in units:
		if not _is_sortie_aircraft(unit):
			continue
		if int(unit.get("aircraft_sortie_id", 0)) == 0:
			_register_aircraft_sortie(unit)
		else:
			_publish_aircraft_sortie(unit)
	_update_visibility()
	_log("배치 완료. 전투 개시.")


func tick(delta : float) -> void:
	if paused or finished or deployment_phase or delta <= 0.0:
		return
	_accumulator += minf(delta * speed, 4.0)
	var steps : int = 0
	# Leave excess simulation time queued so a single slow frame cannot force a long catch-up.
	while _accumulator + 1e-06 >= FIXED_STEP and steps < MAX_STEPS_PER_FRAME and not finished:
		_step(FIXED_STEP)
		_accumulator -= FIXED_STEP
		steps += 1
	interpolation_fraction = clampf(_accumulator / FIXED_STEP, 0.0, 1.0)


func _step(delta : float) -> void:
	_in_step = true
	elapsed += delta


	if _los_cache.size() > 32768:
		_los_cache.clear()
	_rebuild_spatial_index()
	navigation.rebuild(units, terrain)
	for unit in units:
		if bool(unit.get("aircraft_sortie_pending", false)):
			_publish_aircraft_sortie(unit)
		unit["prev_pos"] = unit.pos
		unit["prev_facing"] = unit.facing
		unit["prev_bank"] = float(unit.get("bank", 0.0))
		unit["prev_artillery_elevation"] = float(unit.get("artillery_elevation", 0.0))
	reinforcement_cooldown = maxf(0.0, reinforcement_cooldown - delta)
	artillery_cooldown = maxf(0.0, artillery_cooldown - delta)
	for index in range(effects.size() - 1, -1, -1):
		effects[index]["life"] -= delta
		if float(effects[index].life) <= 0.0:
			effects.remove_at(index)
	for index in range(smokes.size() - 1, -1, -1):
		smokes[index]["life"] -= delta
		if float(smokes[index].life) <= 0.0:
			smokes.remove_at(index)
	_tick_strikes(delta)
	_tick_projectiles(delta)
	_tick_air_refit(delta)
	_vision_timer -= delta
	if _vision_timer <= 0.0:
		_vision_timer = 0.35
		_update_visibility()
	_ai_timer -= delta
	if _ai_timer <= 0.0 and _enemy_order_head >= _enemy_order_queue.size():
		_ai_timer = 3.0
		_queue_enemy_orders()
	_step_enemy_order()

	var active : Array[Dictionary] = units.duplicate()
	for unit in active:
		if not unit.alive:
			continue
		_tick_unit(unit, delta)
	_tick_supply(delta)
	_tick_zones(delta)
	requisition = minf(999.0, requisition + income_rate * delta)
	enemy_requisition = minf(999.0, enemy_requisition + 3.0 * delta)
	_wave_timer -= delta
	if _wave_timer <= 0.0:
		_spawn_enemy_wave()
	if Escalation.supports(str(_mission_state.get("kind", ""))):
		Escalation.advance_mission(self, _mission_state, delta)
	else:
		Scenario.advance_mission(self, _mission_state, delta)
	_check_result()
	_in_step = false


func _tick_unit(unit : Dictionary, delta : float) -> void:
	unit["suppression"] = maxf(0.0, float(unit.suppression) - delta * UnitVeterancy.morale_recovery(unit))
	if elapsed - maxf(float(unit.last_shot), float(unit.last_damage)) < 5.0:
		_award_experience(unit, delta * 0.04)
	unit["critical_timer"] = maxf(0.0, float(unit.critical_timer) - delta)
	if float(unit.critical_timer) <= 0.0:
		unit["critical"] = ""
	unit["smoke_cooldown"] = maxf(0.0, float(unit.smoke_cooldown) - delta)
	unit["morale"] = "침착" if unit.suppression < 0.25 else "동요" if unit.suppression < 0.5 else "불안" if unit.suppression < 0.75 else "공황"
	if float(unit.suppression) >= 0.95 and unit.domain != "plane" and unit.type != "fob":
		unit["morale"] = "패주"
		if unit.order != "rout":
			_assign_path(unit, _base_deployment(int(unit.team)), "rout")
	elif unit.order == "rout" and float(unit.suppression) < 0.45:
		unit["order"] = "hold"
		unit["target"] = unit.pos
		unit["path"] = PackedVector2Array()
	for weapon in unit.weapons:
		weapon["cooldown"] = maxf(0.0, float(weapon.cooldown) - delta)

	if unit.order == "board" and _advance_boarding(unit):
		return
	if unit.has("attack_contact"):
		_observe_attack_contact(unit)
	if unit.has("queued_orders"):
		_advance_queued_order(unit)

	var enemy : Dictionary = {}
	if unit.order == "attack" and (unit.domain != "plane" or unit.has("attack_contact")):
		enemy = _find_target(unit)
	if unit.has("attack_contact") and enemy.is_empty():
		_pursue_attack_contact(unit)
	var arrival_distance : float = 2.5 if int(unit.get("urban_target_id", -1)) >= 0 else 8.0
	var moving : bool = unit.pos.distance_to(unit.target) > arrival_distance and unit.order != "hold"
	if unit.order == "attack" and not enemy.is_empty() and unit.domain != "plane":
		moving = false
	if unit.order == "fire_position":
		moving = false
	if not unit.has("attack_contact") and unit.domain == "ground" and int(unit.get("urban_target_id", -1)) < 0 and unit.order in ["move", "fast", "reverse", "attack"] and Vector2(unit.pos).distance_to(unit.target) <= arrival_distance:
		unit["path"] = PackedVector2Array()
		unit["order"] = "hold"
		unit["target"] = unit.pos
	var yield_target : Vector2 = unit.get("navigation_yield_target", Vector2.INF)
	if unit.domain == "ground" and unit.move_speed > 0.0 and yield_target.is_finite():
		if Vector2(unit.pos).distance_to(yield_target) > 4.0:
			moving = true
		else:
			_clear_navigation_intent(unit)
	if unit.domain == "plane":
		unit["sortie_time"] += delta
		unit["fuel"] = maxf(0.0, float(unit.fuel) - delta * float(unit.fuel_burn))
		if unit.order != "evacuate":
			var winchester : bool = _is_aircraft_winchester(unit)
			if winchester or unit.fuel < 25.0 or unit.sortie_time > 48.0 or unit.hp < 3.0:
				_evacuate(unit, "winchester" if winchester else "bingo")
		moving = true
	elif unit.domain == "helicopter" and not bool(unit.landed) and Vector2(unit.get("velocity", Vector2.ZERO)).length_squared() > 0.25 and unit.order != "fire_position" and enemy.is_empty():
		moving = true
	if moving:
		_move_unit(unit, delta)
	else :
		_brake_unit(unit, delta)
	_tick_urban(unit, delta)
	_tick_setup(unit, delta)
	if unit.domain == "helicopter":
		if not unit.landed:
			unit["fuel"] = maxf(0.0, float(unit.fuel) - delta * float(unit.fuel_burn))
		if unit.fuel <= 0.0 or (unit.order == "land" and Vector2(unit.pos).distance_to(unit.target) < 20.0):
			unit["landed"] = true
			unit["order"] = "hold"
			unit.erase("attack_contact")
			unit.erase("queued_orders")
		if not unit.landed:
			UnitMotion.turn_helicopter(unit, _helicopter_aim_point(unit), delta)
	var left_battlefield : bool = unit.pos.x < 0.0 or unit.pos.y < 0.0 or unit.pos.x > WORLD_SIZE.x or unit.pos.y > WORLD_SIZE.y
	if unit.order == "evacuate" and (Vector2(unit.pos).distance_to(_air_exit(int(unit.team))) < 45.0 or left_battlefield):
		_park_plane(unit)
		return
	if unit.order != "evacuate" and unit.order != "rout" and bool(unit.weapons_enabled) and unit.critical != "무장 고장" and is_weapon_ready(unit):
		for weapon in unit.weapons:
			if not bool(weapon.enabled) or int(weapon.ammo) <= 0 or float(weapon.cooldown) > 0.0:
				continue
			if bool(weapon.radar) and not bool(unit.radar_enabled):
				continue
			if unit.moving and float(weapon.stabilizer) <= 0.0:
				continue
			if unit.order == "fire_position":
				if not ["sam", "aam", "sead", "atgm"].has(weapon.kind) and _position_in_weapon_range(unit, weapon, unit.fire_target) and float(weapon.he) > 0.0:
					if _aim_ready(weapon, "pos_%d_%d" % [int(unit.fire_target.x / 25.0), int(unit.fire_target.y / 25.0)], delta, unit, unit.fire_target):
						_fire_at_position(unit, weapon, unit.fire_target)
				continue
			var target : Dictionary = _find_target(unit, weapon)
			if not target.is_empty():
				unit["attack_target"] = int(unit.attack_contact.id) if unit.has("attack_contact") else target.id
				if _aim_ready(weapon, "unit_%d" % target.id, delta, unit, target.pos):
					_fire_weapon(unit, target, weapon)
	unit["ammo"] = _total_ammo(unit)
	unit["cooldown"] = float(unit.weapons[0].cooldown) if not unit.weapons.is_empty() else 0.0
	_tick_artillery_pose(unit, delta)


func is_weapon_ready(unit : Dictionary) -> bool:
	if not bool(unit.get("towed", false)):
		return true
	return bool(unit.get("alive", false)) and not bool(unit.get("embarked", false)) and not bool(unit.get("moving", false)) and float(unit.get("setup_remaining", unit.get("setup_time", 2.0))) <= 1e-05


func is_artillery(unit : Dictionary) -> bool:
	for weapon in unit.get("weapons", []):
		if str(weapon.get("kind", "")) == "artillery":
			return true
	return false


func get_targeting_status(point : Vector2, target : Dictionary = {}, mode : String = "attack") -> Dictionary:
	var result : Dictionary = _targeting_result("empty", "부대를 선택하세요")
	if not point.is_finite():
		return result
	var observed : Dictionary = {}
	if not target.is_empty():
		observed = _get_unit(int(target.get("id", -1)))
		if observed.is_empty() or int(observed.team) == 0 or not is_unit_visible(observed):
			result.label = "관측된 표적 없음"
			return result
		point = observed.pos
	var shooters : Array[Dictionary] = []
	if mode == "artillery":
		for unit in units:
			if unit.alive and unit.team == 0 and is_artillery(unit):
				shooters.append(unit)
	else :
		shooters = get_selected()
	if shooters.is_empty():
		return result
	result = _targeting_result("no_weapon", "사용 가능한 무장 없음")
	var priorities : Dictionary = {"ready" : 0, "align" : 1, "reload" : 2, "setup" : 3, "blocked" : 4, "armor_stopped" : 5, "range" : 6, "no_ammo" : 7, "no_weapon" : 8}
	var best_priority : int = priorities.size()
	var rocket_alignment_note : String = ""
	var capable : Array[int] = []
	var ready : Array[int] = []
	for unit in shooters:
		for weapon in unit.weapons:
			var candidate : Dictionary = _targeting_weapon_status(unit, weapon, point, observed, mode)
			if candidate.status == "align" and rocket_alignment_note.is_empty():
				rocket_alignment_note = candidate.label
			if bool(candidate.get("capable", false)) and not capable.has(int(unit.id)):
				capable.append(int(unit.id))
			if bool(candidate.can_fire) and not ready.has(int(unit.id)):
				ready.append(int(unit.id))
			var priority : int = int(priorities[candidate.status])
			if priority < best_priority or (priority == best_priority and float(candidate.distance_m) < float(result.distance_m)):
				best_priority = priority
				result = candidate
	result.erase("capable")
	result["ready_count"] = ready.size()
	result["rocket_alignment_note"] = rocket_alignment_note if result.status == "ready" else ""
	result["unit_count"] = shooters.size()
	result["capable_unit_ids"] = capable
	return result


func _targeting_result(status : String, label : String) -> Dictionary:
	return {"status" : status, "state" : status, "label" : label, "can_fire" : false, "in_range" : false, "los" : false, "setup_remaining" : 0.0, "reload_remaining" : 0.0, "aim_remaining" : 0.0, "aim_active" : false, "distance_m" : 0.0, "range_m" : 0.0, "shooter_id" : -1, "ready_count" : 0, "unit_count" : 0, "capable_unit_ids" : [], "armor_result" : {}}


func _targeting_weapon_status(unit : Dictionary, weapon : Dictionary, point : Vector2, target : Dictionary, mode : String) -> Dictionary:
	var result : Dictionary = _targeting_result("no_weapon", "사용 가능한 무장 없음")
	result["shooter_id"] = int(unit.id)
	result["distance_m"] = Vector2(unit.pos).distance_to(point) * REAL_METERS_PER_MAP_UNIT
	if not unit.alive or bool(unit.get("embarked", false)) or unit.order in ["rout", "evacuate"]:
		return result
	if (not bool(unit.weapons_enabled) and not bool(unit.get("mission_forced_hold", false))) or not bool(weapon.enabled) or unit.critical == "무장 고장":
		return result
	if bool(weapon.radar) and not bool(unit.radar_enabled):
		result.label = "레이더 꺼짐"
		return result
	if mode == "artillery" and weapon.kind != "artillery":
		return result
	if mode == "fire" and (weapon.kind in ["sam", "aam", "sead", "atgm"] or float(weapon.he) <= 0.0):
		return result
	if mode == "attack":
		if target.is_empty():
			if not weapon.targets.has("ground") or weapon.kind == "sead":
				return result
		elif not _weapon_can_target(weapon, target):
			return result
	var distance : float = Vector2(unit.pos).distance_to(point)
	var weapon_range : float = _weapon_range(weapon, target) if mode == "attack" and not target.is_empty() else float(weapon.range)
	var minimum : float = float(weapon.get("min_range", 0.0))
	result["range_m"] = weapon_range * REAL_METERS_PER_MAP_UNIT
	result["in_range"] = distance <= weapon_range and distance >= minimum if mode == "attack" else _position_in_weapon_range(unit, weapon, point)
	if not target.is_empty():
		result["armor_result"] = get_penetration_result(unit, target, weapon)
	if int(weapon.ammo) <= 0:
		result.status = "no_ammo"
		result.label = "탄약 없음"
	elif not bool(result.in_range):
		result.status = "range"
		result.label = "최소 사거리 안쪽" if distance < minimum else "사거리 밖"
	else :
		var indirect : bool = weapon.kind in ["artillery", "sead"]
		result["los"] = indirect or (has_unit_los(unit, point, target) if mode == "attack" else terrain.line_of_sight(unit.pos, point, false, _observer_height(unit), 0.8))
		if not bool(result.los):
			result.status = "blocked"
			result.label = "가시선 차단"
		elif not result.armor_result.is_empty() and not bool(result.armor_result.effective):
			result.status = "armor_stopped"
			result.label = "관통력 부족"
		else :
			result["capable"] = true
			result["setup_remaining"] = float(unit.get("setup_remaining", 0.0))
			result["reload_remaining"] = maxf(0.0, float(weapon.cooldown))
			if mode == "artillery":
				result["reload_remaining"] = maxf(float(result.reload_remaining), artillery_cooldown)
			var aim_key : String = "unit_%d" % int(target.id) if mode == "attack" and not target.is_empty() else "pos_%d_%d" % [int(point.x / 25.0), int(point.y / 25.0)]
			var aim_time : float = float(get_weapon_performance(unit, weapon).aim_seconds)
			result["aim_remaining"] = maxf(0.0, aim_time - float(weapon.aim_progress)) if str(weapon.aim_key) == aim_key else aim_time
			result["aim_active"] = str(weapon.aim_key) == aim_key and float(weapon.aim_progress) > 0.0 and float(result.aim_remaining) > 0.0
			if not is_weapon_ready(unit):
				result.status = "setup"
				result.label = "이동 중" if bool(unit.moving) else "방열 중"
			elif bool(unit.moving) and float(weapon.stabilizer) <= 0.0:
				result.status = "blocked"
				result.label = "정지 후 사격"
			elif float(result.reload_remaining) > 0.0:
				result.status = "reload"
				result.label = "재장전 중"
			elif (mode != "attack" or not target.is_empty()) and not _weapon_aligned(unit, weapon, point):
				result.status = "align"
				result.label = "로켓 발사 대기 · 이륙 후 기수 정렬" if bool(unit.landed) else "로켓 발사 대기 · 기수 정렬 필요"
			else :
				result.status = "ready"
				result.label = "사격 가능"
				result.can_fire = true
	result.state = result.status
	return result


func _reset_setup(unit : Dictionary, state : String = "emplacing") -> void:
	if not bool(unit.get("towed", false)):
		return
	unit["setup_remaining"] = float(unit.setup_time)
	unit["setup_progress"] = 0.0
	unit["setup_state"] = state
	for weapon in unit.weapons:
		weapon["aim_progress"] = 0.0
		weapon["aim_key"] = ""


func _tick_setup(unit : Dictionary, delta : float) -> void:
	if not bool(unit.get("towed", false)):
		return
	if bool(unit.moving):
		_reset_setup(unit, "moving")
		return
	unit["setup_remaining"] = maxf(0.0, float(unit.setup_remaining) - delta)
	if float(unit.setup_remaining) <= 1e-05:
		unit["setup_remaining"] = 0.0
	unit["setup_progress"] = 1.0 - float(unit.setup_remaining) / maxf(1e-05, float(unit.setup_time))
	unit["setup_state"] = "deployed" if float(unit.setup_remaining) == 0.0 else "emplacing"


func _tick_artillery_pose(unit : Dictionary, delta : float) -> void:
	if not is_artillery(unit):
		return
	var elevation : float = 0.0
	var available : bool = not bool(unit.moving) and bool(unit.weapons_enabled) and unit.critical != "무장 고장" and unit.order not in ["rout", "evacuate"]
	if available:
		for weapon in unit.weapons:
			if weapon.kind != "artillery" or not bool(weapon.enabled):
				continue
			var target : Vector2 = Vector2.INF
			if int(weapon.ammo) > 0:
				if unit.order == "fire_position" and _position_in_weapon_range(unit, weapon, unit.fire_target):
					target = unit.fire_target
				elif unit.order != "fire_position":
					var enemy : Dictionary = _find_target(unit, weapon)
					if not enemy.is_empty():
						target = enemy.pos
			if not target.is_finite() and elapsed <= float(unit.get("artillery_pose_until", -100.0)):
				target = unit.get("artillery_pose_target", Vector2.INF)
			if target.is_finite():
				unit["turret_facing"] = Vector2(unit.pos).direction_to(target).angle()
				elevation = _artillery_visual_elevation(unit, weapon, target)
				break
	var rate : float = deg_to_rad(70.0 if elevation > float(unit.get("artillery_elevation", 0.0)) else 55.0)
	unit["artillery_elevation"] = move_toward(float(unit.get("artillery_elevation", 0.0)), elevation, rate * delta)


func _artillery_visual_elevation(unit : Dictionary, weapon : Dictionary, target : Vector2) -> float:
	# The firing pose follows distance independently of shell trajectory.
	var distance_ratio : float = clampf(Vector2(unit.pos).distance_to(target) / maxf(1.0, float(weapon.range)), 0.0, 1.0)
	return deg_to_rad(lerpf(45.0, 65.0, distance_ratio))


func _move_unit(unit : Dictionary, delta : float) -> void:
	if float(unit.move_speed) <= 0.0 or (unit.domain == "ground" and float(unit.fuel_burn) > 0.0 and float(unit.fuel) <= 0.0) or bool(unit.landed):
		unit["moving"] = false
		unit["motion_speed"] = 0.0
		unit["velocity"] = Vector2.ZERO
		unit["stationary_time"] += delta
		return
	var destination : Vector2 = unit.target
	var path : PackedVector2Array = unit.path
	var yield_target : Vector2 = unit.get("navigation_yield_target", Vector2.INF)
	var yielding : bool = unit.domain == "ground" and yield_target.is_finite()
	if yielding:
		destination = yield_target
	if unit.domain == "ground" and not yielding:
		if not _in_step:
			navigation.rebuild(units, terrain)
		if _refresh_arrival_goal(unit, delta):
			destination = unit.target
			path = unit.path
		var arrival_distance : float = 4.0 if int(unit.get("urban_target_id", -1)) >= 0 else (3.5 if bool(unit.get("navigation_detour", false)) else 8.0)
		while not path.is_empty() and Vector2(unit.pos).distance_to(path[0]) < arrival_distance:
			path.remove_at(0)
		var lookahead : float = maxf(16.0, float(unit.get("motion_turn_radius", 12.0)) * 2.0)
		while path.size() >= 2:
			var passed : bool = (path[1] - path[0]).dot(path[0] - Vector2(unit.pos)) < 0.0
			var close_corner : bool = not _is_infantry(unit) and Vector2(unit.pos).distance_to(path[0]) < lookahead and Vector2(unit.pos).distance_to(path[1]) < lookahead * 3.0
			if not passed and not close_corner:
				break
			if not navigation.can_skip_waypoint(unit, path[1], terrain, _is_infantry(unit)):
				break
			path.remove_at(0)
		unit["path"] = path
		if path.is_empty():
			if Vector2(unit.pos).distance_to(destination) <= arrival_distance + 1.0:
				navigation.cancel_replan_request(int(unit.id))
				if int(unit.get("urban_target_id", -1)) < 0:
					unit["order"] = "hold"
					unit["target"] = unit.pos
			else:
				unit["navigation_route_retry"] = maxf(0.0, float(unit.get("navigation_route_retry", 0.0)) - delta)
				if float(unit.navigation_route_retry) <= 0.0 and navigation.claim_replan_slot(int(unit.id)):
					path = _route_to_target(unit)
					unit["path"] = path
					unit["navigation_route_retry"] = 1.0
			if path.is_empty():
				unit["moving"] = false
				unit["motion_speed"] = 0.0
				unit["velocity"] = Vector2.ZERO
				unit["stationary_time"] += delta
				return
		destination = path[0]
	var movement_speed : float = float(unit.move_speed)
	var surface : String = terrain_at(unit.pos)
	if unit.domain == "ground":
		if surface == "road" or surface == "bridge":
			movement_speed = float(unit.road_speed)
		elif surface == "forest":
			movement_speed *= 0.85 if _is_infantry(unit) else 0.45
		elif surface == "urban":
			movement_speed *= 0.85 if _is_infantry(unit) else 0.65
		if unit.order == "reverse":
			movement_speed *= 0.42
		if unit.critical == "엔진 고장":
			movement_speed *= 0.2
		movement_speed *= lerpf(1.0, 0.42, float(unit.suppression))
		movement_speed *= GROUND_MOVEMENT_SCALE
	elif unit.domain == "helicopter":
		movement_speed *= HELICOPTER_MOVEMENT_SCALE
	elif unit.domain == "plane":
		movement_speed *= PLANE_MOVEMENT_SCALE
	var before : Vector2 = unit.pos
	var after : Vector2 = before
	if unit.domain == "ground":
		if yielding and not _in_step:
			navigation.rebuild(units, terrain)
		var distance : float = UnitMotion.ground_step(unit, destination, movement_speed, delta)
		after = navigation.move(unit, destination, distance, terrain, _is_infantry(unit))
	elif unit.domain == "plane":
		after = UnitMotion.fly_plane(unit, movement_speed, delta)
	else :
		after = UnitMotion.fly_helicopter(unit, destination, movement_speed, delta)
	unit["pos"] = after
	if unit.domain == "ground":
		UnitMotion.finish_ground_step(unit, before, delta)
		navigation.update_unit(unit)
	var pivoting : bool = bool(unit.get("motion_tracked", false)) and absf(float(unit.get("turn_rate", 0.0))) > 0.1 and before.distance_squared_to(after) < 0.0001
	if unit.domain == "ground" and not bool(unit.get("navigation_waiting", false)) and not bool(unit.get("navigation_yielding", false)) and not bool(unit.get("navigation_escaping", false)) and not pivoting:
		unit["navigation_progress_time"] = float(unit.get("navigation_progress_time", 0.0)) + delta
		if float(unit.navigation_progress_time) >= 1.5 + float(int(unit.id) % 11) * 0.07:
			var waypoint : Vector2 = unit.path[0] if not unit.path.is_empty() else unit.target
			var previous_waypoint : Vector2 = unit.get("navigation_progress_waypoint", waypoint)
			var remaining : float = after.distance_to(waypoint)
			var previous : float = float(unit.get("navigation_progress_distance", remaining))
			var deferred : bool = false
			var retry_delay : float = 0.0
			if waypoint.is_equal_approx(previous_waypoint) and previous - remaining < movement_speed * 0.3 and not unit.path.is_empty():
				if navigation.claim_replan_slot(int(unit.id)):
					var detour : PackedVector2Array = navigation.detour_path(unit, terrain, _is_infantry(unit))
					if not detour.is_empty():
						unit["path"] = detour
						unit["navigation_detour"] = true
						unit["navigation_replan_backoff"] = 0.0
					else :
						var no_escape : bool = str(unit.get("navigation_detour_reason", "")) == "no start connector"
						if not no_escape:
							var fallback : PackedVector2Array = _route_to_target(unit)
							if not fallback.is_empty():
								unit["path"] = fallback
								unit["navigation_detour"] = false
						retry_delay = minf(8.0 if no_escape else 3.0, maxf(0.5, float(unit.get("navigation_replan_backoff", 0.0)) * 2.0))
						unit["navigation_replan_backoff"] = retry_delay
				else :
					deferred = true
			else :
				navigation.cancel_replan_request(int(unit.id))
			if not deferred:
				waypoint = unit.path[0] if not unit.path.is_empty() else unit.target
				unit["navigation_progress_waypoint"] = waypoint
				unit["navigation_progress_distance"] = after.distance_to(waypoint)
				unit["navigation_progress_time"] = -retry_delay
	if not _in_step:
		_spatial_dirty = true
	unit["moving"] = before.distance_to(after) > (1e-06 if bool(unit.get("towed", false)) else 0.01)
	if unit.moving:
		unit["stationary_time"] = 0.0
		if unit.domain == "ground":
			unit["fuel"] = maxf(0.0, float(unit.fuel) - before.distance_to(after) * float(unit.fuel_burn))
	else :
		unit["stationary_time"] += delta
	if unit.domain == "helicopter" and Vector2(unit.pos).distance_to(unit.target) <= 2.5 and Vector2(unit.velocity).length_squared() < 0.25 and unit.order != "land":
		unit["order"] = "hold"


func _brake_unit(unit : Dictionary, delta : float) -> void:
	var previous : Vector2 = unit.pos
	var velocity : Vector2 = unit.get("velocity", Vector2.ZERO)
	var maximum : float = float(unit.move_speed) * (HELICOPTER_MOVEMENT_SCALE if unit.domain == "helicopter" else GROUND_MOVEMENT_SCALE)
	var braking : float = maxf(1.0, maximum / (1.6 if unit.domain == "helicopter" else 1.0))
	velocity = velocity.move_toward(Vector2.ZERO, braking * delta)
	if velocity.length_squared() > 0.01 and unit.domain == "ground" and unit.type != "fob":
		if not _in_step:
			navigation.rebuild(units, terrain)
		unit["navigation_motion_heading"] = velocity.angle()
		unit["navigation_desired_heading"] = velocity.angle()
		unit["navigation_max_turn"] = 0.0
		unit["pos"] = navigation.move(unit, previous + velocity * delta, velocity.length() * delta, terrain, _is_infantry(unit))
		navigation.update_unit(unit)
	elif unit.domain == "helicopter" and not bool(unit.landed):
		unit["pos"] = (previous + velocity * delta).clamp(Vector2(25, 25), WORLD_SIZE - Vector2(25, 25))
	unit["velocity"] = (Vector2(unit.pos) - previous) / delta
	unit["motion_speed"] = Vector2(unit.velocity).length()
	unit["moving"] = float(unit.motion_speed) > 0.2
	if unit.domain != "helicopter" or bool(unit.landed):
		unit["bank"] = move_toward(float(unit.get("bank", 0.0)), 0.0, delta * 0.5)
	unit["stationary_time"] = 0.0 if unit.moving else float(unit.stationary_time) + delta
	if unit.domain == "ground":
		unit["fuel"] = maxf(0.0, float(unit.fuel) - previous.distance_to(unit.pos) * float(unit.fuel_burn))


func _find_target(unit : Dictionary, weapon : Dictionary = {}) -> Dictionary:
	if not unit.alive or not unit.weapons_enabled or unit.critical == "무장 고장" or not _scenario_can_engage(unit):
		return {}
	if weapon.is_empty():
		for candidate_w in unit.weapons:
			if candidate_w.is_empty():
				continue
			var target : Dictionary = _find_target(unit, candidate_w)
			if not target.is_empty() and (not unit.has("attack_contact") or target.id == unit.attack_contact.id):
				return target
		return {}
	var active_weapon : Dictionary = weapon
	if not bool(active_weapon.enabled) or int(active_weapon.ammo) <= 0 or (bool(active_weapon.radar) and not bool(unit.radar_enabled)):
		return {}
	if unit.has("attack_contact"):
		var designated := _get_unit(int(unit.attack_contact.id))
		if not designated.is_empty() and str(designated.uid) == str(unit.attack_contact.uid) and is_unit_visible(designated, int(unit.team)) and _weapon_can_target(active_weapon, designated):
			var distance : float = Vector2(unit.pos).distance_squared_to(designated.pos)
			if distance <= pow(_weapon_range(active_weapon, designated), 2) and distance >= pow(float(active_weapon.get("min_range", 0.0)), 2):
				if ArmorRules.can_damage(unit, designated, active_weapon, _is_infantry(designated)) and (active_weapon.kind in ["artillery", "sead"] or has_unit_los(unit, designated.pos, designated)):
					return designated
	var cache_key : String = str(active_weapon.get("query_key", active_weapon.get("name", "primary")))
	var cache : Dictionary = unit.get("target_cache", {})
	var cached : Dictionary = cache.get(cache_key, {})
	if not cached.is_empty() and int(cached.generation) == _visibility_generation and elapsed - float(cached.time) < 0.25:
		if int(cached.id) < 0:
			return {}
		var previous : Dictionary = _get_unit(int(cached.id))
		if not previous.is_empty() and previous.alive and is_unit_visible(previous, int(unit.team)) and _weapon_can_target(active_weapon, previous):
			var limit : float = _weapon_range(active_weapon, previous)
			var minimum : float = float(active_weapon.get("min_range", 0.0))
			var distance_squared : float = Vector2(unit.pos).distance_squared_to(previous.pos)
			if distance_squared <= limit * limit and distance_squared >= minimum * minimum:
				var clear_smoke : bool = smokes.is_empty() or active_weapon.kind in ["artillery", "sead"] or not _smoke_blocks_line(unit.pos, previous.pos, _observer_height(unit), _observer_height(previous))
				if clear_smoke and ArmorRules.can_damage(unit, previous, active_weapon, _is_infantry(previous)):
					return previous
	var best : Dictionary = {}
	var best_score : float = INF
	var position : Vector2 = unit.pos
	var team : int = int(unit.team)
	var range_squared : float = float(active_weapon.range) * float(active_weapon.range)
	var minimum_range : float = float(active_weapon.get("min_range", 0.0))
	for candidate in _nearby_units(unit.pos, float(active_weapon.range) + 24.0, 1 - int(unit.team)):
		if not candidate.alive or not bool(candidate.detected_by[team]):
			continue
		var distance_squared : float = position.distance_squared_to(candidate.pos)
		if distance_squared > range_squared or distance_squared < minimum_range * minimum_range:
			continue
		var priority : float = 80.0 if candidate.command else 0.0
		if unit.type == "aa" and candidate.domain != "ground" and not candidate.landed:
			priority += float(active_weapon.range) + 80.0
		var improving_distance : float = best_score + priority
		if improving_distance <= 0.0 or distance_squared >= improving_distance * improving_distance:
			continue
		if not _weapon_can_target(active_weapon, candidate):
			continue
		var effective_range : float = _weapon_range(active_weapon, candidate)
		if distance_squared > effective_range * effective_range:
			continue
		if not ArmorRules.can_damage(unit, candidate, active_weapon, _is_infantry(candidate)):
			continue
		var candidate_score : float = sqrt(distance_squared) - priority
		if candidate_score >= best_score:
			continue
		if active_weapon.kind != "artillery" and active_weapon.kind != "sead" and not has_unit_los(unit, candidate.pos, candidate):
			continue
		best_score = candidate_score
		best = candidate
	cache[cache_key] = {"id" : int(best.get("id", -1)), "generation" : _visibility_generation, "time" : elapsed}
	unit["target_cache"] = cache
	return best


func _weapon_range(weapon : Dictionary, target : Dictionary) -> float:
	if not weapon.has("ranges"):
		return float(weapon.range)
	var domain : String = "ground" if bool(target.get("landed", false)) else str(target.domain)
	return float(weapon.ranges.get(domain, weapon.range))


func _position_in_weapon_range(unit : Dictionary, weapon : Dictionary, target : Vector2) -> bool:
	var distance : float = Vector2(unit.pos).distance_to(target)
	var minimum : float = float(weapon.get("min_range", 0.0)) if bool(unit.get("towed", false)) else 0.0
	return distance <= float(weapon.range) and distance >= minimum


func _helicopter_aim_point(unit : Dictionary) -> Vector2:
	if not unit.weapons_enabled or unit.critical == "무장 고장" or unit.order in ["land", "rout", "evacuate"] or not _scenario_can_engage(unit):
		return Vector2.INF
	for weapon in unit.weapons:
		if not weapon.has("forward_half_arc") or not weapon.enabled or int(weapon.ammo) <= 0:
			continue
		if unit.order == "fire_position":
			if _position_in_weapon_range(unit, weapon, unit.fire_target):
				return unit.fire_target
		else:
			var target : Dictionary = _find_target(unit, weapon)
			if not target.is_empty():
				return target.pos
	return Vector2.INF


func _weapon_aligned(unit : Dictionary, weapon : Dictionary, point : Vector2) -> bool:
	if not weapon.has("forward_half_arc"):
		return true
	var direction : Vector2 = point - Vector2(unit.pos)
	return direction.is_finite() and not direction.is_zero_approx() and absf(angle_difference(float(unit.facing), direction.angle())) <= float(weapon.forward_half_arc)


func _weapon_can_target(weapon : Dictionary, target : Dictionary) -> bool:
	if bool(target.get("mission_secured", false)):
		return false
	var domain : String = "ground" if bool(target.get("landed", false)) else str(target.domain)
	if not weapon.targets.has(domain):
		return false
	if weapon.kind == "sead":
		return bool(target.radar_enabled) and bool(catalog[target.type].get("radar", false))
	if weapon.kind == "atgm" and _is_infantry(target):
		return false
	return true


func _fire_weapon(unit : Dictionary, target : Dictionary, weapon : Dictionary) -> void:
	if not _scenario_can_engage(unit) or not bool(unit.weapons_enabled) or not is_weapon_ready(unit):
		return
	if not _weapon_aligned(unit, weapon, target.pos):
		return
	if not ArmorRules.can_damage(unit, target, weapon, _is_infantry(target)):
		return
	if not weapon.kind in ["artillery", "sead"] and not has_unit_los(unit, target.pos, target):
		return
	_mark_scenario_hostility(unit)
	_spend_round(unit, weapon)
	if weapon.kind == "artillery":
		_queue_shell(unit, weapon, target.pos, false)
		return
	var distance : float = Vector2(unit.pos).distance_to(target.pos)
	var accuracy : float = float(get_weapon_performance(unit, weapon).accuracy)
	if target.moving:
		accuracy *= 0.88
	accuracy *= lerpf(1.15, 0.85, clampf(distance / maxf(1.0, _weapon_range(weapon, target)), 0.0, 1.0))
	if target.domain == "ground":
		accuracy *= sqrt(_cover_for_unit(target, unit))
	else :
		accuracy *= 1.0 - float(target.ecm)
	var hit : bool = _rng.randf() < clampf(accuracy, 0.05, 0.95)
	var impact : Vector2 = target.pos if hit else Vector2(target.pos) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(20, 90)
	if not hit and weapon.has("forward_half_arc"):
		var flight : Vector2 = impact - Vector2(unit.pos)
		var spread : float = clampf(angle_difference(float(unit.facing), flight.angle()), -float(weapon.forward_half_arc), float(weapon.forward_half_arc))
		impact = Vector2(unit.pos) + Vector2.from_angle(float(unit.facing) + spread) * flight.length()
	unit["turret_facing"] = Vector2(unit.pos).direction_to(target.pos).angle()
	_launch_projectile(unit, target, weapon, impact, hit)


func _launch_projectile(source : Dictionary, target : Dictionary, weapon : Dictionary, endpoint : Vector2, hit : bool) -> void:
	var speed_value : float = maxf(1.0, float(weapon.get("projectile_speed", PROJECTILE_SPEEDS.get(weapon.kind, 500.0))))
	var travel_time : float = clampf(Vector2(source.pos).distance_to(endpoint) / speed_value, 0.07, 12.0)
	var guided : bool = str(weapon.kind) in ["atgm", "sam", "aam", "sead"]
	var target_id : int = int(target.get("id", -1))
	var presentation : Dictionary = {"weapon_kind" : str(weapon.kind), "weapon_name" : str(weapon.name), "travel_time" : travel_time, "speed" : speed_value, "unit_id" : int(source.id), "target_id" : target_id, "source_domain" : str(source.domain), "target_domain" : str(target.get("domain", "ground")), "guided" : guided, "arc_height" : 38.0 if weapon.kind == "bomb" else 0.0}
	for property in ["sound_category", "projectile_style"]:
		if weapon.has(property):
			presentation[property] = weapon[property]
	var id : int = _emit_visual_event("shot", source.pos, endpoint, int(source.team), presentation)
	projectiles.append({"id" : id, "from" : Vector2(source.pos), "pos" : Vector2(source.pos), "to" : endpoint, "team" : int(source.team), "source_id" : int(source.id), "target_id" : target_id, "target_domain" : str(target.get("domain", "ground")), "target_landed" : bool(target.get("landed", false)), "impact_height" : _visual_impact_height(target), "weapon" : weapon.duplicate(true), "hit" : hit, "guided" : guided, "guidance_lost" : false, "speed" : speed_value, "remaining" : travel_time, "travel_time" : travel_time, "age" : 0.0, "max_age" : travel_time * 3.0 + 3.0})
	_add_effect(source.pos, endpoint, "tracer" if weapon.kind != "bomb" else "artillery", int(source.team), minf(travel_time, 0.3))
	if projectiles.size() > 1024:
		_resolve_projectile(projectiles[0])
		projectiles.pop_front()


func _tick_projectiles(delta : float) -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		var projectile : Dictionary = projectiles[index]
		projectile["age"] += delta
		projectile["remaining"] -= delta
		var target : Dictionary = _get_unit(int(projectile.target_id))
		if projectile.guided and not projectile.guidance_lost:
			var source : Dictionary = _get_unit(int(projectile.source_id))
			var lost : bool = target.is_empty() or not target.alive
			if not lost and projectile.weapon.kind == "sead" and not target.radar_enabled:
				lost = true
			if not lost and projectile.weapon.kind == "sam" and (source.is_empty() or not source.alive or not source.radar_enabled):
				lost = true
			if not lost and projectile.weapon.kind == "atgm" and (source.is_empty() or not source.alive or not has_unit_los(source, target.pos, target)):
				lost = true
			if lost:
				projectile["guidance_lost"] = true
				projectile["hit"] = false
			else :
				projectile["to"] = target.pos
		if projectile.guided:
			projectile["pos"] = Vector2(projectile.pos).move_toward(projectile.to, float(projectile.speed) * delta)
		else :
			projectile["pos"] = Vector2(projectile.from).lerp(projectile.to, clampf(float(projectile.age) / float(projectile.travel_time), 0.0, 1.0))
		var arrived : bool = Vector2(projectile.pos).distance_squared_to(projectile.to) < 4.0
		if arrived or float(projectile.age) >= float(projectile.max_age):
			_resolve_projectile(projectile)
			projectiles.remove_at(index)


func _resolve_projectile(projectile : Dictionary) -> void:
	var weapon : Dictionary = projectile.weapon
	var target : Dictionary = _get_unit(int(projectile.target_id))
	var source : Dictionary = _get_unit(int(projectile.source_id))
	var impact : Vector2 = projectile.pos
	var hit : bool = bool(projectile.hit) and not target.is_empty() and bool(target.alive)
	if hit and Vector2(target.pos).distance_to(impact) > 24.0:
		hit = false

	var attacker : Dictionary = source.duplicate() if not source.is_empty() else {}
	attacker["pos"] = projectile.from
	var armor_result : Dictionary = get_penetration_result(attacker, target, weapon) if hit else {}
	var target_domain : String = str(target.get("domain", projectile.get("target_domain", "ground")))
	var target_landed : bool = bool(target.get("landed", projectile.get("target_landed", false)))
	var impact_height : float = _visual_impact_height(target) if not target.is_empty() else float(projectile.get("impact_height", 0.35))
	_emit_visual_event("impact", impact, impact, int(projectile.team), {"weapon_kind" : str(weapon.kind), "weapon_name" : str(weapon.name), "unit_id" : int(projectile.source_id), "target_id" : int(projectile.target_id), "projectile_id" : int(projectile.id), "target_domain" : target_domain, "target_landed" : target_landed, "impact_height" : impact_height, "hit" : hit, "radius" : maxf(3.0, float(weapon.splash)), "he" : float(weapon.he), "armor_result" : armor_result})
	if hit:
		var damage : float = float(armor_result.damage)
		_damage(target, damage, 0.07 + float(weapon.he) * 0.035, source)
	elif not target.is_empty() and target.alive and impact.distance_to(target.pos) < 90.0:
		target["suppression"] = minf(1.0, float(target.suppression) + 0.035 * maxf(1.0, float(weapon.he)) * UnitVeterancy.suppression_multiplier(target))
	if float(weapon.splash) > 0.0:
		_explode(impact, float(weapon.splash), float(weapon.he), int(projectile.team), source, int(projectile.target_id) if hit else -1, false)


func _visual_impact_height(unit : Dictionary) -> float:
	if bool(unit.get("landed", false)):
		return 0.35
	var domain : String = str(unit.get("domain", "ground"))
	return 13.0 if domain == "plane" else 5.5 if domain == "helicopter" else 0.35


func _spend_round(unit : Dictionary, weapon : Dictionary) -> void:
	weapon["ammo"] = maxi(0, int(weapon.ammo) - 1)
	if int(weapon.burst_remaining) <= 0:
		weapon["burst_remaining"] = int(weapon.salvo_size)
	weapon["burst_remaining"] -= 1
	var performance : Dictionary = get_weapon_performance(unit, weapon)
	weapon["cooldown"] = float(performance.reload_seconds) if int(weapon.burst_remaining) > 0 else float(performance.salvo_reload_seconds)
	if int(weapon.burst_remaining) <= 0:
		weapon["aim_progress"] = 0.0
	unit["last_shot"] = elapsed
	unit["ammo"] = _total_ammo(unit)


func get_weapon_performance(unit : Dictionary, weapon : Dictionary) -> Dictionary:
	var suppression : float = clampf(float(unit.get("suppression", 0.0)), 0.0, 1.0)
	var accuracy : float = float(weapon.get("accuracy", 0.0)) * UnitVeterancy.accuracy_multiplier(unit) * lerpf(1.0, 0.35, suppression)
	if bool(unit.get("moving", false)):
		accuracy *= float(weapon.get("stabilizer", 0.0))
	var reload_factor : float = UnitVeterancy.reload_multiplier(unit) * (1.0 + suppression * 1.8)
	var aim_factor : float = UnitVeterancy.aim_multiplier(unit) * (1.0 + suppression * 1.2)
	return {"accuracy" : clampf(accuracy, 0.0, 0.95), "reload_seconds" : float(weapon.get("reload", 0.0)) * reload_factor, "salvo_reload_seconds" : float(weapon.get("salvo_reload", weapon.get("reload", 0.0))) * reload_factor, "aim_seconds" : float(weapon.get("aim_time", 0.0)) * aim_factor, "accuracy_multiplier" : UnitVeterancy.accuracy_multiplier(unit), "reload_multiplier" : reload_factor, "aim_multiplier" : aim_factor}


func _aim_ready(weapon : Dictionary, key : String, delta : float, unit : Dictionary, point : Vector2) -> bool:
	if not _weapon_aligned(unit, weapon, point):
		weapon["aim_key"] = ""
		weapon["aim_progress"] = 0.0
		return false
	if str(weapon.aim_key) != key:
		weapon["aim_key"] = key
		weapon["aim_progress"] = 0.0
	weapon["aim_progress"] += delta
	var aim_time : float = float(get_weapon_performance(unit, weapon).aim_seconds)
	return float(weapon.aim_progress) >= aim_time


func _award_experience(unit : Dictionary, amount : float) -> void:
	if unit.is_empty() or bool(unit.get("destroyed", false)):
		return
	var promoted : bool = UnitVeterancy.award_experience(unit, amount)
	if promoted:
		unit["optics"] = float(unit.get("base_optics", unit.get("optics", 0.0))) * UnitVeterancy.optics_multiplier(unit)
		_vision_timer = 0.0
		if int(unit.get("team", -1)) == 0:
			_log("숙련도 승급 · %s · %s" % [str(unit.get("display_name", "부대")), str(UnitVeterancy.get_status(unit).label)])
	if bool(unit.get("embarked", false)):
		var carrier : Dictionary = _get_unit(int(unit.get("carrier_id", -1)))
		for record in InfantryTransport.flatten(carrier.get("cargo", [])):
			if str(record.get("uid", "")) == str(unit.get("uid", "")):
				record.merge(UnitVeterancy.record_fields(unit), true)


func calculate_damage(attacker : Dictionary, target : Dictionary, weapon : Dictionary) -> float:
	return float(get_penetration_result(attacker, target, weapon).damage)


func get_penetration_result(attacker : Dictionary, target : Dictionary, weapon : Dictionary) -> Dictionary:
	return ArmorRules.evaluate(attacker, target, weapon, _is_infantry(target), _cover_for_unit(target, attacker))


func armor_facing(target : Dictionary, attacker_position : Vector2, top_attack : bool = false) -> float:
	return float(target.armor.get(ArmorRules.facing(target, attacker_position, top_attack), 0.0))


func _damage(unit : Dictionary, damage : float, suppression : float, attacker : Dictionary = {}) -> void:
	if not unit.alive:
		return
	var dealt : float = minf(float(unit.hp), maxf(0.0, damage))
	unit["hp"] = maxf(0.0, float(unit.hp) - dealt)
	unit["suppression"] = minf(1.0, float(unit.suppression) + maxf(0.0, suppression) * UnitVeterancy.suppression_multiplier(unit))
	var hostile : bool = not attacker.is_empty() and int(attacker.get("team", -1)) != int(unit.team)
	if hostile:
		_award_experience(attacker, dealt * 0.5)
	unit["last_damage"] = elapsed
	if damage > 0.7 and unit.hp < float(unit.max_hp) * 0.5 and unit.critical == "" and _rng.randf() < 0.12:
		unit["critical"] = "엔진 고장" if _rng.randf() < 0.5 else "무장 고장"
		unit["critical_timer"] = 8.0
	if float(unit.hp) > 0.0:
		return
	unit.erase("queued_orders")
	unit.erase("attack_contact")
	unit["destruction_observed_by"] = unit.detected_by.duplicate()
	unit["alive"] = false
	_release_urban(unit)
	unit["destroyed"] = true
	unit["selected"] = false
	selected_ids.erase(int(unit.id))
	var destroyed_kind : String = "infantry" if _is_infantry(unit) else "vehicle" if unit.domain == "ground" else "aircraft"
	_emit_visual_event("destroyed", unit.pos, unit.pos, int(unit.team), {"unit_id" : int(unit.id), "unit_type" : str(unit.type), "domain" : str(unit.domain), "landed" : bool(unit.landed), "impact_height" : _visual_impact_height(unit), "weapon_kind" : destroyed_kind, "travel_time" : 0.0})
	_add_effect(unit.pos, unit.pos, "explosion", int(unit.team), 1.2, false)
	var lost_cargo : Array[Dictionary] = InfantryTransport.flatten(unit.cargo)
	var lost_ids : Dictionary = {}
	for cargo in lost_cargo:
		var cargo_type : String = str(cargo.get("type", "infantry"))
		lost_ids[str(cargo.get("uid", ""))] = true
		var team_losses : Dictionary = losses if unit.team == 0 else enemy_losses
		team_losses[cargo_type] = int(team_losses.get(cargo_type, 0)) + 1
		if battle_mode == "destruction":
			var definition : Dictionary = catalog.get(cargo_type, {})
			var cargo_price : float = float(definition.get("enemy_cost", definition.get("cost", 0))) if unit.team == 1 else float(definition.get("cost", 0))
			if unit.team == 1:
				blue_score += cargo_price
			else :
				red_score += cargo_price
	for passenger in units:
		if passenger.embarked and int(passenger.get("carrier_id", -1)) == int(unit.id) and lost_ids.has(str(passenger.uid)):
			passenger["alive"] = false
			passenger["destroyed"] = true
			passenger["embarked"] = false
			passenger["hp"] = 0.0
			passenger["selected"] = false
			selected_ids.erase(int(passenger.id))
	unit["cargo"] = []
	if unit.team == 0:
		blue_casualties += 1 + lost_cargo.size()
		losses[unit.type] = int(losses.get(unit.type, 0)) + 1
		_log("아군 손실 · " + str(unit.display_name))
		if battle_mode == "destruction":
			red_score += float(unit.cost)
	else :
		red_casualties += 1 + lost_cargo.size()
		enemy_losses[unit.type] = int(enemy_losses.get(unit.type, 0)) + 1
		if battle_mode == "destruction":
			blue_score += float(unit.cost)
	if hostile:
		_award_experience(attacker, 8.0 * (1 + lost_cargo.size()))


func _tick_supply(delta : float) -> void:
	if _spatial_dirty:
		_rebuild_spatial_index()
	var providers : Array = [[], []]
	for provider in units:
		if provider.alive and provider.type in ["supply", "fob"] and float(provider.supply) > 0.0 and not provider.moving:
			providers[int(provider.team)].append(provider)
	for unit in units:
		unit["resupplying"] = false
		unit["supply_source_id"] = -1
		if not unit.alive or unit.moving or unit.domain == "plane" or (unit.domain == "helicopter" and not unit.landed) or elapsed - float(unit.last_damage) < 5.0:
			continue
		var provider : Dictionary = {}
		var best_distance : float = 52900.0
		var refill_stock : bool = unit.type == "supply" and float(unit.supply) < float(unit.supply_capacity)
		var required_supply : float = 0.0
		if float(unit.fuel) >= float(unit.max_fuel) and float(unit.hp) >= float(unit.max_hp):
			var least_round_cost : float = INF
			for weapon in unit.weapons:
				if int(weapon.ammo) < int(weapon.max_ammo):
					least_round_cost = minf(least_round_cost, _ammunition_supply_cost(weapon))
			if is_finite(least_round_cost):
				required_supply = least_round_cost
		for candidate in providers[int(unit.team)]:
			if candidate.id == unit.id or float(candidate.supply) <= 0.0:
				continue
			var distance : float = Vector2(candidate.pos).distance_squared_to(unit.pos)
			if distance > 52900.0:
				continue
			var can_refill_stock : bool = refill_stock and candidate.type == "fob"
			if not can_refill_stock and float(candidate.supply) < required_supply:
				continue
			var preferred_fob : bool = can_refill_stock and (provider.is_empty() or provider.type != "fob")
			var current_fob : bool = refill_stock and not provider.is_empty() and provider.type == "fob" and candidate.type != "fob"
			if preferred_fob or (distance <= best_distance and not current_fob):
				provider = candidate
				best_distance = distance
		if provider.is_empty():
			continue
		var starting_supply : float = float(provider.supply)
		var fuel : float = minf(maxf(0.0, float(unit.max_fuel) - float(unit.fuel)), minf(float(provider.supply), delta * 5.0))
		unit["fuel"] += fuel
		provider["supply"] -= fuel
		var repair : float = minf(maxf(0.0, float(unit.max_hp) - float(unit.hp)), minf(float(provider.supply) / 50.0, delta * 0.1))
		unit["hp"] += repair
		provider["supply"] -= repair * 50.0
		var supplying_ammunition := _replenish_ammunition(unit, provider, delta)
		_award_experience(provider, (starting_supply - float(provider.supply)) * 0.005)
		if unit.type == "supply" and provider.type == "fob":
			var transfer : float = minf(float(provider.supply), minf(maxf(0.0, float(unit.supply_capacity) - float(unit.supply)), 50.0 * delta))
			unit["supply"] += transfer
			provider["supply"] -= transfer
		provider["supply"] = maxf(0.0, float(provider.supply))
		unit["resupplying"] = float(provider.supply) < starting_supply or supplying_ammunition
		if unit.resupplying:
			unit["supply_source_id"] = int(provider.id)


func _replenish_ammunition(unit : Dictionary, provider : Dictionary, delta : float) -> bool:
	var missing : Array[Dictionary] = []
	for weapon in unit.weapons:
		if int(weapon.ammo) < int(weapon.max_ammo):
			missing.append(weapon)
		else:
			weapon["supply_progress"] = 0.0
	if missing.is_empty():
		unit["supply_progress"] = 0.0
		return false
	var allocation : float = 40.0 * delta / float(missing.size())
	var supplying : bool = false
	for weapon in missing:
		var cost : float = _ammunition_supply_cost(weapon)
		supplying = supplying or float(provider.supply) >= cost
		weapon["supply_progress"] = minf(cost + allocation, float(weapon.get("supply_progress", 0.0)) + allocation)
		while int(weapon.ammo) < int(weapon.max_ammo) and float(weapon.supply_progress) >= cost and float(provider.supply) >= cost:
			weapon["ammo"] += 1
			provider["supply"] -= cost
			weapon["supply_progress"] -= cost
	unit["ammo"] = _total_ammo(unit)
	return supplying


func _ammunition_supply_cost(weapon : Dictionary) -> float:
	return maxf(1.0, float(weapon.get("supply_cost", maxf(1.0, float(weapon.ap) * 2.0 + float(weapon.he) * 6.0))))


func _reset_frontline() -> void:
	frontline.setup(WORLD_SIZE, _base_deployment(0), _base_deployment(1), terrain, _contact_frontline)
	if not deployment_phase or _contact_frontline.is_empty():
		frontline.update(units, 0.0, true)


func get_frontline_state() -> Dictionary:
	var state : Dictionary = frontline.snapshot_grid()
	state.merge(frontline.summary(), true)
	state["blue_score_rate"] = maxf(0.0, get_control_share(0) - 0.5) * FRONTLINE_SCORE_RATE
	state["red_score_rate"] = maxf(0.0, get_control_share(1) - 0.5) * FRONTLINE_SCORE_RATE
	return state


func get_control_at(point : Vector2) -> int:
	return frontline.owner_at(point)


func get_control_share(team : int) -> float:
	return float(frontline.summary().get("blue_share" if team == 0 else "red_share", 0.0))


func _tick_zones(delta : float) -> void:


	if not deployment_phase or _contact_frontline.is_empty():
		frontline.update(units, delta, delta <= 0.0)
	for zone in zones:
		zone["owner"] = int(_contact_field.get("zones", {}).get(zone.id, get_control_at(zone.pos))) if deployment_phase else get_control_at(zone.pos)
		zone["capture"] = 0.0
		zone["command_ids"] = []
	income_rate = 3.0 * _cohesion_income
	if battle_mode == "frontline":
		blue_score += delta * maxf(0.0, get_control_share(0) - 0.5) * FRONTLINE_SCORE_RATE
		red_score += delta * maxf(0.0, get_control_share(1) - 0.5) * FRONTLINE_SCORE_RATE


func _point_in_zone(zone : Dictionary, point : Vector2) -> bool:
	if zone.has("polygon"):
		return Geometry2D.is_point_in_polygon(point, zone.polygon)
	return point.distance_squared_to(zone.pos) <= float(zone.radius) * float(zone.radius)


func _update_visibility() -> void:
	if _los_cache.size() > 32768:
		_los_cache.clear()
	_visibility_generation += 1
	_rebuild_spatial_index()
	for target in units:
		var detected : Array[bool] = [false, false]
		if target.alive:
			detected[int(target.team)] = true
			var target_airborne : bool = target.domain != "ground" and not target.landed
			var concealment : float = float(target.stealth)
			if not target_airborne:
				var surface : String = terrain_at(target.pos)
				concealment *= 1.4 if surface == "forest" else 1.6 if surface == "urban" else 1.0
				if target.moving:
					concealment *= 0.8
				if elapsed - float(target.last_shot) < 2.0:
					concealment *= 0.6
			for observer in _units_by_team[1 - int(target.team)]:
				if not observer.alive or observer.team == target.team:
					continue
				var sensor : float = float(observer.optics)
				if target_airborne and bool(observer.radar_enabled) and bool(catalog[observer.type].get("radar", false)):
					sensor *= 1.7
				var sensor_distance : float = maxf(100.0, sensor / maxf(0.5, concealment))
				if Vector2(observer.pos).distance_squared_to(target.pos) > sensor_distance * sensor_distance:
					continue
				if has_unit_los(observer, target.pos, target):
					detected[int(observer.team)] = true
					break
		target["detected_by"] = detected
		target["visible"] = detected[0]
		target["spotted"] = detected[0] if target.team == 1 else detected[1]
		if detected[0] and target.team == 1:
			target["last_known_pos"] = target.pos
			target["last_seen"] = elapsed


func _has_los(from : Vector2, to : Vector2, elevated : bool = false) -> bool:
	return _sight_line(from, to, 5.5 if elevated else 0.8, 5.5 if elevated else 0.8)


func has_unit_los(observer : Dictionary, to : Vector2, target : Dictionary = {}) -> bool:
	if not target.is_empty() and int(observer.get("urban_id", -1)) >= 0 and int(observer.get("urban_id", -1)) == int(target.get("urban_id", -1)):
		return true
	var from_eye : float = _observer_height(observer)
	var to_eye : float = _observer_height(target) if not target.is_empty() else 0.8
	if is_equal_approx(from_eye, 0.8) and is_equal_approx(to_eye, 0.8):
		return _has_los(observer.pos, to)
	return _sight_line(observer.pos, to, from_eye, to_eye)


func _observer_height(unit : Dictionary) -> float:
	if bool(unit.get("landed", false)):
		return 0.8
	if str(unit.get("domain", "ground")) == "ground" and UnitCatalog.SQUAD_SIZES.has(str(unit.get("type", ""))):
		return 0.45
	return 13.0 if str(unit.get("domain", "ground")) == "plane" else 5.5 if str(unit.get("domain", "ground")) == "helicopter" else 0.8


func _sight_line(from : Vector2, to : Vector2, from_eye : float, to_eye : float) -> bool:
	if _smoke_blocks_line(from, to, from_eye, to_eye):
		return false
	var ground : bool = from_eye <= 0.8 and to_eye <= 0.8
	var height_profile : int = (1 if from_eye < 0.6 else 0) + (2 if to_eye < 0.6 else 0)
	var cache : Dictionary = _infantry_los_caches[height_profile - 1] if ground and height_profile > 0 else _los_cache
	var key = Vector4(from.x, from.y, to.x, to.y) if ground else str(Vector4(from.x, from.y, to.x, to.y)) + str(Vector2(from_eye, to_eye))
	if cache.has(key):
		return bool(cache[key])
	var result : bool = terrain.line_of_sight(from, to, from_eye > 0.8 or to_eye > 0.8, from_eye, to_eye)
	if cache.size() >= 32768:
		cache.clear()
	cache[key] = result
	return result


func _clear_los_caches() -> void:
	_los_cache.clear()
	for cache in _infantry_los_caches:
		cache.clear()


func _smoke_blocks_line(from : Vector2, to : Vector2, from_eye : float, to_eye : float) -> bool:
	for smoke in smokes:
		var closest : Vector2 = Geometry2D.get_closest_point_to_segment(smoke.pos, from, to)
		if Vector2(smoke.pos).distance_to(closest) >= float(smoke.radius):
			continue
		var from_base : float = terrain.sample_height(from) if terrain.has_method("sample_height") else 0.0
		var to_base : float = terrain.sample_height(to) if terrain.has_method("sample_height") else 0.0
		var fraction : float = clampf((closest - from).dot(to - from) / maxf(0.001, from.distance_squared_to(to)), 0.0, 1.0)
		var smoke_base : float = terrain.sample_height(smoke.pos) if terrain.has_method("sample_height") else 0.0
		if lerpf(from_base + from_eye, to_base + to_eye, fraction) < smoke_base + 2.8:
			return true
	return false


func is_unit_visible(unit : Dictionary, team : int = 0) -> bool:
	if not bool(unit.get("alive", false)):
		return false
	if int(unit.get("team", -1)) == team:
		return true
	var flags : Array = unit.get("detected_by", [false, false])
	return bool(flags[clampi(team, 0, 1)])


func is_unit_concealed(unit : Dictionary) -> bool:
	if not bool(unit.get("alive", false)) or bool(unit.get("embarked", false)) or str(unit.get("domain", "ground")) != "ground":
		return false
	var surface : String = "urban" if int(unit.get("urban_id", -1)) >= 0 else terrain_at(unit.pos)
	return surface in ["forest", "urban"] and not is_unit_visible(unit, 1 - int(unit.team))


func is_position_visible(pos : Vector2, team : int = 0) -> bool:
	if _spatial_dirty:
		_rebuild_spatial_index()
	for unit in _units_by_team[clampi(team, 0, 1)]:
		if unit.alive and Vector2(unit.pos).distance_squared_to(pos) <= float(unit.optics) * float(unit.optics) and has_unit_los(unit, pos):
			return true
	return false


func get_visibility_sources(team : int = 0) -> Array[Dictionary]:
	var sources : Array[Dictionary] = []
	for unit in units:
		if unit.alive and unit.team == team:
			sources.append({"pos" : unit.pos, "radius" : float(unit.optics), "elevated" : unit.domain != "ground"})
	return sources


func terrain_at(pos : Vector2) -> String:
	return terrain.terrain_at(pos)


func _queue_enemy_orders() -> void:
	_enemy_order_queue.clear()
	_enemy_order_head = 0
	if not _mission_state.is_empty() and not bool(_mission_state.escalated):
		return
	for unit in units:
		if _can_plan_enemy_order(unit):
			_enemy_order_queue.append(unit)


func _can_plan_enemy_order(unit : Dictionary) -> bool:
	return (
		unit.alive and unit.team == 1 and unit.order not in ["rout", "evacuate"]
		and str(unit.get("mission_role", "")) != "arms_cache" and not bool(unit.get("mission_secured", false))
		and unit.type not in ["fob", "radar_aa"] and not is_artillery(unit)
	)


func _step_enemy_order() -> void:
	# Keep route searches on separate simulation steps, in stable roster order.
	while _enemy_order_head < _enemy_order_queue.size():
		var unit : Dictionary = _enemy_order_queue[_enemy_order_head]
		_enemy_order_head += 1
		if _can_plan_enemy_order(unit):
			_plan_enemy_order(unit)
			return


func _plan_enemy_order(unit : Dictionary) -> void:
	var forward : Vector2 = (_base_deployment(0) - _base_deployment(1)).normalized()
	var lateral : Vector2 = Vector2(-forward.y, forward.x)
	var goal : Vector2 = frontline.advance_target(1, unit.pos)
	if Escalation.supports(str(_mission_state.get("kind", ""))):
		goal = Escalation.enemy_goal(_mission_state, unit)
	if unit.type == "supply":
		goal = frontline.nearest_front_point(unit.pos) - forward * 200.0
		if not is_position_visible(unit.pos, 0) and Vector2(unit.pos).distance_to(goal) > 120.0:
			_assign_enemy_path(unit, _nearest_domain_point(unit, goal), "move")
		return
	if unit.type in ["recon", "recon_inf", "scout_helicopter"]:
		goal += forward * 80.0
	elif unit.type == "aa":
		goal -= forward * 160.0
	elif unit.domain != "ground":
		goal = frontline.nearest_front_point(unit.pos) + forward * 120.0
	else:
		goal += lateral * float(int(unit.id) % 5 - 2) * 55.0
	if _is_infantry(unit) and (int(unit.get("urban_target_id", -1)) >= 0 or int(unit.get("urban_id", -1)) >= 0 and Vector2(unit.pos).distance_to(goal) < 250.0):
		return
	if unit.transport and not unit.cargo.is_empty() and Vector2(unit.pos).distance_to(goal) < 300.0:
		_unload_unit(unit)
	if _is_infantry(unit):
		var best_block : int = -1
		var best_distance : float = INF
		for block in get_urban_blocks():
			if Vector2(block.pos).distance_to(goal) > 220.0:
				continue
			var distance : float = Vector2(block.pos).distance_to(goal) + Vector2(block.pos).distance_to(unit.pos) * 0.25
			if distance < best_distance:
				best_distance = distance
				best_block = int(block.id)
		if best_block >= 0 and _queue_urban_entry(unit, best_block):
			return
	var target : Vector2 = _nearest_domain_point(unit, goal) if unit.domain == "ground" else goal.clamp(Vector2(40, 40), WORLD_SIZE - Vector2(40, 40))
	if Vector2(unit.pos).distance_to(target) > 70.0:
		_assign_enemy_path(unit, target, "move" if unit.weapons.is_empty() else "attack")


func _assign_enemy_path(unit : Dictionary, target : Vector2, order : String) -> void:
	var previous_target : Vector2 = unit.get("enemy_order_target", Vector2.INF)
	if unit.order == order and not unit.path.is_empty() and previous_target.is_equal_approx(target):
		return
	if _assign_path(unit, target, order):
		unit["enemy_order_target"] = target


func _spawn_enemy_wave() -> void:
	_wave_timer = 48.0
	if not _mission_state.is_empty() and not bool(_mission_state.escalated):
		return
	var choices : Array = enemy_stock.keys()
	var start : int = _enemy_wave_cursor
	var bought : int = 0
	for offset in range(choices.size()):
		var index : int = (start + offset) % choices.size()
		var kind : String = str(choices[index])
		if not _playable_kind(kind, 1) or kind == "fob" or bool(catalog[kind].get("package_only", false)):
			continue
		var purchase_cost : float = float(get_package_cost(kind, 1))
		if int(enemy_stock.get(kind, 0)) <= 0 or enemy_requisition < purchase_cost:
			continue
		var air_entry : bool = catalog[kind].domain == "plane"
		if not has_entry(1, air_entry):
			continue
		var reinforcement : Dictionary = _spawn_package(kind, 1, _entry_position(1, air_entry) + Vector2(_rng.randf_range(-50, 80), _rng.randf_range(-40, 80)), _enemy_reinforcement_record(kind), 320.0)
		if reinforcement.is_empty():
			continue
		enemy_stock[kind] -= 1
		_claim_division_reserve(reinforcement, kind)
		enemy_requisition -= purchase_cost
		_register_aircraft_sortie(reinforcement)
		bought += 1
		_enemy_wave_cursor = (index + 1) % choices.size()
		if bought >= 2:
			break
	if bought > 0:
		_log("통신 감청 · 적 증원 이동 징후")
	_ai_timer = 0.0


func _enemy_reinforcement_record(kind : String) -> Dictionary:
	if not bool(battle_settings.get("covert_support", false)): return {}
	var variants : Dictionary = {"infantry":"chinese_type56","tank":"chinese_type59" if _next_id % 2 == 0 else "soviet_t55","transport":"soviet_btr60","artillery":"soviet_bm21","plane":"soviet_mig21","fighter":"soviet_mig21","supply":"soviet_supply"}
	var variant : String = str(variants.get(kind,""))
	if variant.is_empty(): return {}
	return {"equipment_variant":variant,"support_origin":"china" if variant.begins_with("chinese") else "ussr"}


func _check_result() -> void:
	if finished or deployment_phase:
		return
	if not _mission_state.is_empty():
		if elapsed >= time_limit:
			_mission_state.phase = "failed"
			var message : String = "임무 실패 · 제한 시간 내 작전 목표 미달성" if Escalation.supports(str(_mission_state.get("kind", ""))) else Scenario.TIMEOUT_MESSAGE
			_mission_state["detail"] = message
			_finish(false, message, "total")
		return
	if not enemy_losses.is_empty():
		var elimination : Dictionary = get_enemy_elimination_progress()
		if int(elimination.total) > 0 and int(elimination.destroyed) * 5 >= int(elimination.total) * 4:
			_finish(true, "전투 승리 · 적 병력 80% 이상 섬멸", "total")
			return
	if battle_mode == "destruction":
		if blue_score >= blue_victory_target:
			_finish_graded(true)
			return
		if red_score >= red_victory_target:
			_finish_graded(false)
			return
		if elapsed >= time_limit:
			_finish(false, "전투 시간 종료 · 무승부", "draw")
			return
	else :
		if blue_score >= blue_victory_target:
			_finish_frontline(true)
			return
		if red_score >= red_victory_target:
			_finish_frontline(false)
			return
		if elapsed >= time_limit:
			var score_difference : float = blue_score - red_score
			var control_difference : float = get_control_share(0) - get_control_share(1)
			if absf(score_difference) < 0.01 and absf(control_difference) < 0.005:
				_finish(false, "전투 시간 종료 · 전선 교착", "draw")
			else :
				var won : bool = score_difference > 0.0 if absf(score_difference) >= 0.01 else control_difference > 0.0
				_finish(won, "전투 시간 종료 · 누적 승점과 통제율 판정", "minor")
			return
	var alive : Array[int] = [0, 0]
	for unit in units:
		if unit.alive:
			alive[int(unit.team)] += 1
	if alive[0] == 0 and not _has_reinforcement_potential(0):
		_finish(false, "전투 패배 · 가용 병력 없음")
	elif alive[1] == 0 and not _has_reinforcement_potential(1):
		_finish(true, "전투 승리 · 적 전투단 전멸")


func get_enemy_elimination_progress() -> Dictionary:
	var destroyed : int = 0
	for count in enemy_losses.values():
		destroyed += maxi(0, int(count))
	var remaining : int = 0
	var identifiers : Dictionary = {}
	for unit in units:
		if int(unit.team) != 1 or bool(unit.destroyed) or bool(unit.embarked) or (not unit.alive and not unit.evacuated):
			continue
		var records : Array[Dictionary] = [unit]
		records.append_array(InfantryTransport.flatten(unit.cargo))
		for record in records:
			var identifier : String = str(record.get("uid", ""))
			if not identifier.is_empty() and identifiers.has(identifier):
				continue
			identifiers[identifier] = true
			remaining += 1
	for kind in enemy_stock:
		if _playable_kind(kind, 1):
			var package_size : int = 2 if not get_transport_type(kind).is_empty() else 1
			remaining += maxi(0, int(enemy_stock[kind])) * package_size
	var total : int = destroyed + remaining
	return {"destroyed" : destroyed, "total" : total, "ratio" : float(destroyed) / float(total) if total > 0 else 0.0, "required" : 0.8}


func _finish_frontline(won : bool) -> void:
	var loser_ratio : float = red_score / maxf(1.0, red_victory_target) if won else blue_score / maxf(1.0, blue_victory_target)
	var grade : String = "total" if loser_ratio < 0.3 else "major" if loser_ratio < 0.6 else "minor"
	_finish(won, "전투 승리 · 전선 우세 달성" if won else "전투 패배 · 적 전선 우세", grade)


func _has_reinforcement_potential(team : int) -> bool:
	var reserves : Dictionary = stock if team == 0 else enemy_stock
	for kind in reserves:
		if _playable_kind(kind, team) and kind != "fob" and int(reserves[kind]) > 0 and has_entry(team, catalog[kind].domain == "plane"):
			return true
	for unit in units:
		if unit.team == team and not unit.destroyed and unit.evacuated and has_entry(team, true):
			return true
	return false


func _finish(won : bool, message : String, grade : String = "total") -> void:
	finished = true
	victory = won and grade != "draw"
	victory_grade = grade
	result = "draw" if grade == "draw" else "victory" if won else "defeat"
	_log(message)


func _finish_graded(won : bool) -> void:
	var loser_ratio : float = red_score / maxf(1.0, red_victory_target) if won else blue_score / maxf(1.0, blue_victory_target)
	var grade : String = "total" if loser_ratio < 0.3 else "major" if loser_ratio < 0.6 else "minor" if loser_ratio < 0.9 else "draw"
	_finish(won, ("전투 승리" if won else "전투 패배") + " · " + {"total" : "완전", "major" : "대승/대패", "minor" : "근소", "draw" : "무승부"} [grade], grade)


func _force_value(team : int, reserves : Dictionary) -> float:
	var value : float = 0.0
	for unit in units:
		if unit.team == team and not unit.destroyed and not unit.embarked and (unit.alive or unit.evacuated):
			value += float(unit.cost)
			for cargo in InfantryTransport.flatten(unit.cargo):
				var definition : Dictionary = catalog.get(cargo.get("type", "infantry"), {})
				value += float(definition.get("enemy_cost", definition.get("cost", 0))) if team == 1 else float(definition.get("cost", 0))
	for kind in reserves:
		if catalog.has(kind):
			value += maxf(0.0, float(reserves[kind])) * get_package_cost(kind, team)
	return value


func select_at(world_pos : Vector2, additive : bool = false) -> void:
	var picked : Dictionary = {}
	var distance : float = 46.0
	for unit in units:
		if unit.alive and unit.team == 0 and Vector2(unit.pos).distance_to(world_pos) < distance:
			picked = unit
			distance = Vector2(unit.pos).distance_to(world_pos)
	select_unit(int(picked.get("id", -1)), additive)


func select_unit(unit_id : int, additive : bool = false) -> void:
	if not additive:
		clear_selection()
	var picked : Dictionary = _get_unit(unit_id)
	if picked.is_empty() or not picked.alive or int(picked.team) != 0:
		return
	var group : int = int(picked.get("platoon_id", 0))
	var selected : bool = not (additive and bool(picked.selected))
	for member in units:
		if not member.alive or int(member.team) != 0:
			continue
		if member.id != picked.id and (group == 0 or int(member.get("platoon_id", 0)) != group):
			continue
		member["selected"] = selected
		if selected and not selected_ids.has(int(member.id)):
			selected_ids.append(int(member.id))
		elif not selected:
			selected_ids.erase(int(member.id))


func select_rect(rect : Rect2, additive : bool = false) -> void:
	if not additive:
		clear_selection()
	for unit in units:
		if unit.alive and unit.team == 0 and rect.abs().has_point(unit.pos):
			unit["selected"] = true
			if not selected_ids.has(int(unit.id)):
				selected_ids.append(int(unit.id))


func clear_selection() -> void:
	selected_ids.clear()
	for unit in units:
		unit["selected"] = false


func select_all() -> void:
	clear_selection()
	for unit in units:
		if unit.alive and unit.team == 0 and unit.type != "fob":
			unit["selected"] = true
			selected_ids.append(int(unit.id))


func get_selected() -> Array[Dictionary]:
	var selected : Array[Dictionary] = []
	for unit in units:
		if unit.alive and unit.team == 0 and unit.selected:
			selected.append(unit)
	return selected


func _mobile_platoon_member(unit : Dictionary) -> bool:
	return unit.domain == "ground" and float(unit.move_speed) > 0.0 and not unit.embarked


func can_form_platoon(selected : Array[Dictionary]) -> bool:
	if finished or selected.size() < 2 or selected.size() > 4:
		return false
	var first : Dictionary = selected[0]
	var previous := int(first.get("platoon_id", 0))
	var changes_membership := previous == 0
	for i in selected.size():
		var member := selected[i]
		if not _mobile_platoon_member(member) or member.type != first.type or member.get("equipment_variant", "") != first.get("equipment_variant", ""):
			return false
		for j in range(i):
			if Vector2(member.pos).distance_squared_to(selected[j].pos) > 180.0 * 180.0:
				return false
		changes_membership = changes_membership or previous != int(member.get("platoon_id", 0))
	return changes_membership


func form_selected_platoon() -> int:
	var selected := get_selected()
	if not can_form_platoon(selected):
		return 0
	# Purchased platoons take the ID of their first vehicle. Reserve a fresh
	# number so a partial regroup never picks up unselected or embarked members.
	var group_id := _next_id
	_next_id += 1
	for member in selected:
		member.platoon_id = group_id
		_platoon_by_uid[str(member.uid)] = group_id
	return selected.size()


func split_selected_platoon() -> int:
	if finished:
		return 0
	var count := 0
	for member in get_selected():
		if _mobile_platoon_member(member) and int(member.get("platoon_id", 0)) != 0:
			member.erase("platoon_id")
			_platoon_by_uid.erase(str(member.uid))
			count += 1
	return count


func _can_spread_member(unit : Dictionary) -> bool:
	return _mobile_platoon_member(unit) and int(unit.get("urban_id", -1)) < 0 and (deployment_phase or float(unit.fuel_burn) <= 0.0 or float(unit.fuel) > 0.0)


func available_platoon_commands() -> Array[bool]:
	var selected := get_selected()
	return [can_form_platoon(selected), not finished and selected.any(func(unit): return _mobile_platoon_member(unit) and int(unit.get("platoon_id", 0)) != 0),
		not finished and selected.filter(_can_spread_member).size() >= 2]


func spread_selected() -> int:
	if finished:
		return 0
	var members : Array[Dictionary] = get_selected().filter(_can_spread_member)
	if members.size() < 2:
		return 0
	var positions := PackedVector2Array()
	var center := Vector2.ZERO
	for member in members:
		var at : Vector2 = member.pos
		if member.order == "move" and member.get("spread_target", Vector2.INF) == member.target:
			at = member.target
		positions.append(at)
		center += at
	center /= float(members.size())
	var reservations := _movement_reservations(0, selected_ids)
	var accepted := 0
	for i in members.size():
		var unit := members[i]
		var origin : Vector2 = positions[i]
		var relative := origin - center
		var outward := relative.normalized() if not relative.is_zero_approx() else Vector2.from_angle(TAU * i / members.size())
		var step := 60.0 + minf(relative.length() * 0.35, 55.0)
		for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
			var goal := origin + outward.rotated(angle) * step
			if not Rect2(Vector2(25, 25), WORLD_SIZE - Vector2(50, 50)).has_point(goal):
				continue
			if deployment_phase and not _in_deployment_zone(goal):
				continue
			if terrain.has_method("vehicle_blocked") and terrain.vehicle_blocked(goal):
				continue
			var infantry := _is_infantry(unit)
			if not UnitNavigation.position_clear(goal, reservations, UnitNavigation.radius(str(unit.type)), terrain, infantry, int(unit.id)):
				continue
			if deployment_phase:
				unit.pos = goal
				unit.prev_pos = goal
				unit.target = goal
				unit.order = "hold"
				_spatial_dirty = true
			else:
				if not UnitNavigation._passable(unit.pos, goal, terrain, infantry):
					var probe : Dictionary = unit.duplicate()
					probe.target = goal
					if navigation.plan_route(probe, terrain, infantry, false, units).is_empty():
						continue
				if not _assign_path(unit, goal, "move", reservations):
					continue
				unit.spread_target = unit.target
			unit.erase("queued_orders")
			reservations.append({"id": -i - 2, "type": unit.type, "pos": unit.target, "alive": true, "domain": "ground"})
			accepted += 1
			break
	if accepted > 0:
		_update_visibility()
	return accepted


func get_urban_blocks() -> Array[Dictionary]:
	return terrain.get_urban_blocks()


func _urban_geometry():
	return TerrainRules.urban_blocks if terrain_profile == "legacy" else terrain.urban_blocks


func get_urban_block_at(point : Vector2) -> int:
	return _urban_geometry().block_at(point)


func _urban_members_for(block_id : int) -> Array:
	var members : Array = []
	for id in _urban_members.get(block_id, []):
		var unit : Dictionary = _get_unit(int(id))
		if not unit.is_empty() and unit.alive and not bool(unit.get("embarked", false)) and (int(unit.get("urban_id", -1)) == block_id or int(unit.get("urban_target_id", -1)) == block_id):
			members.append(id)
	_urban_members[block_id] = members
	return members


func get_urban_status(block_id : int) -> Dictionary:
	block_id = _urban_geometry().canonical_id(block_id)
	var occupants : Array[int] = []
	var reserved : int = 0
	var teams : Array[int] = [0, 0]
	for id in _urban_members_for(block_id):
		var unit : Dictionary = _get_unit(int(id))
		if int(unit.get("urban_id", -1)) == block_id:
			occupants.append(int(id))
			teams[int(unit.team)] += 1
		else :
			reserved += 1
	var contested : bool = teams[0] > 0 and teams[1] > 0
	var urban_list : Array[Dictionary] = get_urban_blocks()
	var cap : int = int(urban_list[block_id].get("capacity", 4)) if block_id >= 0 and block_id < urban_list.size() else 4
	return {"canonical_id" : block_id, "owner" : -2 if contested else 0 if teams[0] > 0 else 1 if teams[1] > 0 else -1, "contested" : contested, "occupants" : occupants, "reserved" : reserved, "teams" : teams, "capacity" : cap}


func _clear_urban_state(unit : Dictionary) -> void:
	unit["urban_id"] = -1
	unit["urban_target_id"] = -1
	unit["urban_slot"] = -1
	unit["urban_state"] = ""
	unit["urban_entry_time"] = 0.0


func _release_urban(unit : Dictionary) -> void:
	var id : int = int(unit.get("urban_target_id", unit.get("urban_id", -1)))
	if id < 0:
		id = int(unit.get("urban_id", -1))
	if _urban_members.has(id):
		_urban_members[id].erase(int(unit.id))
	_clear_urban_state(unit)


func _queue_urban_entry(unit : Dictionary, block_id : int) -> bool:
	block_id = _urban_geometry().canonical_id(block_id)
	if block_id < 0:
		return false
	if not _is_infantry(unit) or not unit.alive or bool(unit.get("embarked", false)):
		return false
	if int(unit.get("urban_id", -1)) == block_id:
		unit["order"] = "hold"
		return true
	var members : Array = _urban_members_for(block_id)
	var used : Array[int] = []
	for id in members:
		var occupant : Dictionary = _get_unit(int(id))
		if int(occupant.team) == int(unit.team) and int(occupant.id) != int(unit.id):
			used.append(int(occupant.get("urban_slot", 0)))
	var urban_list : Array[Dictionary] = get_urban_blocks()
	var cap : int = int(urban_list[block_id].get("capacity", 4)) if block_id >= 0 and block_id < urban_list.size() else 4
	if used.size() >= cap:
		if int(unit.team) == 0:
			_log("시가지 구획 정원 초과 · 다른 시가지 구획을 지정하십시오.")
		return false
	var slot : int = 0
	while slot in used:
		slot += 1
	var anchor : Vector2 = _urban_geometry().slot_position(block_id, slot)
	anchor = terrain.nearest_land(anchor)
	if not _urban_geometry().contains(get_urban_blocks()[block_id], anchor):
		return false
	var route : PackedVector2Array = terrain.find_path(unit.pos, anchor)
	if route.is_empty() and Vector2(unit.pos).distance_to(anchor) > 0.75:
		return false
	_assign_path(unit, anchor, "enter_urban")
	unit["urban_target_id"] = block_id
	unit["urban_state"] = "entering"
	unit["urban_slot"] = slot
	if not _urban_members.has(block_id):
		_urban_members[block_id] = []
	_urban_members[block_id].append(int(unit.id))
	return true


func _tick_urban(unit : Dictionary, delta : float) -> void:
	if not _is_infantry(unit) or not unit.alive or bool(unit.get("embarked", false)):
		return
	var occupied : int = int(unit.get("urban_id", -1))
	if occupied >= 0:
		if not _urban_geometry().contains(get_urban_blocks()[occupied], unit.pos):
			_release_urban(unit)
			return
		var status : Dictionary = get_urban_status(occupied)
		unit["urban_state"] = "assaulting" if status.contested else "garrisoned"
		return
	var pending : int = int(unit.get("urban_target_id", -1))
	if pending < 0:
		if unit.order == "hold" and float(unit.stationary_time) > 0.5:
			var block_id : int = get_urban_block_at(unit.pos)
			if block_id >= 0:
				_queue_urban_entry(unit, block_id)
		return
	var in_target_district : bool = _urban_geometry().contains(get_urban_blocks()[pending], unit.pos)
	var dist_to_slot : float = Vector2(unit.pos).distance_to(unit.target)
	if not in_target_district or dist_to_slot > 7.5:
		if unit.order == "hold":
			_release_urban(unit)
		return
	unit["urban_entry_time"] += delta
	if float(unit.urban_entry_time) < 0.35:
		return
	unit["pos"] = unit.target
	unit["prev_pos"] = unit.pos
	unit["path"] = PackedVector2Array()
	unit["order"] = "hold"
	unit["moving"] = false
	unit["urban_id"] = pending
	unit["urban_target_id"] = -1
	unit["urban_state"] = "assaulting" if get_urban_status(pending).contested else "garrisoned"
	unit["target_cache"] = {}
	_spatial_dirty = true
	if int(unit.team) == 0:
		_log("시가지 엄폐 · " + str(unit.display_name))


func order_leave_urban() -> int:
	var count : int = 0
	for unit in get_selected():
		var block_id : int = int(unit.get("urban_id", -1))
		var pending : int = int(unit.get("urban_target_id", -1))
		if block_id < 0 and pending < 0:
			continue
		unit.erase("queued_orders")
		unit.erase("attack_contact")
		if block_id < 0:
			block_id = pending
			var current : int = get_urban_block_at(unit.pos)
			if current < 0:
				_release_urban(unit)
				unit["target"] = unit.pos
				unit["path"] = PackedVector2Array()
				unit["order"] = "hold"
				unit["moving"] = false
				count += 1
				continue
			block_id = current
		var destination : Vector2 = _urban_geometry().exit_position(block_id, unit.pos)
		var outward : Vector2 = Vector2(unit.pos).direction_to(destination)
		var occupied : Array = _movement_reservations(int(unit.team), [int(unit.id)])
		destination = navigation.find_free_position(terrain.nearest_land(destination + outward * 24.0), occupied, str(unit.type), terrain, true, int(unit.id))
		if not _outside_urban_margin(destination):
			var bounds : Rect2 = get_urban_blocks()[block_id].bounds
			var found : bool = false
			for radius in range(6):
				for direction in range(16):
					var candidate : Vector2 = terrain.nearest_land(Vector2(get_urban_blocks()[block_id].pos) + Vector2.from_angle(direction * TAU / 16.0) * (bounds.size.length() * 0.6 + 25.0 + radius * 24.0))
					candidate = navigation.find_free_position(candidate, occupied, str(unit.type), terrain, true, int(unit.id))
					if _outside_urban_margin(candidate) and not terrain.find_path(unit.pos, candidate).is_empty():
						destination = candidate
						found = true
						break
				if found:
					break
			if not found:
				continue
		_assign_path(unit, destination, "move", occupied, true)
		count += 1
	_update_visibility()
	return count


func _outside_urban_margin(point : Vector2, margin : float = 16.0) -> bool:
	if not point.is_finite():
		return false
	for block in get_urban_blocks():
		if not Rect2(block.bounds).grow(margin).has_point(point):
			continue
		if _urban_geometry().contains(block, point):
			return false
		var polygon : PackedVector2Array = block.polygon
		for edge in range(polygon.size()):
			var nearest : Vector2 = Geometry2D.get_closest_point_to_segment(point, polygon[edge], polygon[(edge + 1) % polygon.size()])
			if point.distance_squared_to(nearest) < margin * margin:
				return false
	return true


func _cover_for_unit(unit : Dictionary, attacker : Dictionary = {}) -> float:
	if _is_infantry(unit) and get_urban_block_at(unit.pos) >= 0:
		if int(unit.get("urban_id", -1)) < 0:
			return 0.85
		if not attacker.is_empty() and int(attacker.get("urban_id", -1)) == int(unit.urban_id):
			return 0.75
		return 0.4
	return terrain.cover_at(unit.pos, _is_infantry(unit))


func order_move(target : Vector2, append : bool = false) -> int:
	return _order(target, "move", append)


func order_attack(target : Vector2, append : bool = false) -> void:
	_order(target, "attack", append)


func order_attack_unit(enemy_id : int, append : bool = false) -> int:
	var enemy := _get_unit(enemy_id)
	if deployment_phase or enemy.is_empty() or int(enemy.team) != 1 or not is_unit_visible(enemy):
		return 0
	return _order(enemy.pos, "attack", append, enemy)


func order_fast(target : Vector2, append : bool = false) -> void:
	_order(target, "fast", append)


func order_reverse(target : Vector2, append : bool = false) -> void:
	_order(target, "reverse", append)


func _order(target : Vector2, order : String, append : bool = false, enemy : Dictionary = {}) -> int:
	if finished or not target.is_finite():
		return 0
	var selected : Array[Dictionary] = []
	var origins : Dictionary = {}
	var center : Vector2 = Vector2.ZERO
	for unit in get_selected():
		if not deployment_phase and float(unit.move_speed) <= 0.0 and (enemy.is_empty() or unit.weapons.is_empty()):
			if not append and unit.has("attack_contact"):
				_finish_attack_contact(unit)
				unit.erase("queued_orders")
			if order == "attack":
				_authorize_scenario_attack(unit)
			continue
		var origin : Vector2 = unit.pos
		if append and not deployment_phase:
			if unit.has("queued_orders"):
				origin = unit.queued_orders.back().position
			elif unit.order in ["move", "fast", "reverse", "attack", "enter_urban"]:
				origin = unit.target
		origins[unit.id] = origin
		selected.append(unit)
		center += origin
	if selected.is_empty():
		return 0
	center /= float(selected.size())
	var forward : Vector2 = center.direction_to(target)
	if forward.length_squared() < 0.1 : forward = Vector2(-1, -0.7).normalized()
	var lateral : Vector2 = Vector2(-forward.y, forward.x)
	var columns : int = maxi(1, ceili(sqrt(float(selected.size()))))
	var rows : int = maxi(1, ceili(float(selected.size()) / columns))
	var unassigned : Array[Dictionary] = selected.duplicate()
	var accepted := 0
	var reservations : Array = []
	var block_id : int = get_urban_block_at(target)
	for index in range(selected.size()):
		var offset : Vector2 = Vector2((index % columns) - (columns - 1) * 0.5, int(index / columns) - (rows - 1) * 0.5) * 65.0
		var destination : Vector2 = (target + lateral * offset.x + forward * offset.y).clamp(Vector2(30, 30), WORLD_SIZE - Vector2(30, 30))
		var nearest : int = 0
		var nearest_distance : float = INF
		for candidate in range(unassigned.size()):
			var distance : float = Vector2(origins[unassigned[candidate].id]).distance_squared_to(destination)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = candidate
		var unit : Dictionary = unassigned[nearest]
		unassigned.remove_at(nearest)
		if not append or deployment_phase:
			unit.erase("queued_orders")
			unit.erase("attack_contact")
		if deployment_phase:
			if order == "attack":
				_authorize_scenario_attack(unit)
			if _in_deployment_zone(destination) and _setup_space_clear(str(unit.type), destination, int(unit.id)):
				unit["pos"] = destination
				unit["prev_pos"] = destination
				unit["target"] = destination
				unit["order"] = "hold"
				unit["stationary_time"] = 1.0
				accepted += 1
				_spatial_dirty = true
				reservations.append({"id" : -index - 2, "type" : unit.type, "pos" : destination, "alive" : true, "domain" : "ground"})
			continue
		var contact := {}
		if not enemy.is_empty():
			contact = {"id": int(enemy.id), "uid": str(enemy.uid), "last": target, "seen_at": elapsed, "offset": destination - target}
		if append and (unit.has("queued_orders") or unit.order in ["move", "fast", "reverse", "attack", "enter_urban"]):
			if not unit.has("queued_orders"):
				unit["queued_orders"] = []
			unit.queued_orders.append({"position": destination, "order": order, "block": block_id, "contact": contact})
			accepted += 1
			continue
		if reservations.is_empty():
			reservations = _movement_reservations(0, selected_ids)
		if _issue_movement_leg(unit, destination, order, block_id, reservations, contact):
			accepted += 1
			if unit.domain == "ground":
				reservations.append({"id" : -index - 2, "type" : unit.type, "pos" : unit.target, "alive" : true, "domain" : "ground"})
	_update_visibility()
	if accepted > 0:
		_add_effect(target, target, "order", 0, 1.2)
	return accepted


func _issue_movement_leg(unit : Dictionary, destination : Vector2, order : String, block_id : int, reservations : Array, contact : Dictionary = {}) -> bool:
	unit.erase("attack_contact")
	if order == "attack":
		_authorize_scenario_attack(unit)
	if not contact.is_empty():
		var enemy := _get_unit(int(contact.id))
		if not enemy.is_empty() and str(enemy.uid) == str(contact.uid):
			if is_unit_visible(enemy, int(unit.team)):
				contact.last = enemy.pos
				contact["planned"] = enemy.pos
				contact["next_update"] = elapsed + 1.0 + float(int(unit.id) % 7) * 0.07
				unit["attack_contact"] = contact
				unit["attack_target"] = int(enemy.id)
				block_id = -1
			elif enemy.has("destruction_observed_by") and bool(enemy.destruction_observed_by[int(unit.team)]):
				_finish_attack_contact(unit)
				return true
			elif float(enemy.last_seen) > float(contact.seen_at):
				contact.last = enemy.last_known_pos
		destination = Vector2(contact.last) + Vector2(contact.offset)
		if not unit.has("attack_contact"):
			block_id = get_urban_block_at(contact.last)
		if float(unit.move_speed) <= 0.0:
			unit["order"] = "attack" if unit.has("attack_contact") else "hold"
			unit["target"] = unit.pos
			return true
	if unit.domain == "ground":
		if _is_infantry(unit) and order in ["move", "attack"] and block_id >= 0:
			return _queue_urban_entry(unit, block_id)
		if block_id >= 0 and not _is_infantry(unit):
			destination = _urban_geometry().exit_position(block_id, unit.pos)
		destination = _nearest_domain_point(unit, destination)
	return _assign_path(unit, destination, order, reservations)


func _observe_attack_contact(unit : Dictionary) -> void:
	var contact : Dictionary = unit.attack_contact
	var enemy := _get_unit(int(contact.id))
	if not enemy.is_empty() and str(enemy.uid) == str(contact.uid):
		if is_unit_visible(enemy, int(unit.team)):
			contact.last = enemy.pos
			unit.order = "attack"
			return
		if enemy.has("destruction_observed_by") and bool(enemy.destruction_observed_by[int(unit.team)]):
			_finish_attack_contact(unit)
			return
	unit.erase("attack_contact")
	if float(unit.move_speed) > 0.0:
		_issue_movement_leg(unit, Vector2(contact.last) + Vector2(contact.offset), "attack", get_urban_block_at(contact.last), [])
	else:
		unit.order = "hold"


func _pursue_attack_contact(unit : Dictionary) -> void:
	if float(unit.move_speed) <= 0.0:
		return
	var contact : Dictionary = unit.attack_contact
	var arrival_radius := 10.0
	if unit.domain == "plane":
		arrival_radius = maxf(90.0, float(unit.get("motion_speed", 0.0)) / 0.85) * 1.8
	var arrived : bool = Vector2(unit.pos).distance_squared_to(unit.target) <= arrival_radius * arrival_radius
	var displacement : float = Vector2(contact.last).distance_squared_to(contact.planned)
	if arrived and displacement <= 12.0 * 12.0:
		_finish_attack_contact(unit)
		return
	if elapsed >= float(contact.next_update) and displacement > (12.0 * 12.0 if arrived else 48.0 * 48.0):
		contact.next_update = elapsed + 1.0 + float(int(unit.id) % 7) * 0.07
		contact.planned = contact.last
		_assign_path(unit, Vector2(contact.last) + Vector2(contact.offset), "attack")


func _finish_attack_contact(unit : Dictionary) -> void:
	unit.erase("attack_contact")
	unit.attack_target = -1
	unit.order = "hold"
	unit.target = unit.pos
	unit.path = PackedVector2Array()


func _advance_queued_order(unit : Dictionary) -> void:
	if unit.has("attack_contact"):
		return
	var complete : bool = unit.order == "hold" and unit.get("urban_state", "") != "assaulting"
	if unit.domain == "helicopter" and unit.order in ["move", "attack", "fast", "reverse"]:
		complete = Vector2(unit.pos).distance_to(unit.target) <= 8.0
	elif unit.domain == "plane" and unit.order != "evacuate":
		# Fixed-wing aircraft join a patrol orbit around their assigned station.
		var orbit : float = maxf(90.0, float(unit.get("motion_speed", 0.0)) / 0.85)
		complete = Vector2(unit.pos).distance_to(unit.target) <= orbit * 1.8
	if not complete:
		return
	var leg : Dictionary = unit.queued_orders.pop_front()
	if unit.queued_orders.is_empty():
		unit.erase("queued_orders")
	if not _issue_movement_leg(unit, leg.position, leg.order, leg.block, _movement_reservations(int(unit.team), [int(unit.id)]), leg.get("contact", {})):
		unit["order"] = "hold"


func _movement_reservations(team : int, excluded_ids : Array[int]) -> Array:
	var reservations : Array = units.duplicate()
	for other in units:
		if int(other.team) != team or int(other.id) in excluded_ids or not UnitNavigation.occupies_ground(other) or other.path.is_empty():
			continue
		reservations.append({"id" : -int(other.id) - 1, "type" : other.type, "pos" : other.target, "alive" : true, "domain" : "ground"})
	return reservations


func _clear_navigation_intent(unit : Dictionary) -> void:
	unit.erase("navigation_yield_target")
	unit.erase("navigation_yield_waypoint")
	unit["navigation_yielding"] = false
	unit["navigation_steering_active"] = false
	unit["navigation_escaping"] = false


func _assign_path(unit : Dictionary, target : Vector2, order : String, reservations : Array = [], require_urban_exit : bool = false) -> bool:
	if float(unit.move_speed) <= 0.0:
		return false
	var destination : Vector2 = target.clamp(Vector2(25, 25), WORLD_SIZE - Vector2(25, 25))
	if unit.domain == "ground":
		destination = terrain.nearest_land(destination)
		if order != "enter_urban":
			var occupied : Array = reservations if not reservations.is_empty() else _movement_reservations(int(unit.team), [int(unit.id)])
			destination = navigation.find_free_position(destination, occupied, str(unit.type), terrain, _is_infantry(unit), int(unit.id))
		if not destination.is_finite() : return false
	if order in ["rout", "board", "land"]:
		unit.erase("queued_orders")
		unit.erase("attack_contact")
	_release_urban(unit)
	unit["target"] = destination
	unit["navigation_goal_anchor"] = destination
	unit["navigation_goal_check"] = 0.0
	unit["navigation_exit_urban"] = require_urban_exit
	if unit.domain == "helicopter" and float(unit.fuel) > 0.0:
		unit["landed"] = false
	unit["order"] = order
	if order != "board":
		unit.erase("boarding_carrier_id")
		unit.erase("boarding_carrier_position")
	unit["artillery_pose_until"] = -100.0
	unit["artillery_pose_target"] = Vector2.INF
	unit["path"] = _route_to_target(unit)
	unit["station"] = unit.target
	unit["stationary_time"] = 0.0
	var waypoint : Vector2 = unit.path[0] if not unit.path.is_empty() else unit.target
	unit["navigation_progress_waypoint"] = waypoint
	unit["navigation_progress_distance"] = Vector2(unit.pos).distance_to(waypoint)
	unit["navigation_progress_time"] = 0.0
	unit["navigation_detour"] = false
	unit["navigation_replan_backoff"] = 0.0
	unit["navigation_route_retry"] = 0.0
	_clear_navigation_intent(unit)
	unit["motion_blocked_time"] = 0.0
	unit["motion_maneuver_time"] = 0.0
	if bool(unit.get("towed", false)) and Vector2(unit.pos).distance_to(unit.target) > 8.0:
		if order != "attack" or _find_target(unit).is_empty():
			_reset_setup(unit, "moving")
	return true


func _route_to_target(unit : Dictionary) -> PackedVector2Array:
	if unit.domain != "ground":
		return terrain.find_path(unit.pos, unit.target, true, unit.order == "fast")
	unit["target"] = _nearest_domain_point(unit, unit.target)
	var route : PackedVector2Array = navigation.plan_route(unit, terrain, _is_infantry(unit), unit.order == "fast", units)
	if route.is_empty() and unit.order != "enter_urban" and int(unit.get("urban_target_id", -1)) < 0:
		return _route_to_available_goal(unit)
	return route


func _route_to_available_goal(unit : Dictionary) -> PackedVector2Array:
	var anchor : Vector2 = unit.get("navigation_goal_anchor", unit.target)
	var approach : Vector2 = anchor.direction_to(unit.pos)
	if approach.length_squared() < 0.01:
		approach = Vector2.LEFT
	var lateral : Vector2 = approach.orthogonal()
	var occupied : Array = _movement_reservations(int(unit.team), [int(unit.id)])
	var best_path := PackedVector2Array()
	var best_goal : Vector2 = unit.target
	var best_score : float = INF
	var examined : Array[Vector2] = []
	for offset in [Vector2.ZERO, approach * 36.0, lateral * 48.0, -lateral * 48.0]:
		var candidate : Vector2 = navigation.find_free_position(anchor + offset, occupied, str(unit.type), terrain, _is_infantry(unit), int(unit.id))
		if not candidate.is_finite() or candidate.distance_squared_to(anchor) > 9216.0 or candidate in examined:
			continue
		if bool(unit.get("navigation_exit_urban", false)) and not _outside_urban_margin(candidate):
			continue
		examined.append(candidate)
		var query : Dictionary = unit.duplicate()
		query["target"] = candidate
		var route : PackedVector2Array = navigation.plan_route(query, terrain, _is_infantry(unit), unit.order == "fast", units)
		if route.is_empty():
			continue
		var score : float = float(query.navigation_route_cost) + candidate.distance_to(anchor) * 2.0
		if score < best_score:
			best_path = route
			best_goal = candidate
			best_score = score
	if not best_path.is_empty():
		unit["target"] = best_goal
		unit["navigation_route_cost"] = navigation.route_cost(unit.pos, best_path, terrain, unit.order == "fast")
		_clear_navigation_intent(unit)
	return best_path


func _refresh_arrival_goal(unit : Dictionary, delta : float) -> bool:
	if int(unit.get("urban_target_id", -1)) >= 0 or Vector2(unit.pos).distance_squared_to(unit.target) > 10000.0:
		return false
	unit["navigation_goal_check"] = maxf(0.0, float(unit.get("navigation_goal_check", 0.0)) - delta)
	if float(unit.navigation_goal_check) > 0.0:
		return false
	unit["navigation_goal_check"] = 0.5 + float(int(unit.id) % 5) * 0.05
	for other in units:
		if int(other.id) == int(unit.id) or not UnitNavigation.occupies_ground(other) or not other.path.is_empty():
			continue
		var separation : float = UnitNavigation.radius(str(unit.type)) + UnitNavigation.radius(str(other.type)) + UnitNavigation.GAP
		if Vector2(other.pos).distance_squared_to(unit.target) >= separation * separation:
			continue
		if not navigation.claim_replan_slot(int(unit.id)):
			unit["navigation_goal_check"] = 0.1
			return false
		var route : PackedVector2Array = _route_to_available_goal(unit)
		if route.is_empty():
			return false
		unit["path"] = route
		unit["navigation_detour"] = false
		unit["navigation_progress_time"] = 0.0
		return true
	return false


func _nearest_domain_point(unit : Dictionary, point : Vector2) -> Vector2:
	if unit.domain != "ground" : return point
	if not _is_infantry(unit) and terrain.has_method("nearest_vehicle_land"):
		return terrain.nearest_vehicle_land(point)
	return terrain.nearest_land(point)


func stop_selected() -> void:
	var selected := get_selected()
	for unit in selected:
		unit.erase("queued_orders")
		unit.erase("attack_contact")
		if int(unit.get("urban_id", -1)) < 0:
			_release_urban(unit)
		unit["target"] = unit.pos
		unit["path"] = PackedVector2Array()
		unit["order"] = "hold"
		unit.erase("boarding_carrier_id")
		unit.erase("boarding_carrier_position")
		unit["moving"] = false
		unit["artillery_pose_until"] = -100.0
		unit["artillery_pose_target"] = Vector2.INF
		_clear_navigation_intent(unit)


func fire_position(target : Vector2) -> void:
	if deployment_phase or finished:
		return
	var selected := get_selected()
	for unit in selected:
		unit.erase("queued_orders")
		unit.erase("attack_contact")
		_authorize_scenario_attack(unit)
		_clear_navigation_intent(unit)
		unit["target"] = unit.pos
		unit["path"] = PackedVector2Array()
		unit["fire_target"] = target.clamp(Vector2.ZERO, WORLD_SIZE)
		unit["order"] = "fire_position"
	_add_effect(target, target, "artillery_target", 0, 2.0)


func toggle_radar_selected() -> void:
	for unit in get_selected():
		if bool(catalog[unit.type].get("radar", false)):
			unit["radar_enabled"] = not bool(unit.radar_enabled)
	_update_visibility()


func toggle_weapons_selected() -> void:
	if deployment_phase and not _mission_state.is_empty() and not bool(_mission_state.escalated):
		return
	var selected := get_selected()
	for unit in selected:
		unit["weapons_enabled"] = not bool(unit.weapons_enabled)
		if not _mission_state.is_empty():
			unit["mission_forced_hold"] = false
			unit["mission_attack_authorized"] = bool(unit.weapons_enabled)


func toggle_selected_weapon(weapon_index : int, weapon_name : String = "") -> bool:
	var changed : bool = false
	var named_enabled : bool = false
	for unit in get_selected():
		var weapons : Array = unit.get("weapons", [])
		var unit_changed : bool = false
		for index in range(weapons.size()):
			var weapon : Dictionary = weapons[index]
			var enabled : bool = bool(weapon.get("enabled", true))
			if weapon_name.is_empty():
				if index != weapon_index:
					continue
				weapon["enabled"] = not enabled
			else:
				if str(weapon.get("name", "")) != weapon_name:
					continue
				if not changed:
					named_enabled = not enabled
				if enabled == named_enabled:
					continue
				weapon["enabled"] = named_enabled
			unit_changed = true
			changed = true
		if unit_changed:
			unit["target_cache"] = {}
	return changed


func get_unit_definition(unit_type : String, team : int = 0) -> Dictionary:
	var definition : Dictionary = catalog.get(unit_type, {})
	return definition.get("red_variant", definition) if team == 1 else definition


func get_stock(unit_type : String) -> int:
	var count : int = int(stock.get(unit_type, 0))
	return _remaining_issue(unit_type, 0, count)


func _remaining_issue(kind : String, team : int, count : int) -> int:
	var limit : int = int(catalog.get(kind, {}).get("issue_limit", -1))
	if limit < 0:
		return count
	for unit in units:
		if unit.type == kind and unit.team == team:
			limit -= 1
	return clampi(count, 0, maxi(limit, 0))


func get_deployment_cost(unit_type : String) -> int:
	return get_package_cost(unit_type, 0)


func get_deployment_veterancy_status(unit_type : String) -> Dictionary:
	return UnitVeterancy.get_status({"veterancy" : 1, "experience" : 0.0})


func get_transport_type(unit_type : String) -> String:
	return InfantryTransport.transport_type(unit_type, catalog)


func get_package_cost(unit_type : String, team : int = 0) -> int:
	var definition : Dictionary = catalog.get(unit_type, {})
	var price : int = int(definition.get("enemy_cost", definition.get("cost", 0))) if team == 1 else int(definition.get("cost", 0))
	var carrier_type : String = get_transport_type(unit_type)
	if not carrier_type.is_empty():
		var carrier : Dictionary = catalog[carrier_type]
		price += int(carrier.get("enemy_cost", carrier.cost)) if team == 1 else int(carrier.cost)
	return price


func can_deploy(unit_type : String) -> bool:
	return deployment_limit(unit_type) > 0


func deployment_limit(kind : String) -> int:
	return int(deployment_availability(kind).limit)


func deployment_availability(kind : String) -> Dictionary:
	if finished:
		return {"limit": 0, "reason": "finished"}
	if not _playable_kind(kind) or bool(catalog[kind].get("package_only", false)):
		return {"limit": 0, "reason": "unavailable"}
	var domain : String = catalog[kind].domain
	if not deployment_phase and kind == "fob":
		return {"limit": 0, "reason": "setup_only"}
	if not deployment_phase and not has_entry(0, domain == "plane"):
		return {"limit": 0, "reason": "no_entry"}
	var remaining : int = get_stock(kind)
	if remaining <= 0:
		return {"limit": 0, "reason": "out_of_stock"}
	var cap : int = 2 if domain == "helicopter" else 4
	if domain == "plane":
		var owned : int = 0
		for unit in units:
			if unit.team == 0 and unit.domain == "plane" and not unit.destroyed:
				owned += 1
		if owned >= AIRPORT_CAPACITY:
			return {"limit": 0, "reason": "airport_full"}
		cap = 1
	elif float(catalog[kind].speed) <= 0.0 and get_transport_type(kind).is_empty():
		cap = 1
	var affordable : int = floori(requisition / maxi(1, get_deployment_cost(kind)))
	if affordable <= 0:
		return {"limit": 0, "reason": "points"}
	return {"limit": mini(cap, mini(remaining, affordable)), "reason": ""}


func deployment_zones(team : int = 0) -> Array[Dictionary]:
	var result_zones : Array[Dictionary] = []
	for zone in zones:
		if int(zone.entry_team) == team:
			result_zones.append(zone)
	return result_zones


func _in_deployment_zone(point : Vector2) -> bool:
	for zone in zones:
		if int(zone.entry_team) == 0 and _point_in_zone(zone, point):
			return true
	return false


func deployment_facing(point : Vector2) -> float:
	return point.direction_to(_home_anchor(1)).angle()


func deployment_positions(kind : String, point : Vector2, count : int = 1, facing : float = NAN) -> PackedVector2Array:
	var positions := PackedVector2Array()
	if not catalog.has(kind) or count < 1 or count > 4 or not point.is_finite():
		return positions
	var heading : float = facing if is_finite(facing) else deployment_facing(point)
	var lateral : Vector2 = Vector2.from_angle(heading + PI * 0.5)
	for index in range(count):
		positions.append(point + lateral * (float(index) - float(count - 1) * 0.5) * 50.0)
	return positions


func _setup_space_clear(kind : String, point : Vector2, ignored_id : int = -1) -> bool:
	if catalog[kind].domain == "helicopter":
		for unit in units:
			if unit.alive and unit.domain == "helicopter" and int(unit.id) != ignored_id and point.distance_squared_to(unit.pos) < 900.0:
				return false
		return true
	var physical_type : String = get_transport_type(kind) if ignored_id < 0 else ""
	if physical_type.is_empty():
		physical_type = kind
	if float(catalog[physical_type].speed) <= 0.0 and terrain_at(point) == "bridge":
		return false
	return UnitNavigation.position_clear(point, units, UnitNavigation.radius(physical_type), terrain, UnitCatalog.squad_size(physical_type) > 0, ignored_id)


func deployment_status(kind : String, point : Vector2, count : int = 1, facing : float = NAN) -> String:
	var availability : Dictionary = deployment_availability(kind)
	if availability.reason in ["setup_only", "no_entry"]:
		return str(availability.reason)
	if count < 1 or count > int(availability.limit):
		return "unavailable"
	var domain : String = catalog[kind].domain
	if domain == "plane":
		return "ready"
	if not point.is_finite():
		return "outside_map"
	for member_point in deployment_positions(kind, point, count, facing):
		if not Rect2(Vector2(25, 25), WORLD_SIZE - Vector2(50, 50)).has_point(member_point):
			return "outside_map"
		if deployment_phase:
			if not _in_deployment_zone(member_point):
				return "outside_zone"
			if not _setup_space_clear(kind, member_point):
				return "blocked"
		elif domain == "ground" and not terrain.vehicle_segment_passable(member_point, member_point):
			return "blocked"
	return "ready"


func deploy(unit_type : String, placement : Vector2 = Vector2.INF, facing : float = NAN) -> bool:
	if not can_deploy(unit_type):
		return false
	if placement == Vector2.INF and catalog[unit_type].domain != "plane":
		# Older callers have no cursor. Prefer an open point in the initial zone.
		var physical_type : String = get_transport_type(unit_type)
		if physical_type.is_empty():
			physical_type = unit_type
		var anchor : Vector2 = _home_anchor(0)
		if not deployment_phase:
			anchor = _entry_position(0, false) + Vector2(-110, -85)
		placement = navigation.find_free_position(anchor, units, physical_type, terrain, false)
	return deploy_group(unit_type, placement, 1, facing)


func deploy_group(kind : String, point : Vector2, count : int = 1, facing : float = NAN) -> bool:
	if deployment_status(kind, point, count, facing) != "ready":
		return false
	var domain : String = catalog[kind].domain
	var airport : bool = domain == "plane"
	var placed_directly : bool = deployment_phase
	var destinations := PackedVector2Array([_base_deployment(0)]) if airport else deployment_positions(kind, point, count, facing)
	var members : Array[Dictionary] = []
	var group_id : int = _next_id
	var entry := Vector2.INF
	if not placed_directly and not airport:
		entry = _entry_position(0, false, point, domain == "helicopter")
		if not entry.is_finite():
			return false
	for destination in destinations:
		var position : Vector2 = destination if not entry.is_finite() else entry
		if entry.is_finite() and domain == "helicopter":
			position = _free_helicopter_entry(kind, entry)
		var offset : float = 0.1 if placed_directly and not airport else 320.0
		var member : Dictionary = _spawn_package(kind, 0, position, {}, offset) if position.is_finite() else {}
		if member.is_empty():
			for spawned in members:
				_erase_deployed_unit(spawned)
			return false
		members.append(member)
	var price : int = get_package_cost(kind)
	requisition -= price * count
	stock[kind] = int(stock.get(kind, 0)) - count
	deployed[kind] = int(deployed.get(kind, 0)) + count
	for index in range(members.size()):
		var unit : Dictionary = members[index]
		_claim_division_reserve(unit, kind)
		if count > 1:
			unit["platoon_id"] = group_id
			for passenger in InfantryTransport.flatten(unit.cargo):
				_platoon_by_uid[str(passenger.uid)] = -group_id
		if deployment_phase:
			_record_staged_purchase(unit, kind, price)
		if airport:
			_ready_at_airport(unit, true)
		elif placed_directly:
			var heading : float = facing if is_finite(facing) else deployment_facing(unit.pos)
			unit["facing"] = heading
			unit["prev_facing"] = heading
			unit["turret_facing"] = heading
		else:
			_assign_path(unit, destinations[index], "fast" if domain == "ground" else "move")
	_log("증원 도착 · " + str(members[0].display_name) + " / 잔여 " + str(stock[kind]))
	_update_visibility()
	_tick_zones(0.0)
	return true


func _free_helicopter_entry(kind : String, entry : Vector2) -> Vector2:
	if _setup_space_clear(kind, entry):
		return entry
	for ring in range(1, 5):
		for index in range(ring * 6):
			var offset : Vector2 = Vector2.from_angle(TAU * index / (ring * 6)) * (36.0 * ring)
			var candidate : Vector2 = (entry + offset).clamp(Vector2(25, 25), WORLD_SIZE - Vector2(25, 25))
			if _setup_space_clear(kind, candidate):
				return candidate
	return Vector2.INF


func _claim_division_reserve(unit : Dictionary, kind : String) -> void:
	var ledger : Dictionary = _division_reserves[int(unit.team)]
	for division in ledger:
		if int(ledger[division].get(kind, 0)) > 0:
			ledger[division][kind] -= 1
			unit["division_id"] = str(division)
			for passenger in InfantryTransport.flatten(unit.cargo):
				passenger["division_id"] = str(division)
			return


func _record_staged_purchase(unit : Dictionary, kind : String, price : int) -> void:
	var uids : Dictionary = {str(unit.uid) : true}
	for passenger in InfantryTransport.flatten(unit.cargo):
		uids[str(passenger.uid)] = true
	var receipt : Dictionary = {"uids" : uids, "kind" : kind, "price" : price, "division_id":unit.get("division_id", "")}
	for uid in uids:
		_staged_by_uid[uid] = receipt


func can_refund_deployment(unit_id : int) -> bool:
	if not deployment_phase or finished:
		return false
	var unit : Dictionary = _get_unit(unit_id)
	return not unit.is_empty() and int(unit.team) == 0 and _staged_by_uid.has(str(unit.uid))


func refund_deployment(unit_id : int) -> bool:
	if not can_refund_deployment(unit_id):
		return false
	var receipt : Dictionary = _staged_by_uid[str(_get_unit(unit_id).uid)]
	var remove_uids : Dictionary = receipt.uids
	var remaining : Array[Dictionary] = []
	var purchased : Array[Dictionary] = []
	for unit in units:
		if remove_uids.has(str(unit.uid)):
			purchased.append(unit)
		else:
			remaining.append(unit)
	# A different squad may have borrowed the purchased truck during setup.
	# Reserve safe dismount points before changing any cargo, stock or cash.
	var dismounts : Array[Dictionary] = []
	for carrier in purchased:
		for passenger in carrier.cargo:
			if remove_uids.has(str(passenger.get("uid", ""))):
				continue
			var kind : String = passenger.type
			var spot : Vector2 = navigation.find_free_position(carrier.pos, remaining, kind, terrain, false)
			if not spot.is_finite():
				return false
			dismounts.append({"carrier" : carrier, "record" : passenger, "spot" : spot})
			remaining.append({"id" : -2 - dismounts.size(), "type" : kind, "alive" : true, "domain" : "ground", "pos" : spot})
	for dismount in dismounts:
		_restore_passenger(dismount.carrier, dismount.record, dismount.spot)
	for unit in units:
		for index in range(unit.cargo.size() - 1, -1, -1):
			if remove_uids.has(str(unit.cargo[index].get("uid", ""))):
				unit.cargo.remove_at(index)
	for unit in purchased:
		_erase_deployed_unit(unit)
	for uid in remove_uids:
		_staged_by_uid.erase(uid)
		_platoon_by_uid.erase(uid)
	requisition += int(receipt.price)
	stock[receipt.kind] = int(stock.get(receipt.kind, 0)) + 1
	if _division_reserves[0].has(receipt.division_id):
		_division_reserves[0][receipt.division_id][receipt.kind] += 1
	deployed[receipt.kind] = maxi(0, int(deployed.get(receipt.kind, 0)) - 1)
	if deployed[receipt.kind] == 0:
		deployed.erase(receipt.kind)
	_update_visibility()
	_tick_zones(0.0)
	return true


func _erase_deployed_unit(unit : Dictionary) -> void:
	_release_urban(unit)
	selected_ids.erase(int(unit.id))
	_unit_lookup.erase(int(unit.id))
	units.erase(unit)
	_spatial_dirty = true


func _ready_at_airport(aircraft : Dictionary, preparing : bool = false) -> void:
	aircraft["alive"] = false
	aircraft["evacuated"] = true
	aircraft["evac_reason"] = ""
	aircraft["aircraft_preparing"] = preparing
	aircraft["refit_remaining"] = AIRCRAFT_PREPARATION_TIME if preparing else 0.0
	aircraft["moving"] = false
	aircraft["motion_speed"] = 0.0
	aircraft["velocity"] = Vector2.ZERO
	_spatial_dirty = true


func can_dispatch_aircraft(unit_id : int) -> bool:
	var aircraft : Dictionary = _get_unit(unit_id)
	return not deployment_phase and not finished and not aircraft.is_empty() and aircraft.team == 0 and aircraft.domain == "plane" and not aircraft.destroyed and aircraft.evacuated and float(aircraft.refit_remaining) <= 0.0 and has_entry(0, true)


func dispatch_aircraft(unit_id : int, destination : Vector2 = Vector2.INF) -> bool:
	if not can_dispatch_aircraft(unit_id):
		return false
	if destination == Vector2.INF:
		destination = WORLD_SIZE * 0.5
	if not destination.is_finite() or not Rect2(Vector2.ZERO, WORLD_SIZE).has_point(destination):
		return false
	var unit : Dictionary = _get_unit(unit_id)
	var previously_flown : bool = int(unit.get("aircraft_sortie_id", 0)) > 0
	unit["alive"] = true
	unit["evacuated"] = false
	unit["evac_reason"] = ""
	unit["pos"] = _entry_position(0, true, destination)
	unit["prev_pos"] = unit.pos
	unit["sortie_time"] = 0.0
	unit["facing"] = Vector2(unit.pos).direction_to(destination).angle()
	unit["prev_facing"] = unit.facing
	unit["motion_speed"] = float(unit.move_speed) * PLANE_MOVEMENT_SCALE
	unit["velocity"] = Vector2.from_angle(float(unit.facing)) * float(unit.motion_speed)
	unit["turn_rate"] = 0.0
	unit["bank"] = 0.0
	unit["prev_bank"] = 0.0
	_assign_path(unit, destination, "attack")
	_register_aircraft_sortie(unit, previously_flown)
	_update_visibility()
	return true



func _is_sortie_aircraft(unit : Dictionary) -> bool:
	return str(unit.get("domain", "")) == "plane" and bool(unit.get("alive", false)) and not bool(unit.get("destroyed", false)) and not bool(unit.get("evacuated", false)) and not bool(unit.get("embarked", false)) and not bool(unit.get("landed", false))


func _register_aircraft_sortie(unit : Dictionary, redeployment : bool = false) -> void:
	if not _is_sortie_aircraft(unit):
		return
	_aircraft_sortie_serial += 1
	unit["aircraft_sortie_id"] = _aircraft_sortie_serial
	unit["aircraft_sortie_redeployment"] = redeployment
	unit["aircraft_sortie_pending"] = true
	_publish_aircraft_sortie(unit)


func _publish_aircraft_sortie(unit : Dictionary) -> void:
	if deployment_phase or paused or finished or not _is_sortie_aircraft(unit):
		return
	var sortie_id : int = int(unit.get("aircraft_sortie_id", 0))
	if sortie_id <= 0 or int(unit.get("aircraft_sortie_announced_id", 0)) == sortie_id:
		return
	unit["aircraft_sortie_announced_id"] = sortie_id
	unit["aircraft_sortie_pending"] = false
	_emit_visual_event("aircraft_sortie", unit.pos, unit.pos, int(unit.team), {"unit_id" : int(unit.id), "unit_type" : str(unit.type), "source_domain" : "plane", "sortie_id" : sortie_id, "redeployment" : bool(unit.get("aircraft_sortie_redeployment", false))})


func can_set_deployment_point(pos : Vector2) -> bool:
	for entry in entry_zones(0):
		if _point_in_zone(entry, pos) or Vector2(entry.entry_pos).distance_to(pos) <= 140.0:
			return true
	return false


func set_deployment_point(pos : Vector2) -> void:
	for entry in entry_zones(0):
		if _point_in_zone(entry, pos) or Vector2(entry.entry_pos).distance_to(pos) <= 140.0:
			_deploy_position = entry.entry_pos
			return


func entry_zones(team : int, air : bool = false) -> Array[Dictionary]:
	var entries : Array[Dictionary] = []
	for zone in zones:
		if int(zone.get("owner", -1)) == team and bool(zone.get("air_entry" if air else "ground_entry", false)):
			entries.append(zone)
	return entries


func has_entry(team : int, air : bool = false) -> bool:
	return not entry_zones(team, air).is_empty()


func _entry_position(team : int, air : bool = false, destination : Vector2 = Vector2.INF, airborne : bool = false) -> Vector2:
	var preferred : Vector2 = destination if destination.is_finite() else _deploy_position if team == 0 else _base_deployment(1)
	var position : Vector2 = preferred
	var distance : float = INF
	var entries : Array[Dictionary] = entry_zones(team, air)
	for entry in entries:
		var candidate : Vector2 = entry.get("air_entry_pos", entry.entry_pos) if air else entry.entry_pos
		var length : float = candidate.distance_to(preferred)
		if destination.is_finite() and not air and not airborne and entries.size() > 1 and length > 1.0:
			var route : PackedVector2Array = terrain.find_vehicle_path(candidate, destination, true) if terrain.has_method("find_vehicle_path") else terrain.find_path(candidate, destination, false, true)
			if route.is_empty():
				continue
			var previous : Vector2 = candidate
			length = 0.0
			for waypoint in route:
				length += previous.distance_to(waypoint)
				previous = waypoint
		if length < distance:
			position = candidate
			distance = length
	if is_inf(distance) and destination.is_finite():
		return Vector2.INF
	return position


func has_boarding_selection() -> bool:
	if finished:
		return false
	for unit in get_selected():
		if int(unit.get("squad_size", 0)) > 0 or bool(unit.get("towed", false)):
			return true
	return false


func can_board_selected(carrier_id : int) -> bool:
	var carrier : Dictionary = _get_unit(carrier_id)
	if finished or not _is_friendly_transport(carrier):
		return false
	for passenger in get_selected():
		if _can_carry_unit(carrier, passenger):
			return true
	return false


func load_selected(carrier_id : int = -1) -> int:
	return int(_board_selected(carrier_id, false).loaded)


func order_board_selected(carrier_id : int = -1) -> Dictionary:
	return _board_selected(carrier_id, not deployment_phase)


func _board_selected(carrier_id : int, allow_approach : bool) -> Dictionary:
	var result := {"loaded": 0, "approaching": 0}
	if finished:
		return result
	var selected : Array[Dictionary] = get_selected()
	if selected.is_empty():
		return result
	var carriers : Array[Dictionary] = []
	if carrier_id >= 0:
		var carrier : Dictionary = _get_unit(carrier_id)
		if not _is_friendly_transport(carrier):
			return result
		carriers.append(carrier)
	else:
		for unit in selected:
			if _is_friendly_transport(unit):
				carriers.append(unit)
		if carriers.is_empty():
			carriers = units
	var incoming : Dictionary = {}
	for unit in units:
		if unit.alive and unit.order == "board":
			var destination : int = int(unit.get("boarding_carrier_id", -1))
			incoming[destination] = int(incoming.get(destination, 0)) + 1
	var candidates : Array[Dictionary] = []
	for carrier in carriers:
		if not _is_friendly_transport(carrier) or carrier.cargo.size() >= _transport_capacity(carrier):
			continue
		for passenger in selected:
			var distance : float = Vector2(carrier.pos).distance_squared_to(passenger.pos)
			var nearby : bool = distance <= BOARDING_RANGE * BOARDING_RANGE
			if (nearby or allow_approach) and _can_carry_unit(carrier, passenger):
				# Among transports within reach, let dismounted crews return to their own vehicle.
				var original : bool = int(passenger.get("last_carrier_id", -1)) == int(carrier.id)
				var priority : int = (0 if original else 1) if nearby else 2
				candidates.append({"carrier": carrier, "passenger": passenger, "distance": distance, "nearby": nearby, "priority": priority})
	candidates.sort_custom(func(a : Dictionary, b : Dictionary) -> bool:
		return int(a.priority) < int(b.priority) if a.priority != b.priority else float(a.distance) < float(b.distance))
	var assigned : Dictionary = {}
	for pair in candidates:
		var carrier : Dictionary = pair.carrier
		var passenger : Dictionary = pair.passenger
		if assigned.has(passenger.id):
			continue
		var previous : int = int(passenger.get("boarding_carrier_id", -1)) if passenger.order == "board" else -1
		var reserved : int = int(incoming.get(carrier.id, 0)) - int(previous == int(carrier.id))
		if carrier.cargo.size() + reserved >= _transport_capacity(carrier):
			continue
		if pair.nearby:
			_board_passenger(carrier, passenger)
			result.loaded += 1
		elif previous == int(carrier.id) or _approach_transport(passenger, carrier):
			incoming[carrier.id] = int(incoming.get(carrier.id, 0)) + 1
			result.approaching += 1
		else:
			if previous >= 0 and passenger.order != "board":
				incoming[previous] = int(incoming.get(previous, 0)) - 1
			continue
		if previous >= 0:
			incoming[previous] = int(incoming.get(previous, 0)) - 1
		assigned[passenger.id] = true
	if int(result.loaded) > 0:
		_spatial_dirty = true
		_update_visibility()
		_log("승차 완료 · " + str(result.loaded) + "개 부대")
	return result


func _approach_transport(passenger : Dictionary, carrier : Dictionary) -> bool:
	if float(passenger.move_speed) <= 0.0:
		return false
	var position : Vector2 = carrier.pos
	var approach : Vector2 = position + position.direction_to(passenger.pos) * (BOARDING_RANGE * 0.5)
	if not _assign_path(passenger, approach, "board"):
		return false
	if passenger.path.is_empty() or Vector2(passenger.target).distance_to(carrier.pos) > BOARDING_RANGE:
		_cancel_boarding(passenger)
		return false
	passenger["boarding_carrier_id"] = int(carrier.id)
	passenger["boarding_carrier_position"] = Vector2(carrier.pos)
	return true


func _advance_boarding(passenger : Dictionary) -> bool:
	var carrier : Dictionary = _get_unit(int(passenger.get("boarding_carrier_id", -1)))
	if not _is_friendly_transport(carrier) or carrier.cargo.size() >= _transport_capacity(carrier) or not _can_carry_unit(carrier, passenger):
		_cancel_boarding(passenger)
		_log("탑승 취소 · 수송차를 이용할 수 없습니다.")
		return false
	if Vector2(passenger.pos).distance_to(carrier.pos) <= BOARDING_RANGE:
		_board_passenger(carrier, passenger)
		_spatial_dirty = true
		_log("승차 완료 · 1개 부대")
		return true
	var drift : float = Vector2(passenger.boarding_carrier_position).distance_to(carrier.pos)
	if drift <= BOARDING_RANGE * 0.45 and Vector2(passenger.pos).distance_to(passenger.target) > 8.0:
		return false
	if drift > 0.1 and _approach_transport(passenger, carrier):
		return false
	_cancel_boarding(passenger)
	_log("탑승 취소 · 수송차에 접근할 수 없습니다.")
	return false


func _cancel_boarding(passenger : Dictionary) -> void:
	passenger.erase("boarding_carrier_id")
	passenger.erase("boarding_carrier_position")
	passenger["target"] = passenger.pos
	passenger["path"] = PackedVector2Array()
	passenger["order"] = "hold"
	_clear_navigation_intent(passenger)


func _board_passenger(carrier : Dictionary, passenger : Dictionary) -> void:
	passenger.erase("queued_orders")
	passenger.erase("attack_contact")
	var selected : bool = passenger.selected
	_embark_unit(carrier, passenger)
	if selected:
		carrier["selected"] = true
		if not selected_ids.has(int(carrier.id)):
			selected_ids.append(int(carrier.id))


func _is_friendly_transport(unit : Dictionary) -> bool:
	return bool(unit.get("transport", false)) and bool(unit.get("alive", false)) and int(unit.get("team", -1)) == 0 and not bool(unit.get("embarked", false))


func _can_carry_unit(carrier : Dictionary, passenger : Dictionary) -> bool:
	return passenger.alive and passenger.team == carrier.team and not bool(passenger.get("embarked", false)) \
		and InfantryTransport.can_carry(str(carrier.type), str(passenger.type), catalog, str(passenger.get("mission_role", "")))


func _transport_capacity(carrier : Dictionary) -> int:
	return int(catalog[carrier.type].get("capacity", 0))


func unload_selected() -> int:
	var count : int = 0
	for unit in get_selected():
		count += _unload_unit(unit, true)
	if count > 0:
		_log("하차 완료 · " + str(count) + "개 부대")
	_update_visibility()
	return count


func _unload_unit(carrier : Dictionary, select_passengers : bool = false) -> int:
	if not carrier.alive or bool(carrier.destroyed) or not carrier.transport or carrier.cargo.is_empty():
		return 0
	var count : int = 0
	var remaining_cargo : Array = []
	for entry in carrier.cargo:
		var passenger_type : String = str(entry.get("type", "infantry"))
		var preferred_position : Vector2 = Vector2(carrier.pos) + Vector2(35 + count * 30, 30)
		if str(entry.get("mission_role", "")) == "engineer" and not _mission_state.is_empty() and Vector2(carrier.pos).distance_to(_mission_state.target) <= 90.0:
			preferred_position = Vector2(_mission_state.target)
		var position : Vector2 = navigation.find_free_position(preferred_position, units, passenger_type, terrain, UnitCatalog.squad_size(passenger_type, int(carrier.team)) > 0)
		if position.is_finite() and get_urban_block_at(position) >= 0:
			position = navigation.find_free_position(position, units, passenger_type, terrain, false)
		if not position.is_finite() or position.distance_to(carrier.pos) > 150.0:
			remaining_cargo.append(entry)
			continue
		var passenger : Dictionary = _restore_passenger(carrier, entry, position)
		if passenger.is_empty():
			remaining_cargo.append(entry)
			continue
		passenger["last_carrier_id"] = int(carrier.id)
		if select_passengers:
			passenger["selected"] = true
			if not selected_ids.has(int(passenger.id)):
				selected_ids.append(int(passenger.id))
		count += 1
	carrier["cargo"] = remaining_cargo
	if count > 0:
		carrier.erase("queued_orders")
		carrier.erase("attack_contact")
	if select_passengers and count > 0 and remaining_cargo.is_empty():
		carrier["selected"] = false
		selected_ids.erase(int(carrier.id))
	_spatial_dirty = true
	return count


func _restore_passenger(carrier : Dictionary, entry : Dictionary, position : Vector2) -> Dictionary:
	for restored in units:
		if not restored.embarked or restored.get("carrier_id", -1) != carrier.id or str(restored.uid) != str(entry.get("uid", "")):
			continue
		restored["alive"] = true
		_clear_navigation_intent(restored)
		restored["embarked"] = false
		restored["pos"] = position
		restored["prev_pos"] = position
		restored["target"] = position
		restored["path"] = PackedVector2Array()
		restored["order"] = "hold"
		restored["moving"] = false
		restored["velocity"] = Vector2.ZERO
		restored["motion_speed"] = 0.0
		restored["turn_rate"] = 0.0
		restored["carrier_id"] = -1
		_reset_setup(restored)
		return restored
	return _spawn_unit(str(entry.get("type", "infantry")), int(carrier.team), position, entry)



func evacuate_selected() -> int:
	if deployment_phase or finished:
		return 0
	var returning := 0
	for unit in get_selected():
		if unit.domain == "plane" and str(unit.order) != "evacuate":
			_evacuate(unit)
			returning += 1
		elif unit.domain == "helicopter" and not bool(unit.landed) and str(unit.order) != "land":
			_assign_path(unit, _base_deployment(int(unit.team)), "land")
			returning += 1
	return returning


func _air_exit(team : int) -> Vector2:
	return Vector2(2350, 1540) if team == 0 else Vector2(60, 60)


func _evacuate(unit : Dictionary, reason : String = "manual") -> void:
	unit.erase("queued_orders")
	unit.erase("attack_contact")
	var was_evac : bool = str(unit.get("order", "")) == "evacuate"
	unit["order"] = "evacuate"
	unit["evac_reason"] = reason
	unit["target"] = _air_exit(int(unit.team))
	unit["path"] = PackedVector2Array([unit.target])
	if not was_evac and reason == "winchester" and int(unit.team) == 0:
		_log("윈체스터 · %s 탄약 소진으로 기지 귀환" % str(unit.get("display_name", unit.type)))


func _park_plane(unit : Dictionary) -> void:
	unit["alive"] = false
	unit["moving"] = false
	unit["velocity"] = Vector2.ZERO
	unit["motion_speed"] = 0.0
	unit["evacuated"] = true
	unit["selected"] = false
	unit["refit_remaining"] = 35.0 + (1.0 - float(unit.hp) / float(unit.max_hp)) * 35.0
	selected_ids.erase(int(unit.id))
	if unit.team == 0:
		_log("항공기 귀환 · 재무장/급유 진행")


func _tick_air_refit(delta : float) -> void:
	for unit in units:
		if not unit.evacuated or unit.destroyed or float(unit.refit_remaining) <= 0.0:
			continue
		unit["refit_remaining"] = maxf(0.0, float(unit.refit_remaining) - delta)
		if float(unit.refit_remaining) <= 0.0:
			if bool(unit.get("aircraft_preparing", false)):
				unit["aircraft_preparing"] = false
				_log("항공기 출격 준비 완료 · %s" % str(unit.display_name))
				continue
			unit["hp"] = unit.max_hp
			unit["fuel"] = unit.max_fuel
			unit["suppression"] = 0.0
			for weapon in unit.weapons:
				weapon["ammo"] = weapon.max_ammo
				weapon["cooldown"] = 0.0
			unit["ammo"] = _total_ammo(unit)
			if unit.team == 0:
				_log("항공기 재출격 가능 · " + str(unit.display_name))


func get_aircraft_ground_status(aircraft : Dictionary) -> String:
	var remaining : int = ceili(float(aircraft.get("refit_remaining", 0.0)))
	if remaining <= 0:
		return "출격 준비 완료"
	var status : String = "출격 준비 %d초" if bool(aircraft.get("aircraft_preparing", false)) else "재정비 %d초"
	return status % remaining


func get_air_status(kind : String) -> String:
	for unit in units:
		if unit.team == 0 and unit.type == kind and not unit.destroyed:
			if unit.alive:
				if unit.order == "evacuate":
					return "윈체스터 귀환" if str(unit.get("evac_reason", "")) == "winchester" else "귀환 중"
				return "작전 중"
			if unit.evacuated:
				return "준비 완료" if float(unit.refit_remaining) <= 0.0 else get_aircraft_ground_status(unit)
	return "대기"


func _artillery_weapon_available(unit : Dictionary, weapon : Dictionary) -> bool:
	return bool(unit.weapons_enabled) and unit.critical != "무장 고장" and weapon.kind == "artillery" and bool(weapon.enabled) and int(weapon.ammo) > 0 and float(weapon.cooldown) <= 0.0


func can_call_artillery() -> bool:
	if finished or deployment_phase or artillery_cooldown > 0.0:
		return false
	for unit in units:
		if unit.alive and unit.team == 0 and not unit.moving:
			for weapon in unit.weapons:
				if _artillery_weapon_available(unit, weapon):
					return true
	return false


func call_artillery(target : Vector2) -> bool:
	if not can_call_artillery():
		return false
	var ordered := false
	for unit in units:
		if not unit.alive or unit.team != 0 or unit.moving:
			continue
		for weapon in unit.weapons:
			if _artillery_weapon_available(unit, weapon) and _position_in_weapon_range(unit, weapon, target):
				_authorize_scenario_attack(unit)
				unit.erase("queued_orders")
				unit.erase("attack_contact")
				unit["order"] = "fire_position"
				unit["target"] = unit.pos
				unit["path"] = PackedVector2Array()
				unit["fire_target"] = target
				weapon["aim_key"] = ""
				weapon["aim_progress"] = 0.0
				ordered = true
	if ordered:
		artillery_cooldown = 1.0
		_add_effect(target, target, "artillery_target", 0, 30.0)
		_log("포병 사격 제원 접수 · 방열과 조준 후 사격, 실제 탄약 소모")
	return ordered


func _fire_at_position(unit : Dictionary, weapon : Dictionary, target : Vector2) -> void:
	if not _scenario_can_engage(unit) or not bool(unit.weapons_enabled) or not is_weapon_ready(unit) or not _position_in_weapon_range(unit, weapon, target):
		return
	if not _weapon_aligned(unit, weapon, target):
		return
	if not weapon.kind in ["artillery", "bomb"] and not terrain.line_of_sight(unit.pos, target, false, _observer_height(unit), 0.8):
		return
	_mark_scenario_hostility(unit)
	_spend_round(unit, weapon)
	if weapon.kind == "artillery":
		_queue_shell(unit, weapon, target, false)
	else :
		var shot_weapon : Dictionary = weapon.duplicate(true)
		if not bool(unit.get("towed", false)):
			shot_weapon["splash"] = maxf(35.0, float(weapon.splash))
		_launch_projectile(unit, {}, shot_weapon, target, false)


func _queue_shell(unit : Dictionary, weapon : Dictionary, target : Vector2, smoke : bool) -> void:
	if not is_weapon_ready(unit):
		return
	var elevation : float = _artillery_visual_elevation(unit, weapon, target)
	unit["turret_facing"] = Vector2(unit.pos).direction_to(target).angle()
	unit["artillery_pose_target"] = target
	unit["artillery_pose_until"] = elapsed + maxf(2.0, float(weapon.cooldown) + 0.3)
	var observed : bool = is_position_visible(target, int(unit.team))
	var scatter : float = (22.0 if observed else 90.0) * UnitVeterancy.artillery_dispersion_multiplier(unit)
	var impact : Vector2 = target + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0, scatter)
	var flight_time : float = 2.5 + Vector2(unit.pos).distance_to(target) / 600.0
	_pending_strikes.append({"pos" : impact, "delay" : flight_time, "team" : unit.team, "he" : weapon.he, "radius" : weapon.splash, "source_id" : unit.id, "smoke" : smoke})
	var shot_id : int = _emit_visual_event("shot", unit.pos, impact, int(unit.team), {"weapon_kind" : "artillery", "weapon_name" : str(weapon.name), "travel_time" : flight_time, "speed" : 600.0, "unit_id" : int(unit.id), "target_id" : -1, "arc_height" : 140.0, "source_domain" : str(unit.domain), "target_domain" : "ground", "smoke" : smoke, "elevation" : elevation, "turret_facing" : float(unit.turret_facing)})
	_pending_strikes.back()["projectile_id"] = shot_id
	_add_effect(unit.pos, target, "artillery", int(unit.team), 0.8)
	if unit.team == 0:
		_add_effect(target, target, "artillery_target", 0, 2.5)


func smoke_at(target : Vector2) -> bool:
	if finished or deployment_phase:
		return false
	for unit in get_selected():
		if is_artillery(unit) and is_weapon_ready(unit):
			for weapon in unit.weapons:
				if _artillery_weapon_available(unit, weapon) and _position_in_weapon_range(unit, weapon, target):
					_spend_round(unit, weapon)
					_queue_shell(unit, weapon, target, true)
					return true
		if int(unit.smoke_charges) > 0 and float(unit.smoke_cooldown) <= 0.0 and Vector2(unit.pos).distance_to(target) < 180.0:
			unit["smoke_charges"] -= 1
			unit["smoke_cooldown"] = 8.0
			smokes.append({"pos" : target, "radius" : 105.0, "life" : 30.0, "team" : unit.team})
			_add_effect(target, target, "smoke", int(unit.team), 30.0)
			_update_visibility()
			return true
	return false


func _tick_strikes(delta : float) -> void:
	for index in range(_pending_strikes.size() - 1, -1, -1):
		var strike : Dictionary = _pending_strikes[index]
		strike["delay"] -= delta
		if float(strike.delay) > 0.0:
			continue
		_emit_visual_event("impact", strike.pos, strike.pos, int(strike.team), {"weapon_kind" : "artillery", "unit_id" : int(strike.source_id), "target_id" : -1, "projectile_id" : int(strike.get("projectile_id", -1)), "target_domain" : "ground", "target_landed" : false, "impact_height" : 0.35, "radius" : float(strike.radius), "he" : float(strike.he), "smoke" : bool(strike.smoke)})
		if strike.smoke:
			smokes.append({"pos" : strike.pos, "radius" : 130.0, "life" : 35.0, "team" : strike.team})
			_add_effect(strike.pos, strike.pos, "smoke", int(strike.team), 35.0)
		else :
			var source : Dictionary = _get_unit(int(strike.source_id))
			_explode(strike.pos, maxf(1.0, float(strike.radius)), float(strike.he), int(strike.team), source, -1, false)
		_pending_strikes.remove_at(index)


func _explode(impact : Vector2, radius : float, he : float, team : int, source : Dictionary = {}, skip_id : int = -1, emit_visual : bool = true) -> void:
	_add_effect(impact, impact, "explosion", team, 1.2, emit_visual)
	for unit in units:
		if not unit.alive or unit.id == skip_id or (unit.domain != "ground" and not unit.landed):
			continue
		var distance : float = Vector2(unit.pos).distance_to(impact)
		if distance > radius:
			continue
		var falloff : float = lerpf(1.0, 0.15, distance / radius)
		var armor : float = float(unit.armor.top)
		var damage : float = he * falloff / maxf(1.0, armor * 0.7)
		damage *= _cover_for_unit(unit)
		_damage(unit, damage, 0.28 * falloff, source)


func _spawn_available_unit(kind : String, team : int, position : Vector2, record : Dictionary = {}, maximum_offset : float = INF) -> Dictionary:
	if not _playable_kind(kind, team):
		return {}
	var location : Vector2 = position
	if str(catalog[kind].domain) == "ground":
		location = navigation.find_free_position(position, units, kind, terrain, UnitCatalog.squad_size(kind, team) > 0)
	if not location.is_finite() or location.distance_to(position) > maximum_offset:
		return {}
	return _spawn_unit(kind, team, location, record)


func _spawn_package(kind : String, team : int, position : Vector2, record : Dictionary = {}, maximum_offset : float = INF) -> Dictionary:
	if get_transport_type(kind).is_empty():
		return _spawn_available_unit(kind, team, position, record, maximum_offset)


	var passenger : Dictionary = {"hp_ratio" : 1.0, "ammo_ratio" : 1.0, "fuel_ratio" : 1.0, "veterancy" : 1}
	passenger.merge(record.duplicate(true), true)
	passenger["type"] = kind
	var records : Array[Dictionary] = [passenger]
	_reserve_unit_uids(units)
	if str(passenger.get("uid", "")).is_empty():
		passenger["uid"] = _new_unit_uid("battle_%d_%d_squad" % [team, _next_id])
	var packaged : Dictionary = InfantryTransport.embark(records, catalog, "battle_%d_%d" % [team, _next_id], true, {}, _unit_uids)
	var carrier_record : Dictionary = packaged.roster[0]
	if team == 1 and not str(record.get("support_origin", "")).is_empty():
		carrier_record["support_origin"] = str(record.support_origin)
		if str(carrier_record.type) == "transport":
			carrier_record["equipment_variant"] = "soviet_btr60"
			carrier_record["support_origin"] = "ussr"
	return _spawn_available_unit(str(carrier_record.type), team, position, carrier_record, maximum_offset)


func _embark_starting_team(team : int) -> void:
	for passenger in units.duplicate():
		if not passenger.alive or int(passenger.team) != team:
			continue
		var carrier_type : String = get_transport_type(str(passenger.type))
		if carrier_type.is_empty():
			continue
		var carrier : Dictionary = {}
		for candidate in units:
			if not candidate.alive or int(candidate.team) != team or candidate.type not in [carrier_type, "heavy_transport"]:
				continue
			if candidate.cargo.size() < int(catalog[candidate.type].get("capacity", 0)) and InfantryTransport.can_carry(str(candidate.type), str(passenger.type), catalog, str(passenger.get("mission_role", ""))):
				carrier = candidate
				break
		if carrier.is_empty():
			passenger["alive"] = false
			carrier = _spawn_available_unit(carrier_type, team, passenger.pos)
			passenger["alive"] = true
		if not carrier.is_empty():
			_embark_unit(carrier, passenger)
	_spatial_dirty = true


func _embark_unit(carrier : Dictionary, passenger : Dictionary) -> void:
	carrier.cargo.append(_unit_record(passenger))
	passenger.erase("boarding_carrier_id")
	passenger.erase("boarding_carrier_position")
	_clear_navigation_intent(passenger)
	_release_urban(passenger)
	_reset_setup(passenger, "moving")
	passenger["alive"] = false
	passenger["embarked"] = true
	passenger["selected"] = false
	passenger["carrier_id"] = carrier.id
	passenger["moving"] = false
	passenger["velocity"] = Vector2.ZERO
	passenger["motion_speed"] = 0.0
	passenger["turn_rate"] = 0.0
	passenger["artillery_elevation"] = 0.0
	passenger["prev_artillery_elevation"] = 0.0
	passenger["artillery_pose_until"] = -100.0
	passenger["artillery_pose_target"] = Vector2.INF
	passenger["pos"] = carrier.pos
	passenger["prev_pos"] = carrier.pos
	selected_ids.erase(int(passenger.id))


func _playable_kind(kind : String, team : int = 0) -> bool:
	var definition : Dictionary = catalog.get(kind, {})
	if definition.is_empty() or not Scenario.PLAYABLE_TYPES.has(kind) or not bool(definition.get("deployable", true)):
		return false
	if bool(definition.get("story_only", false)) and str(battle_settings.get("mission", "")) != str(definition.story_mission):
		return false
	return int(definition.get("exclusive_team", team)) == team


func _playable_stock(reserves : Dictionary, team : int = 0) -> Dictionary:
	var available : Dictionary = {}
	for kind in reserves:
		if _playable_kind(kind, team) and bool(get_unit_definition(kind, team).get("deployable", true)):
			available[kind] = _remaining_issue(kind, team, maxi(0, int(reserves[kind])))
	return available


func _playable_cargo(cargo : Array, team : int) -> Array:
	var available : Array = []
	for item in cargo:
		if item is Dictionary and _playable_kind(str(item.get("type", "infantry")), team) and not bool(catalog[str(item.get("type", "infantry"))].get("story_only", false)):
			var record : Dictionary = item.duplicate(true)
			record["cargo"] = _playable_cargo(record.get("cargo", []), team)
			available.append(record)
	return available


func _reserve_unit_uids(roster : Array) -> void:
	for entry in InfantryTransport.flatten(roster):
		var identifier : String = str(entry.get("uid", entry.get("campaign_id", "")))
		if not identifier.is_empty():
			_unit_uids[identifier] = true


func _new_unit_uid(base : String) -> String:
	_reserve_unit_uids(units)
	var identifier : String = base.left(116)
	var suffix : int = 1
	while _unit_uids.has(identifier):
		identifier = "%s_%d" % [base.left(116), suffix]
		suffix += 1
	_unit_uids[identifier] = true
	return identifier


func _spawn_unit(kind : String, team : int, position : Vector2, record : Dictionary = {}) -> Dictionary:
	if not _playable_kind(kind, team) or _remaining_issue(kind, team, 1) == 0:
		return {}
	var definition : Dictionary = catalog[kind]
	if team == 1 and definition.has("red_variant"):
		definition = definition.red_variant
	definition = UnitCatalog.variant_definition(definition, record, team)
	if not bool(definition.get("deployable", true)):
		return {}
	var maximum_hp : float = float(definition.get("enemy_hp", definition.hp)) if team == 1 else float(definition.hp)
	var weapons : Array[Dictionary] = []
	for source_weapon in definition.weapons:
		var weapon : Dictionary = source_weapon.duplicate(true)
		weapon["query_key"] = str(weapons.size())
		weapon["ammo"] = maxi(0, roundi(int(weapon.max_ammo) * clampf(float(record.get("ammo_ratio", 1.0)), 0.0, 1.0)))
		weapon["cooldown"] = _rng.randf_range(0.0, 0.4)
		weapons.append(weapon)
	var source_ammo : Dictionary = record.get("weapon_ammo_by_source", {}) if record.get("weapon_ammo_by_source", {}) is Dictionary else {}
	if not source_ammo.is_empty():
		for weapon in weapons:
			var key : String = _weapon_ammo_key(weapon)
			if source_ammo.has(key):
				weapon["ammo"] = clampi(int(source_ammo[key]), 0, int(weapon.max_ammo))
	elif record.get("weapon_ammo", []) is Array:
		var saved_ammo : Array = record.get("weapon_ammo", [])
		for index in range(mini(saved_ammo.size(), weapons.size())):
			weapons[index]["ammo"] = clampi(int(saved_ammo[index]), 0, int(weapons[index].max_ammo))
	var armor : Dictionary = definition.armor.duplicate(true)
	_reserve_unit_uids([record])
	var uid : String = str(record.get("uid", record.get("campaign_id", "")))
	if uid.is_empty():
		uid = _new_unit_uid("battle_%d_%d" % [team, _next_id])
	var location : Vector2 = position.clamp(Vector2(25, 25), WORLD_SIZE - Vector2(25, 25))
	if definition.domain == "ground":
		location = terrain.nearest_land(location)
		if UnitCatalog.squad_size(kind, team) == 0 and terrain.has_method("nearest_vehicle_land"):
			location = terrain.nearest_vehicle_land(location)
	var unit : Dictionary = {"id" : _next_id, "uid" : uid, "type" : kind, "team" : team, "pos" : location, "target" : location, "path" : PackedVector2Array(), "hp" : maxf(0.1, maximum_hp * clampf(float(record.get("hp_ratio", 1.0)), 0.0, 1.0)), "max_hp" : maximum_hp, "range" : float(definition.range), "selected" : false, "facing" : -2.5 if team == 0 else 0.7, "cooldown" : 0.0, "suppression" : 0.0, "alive" : true, "destroyed" : false, "order" : "hold", "attack_target" : -1, "ammo" : 0, "max_ammo" : 0, "supply_progress" : 0.0, "fuel" : float(definition.fuel) * clampf(float(record.get("fuel_ratio", 1.0)), 0.0, 1.0), "max_fuel" : float(definition.fuel), "weapons" : weapons, "armor" : armor, "domain" : definition.domain, "display_name" : definition.name if team == 0 else definition.red_name, "name" : definition.name if team == 0 else definition.red_name, "short_name" : str(definition.get("short_name", "")), "veterancy" : clampi(int(record.get("veterancy", 1)), 0, 4), "base_veterancy" : clampi(int(record.get("veterancy", 1)), 0, 4), "experience" : 0.0, "morale" : "침착", "command" : bool(definition.command), "transport" : bool(definition.transport), "cargo" : _playable_cargo(record.get("cargo", []), team), "radar_enabled" : bool(definition.get("radar", false)), "weapons_enabled" : true, "supply" : float(record.get("supply", definition.supply)), "visible" : team == 0, "spotted" : false, "detected_by" : [team == 0, team == 1], "last_known_pos" : location, "last_seen" : -100.0, "last_shot" : -100.0, "last_damage" : -100.0, "moving" : false, "stationary_time" : 1.0, "smoke_charges" : int(definition.smoke_charges), "smoke_cooldown" : 0.0, "critical" : "", "critical_timer" : 0.0, "landed" : false, "evacuated" : false, "evac_reason" : "", "embarked" : false, "carrier_id" : -1, "refit_remaining" : 0.0, "sortie_time" : 0.0, "loiter_angle" : 0.0, "station" : location, "fire_target" : location}
	unit["mission_role"] = str(record.get("mission_role", ""))
	if not _formation_zones.is_empty():
		unit["facing"] = location.direction_to(_home_anchor(1 - team)).angle()
	unit["equipment_variant"] = str(record.get("equipment_variant", definition.get("equipment_variant", "")))
	unit["support_origin"] = str(record.get("support_origin", definition.get("support_origin", "")))
	unit["mission_secured"] = bool(record.get("mission_secured", false))
	unit["model_id"] = str(definition.get("model_id", ""))
	unit["record_display_name"] = str(record.get("display_name", ""))
	unit["division_id"] = str(record.get("division_id", ""))
	if not str(record.get("display_name", "")).is_empty():
		unit["display_name"] = str(record.display_name)
		unit["name"] = str(record.display_name)
	_configure_scenario_unit(unit)
	unit["squad_size"] = UnitCatalog.squad_size(kind, team)
	unit["towed"] = bool(definition.get("towed", false))
	unit["artillery_elevation"] = 0.0
	unit["prev_artillery_elevation"] = 0.0
	unit["artillery_pose_target"] = Vector2.INF
	unit["artillery_pose_until"] = -100.0
	UnitMotion.configure(unit, definition)
	unit["setup_time"] = maxf(0.0, float(definition.get("setup_time", 2.0))) if unit.towed else 0.0
	unit["setup_remaining"] = float(unit.setup_time)
	unit["setup_progress"] = 0.0 if unit.towed else 1.0
	unit["setup_state"] = "emplacing" if unit.towed else "deployed"
	unit["crew_size"] = int(definition.get("crew_size", 0))
	_clear_urban_state(unit)
	unit["ammo"] = _total_ammo(unit)
	unit["move_speed"] = float(definition.speed)
	unit["road_speed"] = float(definition.road_speed)
	unit["fuel_burn"] = float(definition.fuel_burn)
	unit["base_optics"] = float(definition.optics)
	unit["stealth"] = float(definition.stealth)
	unit["ecm"] = float(definition.ecm)
	unit["supply_capacity"] = float(definition.supply)
	unit["source"] = definition.get("source", {}).duplicate(true)
	unit["cost"] = int(definition.get("enemy_cost", definition.cost)) if team == 1 else int(definition.cost)
	unit["supply"] = clampf(float(unit.supply), 0.0, float(unit.supply_capacity))
	unit["smoke_charges"] = clampi(int(record.get("smoke_charges", unit.smoke_charges)), 0, 2)
	UnitVeterancy.configure(unit, record)
	unit["optics"] = float(unit.base_optics) * UnitVeterancy.optics_multiplier(unit)
	unit["turret_facing"] = unit.facing
	if _platoon_by_uid.has(uid):
		unit["platoon_id"] = _platoon_by_uid[uid]
	for weapon in weapons:
		unit["max_ammo"] += int(weapon.max_ammo)
	_next_id += 1
	units.append(unit)
	unit["prev_pos"] = location
	_unit_lookup[int(unit.id)] = unit
	_spatial_dirty = true
	return unit


func _is_infantry(unit : Dictionary) -> bool:
	return not bool(unit.get("towed", false)) and (str(catalog[unit.type].category) == "INF" or unit.type == "recon_inf")


func _get_unit(id : int) -> Dictionary:
	if _unit_lookup.has(id):
		return _unit_lookup[id]
	return {}


func _rebuild_spatial_index() -> void:
	_spatial_bins.clear()
	_units_by_team = [[], []]
	for unit in units:
		if not unit.alive:
			continue
		_units_by_team[int(unit.team)].append(unit)
		var cell = Vector3i(int(unit.pos.x / SPATIAL_CELL), int(unit.pos.y / SPATIAL_CELL), int(unit.team))
		if not _spatial_bins.has(cell):
			_spatial_bins[cell] = []
		_spatial_bins[cell].append(unit)
	_spatial_dirty = false


func _nearby_units(position : Vector2, radius : float, team : int) -> Array:
	if _spatial_dirty:
		_rebuild_spatial_index()
	if radius >= 1800.0:
		return _units_by_team[team]
	var result : Array = []
	var first = Vector2i(floori((position.x - radius) / SPATIAL_CELL), floori((position.y - radius) / SPATIAL_CELL))
	var last = Vector2i(floori((position.x + radius) / SPATIAL_CELL), floori((position.y + radius) / SPATIAL_CELL))
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var cell = Vector3i(x, y, team)
			if _spatial_bins.has(cell):
				result.append_array(_spatial_bins[cell])
	return result


func _is_aircraft_winchester(unit : Dictionary) -> bool:
	var weapons_list : Array = unit.get("weapons", [])
	if weapons_list.is_empty() : return true
	var has_strike_ordnance : bool = false
	var strike_ammo : int = 0
	var has_missiles : bool = false
	var missile_ammo : int = 0
	var enabled_total : int = 0
	for w in weapons_list:
		if not bool(w.get("enabled", true)) : continue
		if int(w.get("burst_remaining", 0)) > 0 and str(w.get("kind", "")) != "autocannon" : return false
		var left : int = int(w.get("ammo", 0))
		enabled_total += left
		var w_kind : String = str(w.get("kind", ""))
		if w_kind in ["atgm", "bomb", "sead", "heat"]:
			has_strike_ordnance = true
			strike_ammo += left
		elif w_kind == "aam":
			has_missiles = true
			missile_ammo += left
	if enabled_total <= 0 : return true
	if has_strike_ordnance and strike_ammo <= 0 : return true
	if not has_strike_ordnance and has_missiles and missile_ammo <= 0 : return true
	return false


func _primary_ammo(unit : Dictionary) -> int:
	return int(unit.weapons[0].ammo) if not unit.weapons.is_empty() else 0


func _total_ammo(unit : Dictionary) -> int:
	var rounds : int = 0
	for weapon in unit.weapons:
		rounds += int(weapon.ammo)
	return rounds


func _unit_record(unit : Dictionary) -> Dictionary:
	var rounds : Array[int] = []
	var source_ammo : Dictionary = {}
	for weapon in unit.weapons:
		rounds.append(int(weapon.ammo))
		source_ammo[_weapon_ammo_key(weapon)] = int(weapon.ammo)
	var record : Dictionary = {"uid" : unit.uid, "type" : unit.type, "hp_ratio" : clampf(float(unit.hp) / maxf(0.1, float(unit.max_hp)), 0.0, 1.0), "ammo_ratio" : clampf(float(unit.ammo) / maxf(1.0, float(unit.max_ammo)), 0.0, 1.0), "fuel_ratio" : clampf(float(unit.fuel) / maxf(1.0, float(unit.max_fuel)), 0.0, 1.0), "cargo" : unit.cargo.duplicate(true), "supply" : maxf(0.0, float(unit.supply)), "weapon_ammo" : rounds, "weapon_ammo_by_source" : source_ammo, "smoke_charges" : int(unit.smoke_charges)}
	record["mission_role"] = str(unit.get("mission_role", ""))
	record["equipment_variant"] = str(unit.get("equipment_variant", ""))
	if not str(unit.get("division_id", "")).is_empty():
		record["division_id"] = str(unit.division_id)
	record["support_origin"] = str(unit.get("support_origin", ""))
	if not str(unit.get("record_display_name", "")).is_empty():
		record["display_name"] = str(unit.record_display_name)
	if bool(unit.get("mission_secured", false)):
		record["mission_secured"] = true
	record.merge(UnitVeterancy.record_fields(unit), true)
	return record


func _weapon_ammo_key(weapon : Dictionary) -> String:
	return str(weapon.source_ammo_id) if weapon.has("source_ammo_id") else "name:" + str(weapon.name)


func battle_report() -> Dictionary:
	var survivors : Array[Dictionary] = []
	var enemy_survivors : Array[Dictionary] = []
	var remaining_supply : float = 0.0
	var enemy_remaining_supply : float = 0.0
	var save_field := _mission_state.is_empty() and battle_settings.has("sector_id")
	var positions : Dictionary = {}
	for unit in units:
		if unit.destroyed or unit.embarked or bool(unit.get("mission_secured", false)) or (not unit.alive and not unit.evacuated):
			continue
		if save_field and unit.alive and not unit.evacuated and unit.domain != "plane":
			positions[str(unit.uid)] = [unit.pos.x, unit.pos.y]
		if unit.team == 0:
			survivors.append(_unit_record(unit))
			remaining_supply += float(unit.supply)
		else :
			enemy_survivors.append(_unit_record(unit))
			enemy_remaining_supply += float(unit.supply)
	var report := {"scenario_id" : Scenario.ID, "mission_status" : get_mission_status(), "survivors" : survivors, "enemy_survivors" : enemy_survivors, "supply_stock" : remaining_supply, "enemy_supply_stock" : enemy_remaining_supply, "losses" : losses.duplicate(true), "enemy_losses" : enemy_losses.duplicate(true), "deployed" : deployed.duplicate(true), "stock" : stock.duplicate(true), "enemy_stock" : enemy_stock.duplicate(true), "division_reserves":_division_reserves.duplicate(true), "victory" : victory, "blue_score" : blue_score, "red_score" : red_score, "blue_victory_target" : blue_victory_target, "red_victory_target" : red_victory_target, "result" : result, "result_grade" : victory_grade, "victory_grade" : victory_grade, "mode" : battle_mode, "elapsed" : elapsed, "requisition" : requisition, "group_id" : battle_settings.get("group_id", "")}
	if save_field:
		var owners : Dictionary = {}
		for zone in zones:
			owners[str(zone.id)] = int(zone.owner)
		report.contact_field = {"terrain_profile": terrain_profile, "positions": positions, "zones": owners,
			"frontline": Marshalls.raw_to_base64(frontline.snapshot_grid().owners)}
	return report


func _add_effect(position : Vector2, endpoint : Vector2, kind : String, team : int, duration : float, emit_visual : bool = true) -> void:
	effects.append({"pos" : position, "to" : endpoint, "kind" : kind, "team" : team, "life" : duration, "max_life" : duration})
	if emit_visual and kind in ["explosion", "smoke"]:
		_emit_visual_event(kind, position, endpoint, team, {"weapon_kind" : kind, "travel_time" : 0.0})


func _emit_visual_event(kind : String, position : Vector2, endpoint : Vector2, team : int, extra : Dictionary = {}) -> int:
	event_seq += 1
	var event : Dictionary = {"id" : event_seq, "kind" : kind, "pos" : position, "to" : endpoint, "team" : team, "weapon_kind" : "", "travel_time" : 0.0, "speed" : 0.0, "unit_id" : -1, "target_id" : -1, "sim_time" : elapsed}
	event.merge(extra, true)
	visual_events.append(event)
	if visual_events.size() > 512:
		visual_events.pop_front()
	return event_seq


func events_after(last_id : int) -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	for event in visual_events:
		if int(event.id) > last_id:
			result.append(event)
	return result


func _is_forest(position : Vector2) -> bool:
	return terrain_at(position) == "forest"


func _log(message : String) -> void:
	messages.push_front(message)
	while messages.size() > 6:
		messages.pop_back()
