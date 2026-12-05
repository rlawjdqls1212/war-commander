shader_type spatial;
render_mode cull_disabled;

uniform int surface_kind = 0;

float grain(vec2 position) {
	return fract(sin(dot(position, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float noise = grain(floor(UV * 55.0));
	vec3 colour = vec3(0.105, 0.112, 0.106);
	if (surface_kind == 1) {
		vec2 grid = UV * vec2(4.0, 3.0);
		grid.x += mod(floor(grid.y), 2.0) * 0.5;
		vec2 edge = min(fract(grid), 1.0 - fract(grid));
		vec2 aa = max(fwidth(grid), vec2(0.001));
		float joint = min(smoothstep(0.025, 0.025 + aa.x, edge.x), smoothstep(0.025, 0.025 + aa.y, edge.y));
		colour = mix(vec3(0.175, 0.18, 0.165), vec3(0.24, 0.25, 0.225), joint);
	} else if (surface_kind == 2) {
		colour = vec3(0.34, 0.35, 0.32);
	} else if (surface_kind == 3) {
		float wear = grain(floor(UV * 2.5));
		colour = mix(vec3(0.24, 0.23, 0.18), vec3(0.37, 0.35, 0.28), wear);
	}
	ALBEDO = colour * (0.96 + noise * 0.08);
	ROUGHNESS = 0.94;
}
