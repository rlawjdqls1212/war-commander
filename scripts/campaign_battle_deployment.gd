extends RefCounted

const StrategicTerrain = preload("res://scripts/panmunjom_strategic_terrain.gd")
const Scenario = preload("res://scripts/scenario_panmunjom_1976.gd")
const Navigation = preload("res://scripts/unit_navigation.gd")
const CENTRE := Vector2(1200, 800)
const APPROACH_NAMES := ["동쪽 진입로", "남동쪽 진입로", "남쪽 진입로", "남서쪽 진입로", "서쪽 진입로", "북서쪽 진입로", "북쪽 진입로", "북동쪽 진입로"]


# Each distinct road of approach gets an entry zone. Multiple formations that
# used the same road share the zone. The first zone replaces the team's home
# so AI, reinforcement routing and frontline scoring use the same geometry.
static func configure(sector : String, origins : Dictionary, rosters : Array, terrain, zones : Array, home_indices : Array, authored_mission : bool) -> Dictionary:
	if origins.is_empty():
		return {}
	var locations : Dictionary = StrategicTerrain.new().get_sector_positions()
	if not locations.has(sector):
		return {}
	var formations : Array[Dictionary] = [{}, {}]
	var headings : Array[Dictionary] = [{}, {}]
	var approach : Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	for team in [0, 1]:
		for record in rosters[team]:
			var id : String = str(record.get("division_id", ""))
			if id.is_empty() or formations[team].has(id):
				continue
			var origin : String = str(origins.get(id, ""))
			if origin == sector or not locations.has(origin):
				origin = ""
			formations[team][id] = origin
			if not origin.is_empty() and not headings[team].has(origin):
				var bearing : Vector2 = Vector2(locations[sector]).direction_to(locations[origin])
				headings[team][origin] = bearing
				approach[team] += bearing
	if headings[0].is_empty() and headings[1].is_empty():
		return {}

	var origin_names := {}
	for strategic_sector in Scenario.sectors():
		origin_names[strategic_sector.id] = strategic_sector.name
	var by_division : Dictionary = {}
	for team in [0, 1]:
		var home_index : int = int(home_indices[team])
		var home : Dictionary = zones[home_index]
		var native_bearing := CENTRE.direction_to(home.pos)
		var opposing_approach := approach[1 - team].normalized()
		var garrison_bearing := -opposing_approach if not opposing_approach.is_zero_approx() else native_bearing
		var by_origin : Dictionary = {}
		for id in formations[team]:
			var origin : String = formations[team][id]
			if not by_origin.has(origin):
				var garrison := origin.is_empty()
				var bearing : Vector2 = garrison_bearing if garrison else headings[team][origin]
				if not garrison:
					bearing = _separate_opposed_approach(bearing, team, headings[1 - team])
				var zone : Dictionary
				if garrison and authored_mission and native_bearing.dot(opposing_approach) < 0.35:
					zone = home.duplicate(true)
				else:
					zone = _entry_zone(terrain, team, origin, bearing, garrison)
					zone.name = str(origin_names.get(origin, "주둔지"))
				var direction := CENTRE.direction_to(zone.entry_pos)
				zone["approach_name"] = APPROACH_NAMES[posmod(roundi(direction.angle() / (PI / 4.0)), 8)]
				if by_origin.is_empty():
					zones[home_index] = zone
				else:
					zones.append(zone)
				by_origin[origin] = zone
			by_division[id] = by_origin[origin]
	return by_division


# Both sides can arrive from one strategic direction. Give them distinct
# lanes on that edge while keeping each force on its side of the battlefield.
static func _separate_opposed_approach(bearing : Vector2, team : int, opposing : Dictionary) -> Vector2:
	const MIN_SEPARATION := PI / 4.0
	var nearest_angle := PI
	for other in opposing.values():
		var angle := bearing.angle_to(other)
		if absf(angle) < absf(nearest_angle):
			nearest_angle = angle
	if absf(nearest_angle) >= MIN_SEPARATION:
		return bearing
	var away := -1.0 if team == 0 else 1.0
	if not is_zero_approx(nearest_angle):
		away = -signf(nearest_angle)
	return bearing.rotated(away * (MIN_SEPARATION - absf(nearest_angle)) * 0.5)


static func _entry_zone(terrain, team : int, origin : String, bearing : Vector2, garrison : bool) -> Dictionary:
	var edge_distance := 1.0 / maxf(absf(bearing.x) / CENTRE.x, absf(bearing.y) / CENTRE.y)
	var edge := CENTRE + bearing * edge_distance
	var mouth := Navigation.find_free_position(CENTRE.lerp(edge, 0.89), [], "tank", terrain)
	var centre := Navigation.find_free_position(CENTRE.lerp(edge, 0.50 if garrison else 0.72), [], "tank", terrain)
	var corners := PackedVector2Array()
	for i in range(16):
		corners.append(centre + Vector2.from_angle(TAU * i / 16.0) * 155.0)
	for offset in [Vector2(-28,-28), Vector2(28,-28), Vector2(28,28), Vector2(-28,28)]:
		corners.append(mouth + offset)
	var identifier := "entry_%d_%s" % [team, origin]
	return {"id": identifier,
		"entry_team": team, "owner": team, "pos": centre, "entry_pos": mouth,
		"air_entry_pos": mouth, "ground_entry": true, "air_entry": true, "income": 0,
		"capture": 1.0 if team == 0 else -1.0, "command_ids": [], "radius": 155.0,
		"polygon": Geometry2D.convex_hull(corners)}


static func position(zone : Dictionary, index : int) -> Vector2:
	var centre : Vector2 = zone.pos
	# Fill the staging area outwards so a large garrison does not form a long
	# column extending beyond its deployment boundary.
	var direction := centre.direction_to(CENTRE).rotated(float(index) * PI * (3.0 - sqrt(5.0)))
	return centre + direction * (24.0 * sqrt(float(index)))
