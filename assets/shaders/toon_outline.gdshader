shader_type spatial;
render_mode unshaded, cull_front;
// 手绘墨线描边：背面外扩一圈深色轮廓（作为 toon_prop 的 next_pass 使用）。

uniform vec4 outline_color : source_color = vec4(0.03, 0.035, 0.06, 1.0);
uniform float outline_width = 0.085;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}