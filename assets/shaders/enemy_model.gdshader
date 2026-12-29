shader_type spatial;
// 敌人 3D 模型统一着色（手绘化）：
// 最终颜色 = 模型各部位底色(base_color) × 主题染色(tint) × 状态色(state_color)
// 状态色分量超过 1 时（受击闪白 / 红蓝蓄力脉冲）叠加自发光，等价于原来 Sprite3D 的 modulate 效果。
// 为了和粗黑墨线手绘场景统一：轮廓用暗色墨边收口（rim），受光用两阶赛璐璐明暗（light 里分段）。
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 state_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float glow : hint_range(0.0, 3.0) = 0.0;
uniform float ink : hint_range(0.0, 1.0) = 0.78;         // 轮廓墨边强度
uniform float shade_floor : hint_range(0.0, 1.0) = 0.66; // 背光面亮度（两阶明暗的暗部）

void fragment() {
	vec3 c = base_color.rgb * tint.rgb * state_color.rgb;
	// 轮廓墨边：视线越贴近表面法线侧面，越压成墨色，和场景的粗黑描边接上
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.0);
	vec3 ink_col = vec3(0.035, 0.04, 0.06);
	ALBEDO = mix(c, ink_col, clamp(rim * ink, 0.0, 1.0));
	EMISSION = c * glow;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}

void light() {
	// 两阶赛璐璐明暗：亮面 / 暗面硬切，不再像光滑塑料
	float ndl = dot(NORMAL, LIGHT);
	float t = smoothstep(-0.10, 0.08, ndl);
	float band = mix(shade_floor, 1.0, t);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * band;
}