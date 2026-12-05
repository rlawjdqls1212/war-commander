extends RefCounted




const BLUE = Color("58c9e5")
const RED = Color("ef7866")
var generation : int = -1
var world_size = Vector2(2400, 1600)
var cell_size = Vector2(36.0, 36.0)
var texture : ImageTexture
var segments = PackedVector2Array()
var _render_segments = PackedVector2Array()
var _owners = PackedByteArray()
var _width : int = 0
var _height : int = 0
var _blue_sides = PackedFloat32Array()
var _ground_cache : Dictionary = {}
var _ground_sampler : Callable
var _projected_lines_cache : Dictionary = {}


func sync(state : Dictionary) -> bool:
	var next_generation : int = int(state.get("generation", -1))
	if next_generation == generation and texture != null : return false
	_width = int(state.get("width", 0))
	_height = int(state.get("height", 0))
	_owners = state.get("owners", PackedByteArray())
	if _width <= 0 or _height <= 0 or _owners.size() != _width * _height : return false
	generation = next_generation
	world_size = Vector2(state.get("world_size", Vector2(2400, 1600)))
	cell_size = Vector2(state.get("cell_size", Vector2(36.0, 36.0)))
	segments = state.get("frontline_segments", PackedVector2Array())
	_soften_contours()
	var land : PackedByteArray = state.get("land_mask", PackedByteArray())
	var pixels = PackedByteArray()
	pixels.resize(_width * _height * 4)
	for index in range(_owners.size()):
		var owner : int = int(_owners[index])
		var color : Color = BLUE if owner == 0 else RED if owner == 1 else Color("bdc4bb")
		var offset : int = index * 4
		pixels[offset] = color.r8
		pixels[offset + 1] = color.g8
		pixels[offset + 2] = color.b8
		pixels[offset + 3] = (23 if owner < 2 else 5) if land.is_empty() or land[index] != 0 else 7
	var image = Image.create_from_data(_width, _height, false, Image.FORMAT_RGBA8, pixels)
	if texture == null or texture.get_width() != _width or texture.get_height() != _height:
		texture = ImageTexture.create_from_image(image)
	else :
		texture.update(image)
	_blue_sides.clear()
	_projected_lines_cache.clear()
	for index in range(0, _render_segments.size() - 1, 2):
		var normal : Vector2 = (_render_segments[index + 1] - _render_segments[index]).orthogonal().normalized()
		var middle : Vector2 = (_render_segments[index] + _render_segments[index + 1]) * 0.5
		var side_offset : float = minf(cell_size.x, cell_size.y) * 0.8
		var side : int = _owner_at(middle + normal * side_offset)
		if side == 2 : side = 1 - _owner_at(middle - normal * side_offset)
		_blue_sides.append(1.0 if side == 0 else -1.0)
	return true


func _soften_contours() -> void:


	_render_segments.clear()
	var adjacency : Dictionary = {}
	for index in range(0, segments.size() - 1, 2):
		for point in [segments[index], segments[index + 1]]:
			if not adjacency.has(point) : adjacency[point] = []
			adjacency[point].append(index)
	var visited : Dictionary = {}
	for point in adjacency:
		if adjacency[point].size() == 2 : continue
		for edge in adjacency[point]:
			if not visited.has(edge) : _append_contour(point, int(edge), adjacency, visited)
	for index in range(0, segments.size() - 1, 2):
		if not visited.has(index) : _append_contour(segments[index], index, adjacency, visited)


func _append_contour(start : Vector2, first_edge : int, adjacency : Dictionary, visited : Dictionary) -> void:
	var chain = PackedVector2Array([start])
	var point : Vector2 = start
	var edge : int = first_edge
	while edge >= 0:
		visited[edge] = true
		point = segments[edge + 1] if segments[edge] == point else segments[edge]
		chain.append(point)
		if point == start or adjacency[point].size() != 2 : break
		edge = -1
		for candidate in adjacency[point]:
			if not visited.has(candidate):
				edge = int(candidate)
				break
	var softened = chain.duplicate()
	for index in range(1, chain.size() - 1):
		softened[index] = chain[index] * 0.5 + (chain[index - 1] + chain[index + 1]) * 0.25
	if chain.size() > 3 and chain[0] == chain[-1]:
		softened[0] = chain[0] * 0.5 + (chain[-2] + chain[1]) * 0.25
		softened[-1] = softened[0]
	for index in range(softened.size() - 1):
		_render_segments.append(softened[index])
		_render_segments.append(softened[index + 1])


