shader_type spatial;
render_mode unshaded, blend_add, depth_draw_opaque, cull_disabled;

uniform sampler2D sprite_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 frame_grid=vec2(1.0);
uniform float frame_index=0.0;
uniform float opacity : hint_range(0.0,1.0)=1.0;
uniform float sprite_rotation=0.0;

void vertex() {
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(
		(INV_VIEW_MATRIX[0]*cos(sprite_rotation)+INV_VIEW_MATRIX[1]*sin(sprite_rotation))*length(MODEL_MATRIX[0].xyz),
		(-INV_VIEW_MATRIX[0]*sin(sprite_rotation)+INV_VIEW_MATRIX[1]*cos(sprite_rotation))*length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2]*length(MODEL_MATRIX[2].xyz),MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX=mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec4 source=texture(sprite_atlas,UV);
	ALBEDO=source.rgb;
	ALPHA=source.a*opacity;
}
