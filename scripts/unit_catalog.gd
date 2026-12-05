extends RefCounted



const REAL_METERS_PER_MAP_UNIT : float = 5.0
const CATEGORIES : Array[String] = ["LOG", "INF", "REC", "TNK", "SUP", "VEH", "HEL", "AIR"]
const SCENARIO_YEAR : int = 1976
const XK1_TRIAL_COUNT : int = 2




const SQUAD_SIZES : Dictionary = {
	"infantry" : [10, 10],
	"light_infantry" : [7, 8],
	"field_engineers" : [8, 8],
	"mg_team" : [3, 4],
	"recon_inf" : [5, 2],
	"command_inf" : [5, 5],
	"atgm" : [2, 2]
}


static func squad_size(kind : String, team : int = 0) -> int:
	var counts : Array = SQUAD_SIZES.get(kind, [0, 0])
	return int(counts[clampi(team, 0, 1)])


static func weapon(label : String, kind : String, meters : float, ap : float, he : float, accuracy : float, reload_time : float, rounds : int, targets : Array[String], stabilizer : float = 0.0, splash : float = 0.0, radar : bool = false) -> Dictionary:
	return {"name" : label, "kind" : kind, "range" : meters / REAL_METERS_PER_MAP_UNIT, "real_range" : meters, "ap" : ap, "he" : he, "accuracy" : accuracy, "reload" : reload_time, "ammo" : rounds, "max_ammo" : rounds, "targets" : targets, "stabilizer" : stabilizer, "splash" : splash, "radar" : radar, "cooldown" : 0.0, "enabled" : true, "aim_time" : 0.2, "aim_progress" : 0.0, "aim_key" : "", "salvo_size" : 1, "burst_remaining" : 0, "salvo_reload" : reload_time}


static func _air_weapon(label : String, kind : String, ground_m : float, heli_m : float, plane_m : float, ap : float, he : float, accuracy : float, reload_time : float, rounds : int, targets : Array[String], splash : float = 0.0, aim_t : float = 0.1) -> Dictionary:
	var max_m : float = maxf(ground_m if targets.has("ground") else 0.0, maxf(heli_m if targets.has("helicopter") else 0.0, plane_m if targets.has("plane") else 0.0))
	var w : Dictionary = weapon(label, kind, max_m, ap, he, accuracy, reload_time, rounds, targets, 1.0, splash, false)
	w["ranges"] = {"ground" : ground_m / REAL_METERS_PER_MAP_UNIT, "helicopter" : heli_m / REAL_METERS_PER_MAP_UNIT, "plane" : plane_m / REAL_METERS_PER_MAP_UNIT}
	w["aim_time"] = aim_t
	return w


static func entry(label : String, red_label : String, short_label : String, category : String, cost : int, speed_value : float, optics : float, armor : Array, weapons : Array[Dictionary], extras : Dictionary = {}) -> Dictionary:
	var main_weapon : Dictionary = weapons[0] if not weapons.is_empty() else {}
	var result : Dictionary = {"name" : label, "red_name" : red_label, "short_name" : short_label, "category" : category, "cost" : cost, "hp" : 10.0, "speed" : speed_value, "road_speed" : speed_value * 1.6, "real_speed" : speed_value * 2.2, "optics" : optics / REAL_METERS_PER_MAP_UNIT, "real_optics" : optics, "stealth" : 1.0, "armor" : {"front" : armor[0], "side" : armor[1], "rear" : armor[2], "top" : armor[3]}, "weapons" : weapons, "range" : main_weapon.get("range", 0.0), "real_range" : main_weapon.get("real_range", 0.0), "damage" : maxf(float(main_weapon.get("ap", 0.0)), float(main_weapon.get("he", 0.0))), "reload" : main_weapon.get("reload", 1.0), "ammo" : main_weapon.get("ammo", 0), "fuel" : 100.0, "fuel_burn" : 0.035, "domain" : "ground", "command" : false, "transport" : false, "supply" : 0.0, "ecm" : 0.0, "color" : Color("93c8bc"), "availability" : 8}
	result.merge(extras, true)
	return result


