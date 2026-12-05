extends RefCounted


const WORLD_SIZE = Vector2(2400, 1600)
var texture : Texture2D
var cover_texture : Texture2D
var size = Vector2i.ZERO
var values = PackedFloat32Array()


func _init(profile_id : String) -> void:
	var root : String = "res://assets/environment/%s_" % profile_id
	if ResourceLoader.exists(root + "shore_distance.png"):
		texture = load(root + "shore_distance.png") as Texture2D
	if ResourceLoader.exists(root + "land_cover.png"):
		cover_texture = load(root + "land_cover.png") as Texture2D
	if texture == null : return
	var image : Image = texture.get_image()
	if image.is_compressed() : image.decompress()
	image.convert(Image.FORMAT_RGB8)
	size = image.get_size()
	var bytes : PackedByteArray = image.get_data()
	values.resize(size.x * size.y)
	for index in range(values.size()):
		var encoded : float = (float(bytes[index * 3]) * 256.0 + float(bytes[index * 3 + 1])) / 65535.0
		values[index] = (encoded - 0.5) * 12.8


func configure_from_profile(profile, profile_data : Dictionary) -> void:
	# Use the simulation geometry for a procedural scenario; no unrelated raster.
	size = Vector2i(480, 320)
	var shore := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var cover := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	values.resize(size.x * size.y)
	for y in range(size.y):
		for x in range(size.x):
			var point := (Vector2(x,y) + Vector2.ONE * 0.5) / Vector2(size) * WORLD_SIZE
			var distance : float = (profile.river_distance(point) - float(profile_data.river_radius)) * 0.1
			values[y * size.x + x] = distance
			var packed : int = clampi(roundi((distance / 12.8 + 0.5) * 65535.0), 0, 65535)
			shore.set_pixel(x,y,Color(float(packed / 256) / 255.0, float(packed % 256) / 255.0, 0))
			var surface : String = profile.terrain_at(point)
			cover.set_pixel(x,y,Color(1.0 if surface == "forest" else 0.0, 1.0 if surface in ["road","bridge"] else 0.0, 1.0 if surface == "urban" else 0.0))
	texture = ImageTexture.create_from_image(shore)
	cover_texture = ImageTexture.create_from_image(cover)


func distance_at(point : Vector2) -> float:
	if values.is_empty() : return 10.0
	var coordinate : Vector2 = (point / WORLD_SIZE * Vector2(size) - Vector2.ONE * 0.5).clamp(Vector2.ZERO, Vector2(size - Vector2i.ONE))
	var cell = Vector2i(floori(coordinate.x), floori(coordinate.y))
	var next = Vector2i(mini(cell.x + 1, size.x - 1), mini(cell.y + 1, size.y - 1))
	var fraction : Vector2 = coordinate - Vector2(cell)
	var a : float = values[cell.y * size.x + cell.x]
	var b : float = values[cell.y * size.x + next.x]
	var c : float = values[next.y * size.x + cell.x]
	var d : float = values[next.y * size.x + next.x]
	return lerpf(lerpf(a, b, fraction.x), lerpf(c, d, fraction.x), fraction.y)


func gradient_at(point : Vector2) -> Vector2:
	return Vector2(distance_at(point + Vector2(3, 0)) - distance_at(point - Vector2(3, 0)), distance_at(point + Vector2(0, 3)) - distance_at(point - Vector2(0, 3))).normalized()
