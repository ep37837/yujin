shader_type spatial;
render_mode unshaded, cull_back;
// 赛璐璐风格 3D 建筑材质：固定方向光 + 3 档硬边明暗 + 顶面提亮，贴合手绘平涂风格。
// 不用 3D 场景灯光，保证在 2D 手绘背景前颜色稳定、不发灰。

uniform vec4 base_color : source_color = vec4(0.5, 0.5, 0.55, 1.0);
uniform vec4 shade_color : source_color = vec4(0.15, 0.17, 0.25, 1.0);
uniform vec4 highlight_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform vec3 light_dir = vec3(-0.5, 0.75, 0.35);
uniform float glow_strength = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.6, 0.2, 1.0);

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = dot(wn, normalize(light_dir));
	float band = 0.05;
	if (d > 0.55) {
		band = 1.0;
	} else if (d > 0.08) {
		band = 0.52;
	}
	vec3 col = mix(shade_color.rgb, base_color.rgb, band);
	if (wn.y > 0.7) {
		col = mix(col, highlight_color.rgb, 0.24 * max(band, 0.5));
	}
	ALBEDO = col + glow_color.rgb * glow_strength;
}