extends RefCounted

const ID : String = "panmunjom_1976"
const TITLE : String = "판문점 1976 · 폴 버니언 작전"
const START_DATE : Dictionary = {"year" : 1976, "month" : 8, "day" : 18}
const OPERATION_DAY : int = 4
const MAX_CAMPAIGN_DAYS : int = 14
const HOME_SECTOR : String = "camp_kitty_hawk"
const MISSION_SECTOR : String = "jsa"
const ENGINEER_UID : String = "paul_bunyan_engineers"
const TREE_POINT := Vector2(1180, 620)
const EXTRACTION_POINT := Vector2(1980, 1320)
const CUTTING_DURATION : float = 45.0
const WORK_RADIUS : float = 55.0
const SECURITY_RADIUS : float = 160.0
const EXTRACTION_RADIUS : float = 70.0
const OBJECTIVE : String = "공병 작업반을 보호해 미루나무를 제거하고 캠프 키티호크 방면으로 안전하게 철수하십시오."
const OPENING_LOG : String = "8월 18일 판문점 작업반이 공격받았습니다. 8월 21일 폴 버니언 작전에서 공병을 호송합니다."
const TIMEOUT_MESSAGE : String = "임무 실패 · 제한 시간 내 공병 철수 미완료"
const PLAYABLE_TYPES : Array[String] = ["tank", "infantry", "recon", "aa", "radar_aa", "artillery", "towed_artillery", "towed_at", "supply", "transport", "truck", "atgm", "helicopter", "plane", "fighter", "fob", "recon_inf", "light_infantry", "mg_team", "scout_helicopter", "heavy_transport", "support_tank", "reserve_tank", "field_engineers", "xk1_trial", "k1"]
const Transport = preload("res://scripts/infantry_transport.gd")
const GameLocale = preload("res://scripts/game_locale.gd")


