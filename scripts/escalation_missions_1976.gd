extends RefCounted

# These combat operations are fictional continuations of the 1976 incident.
# No historical orders or covert shipment are implied by these game objectives.
const IDS : Array[String] = ["border_breakthrough", "covert_supply", "kaesong_capture"]
const CAPTURE_TYPES : Array[String] = ["infantry", "recon_inf", "tank", "recon", "transport", "atgm", "light_infantry", "mg_team", "support_tank", "reserve_tank", "field_engineers", "xk1_trial", "k1"]


static func supports(identifier : String) -> bool:
	return IDS.has(identifier)


static func new_mission(settings : Dictionary) -> Dictionary:
	var identifier : String = str(settings.get("mission", ""))
	if not supports(identifier): return {}
	var fallback : Array = [Vector2(860,390)]
	if identifier == "covert_supply": fallback = [Vector2(980,650),Vector2(1360,530)]
	elif identifier == "kaesong_capture": fallback = [Vector2(980,950),Vector2(1250,680),Vector2(1540,430)]
	var points : Array = settings.get("objective_points",fallback)
	var uids : Array = settings.get("objective_uids",["soviet_cache","chinese_cache"] if identifier == "covert_supply" else [])
	var objectives : Array[Dictionary] = []
	for index in range(points.size()):
		var position : Vector2 = _point(points[index],fallback[mini(index,fallback.size()-1)])
		var label : String = "북측 검문소"
		if identifier == "covert_supply": label = "소련 지원 장비 집적소" if index == 0 else "중국 지원 장비 집적소"
		elif identifier == "kaesong_capture": label = ["개성 남부 진입로", "개성 도심 교차로", "개성 북부 통제소"][mini(index,2)]
		objectives.append({"id":"objective_%d"%index, "label":label,"pos":position,"radius":float(settings.get("capture_radius",100.0 if identifier == "covert_supply" else 130.0 if identifier == "kaesong_capture" else 140.0)),"uid":str(uids[index]) if index<uids.size() else "","capture_time":0.0,"progress":0.0,"secured":false,"contested":false,"blue_presence":0,"enemy_presence":0,"target_found":identifier != "covert_supply"})
	var duration : float = float(settings.get("cache_secure_seconds",15.0)) if identifier == "covert_supply" else float(settings.get("hold_duration",30.0)) if identifier == "border_breakthrough" else float(settings.get("capture_seconds",20.0))
	return {"mission_id":identifier,"kind":identifier,"phase":"advance","objectives":objectives,"capture_duration":maxf(1.0,duration),"hold_duration":maxf(1.0,float(settings.get("hold_duration",60.0))),"hold_progress":0.0,"progress":0.0,"escalated":true,"fictional_contingency":true,"target":objectives[0].pos if not objectives.is_empty() else Vector2(1200,800),"title":_title(identifier),"detail":"지상 전투 병력을 목표 구역으로 이동시키십시오.","completed_objectives":0,"failure_reason":""}


static func _point(value : Variant, fallback : Vector2) -> Vector2:
	if value is Vector2 and value.is_finite(): return value
	if value is Array and value.size() == 2 and (value[0] is float or value[0] is int) and (value[1] is float or value[1] is int):
		var result := Vector2(float(value[0]),float(value[1]))
		if result.is_finite(): return result
	return fallback


static func _title(identifier : String) -> String:
	return {"border_breakthrough":"확전선 돌파", "covert_supply":"비밀 보급선 차단", "kaesong_capture":"개성 확보"}.get(identifier,"후속 작전")


static func _eligible(unit : Dictionary, team : int, include_routed : bool = false) -> bool:
	if int(unit.get("team",-1)) != team or not bool(unit.get("alive",false)) or bool(unit.get("destroyed",false)) or bool(unit.get("embarked",false)) or str(unit.get("domain","ground")) != "ground": return false
	if bool(unit.get("mission_secured",false)) or str(unit.get("mission_role","")) == "arms_cache": return false
	if not include_routed and str(unit.get("order","")) == "rout": return false
	return CAPTURE_TYPES.has(str(unit.get("type",""))) if team == 0 else str(unit.get("type","")) not in ["supply","truck","heavy_transport","fob"]


