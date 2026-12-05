shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D source_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 base_colour : source_color = vec4(1.0);
uniform bool use_texture = true;
uniform float source_height = 1.0;
uniform vec3 mesh_origin = vec3(0.0);
varying vec3 source_position;
varying vec3 local_normal;

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(127.1,311.7))) * 43758.5453);
}

void vertex() {
	source_position = VERTEX + mesh_origin;
	local_normal = NORMAL;
}

void fragment() {
	vec4 paint = base_colour;
	if (use_texture) paint *= texture(source_texture, UV);
	float micro = grain(floor(UV * 1024.0));
	float panel = grain(floor(UV * 128.0));
	float h_norm = clamp(source_position.y / max(source_height, 0.001), 0.0, 1.0);
	float dust = 1.0 - smoothstep(0.03, 0.36, h_norm);
	float ground_ao = mix(0.66, 1.0, smoothstep(0.0, 0.30, h_norm));
	float top_sheen = mix(0.92, 1.10, clamp(local_normal.y * 0.5 + 0.5, 0.0, 1.0));
	float luma = dot(paint.rgb, vec3(0.30, 0.59, 0.11));
	vec3 colour = (paint.rgb * 1.12 + vec3(0.004, 0.0045, 0.0035)) * ground_ao * top_sheen;
	colour = mix(colour, vec3(0.145, 0.128, 0.092), dust * 0.15);
	float edge_highlight = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.2);
	colour += paint.rgb * edge_highlight * 0.09 * (1.0 - dust * 0.5);
	ALBEDO = colour * (0.96 + micro * 0.06 + (panel - 0.5) * 0.03);
	METALLIC = clamp(0.16 - dust * 0.08 + luma * 0.06, 0.04, 0.28);
	ROUGHNESS = clamp(0.62 + dust * 0.22 + (micro - 0.5) * 0.06 - luma * 0.12, 0.44, 0.90);
	SPECULAR = 0.46;
	NORMAL_MAP = normalize(vec3(0.5 + (micro - 0.5) * 0.04, 0.5 + (panel - 0.5) * 0.04, 1.0));
	NORMAL_MAP_DEPTH = 0.24;
}