static func missions() -> Array[Dictionary]:
	return [
		{
			"id": "paul_bunyan",
			"title": "폴 버니언 작전",
			"sector": "jsa",
			"date": "1976-08-21",
			"day": 4,
			"fictional": false,
			"terrain_profile": "jsa",
			"group_id": "engineer_task_force",
			"enemy_id": "kpa_jsa",
			"objective": OBJECTIVE,
			"briefing": "8월 21일 아침, 사흘 전 중단된 작업을 마치기 위해 공병대가 판문점으로 돌아갑니다.",
			"us_plan": "작업 지점에서 수송차를 선택하고 U로 공병을 내리십시오. 공병이 나무 곁에 멈춰 있고 경호 병력이 가까이 있으면 45초 동안 벌목이 진행됩니다.",
			"intelligence": "벌목이 끝나면 철수 지점이 표시됩니다. 공병은 도보 또는 차량으로 복귀할 수 있습니다.",
			"aftermath": "공병 작업반이 캠프 키티호크로 복귀했습니다."
		},
		{
			"id": "border_breakthrough",
			"title": "제2장 · 확전선 돌파",
			"sector": "northern_approach",
			"date": "1976-08-22",
			"day": 5,
			"fictional": true,
			"terrain_profile": "jsa",
			"group_id": "rear_reserve",
			"enemy_id": "kpa_reserve",
			"objective": "북측 접근로의 경계 거점을 확보하고 30초 동안 유지하십시오.",
			"briefing": "21일 저녁, 연락병 두 명이 정시 교신을 놓쳤습니다. 북측 연락관은 두 사람을 찾으면 검문소에서 인계하겠다고 답했습니다. 교대 일지에는 인계 장소만 적혔고, 다음 당직자는 두 사람이 이미 그곳에 있다고 판단해 경비대를 보냈습니다.",
			"us_plan": "북측 검문소 안에 아군 지상 전투부대를 두고 30초 동안 유지하십시오.",
			"intelligence": "아군이 모두 떠나거나 상대 경비 병력이 들어오면 유지 시간이 초기화됩니다.",
			"aftermath": "문산 정비소에서 전화가 왔습니다. 연락병 둘은 고장 난 지프와 함께 무사히 돌아왔습니다. 그사이 양측 경비대가 검문소에서 마주쳤고, 어느 쪽도 먼저 철수하라는 명령을 받지 못했습니다. 북측은 개성행 도로를 군용 차량에만 열었습니다."
		},
		{
			"id": "covert_supply",
			"title": "제3장 · 비밀 보급선 차단",
			"sector": "kaesong_depot",
			"date": "1976-08-24",
			"day": 7,
			"fictional": true,
			"terrain_profile": "kaesong_outskirts",
			"group_id": "rear_reserve",
			"enemy_id": "kpa_depot",
			"objective": "소련·중국 지원 장비가 모인 두 보급 거점을 파괴하거나 경계 병력을 몰아내고 확보하십시오.",
			"briefing": "북측은 검문소를 되찾으려고 개성 외곽 창고에서 예비대에 장비를 내주기 시작했습니다. 유엔사는 이를 추가 병력 투입의 전조로 판단해 반출 중단을 명령했습니다. 이 결정으로 충돌이 판문점 밖까지 번집니다.",
			"us_plan": "두 보급지를 각각 확보하거나 파괴하십시오. 온전히 확보하려면 경비 병력이 없는 목표 원 안에 지상 전투부대를 두고 15초의 확보 시간을 채우십시오.",
			"intelligence": "두 창고에는 이전에 인도된 소련제 부품과 중국제 차량이 있습니다. 보급지를 온전히 확보하면 참관단이 대조할 장부 한 권이 남습니다.",
			"aftermath": "장비 반출이 멎자 양측 연락관이 다시 마주 앉았습니다. 북측은 검문소 반환을, 유엔사는 예비대 철수와 민간 차량 통행 재개를 요구했습니다."
		},
		{
			"id": "kaesong_capture",
			"title": "제4장 · 개성 확보",
			"sector": "kaesong",
			"date": "1976-08-26",
			"day": 9,
			"fictional": true,
			"terrain_profile": "kaesong_city",
			"group_id": "rear_reserve",
			"enemy_id": "kpa_kaesong",
			"objective": "개성의 세 지구를 모두 확보하고 60초 동안 유지하십시오.",
			"briefing": "양측은 같은 시각에 검문소를 돌려주고 도로를 열기로 했습니다. 하지만 철수 시각을 확인하지 못한 개성 수비대는 첫 약품차를 돌려보냈습니다. 유엔사는 현지 통제권을 넘겨줄 때까지 세 지구에서 통행을 확보하라는 한시 명령을 내렸습니다.",
			"us_plan": "남부 진입로, 도심 교차로, 북부 통제소를 각각 20초간 확보하십시오. 이어 세 곳에 아군을 남겨 60초 동안 동시에 유지하십시오.\n문산 시험지원반의 XK1 시제차 두 대를 이 임무에 요청할 수 있습니다.",
			"intelligence": "한 지구라도 비거나 경합 상태가 되면 공동 유지 시간이 초기화됩니다.",
			"aftermath": "참관단이 약품차의 통과를 확인했습니다. 양측 연락관은 같은 철수 시각을 적은 인계서에 서명했습니다. 북측은 검문소를 돌려받았고, 개성 도로에는 다시 민간 차량이 다니기 시작했습니다."
		}
	]


static func mission_at(stage : int) -> Dictionary:
	var definitions : Array[Dictionary] = missions()
	return definitions[clampi(stage,0,definitions.size()-1)].duplicate(true)


static func reinforcement_dispatch(stage : int) -> Dictionary:
	match stage:
		1:
			return {
				"title": "문산 예비대 편성",
				"body": "이번 임무부터 관측헬기, 병력수송 트럭, 보병지원전차를 요청할 수 있습니다."
			}
		2:
			return {
				"title": "개성 외곽 증원",
				"body": "문산 예비대의 M47과 야전공병이 개성 외곽에 도착했습니다. 상대군도 T-34-85 예비대와 야전공병을 배치했습니다."
			}
		3:
			return {
				"title": "시제차 반출증",
				"body": "이 시나리오에서는 한국형 전차 개발이 앞당겨져, 위기 전부터 문산에서 XK1 두 대를 시험하고 있었습니다. 시험지원반에 임시 배정된 이 두 대를 전차 증원 카드로 한 대씩 요청할 수 있습니다.",
				"historical_note": "이 캠페인은 XK1 시제차의 등장을 1976년으로 앞당겼습니다. 실제 1976년에 국과연은 M48 전차의 개조 사업을 진행했습니다. 한국형 전차의 첫 시제차(PV1)가 국내에 인도된 때는 1984년 9월입니다.",
				"source_title": "국방일보 · 한국형 전차 개발사 (2020년 4월)",
				"source_url": "https://kookbang.dema.mil.kr/newsWeb/20200420/1/ATCE_CTGR_0080010001/view.do"
			}
	return {}


