shader_type spatial;
render_mode cull_disabled, diffuse_burley;

varying vec3 world_position;
uniform vec3 vegetation_tint = vec3(1.0);

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float tip = clamp(VERTEX.y / 0.23, 0.0, 1.0);
	VERTEX.x += sin(TIME * 1.2 + world.x * 1.6 + world.z * 0.8) * tip * tip * 0.025;
	world_position = world;
}

void fragment() {
	ALBEDO = COLOR.rgb * vegetation_tint * mix(0.68, 1.08, UV.y);
	ROUGHNESS = 0.91;
	SPECULAR = 0.12;
	BACKLIGHT = COLOR.rgb * 0.10;
}
