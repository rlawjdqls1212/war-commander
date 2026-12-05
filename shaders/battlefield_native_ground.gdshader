shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D land_cover : filter_linear, repeat_disable;
uniform sampler2D shore_distance : filter_linear, repeat_disable;
uniform sampler2D field_mask : filter_linear, repeat_disable;
uniform bool use_fields = false;
uniform bool use_asphalt_roads = false;
uniform sampler2D aerial_ground : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool use_aerial = false;
uniform float satellite_amount : hint_range(0.0,1.0) = 0.0;
varying vec3 world_position;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
float noise(vec2 p) {
	vec2 cell=floor(p);
	vec2 fraction=fract(p);
	fraction=fraction*fraction*(3.0-2.0*fraction);
	return mix(mix(hash(cell),hash(cell+vec2(1.0,0.0)),fraction.x),
		mix(hash(cell+vec2(0.0,1.0)),hash(cell+vec2(1.0)),fraction.x),fraction.y);
}
vec2 noise_grad(vec2 p) {
	float eps = 0.08;
	return vec2(noise(p + vec2(eps, 0.0)) - noise(p - vec2(eps, 0.0)),
		noise(p + vec2(0.0, eps)) - noise(p - vec2(0.0, eps))) / (2.0 * eps);
}
float shore(vec2 uv) {
	vec2 packed=texture(shore_distance,uv).rg;
	return (((packed.r*256.0+packed.g)/257.0)-0.5)*12.8;
}
void vertex() {
	world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec2 ground=world_position.xz;
	vec3 detail_a=texture(meadow,ground/1.45).rgb;
	vec2 rotated=mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*ground;
	vec3 detail_b=texture(meadow,rotated/1.95+vec2(0.37,0.71)).rgb;
	vec3 grass_texture=mix(detail_a,detail_b,0.34);
	float texture_luma=max(dot(grass_texture,vec3(0.3,0.59,0.11)),0.025);
	vec3 grass=vec3(0.072,0.112,0.056)*clamp(grass_texture/texture_luma,vec3(0.68),vec3(1.18));
	grass*=mix(1.0,clamp(texture_luma/0.14,0.32,1.92),0.82);
	float broad=noise(ground*0.042);
	float fine=noise(ground*14.0);
	float micro=noise(ground*42.0);
	float middle=noise(ground*0.42+vec2(7.0,23.0));
	float tussock=noise(ground*1.7+noise(ground*0.3)*2.0);
	grass*=0.83+broad*0.21+middle*0.12+(micro-0.5)*0.07;
	float old_grass=smoothstep(0.45,0.73,noise(ground*0.14+vec2(27.0,4.0)))*smoothstep(0.24,0.67,middle);
	grass=mix(grass,vec3(0.124,0.136,0.066)*(0.82+tussock*0.26),old_grass*0.36);
	grass=mix(grass,grass*vec3(0.74,0.92,0.72),smoothstep(0.50,0.79,tussock)*0.26);
	float dry=smoothstep(0.40,0.72,noise(ground*0.063+vec2(13.0,7.0)));
	float bare=smoothstep(0.61,0.79,noise(ground*0.18+vec2(3.0,17.0)));
	grass=mix(grass,vec3(0.128,0.112,0.058)*(0.78+fine*0.28),dry*0.24);
	grass=mix(grass,vec3(0.068,0.054,0.033)*(0.78+fine*0.34),bare*0.18);
	vec3 cover=texture(land_cover,UV).rgb;
	float woodland=smoothstep(0.15,0.7,cover.r);
	vec3 soil=vec3(0.058,0.049,0.030)*(0.82+fine*0.28+broad*0.15);
	vec3 base=mix(grass,mix(grass*0.58,soil,0.52),woodland*0.74);
	float slope=1.0-abs(world_normal.y);
	float cliff=smoothstep(0.11,0.44,slope);
	float strata=sin(world_position.y*6.5+noise(ground*0.5)*3.2)*0.5+0.5;
	vec3 rock=mix(vec3(0.22,0.215,0.188),vec3(0.105,0.115,0.102),noise(ground*0.95)*0.7+strata*0.3);
	rock*=0.82+fine*0.24+strata*0.12;
	base=mix(base,rock,cliff);
	float distance=shore(UV);
	float bank=1.0-smoothstep(0.08,1.85,distance);
	vec3 gravel=mix(vec3(0.225,0.20,0.142),vec3(0.12,0.128,0.095),fine*0.7+micro*0.3);
	gravel*=0.86+broad*0.18;
	base=mix(base,gravel,bank*(1.0-cliff*0.25));
	float wet=1.0-smoothstep(-0.15,0.72,distance);
	base*=1.0-wet*0.32;
	float road=smoothstep(0.09,0.52,cover.g)*smoothstep(0.2,1.1,distance);
	vec3 road_color=mix(vec3(0.215,0.192,0.138),vec3(0.125,0.128,0.112),smoothstep(0.28,0.74,cover.g));
	if (use_asphalt_roads) {
		float wear=noise(ground*2.8)*0.5+noise(ground*16.0)*0.5;
		road_color=mix(vec3(0.135,0.136,0.120),vec3(0.082,0.088,0.086),smoothstep(0.26,0.74,cover.g));
		road_color*=0.90+wear*0.18;
	}
	base=mix(base,road_color*(0.88+fine*0.16),road);
	ALBEDO=base;
	ROUGHNESS=mix(mix(0.92,0.76,road*0.5+cliff*0.35),0.28,wet);
	SPECULAR=mix(mix(0.12,0.22,road*0.6+cliff*0.4),0.48,wet);
	vec2 g_tussock=noise_grad(ground*2.2)*(1.0-road)*0.045;
	vec2 g_fine=noise_grad(ground*18.0)*0.032;
	vec2 g_rock=noise_grad(ground*3.8)*cliff*0.085;
	vec2 n_xy=g_tussock+g_fine+g_rock+vec2((micro-0.5)*0.04);
	NORMAL_MAP=normalize(vec3(0.5+n_xy.x,0.5+n_xy.y,1.0));
	NORMAL_MAP_DEPTH=0.58;
	if (use_fields) {
		vec4 lot=texture(field_mask,UV);
		vec2 local=(lot.rg-vec2(0.5))*20.0;
		float row_coordinate=(local.x+sin(local.y*1.2)*0.006)/0.18;
		float antialias=max(fwidth(row_coordinate),0.04);
		float row=1.0-smoothstep(0.13,0.13+antialias,abs(fract(row_coordinate)-0.5));
		float row_detail=1.0-smoothstep(0.45,1.5,antialias);
		float flooded=lot.b;
		float mottling=noise(local*1.7);
		vec3 mud=mix(vec3(0.152,0.132,0.076),vec3(0.106,0.128,0.064),mottling);
		mud*=0.89+noise(local*12.0)*0.19;
		vec3 paddy_water=vec3(0.075,0.115,0.102);
		mud=mix(mud,paddy_water,flooded*(1.0-row*0.55)*0.68);
		float pass=0.5+0.5*sin(local.x*7.4+noise(local*0.5)*0.12);
		float pass_detail=1.0-smoothstep(0.65,2.4,fwidth(local.x*7.4));
		mud*=1.0+(pass-0.5)*0.17*pass_detail;
		vec3 planted=mix(mud,vec3(0.118,0.172,0.058),0.42);
		vec3 field=mix(mud,planted,row*row_detail*0.58);
		ALBEDO=mix(ALBEDO,field,lot.a*0.97);
		ROUGHNESS=mix(ROUGHNESS,mix(0.92,0.20,flooded*(1.0-row*0.72)),lot.a);
		SPECULAR=mix(SPECULAR,mix(0.12,0.52,flooded*(1.0-row*0.72)),lot.a);
		float ripple=sin(local.x*39.0+TIME*0.55)*sin(local.y*47.0-TIME*0.38);
		float corrugation=cos(row_coordinate*6.283185)*row_detail*0.052;
		NORMAL_MAP=normalize(vec3(0.5+(corrugation+ripple*flooded*0.018)*lot.a,0.5+ripple*flooded*lot.a*0.014,1.0));
	}
	if (use_aerial) {
		// Shared campaign atlas aligns the field boundaries, wooded areas and
		// roads with the smaller map. Local material detail returns at ground level.
		vec2 edge = min(UV, vec2(1.0)-UV);
		float inside = smoothstep(-0.04,0.0,min(edge.x,edge.y));
		vec2 folded_uv = 1.0 - abs(mod(UV,2.0)-1.0);
		vec3 survey = texture(aerial_ground,folded_uv).rgb * 0.44;
		float grain = (texture_luma - 0.14)*0.48 + (fine-0.5)*0.10;
		vec3 textured = survey*(1.0 + clamp(grain,-0.25,0.26));
		ALBEDO = mix(ALBEDO,textured,mix(0.65,1.0,inside)*mix(0.84,0.97,satellite_amount));
		ALBEDO *= mix(0.66,1.0,inside);
		// Relief lines follow the live mesh rather than an independent elevation source.
		float level = world_position.y / 0.72;
		float variation = max(fwidth(level),0.001);
		float line = 1.0-smoothstep(variation*0.5,variation*1.65,abs(fract(level+0.5)-0.5));
		ALBEDO *= 1.0-line*satellite_amount*0.16*inside*smoothstep(0.12,0.8,distance);
	}
}
