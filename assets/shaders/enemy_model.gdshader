shader_type spatial;
// 敌人 3D 模型统一着色：
// 最终颜色 = 模型各部位底色(base_color) × 主题染色(tint) × 状态色(state_color)
// 状态色分量超过 1 时（受击闪白 / 红蓝蓄力脉冲）叠加自发光，等价于原来 Sprite3D 的 modulate 效果。
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 state_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float glow : hint_range(0.0, 3.0) = 0.0;

void fragment() {
	vec3 c = base_color.rgb * tint.rgb * state_color.rgb;
	ALBEDO = c;
	EMISSION = c * glow;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
