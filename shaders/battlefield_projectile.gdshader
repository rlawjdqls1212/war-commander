shader_type spatial;
render_mode unshaded, cull_disabled;

void fragment() {
	vec3 colour=pow(COLOR.rgb,vec3(2.2));
	float flame=step(0.5,UV2.x);
	float flicker=0.87+sin(TIME*95.0+VERTEX.z*27.0)*0.13;
	ALBEDO=colour;
	EMISSION=colour*flame*(1.9+flicker);
}
