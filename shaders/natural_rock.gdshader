shader_type spatial;
render_mode diffuse_burley;
varying vec3 world_position;
float hash(vec3 p) { return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453); }
void vertex() { world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	float fleck=hash(floor(world_position*85.0));
	float lichen=sin(world_position.x*17.0+world_position.y*9.0)*cos(world_position.z*13.0);
	ALBEDO=mix(vec3(0.19,0.20,0.18),vec3(0.28,0.285,0.245),fleck);
	ALBEDO=mix(ALBEDO,vec3(0.21,0.23,0.135),smoothstep(0.55,0.85,lichen)*0.28);
	ROUGHNESS=0.96;
	SPECULAR=0.09;
}
