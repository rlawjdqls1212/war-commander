shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float grain = fract(sin(dot(floor(local_position.xz * 1800.0),vec2(127.1,311.7))) * 43758.5453);
	float ao = mix(0.74, 1.06, smoothstep(0.0, 0.45, local_position.y));
	float finish = UV2.x;
	bool transport = finish >= 5.5;
	vec3 colour = pow(COLOR.rgb, vec3(2.2));
	float grain_amount = 0.14;
	if (transport) {
		// Average out sub-pixel grain at the overhead gameplay distance.
		float cell_width = 1800.0 * max(fwidth(local_position.x), fwidth(local_position.z));
		grain_amount = 0.06 * (1.0 - smoothstep(0.35, 1.0, cell_width));
	}
	ALBEDO = colour * (1.0 + (grain - 0.5) * grain_amount) * ao;
	METALLIC = UV2.x == 3.0 ? 0.46 : 0.08;
	ROUGHNESS = UV2.x == 3.0 ? 0.48 : 0.78;
	SPECULAR = 0.42;
	if (transport) {
		bool metal = abs(finish - 7.0) < 0.5;
		bool rubber = abs(finish - 8.0) < 0.5;
		bool glass = abs(finish - 9.0) < 0.5;
		METALLIC = metal ? 0.40 : 0.0;
		ROUGHNESS = glass ? 0.22 : (metal ? 0.55 : (rubber ? 0.95 : 0.86));
		SPECULAR = glass ? 0.58 : (rubber ? 0.18 : 0.35);
		if (glass) {
			float grazing = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 3.0);
			ALBEDO = mix(colour, vec3(0.23, 0.30, 0.34), 0.22 * grazing);
		}
	}
}
