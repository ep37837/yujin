shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// 手绘立牌材质：给透明底手绘道具加一点色阶化 + 纸面颗粒，和手绘底图的质感统一
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float levels = 10.0;
uniform float grain = 0.045;

void vertex() {
	// 立牌正对相机（和主角/怪物 Sprite3D 一样是广告牌），避免 58° 俯视把竖直立牌压扁
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	vec3 col = c.rgb * tint.rgb;
	// 轻微色阶化，避免立牌比背景过于平滑
	col = floor(col * levels + vec3(0.5)) / levels;
	// 固定屏幕坐标纸面颗粒，像手绘稿的粗糙质感
	float n = fract(sin(dot(floor(FRAGCOORD.xy * 0.5), vec2(12.9898, 78.233))) * 43758.5453);
	col += vec3((n - 0.5) * grain);
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ALPHA = c.a;
}