static func advance_mission(sim, mission : Dictionary, delta : float) -> void:
	if mission.is_empty() or sim.finished or sim.deployment_phase: return
	var has_force : bool = false
	for unit in sim.units:
		if _eligible(unit,0,true):
			has_force = true
			break
		if int(unit.team) == 0 and bool(unit.alive) and not bool(unit.destroyed):
			if str(mission.kind) == "covert_supply" and not unit.weapons.is_empty():
				has_force = true
			for cargo in unit.get("cargo",[]):
				if CAPTURE_TYPES.has(str(cargo.get("type",""))): has_force = true
	if not has_force and not _has_useful_reserves(sim,mission):
		_fail(sim,mission,"임무 실패 · 목표를 확보할 지상 전투 병력이 없습니다.")
		return
	var secured : int = 0
	var total_progress : float = 0.0
	var occupied : int = 0
	for objective in mission.objectives:
		var blue : int = 0
		var enemy : int = 0
		for unit in sim.units:
			if Vector2(unit.pos).distance_squared_to(objective.pos) > float(objective.radius)*float(objective.radius): continue
			if _eligible(unit,0): blue += 1
			elif _eligible(unit,1): enemy += 1
		objective.blue_presence = blue
		objective.enemy_presence = enemy
		objective.contested = enemy > 0
		if blue > 0 and enemy == 0:
			occupied += 1
		var cache : Dictionary = {}
		if str(mission.kind) == "covert_supply":
			for unit in sim.units:
				if str(unit.get("uid","")) == str(objective.uid): cache = unit; break
			objective.target_found = not cache.is_empty()
			if cache.is_empty():
				_fail(sim,mission,"임무 오류 · 지정된 장비 집적소를 찾을 수 없습니다.")
				return
			if bool(cache.destroyed) or not bool(cache.alive):
				objective.capture_time = float(mission.capture_duration)
				objective.secured = true
		if not bool(objective.secured) or str(mission.kind) != "covert_supply":
			if blue > 0 and enemy == 0:
				objective.capture_time = minf(float(mission.capture_duration),float(objective.capture_time)+delta)
			elif str(mission.kind) == "border_breakthrough":
				objective.capture_time = 0.0
			elif enemy > 0 and blue == 0:
				objective.capture_time = maxf(0.0,float(objective.capture_time)-delta*1.25)
			objective.secured = float(objective.capture_time) >= float(mission.capture_duration)-0.001
		objective.progress = clampf(float(objective.capture_time)/float(mission.capture_duration),0.0,1.0)
		if bool(objective.secured):
			secured += 1
			if not cache.is_empty() and not objective.has("ledger_intact"):
				objective["ledger_intact"] = bool(cache.alive) and not bool(cache.destroyed)
			if not cache.is_empty() and bool(cache.alive):
				cache["mission_secured"] = true
				cache["supply"] = 0.0
				cache["supply_capacity"] = 0.0
				cache["weapons_enabled"] = false
		total_progress += float(objective.progress)
	mission.completed_objectives = secured
	var count : int = mission.objectives.size()
	if count == 0:
		_fail(sim,mission,"임무 오류 · 작전 목표가 없습니다.")
		return
	var ready : bool = secured == count
	if str(mission.kind) == "kaesong_capture":
		var holding : bool = ready and occupied == count
		if holding:
			mission.hold_progress = minf(float(mission.hold_duration),float(mission.hold_progress)+delta)
		else:
			mission.hold_progress = 0.0
		mission.progress = total_progress/float(count)*0.75+float(mission.hold_progress)/float(mission.hold_duration)*0.25
		mission.phase = "hold" if holding else "secure" if total_progress > 0.0 else "advance"
		mission.detail = "개성의 세 통제 구역을 확보하고 지상 병력으로 유지하십시오."
		if holding:
			mission.detail = "개성 통제 구역 유지 · %d / %d초"%[int(mission.hold_progress),int(mission.hold_duration)]
		ready = holding and float(mission.hold_progress) >= float(mission.hold_duration)-0.001
	else:
		mission.progress = total_progress/float(count)
		mission.phase = "secure" if total_progress > 0.0 else "advance"
		mission.detail = "검문소 주변의 적을 배제하고 지상 병력으로 30초간 확보하십시오." if str(mission.kind) == "border_breakthrough" else "표시된 장비 집적소 두 곳을 파괴하거나 주변 적을 배제한 뒤 지상 병력으로 확보하십시오."
	for objective in mission.objectives:
		var needs_garrison : bool = str(mission.kind) == "kaesong_capture" and (bool(objective.contested) or int(objective.blue_presence) == 0)
		if not bool(objective.secured) or needs_garrison:
			mission.target = objective.pos
			break
	if ready:
		mission.phase = "complete"
		mission.progress = 1.0
		mission.detail = {
			"border_breakthrough": "북측 검문소 30초 유지 완료",
			"covert_supply": "두 보급지의 장비 반출 중단",
			"kaesong_capture": "개성 세 지구 60초 유지 완료"
		}.get(str(mission.kind),"작전 목표 완료")
		sim._finish(true,str(mission.detail),"total")


static func _has_useful_reserves(sim, mission : Dictionary) -> bool:
	for kind in sim.stock:
		if int(sim.stock[kind]) <= 0 or not sim.catalog.has(kind): continue
		var can_destroy_cache : bool = str(mission.kind) == "covert_supply" and not sim.catalog[kind].weapons.is_empty()
		if not CAPTURE_TYPES.has(str(kind)) and not can_destroy_cache: continue
		if sim.has_entry(0,str(sim.catalog[kind].domain) != "ground"): return true
	if str(mission.kind) == "covert_supply":
		for unit in sim.units:
			if int(unit.team) == 0 and bool(unit.evacuated) and not bool(unit.destroyed) and sim.has_entry(0,true): return true
	return false


static func _fail(sim, mission : Dictionary, reason : String) -> void:
	mission.phase = "failed"
	mission.failure_reason = reason
	mission.detail = reason
	sim._finish(false,reason,"total")


static func mission_status(mission : Dictionary) -> Dictionary:
	return mission.duplicate(true)


static func enemy_goal(mission : Dictionary, unit : Dictionary) -> Vector2:
	var best : Vector2 = mission.target
	var distance : float = INF
	for objective in mission.objectives:
		var score : float = Vector2(unit.pos).distance_squared_to(objective.pos)
		if bool(objective.secured): score *= 0.7
		if score < distance:
			distance = score
			best = objective.pos
	var offset := Vector2.from_angle(float(int(unit.id)%8)*TAU/8.0)*minf(70.0,float(mission.objectives[0].radius)*0.5)
	return best+offset
