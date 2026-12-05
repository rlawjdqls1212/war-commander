shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying float material_role;
varying float building_weather;
varying float local_height;

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	material_role = mod(UV2.x, 8.0);
	building_weather = INSTANCE_CUSTOM.z;
	local_height = VERTEX.y;
	if (UV2.x >= 8.0) {
		vec2 anchor = vec2((COLOR.a - 0.5) * 2.0, UV2.y);
		vec2 detail_scale = vec2(2.0, 1.7) / max(INSTANCE_CUSTOM.xy, vec2(0.65));
		VERTEX.xz = anchor + (VERTEX.xz - anchor) * detail_scale;
		if (UV2.x >= 24.0 && INSTANCE_CUSTOM.x < 1.5) {
			VERTEX = vec3(anchor.x, 0.43, anchor.y);
		}
	}
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	vec3 base = paint;
	vec2 cell = fract(UV);
	float footprint = max(fwidth(UV.x), fwidth(UV.y));
	float pattern_visibility = 1.0 - smoothstep(0.18, 0.75, footprint);
	float noise = mix(0.5, grain(floor(UV * 41.0)), 1.0 - smoothstep(0.008, 0.04, footprint));
	float weather = 0.95 + building_weather * 0.065;
	float plinth_ao = mix(0.76, 1.0, smoothstep(0.0, 0.42, local_height));
	ROUGHNESS = 0.86;
	SPECULAR = 0.22;
	if (material_role > 0.5 && material_role < 1.5) {
		vec2 roof_uv = UV * 0.19;
		vec3 scanned_roof = texture(roof_albedo, roof_uv).rgb;
		float roof_luma = dot(scanned_roof,vec3(0.30,0.59,0.11));
		base = paint * clamp(roof_luma * 2.1 + 0.55, 0.68, 1.35) * weather;
		NORMAL_MAP = texture(roof_normal, roof_uv).rgb;
		NORMAL_MAP_DEPTH = 0.56;
		ROUGHNESS = 0.76;
		SPECULAR = 0.28;
	} else if (material_role > 2.5 && material_role < 3.5) {
		// Window glass with subtle sky reflection and warm interior glow
		base = mix(paint, vec3(0.14, 0.19, 0.23), 0.28 + building_weather * 0.10);
		base *= 0.88 + smoothstep(0.0, 1.0, cell.y) * 0.24;
		ROUGHNESS = 0.18;
		SPECULAR = 0.68;
		METALLIC = 0.22;
		EMISSION = vec3(0.24, 0.17, 0.085) * (0.015 + building_weather * 0.022);
	} else if (material_role > 3.5 && material_role < 4.5) {
		vec2 stone = fract(vec2(UV.x * 1.7 + floor(UV.y * 1.8) * 0.5, UV.y * 1.8));
		float mortar = step(0.06, stone.x) * step(0.07, stone.y);
		base *= mix(0.72, 0.96 + noise * 0.12, mortar) * weather * plinth_ao;
	} else if (material_role > 4.5 && material_role < 5.5) {
		float corrugation = sin(UV.x * 94.2478);
		base *= (0.95 + corrugation * 0.045 * (1.0 - smoothstep(0.015, 0.06, footprint)) + noise * 0.03) * weather;
		ROUGHNESS = 0.64;
		SPECULAR = 0.34;
	} else if (material_role > 5.5 && material_role < 6.5) {
		vec2 brick = fract(vec2(UV.x * 5.0 + floor(UV.y * 8.0) * 0.5, UV.y * 8.0));
		float mortar = step(0.04, brick.x) * step(0.10, brick.y);
		base *= mix(0.95, mix(0.70, 0.97 + noise * 0.10, mortar), pattern_visibility) * weather * plinth_ao;
		ROUGHNESS = 0.84;
	} else if (material_role < 0.5) {
		vec2 wall_uv = UV.yx * 0.22;
		vec3 plaster = texture(wall_albedo, wall_uv).rgb;
		float plaster_luma = dot(plaster, vec3(0.30, 0.59, 0.11));
		base *= clamp(plaster_luma * 0.80 + 0.56, 0.74, 1.18) * weather * plinth_ao;
		NORMAL_MAP = texture(wall_normal, wall_uv).rgb;
		NORMAL_MAP_DEPTH = 0.42;
	} else if (material_role > 1.5 && material_role < 2.5) {
		base *= (0.90 + sin(UV.y * 73.0 + noise * 0.8) * 0.03 + noise * 0.09) * plinth_ao;
	} else {
		base *= (0.95 + noise * 0.08) * plinth_ao;
	}
	ALBEDO = base;
}