static func trial_receipt(status : String) -> String:
	match status:
		"returned":
			return "시제차가 돌아오자 시험반장은 주행 거리를 받아 적었습니다. 문산 정비소의 수첩에 반납 시각이 한 줄 늘었습니다."
		"lost":
			return "시제차가 돌아올 자리는 끝내 비었습니다. 시험반장은 손실 보고서를 반출증에 붙이고 반납 시각에 짧은 줄을 그었습니다."
		"unissued":
			return "시제차를 불러 달라는 연락은 오지 않았습니다. 시험반장은 문산에 그대로 서 있는 차를 보고 반출증 두 장에 ‘미출고’ 도장을 찍었습니다."
	return ""


static func trial_receipt_text(counts : Dictionary, legacy_status : String = "", localize : bool = true) -> String:
	var receipt : String = trial_receipt(legacy_status)
	if not counts.is_empty():
		receipt = "문산 정비소에 기록이 남았습니다. 반납 %d대 · 손실 %d대 · 미출고 %d대" % [
			int(counts.get("returned", 0)), int(counts.get("lost", 0)), int(counts.get("unissued", 0))
		]
	return GameLocale.text(receipt) if localize else receipt


static func report_depot_records(report : Dictionary, previous_report : Dictionary) -> int:
	var status : Dictionary = report.mission_status if report.get("mission_status") is Dictionary else {}
	if str(status.get("kind", "")) != "covert_supply" or str(status.get("phase", "")) != "complete":
		return clampi(int(previous_report.get("depot_records", -1)), -1, 2)
	var objectives : Array = status.get("objectives", [])
	if objectives.size() != 2:
		return -1
	var intact : int = 0
	for objective in objectives:
		if not objective is Dictionary or not objective.get("secured", false) or not objective.has("ledger_intact"):
			return -1
		if objective.ledger_intact:
			intact += 1
	return intact


static func depot_evidence_note(intact : int) -> String:
	match intact:
		0: return "두 창고가 모두 파괴돼 원본 장부를 잃었습니다. 참관단은 수량을 확정하지 않고 창고지기 두 사람의 증언을 따로 받습니다."
		1: return "한 창고의 장부가 남았습니다. 참관단은 그 물량만 대조할 수 있어 다른 창고에는 별도의 증인 진술을 요청합니다."
		2: return "두 창고의 장부를 온전히 확보했습니다. 참관단은 두 인수증 사본을 각각의 원본과 대조해 인계 수량을 확인합니다."
	return ""


static func tactical_settings(stage : int) -> Dictionary:
	var definition : Dictionary = mission_at(stage)
	if stage == 0: return mission_settings()
	var settings : Dictionary = {"scenario_id":ID, "mission":definition.id, "mode":definition.id, "campaign_stage":stage, "fictional_contingency":true, "terrain_profile":definition.terrain_profile, "time_limit":1500.0, "capture_radius":140.0, "capture_seconds":20.0, "mission_title":definition.title, "mission_objective":definition.objective, "us_plan":definition.us_plan, "intelligence":definition.intelligence}
	match stage:
		1:
			settings.merge({"objective_points":[Vector2(860,390)], "hold_duration":30.0},true)
		2:
			settings.merge({"objective_points":[Vector2(980,650),Vector2(1360,530)], "objective_uids":["soviet_cache","chinese_cache"], "capture_radius":100.0, "cache_secure_seconds":15.0, "covert_support":true},true)
		3:
			settings.merge({"objective_points":[Vector2(980,950),Vector2(1250,680),Vector2(1540,430)], "capture_radius":130.0, "hold_duration":60.0, "covert_support":true},true)
	return settings


static func chronology() -> Array[Dictionary]:
	return [
		{"date" : "1976-08-18", "title" : "판문점 사건", "body" : "공동경비구역의 나무 가지치기 작업 중 미군 장교 두 명이 사망했습니다."},
		{"date" : "1976-08-19", "title" : "대응 계획", "body" : "사건 이후 유엔사와 미·한 당국은 후속 작업과 대응 태세를 준비했습니다."},
		{"date" : "1976-08-20", "title" : "작업 준비", "body" : "공병과 경비 인원의 보호, 접근로와 철수 계획을 확인합니다."},
		{"date" : "1976-08-21", "title" : "폴 버니언 작전", "body" : "작업반을 보호해 벌목을 끝내고 공병과 함께 철수하십시오."}
	]