# This roster is a period reconstruction. Costs, ranges, damage and unit counts
# are tactical game values, not a claim about the exact Paul Bunyan order of battle.
static func build() -> Dictionary:
	var ground : Array[String] = ["ground"]
	var air : Array[String] = ["helicopter", "plane"]
	var all_targets : Array[String] = ["ground", "helicopter", "plane"]
	var catalog : Dictionary = {}
	catalog.infantry = entry("한미 경비 소총분대", "인민군 경비분대", "경비분대", "INF", 15, 6, 1500, [0,0,0,0], [weapon("M16A1 소총", "small_arms", 525, 0, 2.0, 0.6, 1.4, 240, ground, 0.4), weapon("M72 LAW", "heat", 525, 12, 1, 0.45, 6, 6, ground)], {"stealth":1.5, "real_speed":29.7, "fuel_burn":0.0, "availability":20})
	catalog.recon_inf = entry("한국군 특전 경계조", "인민군 정찰조", "특전 경계", "REC", 30, 6, 3000, [0,0,0,0], [weapon("M16A1 / M60", "small_arms", 875, 0, 2.8, 0.7, 2.0, 180, ground)], {"stealth":2.0, "real_speed":33.0, "fuel_burn":0.0, "availability":6})
	catalog.command_inf = entry("현장 지휘조", "경비 지휘조", "지휘조", "LOG", 75, 6, 2000, [0,0,0,0], [weapon("M16A1 소총", "small_arms", 525, 0, 1.5, 0.6, 1.8, 120, ground)], {"command":true, "real_speed":29.7, "fuel_burn":0.0, "availability":3})
	catalog.tank = entry("M48A1 패튼 · 후방 예비", "T-55 전차", "M48A1", "TNK", 55, 8, 2000, [9,4,2,1], [weapon("90mm M41 전차포", "ke", 1750, 10, 3, 0.55, 7.5, 54, ground, 0.15), weapon(".50 M2 기관총", "small_arms", 875, 1, 1.2, 0.5, 0.8, 250, ground)], {"real_speed":45.0, "availability":4})
	catalog.recon = entry("M151 경계 지프", "BRDM-2 정찰차", "M151", "REC", 20, 10, 3000, [0,0,0,0], [weapon("7.62mm M60", "small_arms", 875, 0, 1.4, 0.6, 0.75, 250, ground)], {"real_speed":72.0, "hp":5.0, "availability":6})
	catalog.transport = entry("M113 병력수송장갑차", "BTR-60PB 수송차", "M113", "VEH", 15, 10, 1600, [2,1,1,1], [weapon(".50 M2 기관총", "small_arms", 875, 1, 1.5, 0.5, 0.8, 250, ground)], {"real_speed":64.0, "transport":true, "capacity":1, "cargo_type":"infantry", "availability":8})
	catalog.supply = entry("M35 두돈반 보급차", "ZIL-157 보급차", "M35 보급", "LOG", 20, 10, 1300, [0,0,0,0], [], {"real_speed":65.0, "fuel_move_duration":800.0, "supply":1600.0, "hp":5.0, "availability":6})
	catalog.fob = entry("캠프 키티호크 보급소", "후방 보급소", "FOB", "LOG", 75, 0, 1600, [1,1,1,1], [], {"real_speed":0.0, "supply":6000.0, "fuel_burn":0.0, "availability":1})
	catalog.command = entry("M577 지휘장갑차", "BRDM 지휘차", "M577", "LOG", 90, 10, 2000, [2,1,1,1], [], {"real_speed":64.0, "command":true, "availability":0, "deployable":false})
	var howitzer := weapon("155mm M185 고폭탄", "artillery", 18100, 0, 7, 0.4, 8.0, 28, ground, 0, 22.0)
	howitzer.merge({"aim_time":10.0, "min_range":120.0, "supply_cost":40.0}, true)
	catalog.artillery = entry("미군 M109A1 155mm · 후방", "BM-21 122mm 다연장포", "M109A1", "SUP", 80, 8, 1300, [2,1,1,1], [howitzer], {"real_speed":56.0, "availability":3})
	var field_gun := weapon("105mm M1 고폭탄", "artillery", 11270, 0, 4.5, 0.42, 9.0, 32, ground, 0, 17.0)
	field_gun.merge({"aim_time":0.15, "min_range":80.0, "supply_cost":25.0}, true)
	catalog.towed_artillery = entry("M101A1 105mm 견인곡사포", "D-44 85mm 지원포", "M101A1", "SUP", 40, 0, 1500, [0,0,0,0], [field_gun], {"real_speed":6.0, "towed":true, "setup_time":1.0, "crew_size":6, "hp":6.0, "fuel_burn":0.0, "availability":4})
	var recoilless := weapon("M40A1 106mm 성형작약탄", "heat", 1100, 16, 3.5, 0.6, 7.0, 18, ground, 0, 4.0)
	recoilless.merge({"aim_time":0.15, "supply_cost":16.0, "sound_category":"cannon", "projectile_style":"shell", "projectile_speed":300.0}, true)
	catalog.towed_at = entry("M40A1 106mm 무반동포", "B-10 82mm 무반동포", "M40A1", "VEH", 25, 0, 1800, [0,0,0,0], [recoilless], {"real_speed":10.0, "towed":true, "setup_time":2.0, "crew_size":3, "hp":3.0, "fuel_burn":0.0, "availability":4})
	catalog.atgm = entry("BGM-71A TOW 대전차반", "9M14 말륫카 대전차반", "TOW", "INF", 35, 5, 2000, [0,0,0,0], [weapon("BGM-71A TOW", "atgm", 3000, 18, 1, 0.6, 8, 8, ground)], {"real_speed":23.1, "stealth":1.7, "fuel_burn":0.0, "availability":3})
	catalog.aa = entry(
		"M163 자주방공포", "ZSU-57-2 자주방공포", "M163", "SUP", 35, 9, 2000, [2,1,1,1],
		[weapon("20mm M168 발칸", "autocannon", 1575, 1, 1.2, 0.45, 0.45, 400, all_targets)],
		{"real_speed":64.0, "availability":2, "red_short_name":"ZSU-57-2",
		 "role_description":"이동 가능한 방공포입니다. 정차하면 적 항공기와 지상 병력에 연사합니다."}
	)
	catalog.radar_aa = entry(
		"HAWK 견인식 지대공미사일", "S-75 견인식 지대공미사일", "HAWK", "SUP", 70, 0, 3500, [0,0,0,0],
		[weapon("MIM-23A HAWK", "sam", 4200, 0, 6, 0.6, 7, 3, air, 0, 0, true)],
		{"real_speed":0.0, "radar":true, "towed":true, "setup_time":1.5, "crew_size":4, "availability":2, "fuel_burn":0.0, "red_short_name":"S-75",
		 "role_description":"견인차로 이동합니다. U로 발사대를 전개하고, 발사대와 견인차를 함께 선택해 L로 다시 연결합니다."}
	)
	var rockets := weapon("2.75인치 FFAR 로켓", "heat", 2100, 0, 2.5, 0.3, 0.2, 38, ground, 0.5, 3.8)
	rockets["forward_half_arc"] = deg_to_rad(6.0)
	rockets["projectile_style"] = "rocket"
	catalog.helicopter = entry("미군 AH-1G 코브라", "Mi-4 지원헬기", "AH-1G", "HEL", 70, 20, 3000, [0,0,0,0], [rockets, weapon("7.62mm M134 미니건", "small_arms", 1050, 0, 1.3, 0.5, 0.4, 250, ["ground", "helicopter"], 0.6)], {"real_speed":277.0, "domain":"helicopter", "hp":6.0, "availability":3})
	catalog.plane = entry("미군 F-4E 팬텀 II · 지원", "MiG-21MF 지상지원", "F-4E", "AIR", 90, 50, 3500, [0,0,0,0], [weapon("Mk 82 500lb 폭탄", "bomb", 2100, 0, 9, 0.55, 1.0, 6, ground, 1.0, 24.0), weapon("AIM-9J 사이드와인더", "aam", 3500, 0, 4.5, 0.5, 2, 2, air, 1), weapon("20mm M61A1 발칸", "autocannon", 2100, 1, 1.0, 0.45, 0.45, 50, all_targets, 1)], {"real_speed":950.0, "domain":"plane", "ecm":0.15, "availability":2})
	catalog.fighter = entry("미군 F-4E 팬텀 II · 제공", "MiG-21MF 요격기", "F-4E", "AIR", 115, 60, 4000, [0,0,0,0], [_air_weapon("AIM-7E 스패로", "aam", 0, 4550, 7000, 0, 6, 0.5, 1.6, 4, air), _air_weapon("AIM-9J 사이드와인더", "aam", 0, 2800, 3500, 0, 4.5, 0.5, 1.4, 4, air), _air_weapon("20mm M61A1 발칸", "autocannon", 2100, 1575, 2450, 1, 1.2, 0.45, 0.35, 60, all_targets)], {"real_speed":1100.0, "domain":"plane", "ecm":0.15, "availability":2})
	# Keep the legacy type addressable for old tooling, with no modern SEAD unit.
	catalog.sead = catalog.plane.duplicate(true)
	catalog.sead.merge({"name":"F-4E 예비기 · 비활성", "availability":0, "deployable":false}, true)
	var truck : Dictionary = catalog.supply.duplicate(true)
	truck.merge({"name":"M35 두돈반 이동차량", "red_name":"ZIL-157 이동차량", "short_name":"M35", "category":"VEH", "cost":10, "transport":true, "capacity":1, "cargo_type":"towed", "supply":0.0, "availability":0, "package_only":true}, true)
	catalog.truck = truck
	catalog.light_infantry = entry(
		"한국군 경보병분대", "인민군 경보병조", "경보병", "INF", 10, 6, 1750, [0,0,0,0],
		[catalog.infantry.weapons[0].duplicate(true)],
		{"real_speed":36.0, "stealth":1.8, "fuel_burn":0.0, "availability":12, "red_short_name":"경보병조",
		 "role_description":"빠르게 이동하는 소총분대입니다. 일반 경비분대보다 인원이 적습니다."}
	)
	catalog.mg_team = entry(
		"미군 기관총반", "인민군 기관총조", "기관총반", "INF", 20, 5, 1500, [0,0,0,0],
		[weapon("기관총", "small_arms", 875, 0, 2.4, 0.62, 0.9, 220, ground)],
		{"real_speed":24.0, "stealth":1.4, "fuel_burn":0.0, "availability":5, "red_short_name":"기관총조",
		 "role_description":"소수 인원이 기관총으로 아군 보병을 지원합니다."}
	)
	catalog.scout_helicopter = entry(
		"미군 관측헬기", "인민군 연락헬기", "관측헬기", "HEL", 35, 18, 4250, [0,0,0,0], [],
		{"real_speed":220.0, "domain":"helicopter", "hp":4.0, "availability":3, "red_short_name":"연락헬기",
		 "role_description":"무장 없이 넓은 지역을 관측하는 헬기입니다."}
	)
	catalog.heavy_transport = entry(
		"M35 병력수송 트럭", "ZIL-157 병력수송 트럭", "M35 수송", "VEH", 15, 9, 1250, [0,0,0,0], [],
		{"real_speed":62.0, "fuel_move_duration":800.0, "hp":5.0, "transport":true, "capacity":2,
		 "cargo_type":"infantry", "availability":5, "red_short_name":"ZIL 수송",
		 "role_description":"보병 두 부대를 함께 태울 수 있는 비무장 트럭입니다."}
	)
	catalog.support_tank = entry(
		"M48 보병지원전차", "T-55 보병지원전차", "M48 지원", "TNK", 45, 8, 1650, [8,4,2,1],
		[weapon("지원전차포", "ke", 1400, 3, 4.5, 0.52, 6.2, 34, ground, 0.15, 5.0),
		 catalog.tank.weapons[1].duplicate(true)],
		{"real_speed":40.0, "availability":3, "red_short_name":"T-55 지원",
		 "role_description":"보병 지원에 맞춰 고폭 화력을 높이고 장갑 관통력을 낮춘 전차입니다."}
	)
	catalog.reserve_tank = entry(
		"한국군 M47 패튼", "인민군 T-34-85", "M47", "TNK", 35, 7, 1500, [6,3,2,1],
		[weapon("예비 전차포", "ke", 1400, 7, 3, 0.48, 7.8, 36, ground, 0.1),
		 catalog.tank.weapons[1].duplicate(true)],
		{"real_speed":37.0, "availability":3, "red_short_name":"T-34-85",
		 "role_description":"적은 배치 포인트로 부를 수 있는 예비 전차입니다."}
	)
	catalog.field_engineers = entry(
		"한국군 야전공병분대", "인민군 야전공병분대", "야전공병", "INF", 20, 6, 1400, [0,0,0,0],
		[catalog.infantry.weapons[0].duplicate(true)],
		{"real_speed":31.0, "stealth":1.5, "fuel_burn":0.0, "availability":4, "red_short_name":"야전공병",
		 "role_description":"장갑차를 타고 도착합니다. 하차한 공병은 연막을 펼치고 목표 지구를 확보할 수 있습니다."}
	)
	catalog.xk1_trial = entry(
		"ADD XK1 시제전차", "", "XK1", "TNK", 85, 9, 2100, [11,5,2,1],
		[weapon("시제 전차포", "ke", 1750, 12, 3, 0.64, 7.2, 24, ground, 0.25),
		 catalog.tank.weapons[1].duplicate(true)],
		{"real_speed":48.0, "fuel_move_duration":900.0, "availability":0, "issue_limit":XK1_TRIAL_COUNT,
		 "story_only":true, "story_mission":"kaesong_capture", "exclusive_team":0, "red_short_name":"",
		 "role_description":"개성 임무에 XK1 시제차 두 대를 요청할 수 있습니다. 잃은 시제차는 교체할 수 없습니다."}
	)
	catalog.k1 = entry(
		"K1 주력전차", "", "K1", "TNK", 90, 10, 2100, [12,5,2,1],
		[weapon("105mm 강선포", "ke", 1750, 13, 3, 0.65, 7, 32, ground, 0.45),
		 catalog.tank.weapons[1].duplicate(true)],
		{"real_speed":55.0, "availability":0, "exclusive_team":0,
		 "role_description":"수도기계화보병사단의 K1입니다. 사단을 임무 지역에 배치하면 선발 전차와 예비 전차를 쓸 수 있습니다."}
	)
	for kind in catalog:
		var unit : Dictionary = catalog[kind]
		unit["smoke_charges"] = 2 if unit.category == "TNK" or kind in ["command", "transport", "field_engineers"] else 0
		unit["scenario_year"] = SCENARIO_YEAR
		unit["source"] = {"era":"1976", "verified":[], "inferred":["period_reconstruction", "tactical_balance", "not_exact_operation_oob"]}
		if kind == "xk1_trial":
			unit["source"] = {"era":"alternate_1976", "verified":["PV1_received_in_Korea_1984"], "inferred":["fictional_early_arrival", "tactical_balance"]}
		elif kind == "k1":
			unit["source"] = {"era":"alternate_1976", "verified":[], "inferred":["fictional_early_arrival", "tactical_balance"]}
		unit["cost_is_inferred"] = true
		unit["optical_strength"] = int(float(unit.optics) / 5.0)
		_normalize_motion(unit)
		if SQUAD_SIZES.has(kind):
			unit["squad_size"] = squad_size(kind)
			unit["enemy_squad_size"] = squad_size(kind, 1)
			unit["hp"] = float(unit.squad_size)
			unit["enemy_hp"] = float(unit.enemy_squad_size)
		if SQUAD_SIZES.has(kind) and kind != "command_inf" : unit["transport_type"] = "transport"
		if bool(unit.get("towed", false)) : unit["transport_type"] = "truck"
		var red : Dictionary = unit.duplicate(true)
		red["name"] = str(unit.red_name)
		red["short_name"] = unit.get("red_short_name", str(unit.red_name).split(" ")[0])
		if kind in ["infantry", "recon_inf", "command_inf"]:
			red["weapons"] = [weapon("AKM / RPD", "small_arms", 525, 0, 2.0, 0.55, 1.5, 240, ground, 0.35)]
		elif kind in ["light_infantry", "field_engineers"]:
			red["weapons"] = [weapon("AKM", "small_arms", 525, 0, 2.0, 0.55, 1.5, 240, ground, 0.35)]
		elif kind == "mg_team":
			red["weapons"] = [weapon("RPD", "small_arms", 875, 0, 2.2, 0.56, 0.85, 200, ground)]
		elif kind == "support_tank":
			red.weapons[0].merge({"he":5.0, "reload":7.0, "salvo_reload":7.0}, true)
			red.weapons[1] = weapon("기관총", "small_arms", 875, 0, 1.4, 0.5, 0.9, 220, ground)
		elif kind == "reserve_tank":
			red.weapons[1] = weapon("기관총", "small_arms", 875, 0, 1.4, 0.5, 0.9, 220, ground)
			red["armor"] = {"front":5, "side":3, "rear":2, "top":1}
		elif kind in ["xk1_trial", "k1"]:
			red["deployable"] = false
			red["weapons"] = []
		elif kind == "tank":
			red["weapons"] = [weapon("100mm D-10T 전차포", "ke", 1750, 11, 3, 0.5, 8.5, 43, ground, 0.2)]
			red["armor"] = {"front":8,"side":4,"rear":2,"top":1}
		elif kind == "transport":
			red["weapons"] = [weapon("14.5mm KPVT", "autocannon", 1050, 2, 1.4, 0.45, 0.7, 250, ground)]
		elif kind == "atgm":
			red["weapons"] = [weapon("9M14 말륫카", "atgm", 3000, 16, 1, 0.4, 10, 6, ground)]
		elif kind == "helicopter":
			red["weapons"] = []
			red["availability"] = 0
			red["deployable"] = false
		elif kind == "recon":
			red["weapons"] = [weapon("14.5mm KPVT", "autocannon", 1050, 2, 1.3, 0.5, 0.7, 200, ground)]
		elif kind == "aa":
			red["weapons"] = [weapon("57mm S-68 쌍열포", "autocannon", 2100, 3, 2.0, 0.4, 1.4, 200, all_targets)]
		elif kind == "artillery":
			red["weapons"] = [weapon("122mm M-21OF 로켓", "artillery", 20400, 0, 5, 0.3, 0.5, 40, ground, 0, 26)]
			red.weapons[0].merge({"aim_time":10.0,"salvo_size":8,"salvo_reload":24.0},true)
		elif kind == "towed_artillery":
			red["weapons"] = [weapon("85mm D-44 고폭탄", "artillery", 15650, 0, 4, 0.4, 10, 32, ground, 0, 15)]
		elif kind == "towed_at":
			red["weapons"] = [weapon("82mm B-10 성형작약탄", "heat", 900, 11, 3, 0.5, 8, 18, ground)]
		elif kind in ["plane", "fighter", "sead"]:
			red["weapons"] = [_air_weapon("R-3S 적외선 미사일", "aam", 0, 2400, 3500, 0, 4, 0.4, 2, 4, air), _air_weapon("23mm GSh-23L", "autocannon", 1750, 1400, 2100, 1, 1.1, 0.4, 0.4, 50, all_targets)]
			if kind == "plane" : red.weapons.push_front(weapon("FAB-250 폭탄", "bomb", 1750, 0, 7, 0.45, 1, 2, ground, 1, 20))
			red["ecm"] = 0.0
		elif kind == "radar_aa":
			red["weapons"] = [weapon("V-750 S-75", "sam", 4200, 0, 6, 0.5, 9, 3, air, 0, 0, true)]
		_refresh_primary(red)
		unit["red_variant"] = red
		_refresh_primary(unit)
	return catalog


