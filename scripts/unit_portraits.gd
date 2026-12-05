extends RefCounted



const DIRECTORY : String = "res://assets/distribution/portraits"
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
static var _textures : Dictionary = {}


static func path(kind : String, team : int = 0) -> String:
	if kind == "truck":
		kind = "supply"
	var result := "%s/%s_%s.png" % [DIRECTORY, kind, "red" if team == 1 else "blue"]
	return result if ResourceLoader.exists(result) or FileAccess.file_exists(result) else ""


static func has_portrait(kind : String, team : int = 0) -> bool:
	return not path(kind, team).is_empty()


static func texture(kind : String, team : int = 0) -> Texture2D:
	var image_path : String = path(kind, team)
	if image_path.is_empty():
		return null
	if not _textures.has(image_path):
		var resource : Texture2D
		if ResourceLoader.exists(image_path):
			resource = load(image_path)
		if resource == null:

			var image : Image = Image.load_from_file(image_path)
			if image == null or image.is_empty():
				return null
			image.generate_mipmaps()
			resource = ImageTexture.create_from_image(image)
		_textures[image_path] = resource
	return _textures[image_path]


static func coverage(kinds : Array) -> Dictionary:
	var missing : Array[String] = []
	var count : int = 0
	var expected : int = 0
	var definitions := UnitCatalog.build()
	for kind in kinds:
		var exclusive : int = int(definitions.get(kind, {}).get("exclusive_team", -1))
		for team in [0, 1]:
			if exclusive >= 0 and exclusive != team:
				continue
			expected += 1
			if has_portrait(str(kind), team):
				count += 1
			else :
				missing.append("%s:%d" % [kind, team])
	return {"count" : count, "expected" : expected, "missing" : missing, "complete" : missing.is_empty()}


static func clear_cache() -> void:
	_textures.clear()