static func sectors() -> Array[Dictionary]:
	var definitions : Array[Dictionary] = [
		{"id" : "munsan", "name" : "문산 지원기지", "subtitle" : "병참과 예비대", "owner" : 0, "pos" : Vector2(0.28, 0.87), "connections" : ["paju", "imjin"], "enemy_strength" : 0, "difficulty" : 0, "income" : 3, "description" : "공동경비구역 접근로의 후방 지원 거점입니다. 기갑 예비대와 포병대가 이곳에 대기합니다."},
		{"id" : "paju", "name" : "파주 집결지", "subtitle" : "후방 차량 집결", "owner" : 0, "pos" : Vector2(0.64, 0.87), "connections" : ["munsan", "imjin"], "enemy_strength" : 0, "difficulty" : 0, "income" : 2, "description" : "보급 차량과 경비 증원을 준비하는 후방 집결 구역입니다."},
		{"id" : "imjin", "name" : "임진강 접근로", "subtitle" : "전방 지원로", "owner" : 0, "pos" : Vector2(0.53, 0.65), "connections" : ["munsan", "paju", "camp_kitty_hawk"], "enemy_strength" : 0, "difficulty" : 0, "income" : 2, "description" : "공동경비구역 남쪽의 지원 접근로입니다. 중장비는 후방에서 대기합니다."},
		{"id" : "camp_kitty_hawk", "name" : "캠프 키티호크", "subtitle" : "공병 호송 출발·철수 거점", "owner" : 0, "pos" : Vector2(0.68, 0.46), "connections" : ["imjin", "jsa"], "enemy_strength" : 0, "difficulty" : 0, "income" : 2, "description" : "공병과 경비대가 출발하는 거점입니다. 나무 제거 후 공병을 이 방면으로 철수시키십시오."},
		{"id" : "jsa", "name" : "판문점 공동경비구역", "subtitle" : "폴 버니언 작업 임무", "owner" : -1, "pos" : Vector2(0.46, 0.31), "connections" : ["camp_kitty_hawk", "cp3", "bridge_no_return"], "enemy_strength" : 20, "difficulty" : 0, "income" : 0, "description" : "공병 작업반과 경비대를 투입해 미루나무를 제거하고 철수합니다."},
		{"id" : "cp3", "name" : "제3초소", "subtitle" : "미루나무와 관측 시야", "owner" : -1, "pos" : Vector2(0.25, 0.28), "connections" : ["jsa", "northern_approach"], "enemy_strength" : 10, "difficulty" : 0, "income" : 0, "description" : "미루나무 가지가 관측소에서 제3초소로 이어지는 시야를 가립니다."},
		{"id" : "bridge_no_return", "name" : "돌아오지 않는 다리", "subtitle" : "공동경비구역 서쪽 접근", "owner" : -1, "pos" : Vector2(0.18, 0.11), "connections" : ["jsa", "northern_approach"], "enemy_strength" : 10, "difficulty" : 0, "income" : 0, "description" : "북측 접근로와 연결되는 경계 지점입니다. 나무 제거 임무는 이 다리를 점령하는 임무가 아닙니다."},
		{"id" : "northern_approach", "name" : "북측 접근로", "subtitle" : "북측 경비와 예비대", "owner" : 1, "pos" : Vector2(0.48, 0.08), "connections" : ["cp3", "bridge_no_return"], "enemy_strength" : 35, "difficulty" : 1, "income" : 0, "description" : "북측 검문소는 공동경비구역과 개성 외곽을 잇는 길목입니다."}
	]
	var positions : Dictionary = {"munsan":Vector2(0.25,0.91),"paju":Vector2(0.76,0.91),"imjin":Vector2(0.49,0.77),"camp_kitty_hawk":Vector2(0.76,0.63),"jsa":Vector2(0.51,0.51),"cp3":Vector2(0.27,0.49),"bridge_no_return":Vector2(0.17,0.34),"northern_approach":Vector2(0.47,0.31)}
	for sector in definitions:
		sector.pos = positions[sector.id]
		if sector.id == "northern_approach": sector.connections.append("kaesong_depot")
	definitions.append({"id":"kaesong_depot","name":"개성 외곽 보급지","subtitle":"소련·중국 비밀 지원","owner":1,"pos":Vector2(0.74,0.19),"connections":["northern_approach","kaesong"],"enemy_strength":55,"difficulty":2,"income":0,"description":"개성 외곽의 두 장비 보급지가 있는 구역입니다."})
	definitions.append({"id":"kaesong","name":"개성","subtitle":"도시 확보 최종 임무","owner":1,"pos":Vector2(0.41,0.065),"connections":["kaesong_depot"],"enemy_strength":80,"difficulty":3,"income":0,"description":"개성 남부 진입로에서 도심 교차로를 거쳐 북부 통제소로 이어집니다."})
	return definitions



