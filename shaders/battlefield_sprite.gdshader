shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D sprite_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 frame_grid=vec2(8.0,4.0);
uniform float frame_index=0.0;
uniform float opacity : hint_range(0.0,1.0)=1.0;
uniform vec4 tint : source_color=vec4(1.0);
uniform float sprite_roll=0.0;
uniform float heat=0.0;

void vertex() {
	float sine=sin(sprite_roll);
	float cosine=cos(sprite_roll);
	VERTEX.xy=mat2(vec2(cosine,sine),vec2(-sine,cosine))*VERTEX.xy;
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(
		INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2]*length(MODEL_MATRIX[2].xyz),MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX=mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec2 padding=frame_grid/vec2(textureSize(sprite_atlas,0))*0.5;
	vec2 local_uv=clamp(UV,padding,vec2(1.0)-padding);
	float first=floor(frame_index);
	float next=min(first+1.0,frame_grid.x*frame_grid.y-1.0);
	vec2 frame=vec2(mod(first,frame_grid.x),floor(first/frame_grid.x));
	vec2 next_frame=vec2(mod(next,frame_grid.x),floor(next/frame_grid.x));
	vec4 source=mix(texture(sprite_atlas,(local_uv+frame)/frame_grid),texture(sprite_atlas,(local_uv+next_frame)/frame_grid),fract(frame_index));
	ALBEDO=source.rgb*tint.rgb;
	float hot=max(0.0,max(source.r,max(source.g,source.b))-0.45);
	EMISSION=source.rgb*tint.rgb*hot*heat;
	ALPHA=source.a*opacity*tint.a;
}
