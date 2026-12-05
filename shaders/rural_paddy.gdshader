shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// UVs are measured in local field metres, keeping planted rows the same width
// across lots. Vertex alpha selects flooded rice or a dry upland crop.
varying vec3 world_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 fraction = fract(p);
	fraction = fraction * fraction * (3.0 - 2.0 * fraction);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), fraction.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), fraction.x), fraction.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float wet = COLOR.a;
	float row_coordinate = UV.x / 0.14;
	float antialias = max(fwidth(row_coordinate), 0.035);
	float row = 1.0 - smoothstep(0.12, 0.12 + antialias, abs(fract(row_coordinate) - 0.5));
	float mottling = noise(UV * 3.5);
	float clods = noise(UV * 15.0);
	vec3 soil = COLOR.rgb * (0.70 + mottling * 0.24 + clods * 0.06);
	vec3 crop = COLOR.rgb * vec3(0.92, 1.18, 0.76);
	vec3 shallow_water = mix(vec3(0.19, 0.245, 0.205), COLOR.rgb * 0.68, 0.42);
	vec3 base = mix(soil, shallow_water, wet * 0.8);
	ALBEDO = mix(base, crop, row * mix(0.16, 0.42, wet));
	ROUGHNESS = mix(0.96, 0.29, wet * (1.0 - row * 0.8));
	SPECULAR = mix(0.12, 0.35, wet);
	float ripple = sin(world_position.x * 13.0 + TIME * 0.7) * sin(world_position.z * 16.0 - TIME * 0.45);
	NORMAL_MAP = vec3(0.5 + ripple * wet * 0.018, 0.5 + cos(UV.y * 18.0) * wet * 0.014, 1.0);
	NORMAL_MAP_DEPTH = 0.14;
}