static func group_specs() -> Array[Dictionary]:
	var definitions : Array[Dictionary] = [
		{"id" : "engineer_task_force", "name" : "공병 호송 작업대", "team" : 0, "sector" : HOME_SECTOR, "kind" : "mechanized", "types" : ["infantry", "infantry", "recon_inf", "recon", "supply", "truck", "transport"], "stock" : {"infantry" : 3, "recon_inf" : 1, "recon" : 1, "supply" : 2, "transport" : 2, "truck" : 1, "tank" : 1, "towed_at" : 1, "helicopter" : 1, "plane" : 1, "fighter" : 1, "light_infantry" : 2, "mg_team" : 1, "aa" : 1, "radar_aa" : 1}, "engineer" : true},
		{"id" : "unc_security", "name" : "유엔사 경비대", "team" : 0, "sector" : HOME_SECTOR, "kind" : "mechanized", "types" : ["infantry", "infantry", "recon", "transport", "supply"], "stock" : {"infantry" : 3, "transport" : 2, "recon" : 1, "supply" : 1, "mg_team" : 1, "heavy_transport" : 1}},
		{"id" : "rok_security", "name" : "대한민국 특전 경계대", "team" : 0, "sector" : HOME_SECTOR, "kind" : "mechanized", "types" : ["recon_inf", "infantry", "recon", "transport"], "stock" : {"recon_inf" : 2, "infantry" : 2, "transport" : 1, "recon" : 1, "light_infantry" : 2, "scout_helicopter" : 1}},
		{"id" : "rear_reserve", "name" : "후방 기갑 예비대", "team" : 0, "sector" : "imjin", "kind" : "armor"},
		{"id" : "rear_support", "name" : "후방 화력지원대", "team" : 0, "sector" : "munsan", "kind" : "support"},
		{"id" : "kpa_jsa", "name" : "북측 경비 인원", "team" : 1, "sector" : MISSION_SECTOR, "kind" : "mechanized", "types" : ["infantry", "infantry", "infantry", "recon"], "stock" : {"infantry" : 2, "transport" : 1, "recon" : 1, "supply" : 1, "tank" : 1, "light_infantry" : 2, "mg_team" : 1, "aa" : 1, "radar_aa" : 1}, "foot" : true},
		{"id" : "kpa_reserve", "name" : "북측 예비대", "team" : 1, "sector" : "northern_approach", "kind" : "armor", "types" : ["tank", "support_tank", "infantry", "recon", "transport", "supply", "light_infantry", "mg_team", "aa"]}
	]
	definitions.append({"id":"kpa_depot","name":"비밀 지원 장비 경비대","team":1,"sector":"kaesong_depot","kind":"mechanized","types":["tank","tank","infantry","mg_team","atgm","aa","recon","heavy_transport","scout_helicopter","radar_aa"],"stock":{"tank":2,"infantry":3,"transport":2,"supply":2,"artillery":1,"fighter":1,"light_infantry":2,"mg_team":1,"heavy_transport":2,"scout_helicopter":1,"support_tank":1,"aa":1,"radar_aa":1},"foot":true,"covert_support":true,"records":[{"uid":"soviet_cache","type":"fob","mission_role":"arms_cache","support_origin":"ussr","deployment_position":[980.0,650.0]},{"uid":"chinese_cache","type":"fob","mission_role":"arms_cache","support_origin":"china","deployment_position":[1360.0,530.0]}]})
	definitions.append({"id":"kpa_kaesong","name":"개성 혼성 방어대","team":1,"sector":"kaesong","kind":"armor","types":["tank","tank","tank","support_tank","infantry","mg_team","light_infantry","infantry","aa","artillery","recon","supply","transport","heavy_transport","radar_aa"],"stock":{"tank":3,"infantry":4,"transport":2,"supply":2,"artillery":1,"fighter":1,"light_infantry":2,"mg_team":2,"heavy_transport":1,"scout_helicopter":1,"support_tank":2,"aa":2,"radar_aa":1},"foot":true,"covert_support":true})
	return definitions



