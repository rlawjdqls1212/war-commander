shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform float plant_kind = 0.0;
varying vec3 plant_color;

void vertex() {
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	float tip=clamp(UV.y,0.0,1.0);
	float gust=sin(TIME*0.83+world.x*0.27+world.z*0.18)*0.62+sin(TIME*1.7+world.z*1.6)*0.23;
	float bend=tip*tip*mix(0.032,0.013,plant_kind)*gust;
	VERTEX.x+=bend;
	VERTEX.z+=bend*0.48;
	float variation=0.88+0.16*fract(sin(dot(floor(world.xz*2.0),vec2(19.7,37.3)))*1173.7);
	plant_color=COLOR.rgb*variation;
}

void fragment() {
	ALBEDO=plant_color*mix(0.64,1.08,clamp(UV.y,0.0,1.0));
	ROUGHNESS=0.94;
	SPECULAR=0.08;
	BACKLIGHT=plant_color*0.10;
}
