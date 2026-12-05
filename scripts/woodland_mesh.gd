extends RefCounted

# One vertex-coloured surface for each tree shape, shared by every woodland batch.
static func create(columnar : bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31709 if columnar else 17491
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Color("695a43")
	_stem(surface, Vector3.ZERO, Vector3(0.025, 1.10, 0), 0.083, 0.035, trunk)
	var lobes := 6 if columnar else 5
	for index in range(lobes):
		var angle := index * 2.39996
		var side := Vector3(cos(angle), 0, sin(angle))
		var spread := 0.19 if columnar else 0.34
		var center := side * spread * rng.randf_range(0.68, 1.12)
		center.y = 0.89 + index * (0.13 if columnar else 0.085)
		_stem(surface, Vector3(0, center.y - 0.45, 0), center, 0.040, 0.014, trunk)
		var shape := Vector3(0.34, 0.54, 0.34) if columnar else Vector3(0.46, 0.41, 0.43)
		_crown(surface, center, shape * rng.randf_range(0.84, 1.10), rng, columnar)
	var tip := 1.66 if columnar else 1.41
	_crown(surface, Vector3(0, tip, 0), Vector3(0.34, 0.47, 0.37), rng, columnar)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.98
	var mesh := surface.commit()
	mesh.surface_set_material(0, material)
	return mesh


static func _stem(surface : SurfaceTool, foot : Vector3, tip : Vector3, bottom : float, top : float, tint : Color) -> void:
	var axis := (tip - foot).normalized()
	var u := axis.cross(Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	for i in range(5):
		var a := u * cos(TAU * i / 5.0) + v * sin(TAU * i / 5.0)
		var b := u * cos(TAU * (i + 1) / 5.0) + v * sin(TAU * (i + 1) / 5.0)
		_face(surface, foot + a * bottom, foot + b * bottom, tip + a * top, a + b, tint)
		_face(surface, foot + b * bottom, tip + b * top, tip + a * top, a + b, tint)


static func _crown(surface : SurfaceTool, center : Vector3, size : Vector3, rng : RandomNumberGenerator, columnar : bool) -> void:
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	var phase := rng.randf() * TAU
	var base := Color("465831") if columnar else Color("53643a")
	base = base.lightened(rng.randf_range(0.0, 0.10))
	for i in range(7):
		var angle := phase + TAU * i / 7.0
		low.append(center + size * Vector3(cos(angle), rng.randf_range(-0.47,-0.24), sin(angle)) * rng.randf_range(0.78,1.05))
		high.append(center + size * Vector3(cos(angle+0.20), rng.randf_range(0.33,0.56), sin(angle+0.20)) * rng.randf_range(0.70,0.99))
	for i in range(7):
		var j := (i+1) % 7
		var outward := low[i] + low[j] - 2.0 * center
		var leaf := base.lightened(rng.randf_range(0,0.07))
		_face(surface, center - Vector3.UP * size.y, low[j], low[i], outward + Vector3.DOWN, leaf.darkened(0.13), center)
		_face(surface, low[i], low[j], high[i], outward, leaf, center)
		_face(surface, low[j], high[j], high[i], outward, leaf, center)
		_face(surface, high[i], high[j], center + Vector3.UP * size.y, outward + Vector3.UP, leaf.lightened(0.055), center)


static func _face(surface : SurfaceTool, a : Vector3, b : Vector3, c : Vector3, outward : Vector3, tint : Color, crown_center : Variant = null) -> void:
	var normal := (c-a).cross(b-a).normalized()
	if normal.dot(outward) < 0.0:
		var old_b := b
		b = c
		c = old_b
		normal = -normal
	for point : Vector3 in [a,b,c]:
		var vertex_normal := normal
		if crown_center != null:
			vertex_normal = normal.lerp((point - Vector3(crown_center)).normalized(), 0.80).normalized()
		surface.set_normal(vertex_normal)
		surface.set_color(tint.srgb_to_linear())
		surface.add_vertex(point)
