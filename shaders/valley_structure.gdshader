shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 surface_color = vec3(0.1);
varying vec3 world_position;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float grain = hash(floor(world_position.xz * 35.0));
	float macro = noise(world_position.xz * 0.45);
	float slope_shade = mix(0.86, 1.05, clamp(world_normal.y * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = surface_color * (0.91 + grain * 0.09 + macro * 0.08) * slope_shade;
	ROUGHNESS = 0.84;
	SPECULAR = 0.20;
	NORMAL_MAP = normalize(vec3(0.5 + (grain - 0.5) * 0.05, 0.5 + (macro - 0.5) * 0.05, 1.0));
	NORMAL_MAP_DEPTH = 0.25;
}
