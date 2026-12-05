shader_type canvas_item;
render_mode unshaded;

uniform float grade_strength : hint_range(0.0, 1.0) = 0.58;

void fragment() {
	vec3 source = COLOR.rgb;
	float luminance = dot(source, vec3(0.2126, 0.7152, 0.0722));
	vec3 muted = mix(source, vec3(luminance), 0.47);
	vec2 frame_edge = (UV - vec2(0.5, 0.44)) * vec2(1.23, 1.0);
	float falloff = smoothstep(0.08, 0.47, dot(frame_edge, frame_edge));
	float low_haze = smoothstep(0.28, 0.70, UV.y) * (1.0 - smoothstep(0.70, 1.0, UV.y));
	vec3 graded = muted * vec3(0.71, 0.78, 0.84) * (1.0 - 0.24 * falloff);
	graded += vec3(0.016, 0.029, 0.036) * (0.4 + low_haze);
	COLOR.rgb = mix(source, graded, grade_strength);
}