func _owner_at(point : Vector2) -> int:
	var x : int = clampi(floori(point.x / cell_size.x), 0, _width - 1)
	var y : int = clampi(floori(point.y / cell_size.y), 0, _height - 1)
	return int(_owners[y * _width + x])


func draw_territory(canvas : CanvasItem, rect : Rect2, opacity : float = 1.0) -> void:
	if texture != null:
		canvas.draw_texture_rect_region(texture, rect, Rect2(Vector2.ZERO, world_size / cell_size), Color(1, 1, 1, opacity))


func draw_frontline(canvas : CanvasItem, project : Callable, width : float = 1.6, projection_key : Variant = null) -> void:
	var lines : Dictionary = _get_projected_lines(project, width, projection_key)
	if lines.shadow.is_empty() : return
	canvas.draw_multiline(lines.shadow, Color(0.025, 0.04, 0.045, 0.6), width * 3.6, true)
	canvas.draw_multiline(lines.blue, Color(BLUE, 0.9), width, true)
	canvas.draw_multiline(lines.red, Color(RED, 0.9), width, true)


func _get_projected_lines(project : Callable, width : float, projection_key : Variant = null) -> Dictionary:


	if projection_key != null:
		var cached : Dictionary = _projected_lines_cache.get(projection_key[0], {})
		if not cached.is_empty() and cached.key == projection_key and float(cached.width) == width:
			return cached.lines
	var shadow = PackedVector2Array()
	var blue = PackedVector2Array()
	var red = PackedVector2Array()
	for index in range(0, _render_segments.size() - 1, 2):
		var first : Vector2 = project.call(_render_segments[index])
		var last : Vector2 = project.call(_render_segments[index + 1])
		if not first.is_finite() or not last.is_finite() or first.distance_squared_to(last) < 0.01 : continue
		var normal : Vector2 = (_render_segments[index + 1] - _render_segments[index]).orthogonal().normalized()
		var side_point : Vector2 = project.call((_render_segments[index] + _render_segments[index + 1]) * 0.5 + normal * 12.0)
		var screen_normal : Vector2 = (last - first).orthogonal().normalized()
		if side_point.is_finite() and screen_normal.dot(side_point - (first + last) * 0.5) < 0.0 : screen_normal = -screen_normal
		var offset : Vector2 = screen_normal * _blue_sides[index >> 1] * width * 0.52
		shadow.append(first)
		shadow.append(last)
		blue.append(first + offset)
		blue.append(last + offset)
		red.append(first - offset)
		red.append(last - offset)
	var lines : Dictionary = {"shadow" : shadow, "blue" : blue, "red" : red}
	if projection_key != null:
		_projected_lines_cache[projection_key[0]] = {"key" : projection_key.duplicate(), "width" : width, "lines" : lines}
	return lines


func ground_at(point : Vector2) -> Vector3:
	if not _ground_cache.has(point) : _ground_cache[point] = Vector3(_ground_sampler.call(point)) + Vector3(0, 0.12, 0)
	return _ground_cache[point]


func make_ground_surface(sample_world : Callable) -> MeshInstance3D:
	if _ground_sampler != sample_world:
		_ground_cache.clear()
		_projected_lines_cache.clear()
	_ground_sampler = sample_world
	var vertices = PackedVector3Array()
	var uv = PackedVector2Array()
	var indices = PackedInt32Array()
	for y in range(_height + 1):
		for x in range(_width + 1):
			var point = Vector2(minf(x * cell_size.x, world_size.x), minf(y * cell_size.y, world_size.y))
			vertices.append(ground_at(point))
			uv.append(point / (Vector2(_width, _height) * cell_size))
	for y in range(_height):
		for x in range(_width):
			var first : int = y * (_width + 1) + x
			indices.append_array(PackedInt32Array([first, first + _width + 1, first + 1, first + 1, first + _width + 1, first + _width + 2]))
	var arrays : Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var surface = MeshInstance3D.new()
	surface.name = "PublicTerritoryControl"
	surface.mesh = mesh
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return surface