static func group_template(kind : String) -> Dictionary:
	match kind:
		"armor":
			return {"types" : ["tank", "tank", "infantry", "recon", "transport", "supply", "light_infantry", "heavy_transport", "aa"], "stock" : {"tank" : 2, "infantry" : 2, "transport" : 2, "recon" : 1, "supply" : 2, "towed_at" : 1, "helicopter" : 1, "plane" : 1, "fighter" : 1, "light_infantry" : 2, "mg_team" : 1, "heavy_transport" : 1, "scout_helicopter" : 1, "support_tank" : 1, "aa" : 2, "radar_aa" : 1}}
		"support":
			return {"types" : ["artillery", "towed_artillery", "supply", "fob", "helicopter", "mg_team", "scout_helicopter", "aa", "radar_aa"], "stock" : {"artillery" : 1, "towed_artillery" : 2, "towed_at" : 1, "supply" : 2, "helicopter" : 1, "plane" : 1, "fighter" : 1, "mg_team" : 2, "heavy_transport" : 1, "scout_helicopter" : 1, "aa" : 2, "radar_aa" : 1}}
	return {"types" : ["infantry", "light_infantry", "recon", "heavy_transport", "supply"], "stock" : {"infantry" : 3, "transport" : 2, "recon" : 1, "supply" : 2, "towed_at" : 1, "helicopter" : 1, "plane" : 1, "fighter" : 1, "light_infantry" : 2, "mg_team" : 1, "heavy_transport" : 2, "aa" : 1, "radar_aa" : 1}}


static func initial_roster(team : int, definitions : Dictionary) -> Array[Dictionary]:
	var roster : Array[Dictionary] = []
	for specification in group_specs():
		if int(specification.team) != team or str(specification.id) not in ["engineer_task_force", "kpa_jsa"]:
			continue
		var members : Array[Dictionary] = []
		for index in range(specification.types.size()):
			var kind : String = str(specification.types[index])
			members.append({"uid" : "%s_%d" % [specification.id, index + 1], "type" : kind, "veterancy" : 1})
		if bool(specification.get("engineer", false)):
			for member in members:
				if str(member.type) == "truck":
					member["cargo"] = [{"uid" : ENGINEER_UID, "type" : "infantry", "mission_role" : "engineer", "veterancy" : 1}]
		if not bool(specification.get("foot", false)):
			members = Transport.embark(members, definitions, str(specification.id)).roster
		roster.append_array(members)
	return roster


static func initial_stock(team : int) -> Dictionary:
	var stock : Dictionary = {}
	for specification in group_specs():
		if int(specification.team) != team or str(specification.id) not in ["engineer_task_force", "kpa_jsa"]:
			continue
		for kind in specification.stock:
			stock[kind] = int(stock.get(kind, 0)) + int(specification.stock[kind])
	return stock


static func mission_settings() -> Dictionary:
	return {"scenario_id" : ID, "mission" : "paul_bunyan", "fictional_contingency" : true, "tree_point" : TREE_POINT, "extraction_point" : EXTRACTION_POINT, "engineer_uid" : ENGINEER_UID, "cutting_duration" : CUTTING_DURATION, "time_limit" : 1200.0}


static func new_mission(settings : Dictionary) -> Dictionary:
	return {"phase" : "escort", "cutting_progress" : 0.0, "cutting_duration" : maxf(1.0, float(settings.get("cutting_duration", CUTTING_DURATION))), "tree_removed" : false, "escalated" : false, "target" : settings.get("tree_point", TREE_POINT), "extraction" : settings.get("extraction_point", EXTRACTION_POINT), "engineer_uid" : str(settings.get("engineer_uid", ENGINEER_UID)), "pause_reason" : ""}


