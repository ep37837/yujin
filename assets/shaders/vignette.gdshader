shader_type canvas_item;
render_mode unshaded;
// 屏幕暗角：压暗四角与上下边缘，把视线收进手绘场景里，同时让 HUD 文字更清楚
uniform float strength = 0.44;
uniform float softness = 0.40;
uniform vec4 tint : source_color = vec4(0.015, 0.02, 0.045, 1.0);

void fragment() {
	vec2 p = UV - vec2(0.5);
	p.x *= 1.12;
	float d = length(p);
	float v = smoothstep(softness * 0.85, 0.78, d) * strength;
	float bottom = smoothstep(0.80, 1.0, UV.y) * 0.26;
	float top = smoothstep(0.10, 0.0, UV.y) * 0.16;
	COLOR = vec4(tint.rgb, clamp(v + bottom + top, 0.0, 0.80));
}