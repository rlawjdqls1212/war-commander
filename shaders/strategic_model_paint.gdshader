shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 hull_color : source_color;
uniform sampler2D source_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool textured = false;
uniform bool vertex_paint = false;

void fragment() {
	// The tactical livery contains fine camouflage and stowage. Compress its
	// contrast so the shape of a 40-pixel vehicle still reads at map scale.
	float detail = textured ? dot(texture(source_texture, UV, 0.8).rgb, vec3(0.30, 0.59, 0.11)) : 0.42;
	vec3 paint = hull_color.rgb * mix(0.38, 1.22, sqrt(clamp(detail, 0.0, 1.0)));
	if (vertex_paint) {
		float value = dot(COLOR.rgb, vec3(0.30, 0.59, 0.11));
		paint = mix(COLOR.rgb * 0.70, hull_color.rgb, smoothstep(0.12, 0.45, value));
		if (UV2.x >= 5.5) {
			// Keep dark tires, blue-gray windows and canvas distinct at icon size.
			paint = UV2.x < 6.5 ? mix(COLOR.rgb, hull_color.rgb, 0.45) : COLOR.rgb;
		}
	}
	ALBEDO = paint;
	ROUGHNESS = 0.78;
	METALLIC = 0.08;
}
