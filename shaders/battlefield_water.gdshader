shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

varying vec3 world_position;
uniform vec4 water_color : source_color=vec4(0.20,0.32,0.29,0.94);
void vertex() { world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	float a=sin(world_position.x*2.0+world_position.z*0.8+TIME*0.7);
	float b=sin(world_position.z*2.9-world_position.x*0.7-TIME*0.55);
	ALBEDO=water_color.rgb+vec3((a+b)*0.014);
	NORMAL=normalize(vec3(a*0.055,1.0,b*0.035));
	ROUGHNESS=0.23;
	METALLIC=0.15;
	SPECULAR=0.55;
	ALPHA=water_color.a;
}
