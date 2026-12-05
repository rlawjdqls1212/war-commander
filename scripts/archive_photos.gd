extends RefCounted

const EDIT_PATH := "res://assets/cinematics/photo_edit.json"
static var _catalog : Dictionary = {}

var shots : Array

func _init(film : String) -> void:
	if _catalog.is_empty() and FileAccess.file_exists(EDIT_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(EDIT_PATH))
		if parsed is Dictionary:
			_catalog = parsed
	shots = _catalog.get("films", {}).get(film, [])


func at_time(seconds : float) -> Dictionary:
	for index in range(shots.size() - 1, -1, -1):
		var shot : Dictionary = shots[index]
		if seconds >= float(shot.at):
			return _catalog.get("photos", {}).get(shot.photo, {})
	return {}


func credits() -> Array[Dictionary]:
	var listed : Array[Dictionary] = []
	var seen : Dictionary = {}
	for shot in shots:
		if seen.has(shot.photo):
			continue
		seen[shot.photo] = true
		var photo : Dictionary = _catalog.get("photos", {}).get(shot.photo, {})
		if not photo.is_empty():
			listed.append(photo)
	return listed


func next_cut(seconds : float) -> float:
	for shot in shots:
		if float(shot.at) > seconds:
			return float(shot.at)
	return INF


static func caption(photo : Dictionary, locale : String) -> String:
	return str(photo.get("caption_" + locale, ""))


static func kind_label(record : Dictionary, locale : String) -> String:
	if record.get("kind", "photo") == "document":
		return "Document" if locale == "en" else "기록문서"
	return "Photograph" if locale == "en" else "기록사진"


static func source_line(photo : Dictionary, locale : String) -> String:
	var date : String = str(photo.get("date_" + locale, photo.get("date", "")))
	return " · ".join(PackedStringArray([date, str(photo.get("credit_" + locale, photo.get("credit", "")))]))
