shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float variation = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	float radius = length(point);
	float angle = atan(point.y, point.x);
	float lobes = 0.04 * sin(angle * 7.0 + variation) + 0.025 * sin(angle * 13.0 - variation);
	float halo = exp(-radius * radius * 7.0) * (1.0 - smoothstep(0.7, 1.0, radius));
	float core = 1.0 - smoothstep(0.08, 0.42 + lobes, radius);
	float fade = pow(1.0 - progress, 1.7);
	vec3 colour = mix(vec3(1.0, 0.31, 0.045), vec3(1.0, 0.94, 0.72), core);
	ALBEDO = colour;
	EMISSION = colour * core * fade * 1.2;
	ALPHA = (core * 0.85 + halo * 0.45) * fade;
}
