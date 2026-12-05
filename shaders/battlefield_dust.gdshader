shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled;

uniform float progress = 0.0;
uniform int surface_kind = 0;
uniform float variation = 0.0;

float hash(vec2 point) {
	return fract(sin(dot(point,vec2(127.1,311.7))) * 43758.5453);
}

float noise(vec2 point) {
	vec2 cell=floor(point);
	vec2 fraction=fract(point);
	fraction=fraction*fraction*(3.0-2.0*fraction);
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),fraction.x),mix(hash(cell+vec2(0,1)),hash(cell+vec2(1)),fraction.x),fraction.y);
}

void vertex() {
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0].xyz),INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1].xyz),INV_VIEW_MATRIX[2]*length(MODEL_MATRIX[2].xyz),MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX=mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 position=UV*2.0-1.0;
	float detail=noise(UV*6.0+vec2(variation,progress*0.7));
	float fine=noise(UV*17.0+variation*7.0);
	float edge=1.0-smoothstep(0.35+detail*0.18,1.0,length(position*vec2(1.0,0.90)));
	float fade=smoothstep(0.0,0.09,progress)*(1.0-smoothstep(0.32,1.0,progress));
	vec3 colour=mix(vec3(0.29,0.245,0.17),vec3(0.51,0.46,0.35),detail);
	float opacity=edge*fade*(0.34+fine*0.20);
	if (surface_kind==1) {
		colour=mix(vec3(0.31,0.32,0.29),vec3(0.55,0.54,0.46),detail);
	} else if (surface_kind==2) {
		float jets=smoothstep(0.42,0.70,noise(vec2(UV.x*27.0,UV.y*3.0+variation)));
		opacity*=jets*(1.0-smoothstep(0.0,1.0,UV.y))*1.6;
		colour=mix(vec3(0.36,0.48,0.48),vec3(0.81,0.86,0.79),fine);
	}
	ALBEDO=colour;
	ALPHA=opacity;
}
