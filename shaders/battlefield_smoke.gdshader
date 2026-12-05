shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled;

uniform float cloud_opacity : hint_range(0.0,1.0)=0.65;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0)),f.x),f.y);
}
void vertex() {
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(
		INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2]*length(MODEL_MATRIX[2].xyz),MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX=mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec2 centered=UV*2.0-1.0;
	float radius=length(centered);
	float texture_noise=noise(UV*6.0+vec2(TIME*0.025,0.0));
	float edge=1.0-smoothstep(0.4+texture_noise*0.12,1.0,radius);
	ALBEDO=mix(vec3(0.56,0.58,0.55),vec3(0.78,0.79,0.75),texture_noise);
	ALPHA=edge*(0.7+texture_noise*0.3)*cloud_opacity;
}
