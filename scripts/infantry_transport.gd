extends RefCounted


const UnitVeterancy = preload("res://scripts/unit_veterancy.gd")

static func transport_type(kind : String, definitions : Dictionary) -> String:
	var definition : Dictionary = definitions.get(kind, {})
	var carrier : String = str(definition.get("transport_type", ""))
	if carrier.is_empty():
		if bool(definition.get("towed", false)):
			carrier = "truck"
		elif kind in ["infantry", "recon_inf", "atgm"]:
			carrier = "transport"
	return carrier if definitions.has(carrier) and bool(definitions[carrier].get("transport", false)) else ""


static func can_carry(carrier_type : String, passenger_type : String, definitions : Dictionary, mission_role : String = "") -> bool:
	var carrier : Dictionary = definitions.get(carrier_type, {})
	var passenger : Dictionary = definitions.get(passenger_type, {})
	if not bool(carrier.get("transport", false)) or int(carrier.get("capacity", 0)) <= 0 or passenger.is_empty():
		return false
	if str(carrier.get("cargo_type", "")) == "towed":
		return bool(passenger.get("towed", false)) or (mission_role == "engineer" and int(passenger.get("squad_size", 0)) > 0)
	return str(carrier.get("cargo_type", "")) == "infantry" and int(passenger.get("squad_size", 0)) > 0


static func flatten(roster : Array) -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	for entry in roster:
		if entry is Dictionary:
			result.append(entry)
			result.append_array(flatten(entry.get("cargo", [])))
	return result


static func strength(roster : Array) -> int:
	return flatten(roster).size()


static func embark(roster : Array, definitions : Dictionary, prefix : String, create_missing : bool = true, reserves : Dictionary = {}, reserved_identifiers : Dictionary = {}, passenger_types : Array[String] = []) -> Dictionary:
	var working : Array[Dictionary] = []
	for entry in roster:
		if entry is Dictionary:
			working.append(entry.duplicate(true))
	for record in flatten(working):
		record.merge(UnitVeterancy.record_fields(record), true)
	var identifiers : Dictionary = reserved_identifiers.duplicate()
	for entry in flatten(working):
		identifiers[str(entry.get("uid", ""))] = true
	var removed : Dictionary = {}
	var added : int = 0
	for index in range(working.size()):
		var passenger : Dictionary = working[index]
		if not passenger_types.is_empty() and not passenger_types.has(str(passenger.get("type", ""))):
			continue
		var passenger_type : String = str(passenger.get("type", ""))
		var carrier_type : String = transport_type(passenger_type, definitions)
		if carrier_type.is_empty() or not passenger.get("cargo", []).is_empty():
			continue
		if str(passenger.get("uid", "")).is_empty():
			passenger["uid"] = _unique_identifier("%s_%d" % [prefix, index], identifiers)
		var carrier : Dictionary = {}
		for candidate in working:
			var candidate_type : String = str(candidate.get("type", ""))
			if can_carry(candidate_type, passenger_type, definitions) and candidate.get("cargo", []).size() < int(definitions[candidate_type].capacity):
				carrier = candidate
				break
		if not carrier.is_empty():
			if not carrier.has("cargo"):
				carrier["cargo"] = []
			if passenger.has("deployment_position") and not carrier.has("deployment_position"):
				carrier.deployment_position = passenger.deployment_position.duplicate()
			carrier.cargo.append(passenger)
			removed[index] = true
			continue
		if not create_missing and int(reserves.get(carrier_type, 0)) <= 0:
			if int(reserves.get("heavy_transport", 0)) > 0 and can_carry("heavy_transport", passenger_type, definitions):
				carrier_type = "heavy_transport"
			else:
				continue
		if not create_missing:
			reserves[carrier_type] = int(reserves[carrier_type]) - 1
		var carrier_suffix : String = "_truck" if carrier_type == "truck" else "_apc"
		var base_uid : String = str(passenger.get("uid", "%s_%d" % [prefix, index])).left(108) + carrier_suffix
		var identifier : String = _unique_identifier(base_uid, identifiers)
		var carrier_record : Dictionary = {"uid" : identifier, "type" : carrier_type, "hp_ratio" : 1.0, "ammo_ratio" : 1.0, "fuel_ratio" : 1.0, "veterancy" : int(passenger.get("veterancy", 1)), "cargo" : [passenger]}
		if passenger.has("deployment_position"):
			carrier_record.deployment_position = passenger.deployment_position.duplicate()
		UnitVeterancy.configure(carrier_record, {"veterancy" : int(passenger.get("veterancy", 1))})
		working[index] = carrier_record
		added += 1
	var result : Array[Dictionary] = []
	for index in range(working.size()):
		if not removed.has(index):
			result.append(working[index])
	return {"roster" : result, "added_carriers" : added}


static func _unique_identifier(base : String, identifiers : Dictionary) -> String:
	var identifier : String = base.left(116)
	var suffix : int = 1
	while identifiers.has(identifier):
		identifier = "%s_%d" % [base.left(116), suffix]
		suffix += 1
	identifiers[identifier] = true
	return identifier
