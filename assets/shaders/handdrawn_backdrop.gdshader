shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// 2D 手绘底图材质：1:1 显示 + 邻近 texel 的轻度锐化（unsharp mask）+ 轻对比/饱和，抵消 1920→1280 双线性缩放的发虚，
// 让粗黑墨线更黑更利落、平涂色块更实，同时保留纸面颗粒。tint 用于宝箱房/商店房的氛围染色。
uniform sampler2D albedo_tex : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float sharpen = 0.55;
uniform float contrast = 1.06;
uniform float saturation = 1.08;

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(albedo_tex, 0));
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 nb = texture(albedo_tex, UV + vec2(px.x, 0.0)).rgb
		+ texture(albedo_tex, UV - vec2(px.x, 0.0)).rgb
		+ texture(albedo_tex, UV + vec2(0.0, px.y)).rgb
		+ texture(albedo_tex, UV - vec2(0.0, px.y)).rgb;
	vec3 col = c + (c - nb * 0.25) * sharpen;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, saturation);
	col = (col - vec3(0.5)) * contrast + vec3(0.5);
	ALBEDO = clamp(col * tint.rgb, vec3(0.0), vec3(1.0));
}