static func find_engineer(units : Array, mission : Dictionary) -> Dictionary:
	var identifier : String = str(mission.get("engineer_uid", ENGINEER_UID))
	for unit in units:
		if int(unit.team) != 0 or not bool(unit.alive) or bool(unit.destroyed) or bool(unit.embarked):
			continue
		if str(unit.uid) == identifier:
			return {"unit" : unit, "pos" : Vector2(unit.pos), "id" : int(unit.id), "embarked" : false}
		for cargo in Transport.flatten(unit.get("cargo", [])):
			if str(cargo.get("uid", "")) == identifier:
				return {"unit" : unit, "pos" : Vector2(unit.pos), "id" : int(unit.id), "embarked" : true}
	return {}


static func advance_mission(sim, mission : Dictionary, delta : float) -> void:
	if mission.is_empty() or sim.finished or sim.deployment_phase:
		return
	var engineer : Dictionary = find_engineer(sim.units, mission)
	if engineer.is_empty():
		mission.phase = "failed"
		sim._finish(false, "임무 실패 · 공병 작업반 손실", "total")
		return
	if bool(mission.tree_removed):
		mission.phase = "withdraw"
		if Vector2(engineer.pos).distance_to(mission.extraction) <= EXTRACTION_RADIUS:
			mission.phase = "complete"
			sim._finish(true, "임무 완료 · 미루나무 제거와 공병 철수", "total")
		return
	var security : bool = false
	for unit in sim.units:
		if int(unit.team) == 0 and unit.alive and not unit.embarked and unit.domain == "ground" and str(unit.uid) != str(mission.engineer_uid) and unit.type not in ["supply", "fob", "truck", "heavy_transport"] and Vector2(unit.pos).distance_to(mission.target) <= SECURITY_RADIUS:
			security = true
			break
	var crew : Dictionary = engineer.unit
	var at_tree : bool = Vector2(engineer.pos).distance_to(mission.target) <= WORK_RADIUS
	var safe : bool = not crew.moving and float(crew.suppression) < 0.75 and sim.elapsed - float(crew.last_damage) >= 3.0
	mission.pause_reason = "공병을 작업 지점으로 호송하십시오."
	if at_tree and bool(engineer.embarked):
		mission.pause_reason = "공병 차량을 선택하고 U로 하차시키십시오."
	elif at_tree and not security:
		mission.pause_reason = "경비 병력을 작업 지점 근처에 배치하십시오."
	elif at_tree and not safe:
		mission.pause_reason = "공병이 정지하고 작업 구역이 안전해질 때까지 대기합니다."
	elif at_tree:
		mission.phase = "cutting"
		mission.pause_reason = "경비 병력으로 공병 작업을 보호하십시오."
		mission.cutting_progress = minf(float(mission.cutting_duration), float(mission.cutting_progress) + delta)
		if float(mission.cutting_progress) >= float(mission.cutting_duration):
			mission.tree_removed = true
			mission.phase = "withdraw"
			sim._log("미루나무 제거 완료 · 공병을 캠프 키티호크 방면으로 철수시키십시오.")


static func mission_status(mission : Dictionary, units : Array) -> Dictionary:
	if mission.is_empty():
		return {}
	var status : Dictionary = mission.duplicate(true)
	var engineer : Dictionary = find_engineer(units, mission)
	status["engineer_id"] = int(engineer.get("id", -1))
	status["engineer_embarked"] = bool(engineer.get("embarked", false))
	status["engineer_position"] = engineer.get("pos", EXTRACTION_POINT)
	status["fictional_contingency"] = true
	status["progress"] = float(mission.cutting_progress) / maxf(1.0, float(mission.cutting_duration))
	status["title"] = {"escort" : "공병 호송", "cutting" : "미루나무 제거", "withdraw" : "공병 철수", "complete" : "작전 완료", "failed" : "임무 실패"}.get(str(mission.phase), "폴 버니언 작전")
	status["detail"] = "공병을 캠프 키티호크 방면 철수 지점으로 이동시키십시오. 차량 재탑승도 가능합니다." if bool(mission.tree_removed) else str(mission.get("pause_reason", "공병을 작업 지점으로 호송한 뒤 하차시키십시오."))
	if str(mission.phase) == "complete":
		status.detail = "미루나무 제거와 공병의 안전한 철수를 완료했습니다."
	elif str(mission.phase) == "failed":
		status.detail = "공병 작업반의 생존과 제한 시간 내 철수를 확보하지 못했습니다."
	return status