static func _normalize_motion(unit : Dictionary) -> void:
	var kmh : float = float(unit.real_speed)
	unit["speed"] = kmh / 3.6 / REAL_METERS_PER_MAP_UNIT
	var road_multiplier : float = 1.4 if unit.domain == "ground" and float(unit.fuel_burn) > 0 else 1.0
	unit["road_speed"] = float(unit.speed) * road_multiplier
	unit["real_road_speed"] = kmh * road_multiplier
	if float(unit.fuel_burn) > 0:
		# Ground reserves cover a full tactical-map advance. Long detours and
		# repeated movement still require the existing finite supply system.
		var duration : float = 180.0 if unit.domain == "plane" else 500.0 if unit.domain == "helicopter" else 1200.0
		unit["fuel_move_duration"] = float(unit.get("fuel_move_duration",duration))
		unit["fuel_burn"] = 100.0 / float(unit.fuel_move_duration) if unit.domain != "ground" else 100.0 / maxf(1.0, float(unit.speed) * float(unit.fuel_move_duration))


static func _refresh_primary(unit : Dictionary) -> void:
	var primary : Dictionary = unit.weapons[0] if not unit.weapons.is_empty() else {}
	unit["range"] = float(primary.get("range", 0.0))
	unit["real_range"] = float(primary.get("real_range", 0.0))
	unit["ammo"] = int(primary.get("ammo", 0))
	unit["reload"] = float(primary.get("reload", 1.0))
	unit["damage"] = maxf(float(primary.get("ap", 0.0)), float(primary.get("he", 0.0)))


