shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float variation = 0.0;
uniform int surface_kind = 0;

float hash(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 local = fract(point);
	local = local * local * (3.0 - 2.0 * local);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), local.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), local.x), local.y);
}

void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	float detail = noise(point * 8.0 + variation);
	float grains = noise(point * 23.0 + variation * 2.1);
	float radius = length(point) + (detail - 0.5) * 0.065;
	float front = mix(0.12, 0.94, pow(progress, 0.48));
	float width = mix(0.12, 0.055, progress);
	float ridge = 1.0 - smoothstep(width * 0.25, width, abs(radius - front));
	float wake = smoothstep(front - width * 3.0, front, radius) * (1.0 - smoothstep(front, front + width, radius));
	float fade = pow(1.0 - progress, 1.5);
	vec3 earth = mix(vec3(0.35, 0.29, 0.19), vec3(0.62, 0.54, 0.39), detail);
	if (surface_kind == 1) {
		earth = mix(vec3(0.34, 0.35, 0.31), vec3(0.60, 0.59, 0.51), detail);
	}
	ALBEDO = earth;
	ALPHA = (ridge * 0.32 + wake * 0.10) * fade * (0.55 + grains * 0.45);
}
