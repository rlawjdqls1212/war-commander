shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 leaf_tint : source_color = vec4(1.0);
varying float canopy_height;
varying vec3 world_pos;

void vertex() {
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	canopy_height=clamp((VERTEX.y-0.18)/0.82,0.0,1.0);
	float gust=sin(TIME*0.64+world_pos.x*0.12+world_pos.z*0.19);
	float flutter=sin(TIME*2.1+world_pos.x*5.7+world_pos.z*3.1);
	VERTEX.x+=canopy_height*canopy_height*(gust*0.012+flutter*0.0018);
	VERTEX.z+=canopy_height*canopy_height*gust*0.006;
}

void fragment() {
	vec4 leaf=texture(leaf_albedo,UV)*leaf_tint;
	float tree_var=fract(sin(dot(floor(world_pos.xz*0.4),vec2(127.1,311.7)))*43758.5453);
	vec3 rich_leaf=leaf.rgb*mix(vec3(0.86,0.94,0.80),vec3(1.06,1.08,0.92),tree_var);
	float crown_ao=mix(0.68,1.14,smoothstep(0.0,0.95,canopy_height));
	ALBEDO=rich_leaf*crown_ao;
	ALPHA=leaf.a;
	ALPHA_SCISSOR_THRESHOLD=0.38;
	ROUGHNESS=0.78;
	SPECULAR=0.22;
	BACKLIGHT=rich_leaf*vec3(0.22,0.28,0.12)*(0.45+0.55*canopy_height);
}