# Equipment provenance belongs to the alternate-history campaign. It does not
# claim these shipments took place during the real 1976 crisis.
static func variant_definition(definition : Dictionary, record : Dictionary, team : int = 0) -> Dictionary:
	var result : Dictionary = definition.duplicate(true)
	var identifier : String = str(record.get("equipment_variant", ""))
	if team != 1 or identifier.is_empty(): return result
	var variants : Dictionary = {
		"type59":{"name":"중국 지원 59식 전차","short_name":"59식","support_origin":"china","model_id":"type59_t55_family_proxy","introduction_year":1959},
		"chinese_type59":{"name":"중국 지원 59식 전차","short_name":"59식","support_origin":"china","model_id":"type59_t55_family_proxy","introduction_year":1959},
		"type56":{"name":"중국 지원 56식 소총분대","short_name":"56식 분대","support_origin":"china","introduction_year":1956},
		"chinese_type56":{"name":"중국 지원 56식 소총분대","short_name":"56식 분대","support_origin":"china","introduction_year":1956},
		"chinese_supply":{"name":"중국 지원 CA-30 보급차","short_name":"CA-30","support_origin":"china","introduction_year":1958},
		"soviet_t55":{"name":"소련 지원 T-55 전차","short_name":"T-55","support_origin":"ussr","introduction_year":1958},
		"soviet_btr60":{"name":"소련 지원 BTR-60PB","short_name":"BTR-60PB","support_origin":"ussr","introduction_year":1966},
		"soviet_bm21":{"name":"소련 지원 BM-21 다연장포","short_name":"BM-21","support_origin":"ussr","introduction_year":1963},
		"soviet_mig21":{"name":"소련 지원 MiG-21MF","short_name":"MiG-21MF","support_origin":"ussr","introduction_year":1970},
		"soviet_supply":{"name":"소련 지원 ZIL-157 보급차","short_name":"ZIL-157","support_origin":"ussr","introduction_year":1958}
	}
	if not variants.has(identifier): return result
	result.merge(variants[identifier],true)
	result["red_name"] = result.name
	result["equipment_variant"] = identifier
	result["fictional_support"] = true
	var ground : Array[String] = ["ground"]
	if identifier in ["type59","chinese_type59"]:
		result["weapons"] = [weapon("59식 100mm 전차포","ke",1750,10,3,0.5,8.5,43,ground,0.15)]
	elif identifier in ["type56","chinese_type56"]:
		result["weapons"] = [weapon("56식 소총 / RPD","small_arms",525,0,2.0,0.55,1.5,240,ground,0.35)]
	result.source.inferred.append("fictional_covert_support")
	_refresh_primary(result)
	return result



