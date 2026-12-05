shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D shore_distance : filter_linear, repeat_disable;
varying vec3 world_position;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float shore(vec2 coordinate) {
	vec2 packed=texture(shore_distance,coordinate).rg;
	return (((packed.r*256.0+packed.g)/257.0)-0.5)*12.8;
}
vec3 noise_gradient(vec2 p) {
	vec2 cell=floor(p);
	vec2 f=fract(p);
	vec2 u=f*f*(3.0-2.0*f);
	vec2 derivative=6.0*f*(1.0-f);
	float a=hash(cell);
	float b=hash(cell+vec2(1.0,0.0));
	float c=hash(cell+vec2(0.0,1.0));
	float d=hash(cell+vec2(1.0));
	return vec3(mix(mix(a,b,u.x),mix(c,d,u.x),u.y),
		mix(b-a,d-c,u.y)*derivative.x,mix(c-a,d-b,u.x)*derivative.y);
}
void vertex() { world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	float distance=shore(UV);
	vec2 p=world_position.xz*2.8+vec2(TIME*0.065,-TIME*0.085);
	vec3 first=noise_gradient(p);
	vec3 second=noise_gradient(p*2.35+vec2(11.3 - TIME*0.04,5.7 + TIME*0.05));
	vec3 third=noise_gradient(world_position.xz*7.5+vec2(-TIME*0.11,TIME*0.09));
	float bank_variation=(first.x-0.5)*0.035;
	if (distance>bank_variation) { discard; }
	float depth=smoothstep(0.04,2.8,-distance);
	vec2 gradient=vec2(shore(UV+vec2(0.0018,0.0))-shore(UV-vec2(0.0018,0.0)),
		shore(UV+vec2(0.0,0.0027))-shore(UV-vec2(0.0,0.0027)));
	vec2 bank_normal=normalize(gradient+vec2(0.0001));
	vec2 bank_flow=vec2(-bank_normal.y,bank_normal.x);
	if (dot(bank_flow,vec2(0.55,0.83))<0.0) { bank_flow=-bank_flow; }
	vec2 flow=normalize(vec2(0.55,0.83));
	vec2 local_flow=normalize(mix(flow,bank_flow,smoothstep(0.04,0.35,length(gradient))*0.72));
	vec2 across=vec2(-flow.y,flow.x);
	vec2 channel=vec2(dot(world_position.xz,flow)*0.52-TIME*0.14,dot(world_position.xz,across)*4.1);
	vec3 streaming=noise_gradient(channel+vec2(3.0,8.0));
	vec3 shallow=vec3(0.072,0.148,0.128);
	vec3 mid_water=vec3(0.028,0.088,0.098);
	vec3 deep=vec3(0.014,0.048,0.068);
	vec3 base=mix(shallow,mix(mid_water,deep,smoothstep(0.35,1.0,depth)),depth)*(0.88+first.x*0.09+streaming.x*0.19);
	vec2 ripple=first.yz*0.028+second.yz*0.016+third.yz*0.009+local_flow*streaming.y*0.014+vec2(-local_flow.y,local_flow.x)*streaming.z*0.024;
	NORMAL_MAP=normalize(vec3(0.5+ripple.x,0.5+ripple.y,1.0));
	NORMAL_MAP_DEPTH=0.68;
	float facing=clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0);
	float fresnel=pow(1.0-facing,3.8);
	vec3 sky=vec3(0.12,0.20,0.25)*(0.92+first.x*0.08);
	base=mix(base,sky,0.14+fresnel*0.38);
	float crest=smoothstep(0.58,0.84,streaming.x)*smoothstep(0.10,0.8,-distance);
	float sparkle=smoothstep(0.74,0.92,first.x*0.5+second.x*0.3+third.x*0.2)*smoothstep(0.15,0.9,-distance);
	base+=vec3(0.010,0.022,0.026)*crest*(0.55+fresnel*0.45)+vec3(0.06,0.055,0.04)*sparkle*0.35;
	float foam=(1.0-smoothstep(0.01,0.15,abs(distance)))*smoothstep(0.60,0.86,second.x);
	float bank_ripple=(0.5+0.5*sin(distance*47.0-TIME*1.1+first.x*2.1))*(1.0-smoothstep(0.10,0.75,-distance));
	bank_ripple*=smoothstep(0.45,0.72,streaming.x)*smoothstep(0.01,0.12,-distance);
	ALBEDO=mix(base,vec3(0.28,0.31,0.29),foam*0.32+bank_ripple*0.085);
	ROUGHNESS=mix(0.24,0.12,depth);
	METALLIC=0.04;
	SPECULAR=0.68;
	ALPHA=mix(0.86,0.99,smoothstep(0.0,0.48,-distance));
}
