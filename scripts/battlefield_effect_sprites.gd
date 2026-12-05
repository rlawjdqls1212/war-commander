extends RefCounted


const TEXTURES := {
	"flash": preload("res://assets/effects/flash.png"),
	"fire": preload("res://assets/effects/fire.png"),
	"smoke": preload("res://assets/effects/smoke.png"),
	"muzzle": preload("res://assets/effects/muzzle.png"),
}


func has_effect(kind : String) -> bool:
	return TEXTURES.has(kind)


func make_mesh(kind : String) -> QuadMesh:
	var mesh = QuadMesh.new()
	mesh.size = Vector2(2.0, 1.0) if kind == "muzzle" else Vector2(2.0, 2.0)
	return mesh


func make_material(kind : String) -> ShaderMaterial:
	var material = ShaderMaterial.new()
	material.shader = load("res://shaders/battlefield_muzzle.gdshader" if kind == "muzzle" else "res://shaders/battlefield_sprite.gdshader")
	material.set_shader_parameter("sprite_atlas", TEXTURES[kind])
	material.set_shader_parameter("frame_grid", Vector2.ONE if kind == "muzzle" else Vector2(6, 4))
	return material


func update(node : MeshInstance3D, kind : String, age : float, lifetime : float) -> void:
	var ratio : float = clampf(age / maxf(0.01, lifetime), 0.0, 1.0)
	var frame : float = 0.0 if kind == "muzzle" else ratio * 23.0
	if kind == "fire":
		frame = fposmod(age * 20.0, 24.0)
	var opacity : float = 1.0
	if kind in ["fire", "muzzle"] : opacity = minf(1.0, (1.0 - ratio) * 4.0)
	elif kind == "smoke" : opacity = smoothstep(0.0, 0.08, ratio) * pow(1.0 - ratio, 0.55) * 0.72
	elif kind == "flash" : opacity = 1.0 - smoothstep(0.65, 1.0, ratio)
	var alpha_step : int = roundi(opacity * 40.0)
	var frame_step : int = roundi(frame * 8.0)
	if int(node.get_meta("sprite_frame", -1)) != frame_step:
		node.material_override.set_shader_parameter("frame_index", float(frame_step) / 8.0)
		node.set_meta("sprite_frame", frame_step)
	if int(node.get_meta("sprite_alpha", -1)) != alpha_step:
		node.material_override.set_shader_parameter("opacity", float(alpha_step) / 40.0)
		node.set_meta("sprite_alpha", alpha_step)
