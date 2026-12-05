shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D detail_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_detail_texture = false;
uniform float texture_scale = 0.22;
varying vec3 world_position;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() { world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	float large=noise(world_position.xz*0.22);
	float fine=noise(world_position.xz*3.1);
	float grain=noise(world_position.xz*18.0);
	vec3 base=COLOR.rgb*(0.88+large*0.18+fine*0.035+grain*0.012);
	if(use_detail_texture) { base=mix(base,texture(detail_texture,world_position.xz*texture_scale).rgb*COLOR.rgb*1.9,0.58); }
	ALBEDO=base;
	ROUGHNESS=0.93;
	SPECULAR=0.13;
}
