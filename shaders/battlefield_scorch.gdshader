shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

varying vec4 mark_data;

float hash(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float smooth_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 local = fract(point);
	local = local * local * (3.0 - 2.0 * local);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), local.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), local.x), local.y);
}

void vertex() {
	mark_data = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	vec2 seed = vec2(mark_data.x * 43.7, mark_data.x * 91.3);
	float mottling = smooth_noise(point * 4.0 + seed);
	float detail = smooth_noise(point * 13.0 + seed * 1.7);
	float grain = hash(floor(UV * 85.0) + seed);
	vec2 distortion = vec2(mottling - 0.5, smooth_noise(point * 3.1 + seed.yx) - 0.5) * 0.18;
	float radius = length(point + distortion);
	float edge = 0.82 + (mottling - 0.5) * 0.22;
	float earth = (1.0 - smoothstep(edge - 0.3, edge + 0.12, radius)) * (0.4 + detail * 0.6);
	float charred = (1.0 - smoothstep(0.08, 0.55 + mottling * 0.14, radius)) * (0.6 + detail * 0.4);
	vec3 soil = mix(vec3(0.11, 0.085, 0.055), vec3(0.17, 0.14, 0.10), grain * 0.4);
	ALBEDO = mix(soil, vec3(0.035, 0.032, 0.027), charred);
	ROUGHNESS = 0.98;
	float contrast = mix(0.8, 1.0, mark_data.y);
	ALPHA = max(charred * 0.44, earth * 0.22) * contrast * COLOR.a;
}
