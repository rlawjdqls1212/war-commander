extends RefCounted

const Transport = preload("res://scripts/infantry_transport.gd")
const UnitPortraits = preload("res://scripts/unit_portraits.gd")

# The named formations are period units. Rosters are game-scale detachments.
const RECRUITABLE : Dictionary = {
	"rok_1st_infantry" : {
		"name" : "한국군 제1보병사단", "service" : "ROK", "kind" : "mechanized", "cost" : 10, "marker" : "transport",
		"types" : ["infantry", "infantry", "light_infantry", "recon", "transport", "supply"],
		"stock" : {"infantry" : 3, "light_infantry" : 2, "recon" : 1, "transport" : 2, "supply" : 2, "towed_at" : 1, "aa" : 1}
	},
	"rok_9th_infantry" : {
		"name" : "한국군 제9보병사단", "service" : "ROK", "kind" : "support", "cost" : 10, "marker" : "towed_artillery",
		"types" : ["infantry", "infantry", "light_infantry", "mg_team", "recon", "towed_artillery", "truck", "supply"],
		"stock" : {"infantry" : 2, "light_infantry" : 2, "mg_team" : 1, "towed_artillery" : 2, "towed_at" : 1, "supply" : 2, "aa" : 1}
	},
	"us_2nd_infantry" : {
		"name" : "미군 제2보병사단", "service" : "USA", "kind" : "armor", "cost" : 15, "marker" : "tank",
		"types" : ["infantry", "infantry", "tank", "transport", "recon", "artillery", "atgm", "supply"],
		"stock" : {"tank" : 2, "infantry" : 2, "transport" : 2, "recon" : 1, "artillery" : 1, "atgm" : 1, "supply" : 2, "helicopter" : 1}
	},
	"us_51st_composite_wing" : {
		"name" : "미 공군 제51혼성비행단", "service" : "USA", "kind" : "aviation", "cost" : 12, "marker" : "fighter",
		"types" : ["fighter", "plane"],
		"stock" : {"fighter" : 1, "plane" : 1}
	}
}

static var _textures : Dictionary = {}


static func map_texture(kind : String, team : int) -> Texture2D:
	var key : String = "%s_%s" % [kind, "blue" if team == 0 else "red"]
	if not _textures.has(key):
		var path : String = "res://assets/distribution/markers/%s.png" % key
		_textures[key] = load(path) if ResourceLoader.exists(path) else UnitPortraits.texture(kind, team)
	return _textures[key]


static func roster(groups : Array) -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	for group in groups:
		var records : Array = group.roster.duplicate(true)
		for unit in Transport.flatten(records):
			unit["division_id"] = str(group.id)
		result.append_array(records)
	return result


static func reserves(groups : Array) -> Dictionary:
	var total : Dictionary = {}
	for group in groups:
		for kind in group.stock:
			total[kind] = int(total.get(kind, 0)) + int(group.stock[kind])
	return total


static func stock_by_division(groups : Array) -> Dictionary:
	var result : Dictionary = {}
	for group in groups:
		result[group.id] = group.stock.duplicate(true)
	return result


static func surviving_rosters(groups : Array, survivors : Array) -> Dictionary:
	var result : Dictionary = {}
	var owners : Dictionary = {}
	for group in groups:
		result[group.id] = []
		for unit in Transport.flatten(group.roster):
			owners[str(unit.uid)] = str(group.id)
	if not groups.is_empty():
		for survivor in survivors:
			_return_unit(survivor, str(groups[0].id), {}, result, owners)
	return result


static func _return_unit(source : Dictionary, carrier_owner : String, carrier : Dictionary, result : Dictionary, owners : Dictionary) -> void:
	var owner : String = str(source.get("division_id", owners.get(str(source.get("uid", "")), carrier_owner)))
	if not result.has(owner):
		owner = str(owners.get(str(source.get("uid", "")), carrier_owner))
	var unit : Dictionary = source.duplicate()
	unit.erase("division_id")
	unit["cargo"] = []
	if not carrier.is_empty() and owner == carrier_owner:
		carrier.cargo.append(unit)
	else:
		result[owner].append(unit)
	for passenger in source.get("cargo", []):
		_return_unit(passenger, owner, unit, result, owners)


static func representative(group : Dictionary) -> String:
	var present : Dictionary = {}
	for record in group.get("roster", []):
		present[record.type] = true
	if str(group.get("id", "")) == "add_trials" and int(group.get("stock", {}).get("xk1_trial", 0)) > 0:
		return "xk1_trial"
	var preferred : Array = ["transport", "heavy_transport", "recon", "tank", "supply", "truck"]
	match str(group.get("kind", "")):
		"armor": preferred = ["k1", "xk1_trial", "tank", "reserve_tank", "support_tank", "transport", "recon", "supply"]
		"support": preferred = ["artillery", "towed_artillery", "aa", "truck", "supply", "heavy_transport"]
		"aviation": preferred = ["fighter", "plane"]
	for kind in preferred:
		if present.has(kind):
			return kind
	return "recon"
