shader_type spatial;
// 统一「手绘墨线 + 两阶赛璐璐」着色器：场景建筑 / 道具 / 角色配件 / 3D 主角共用
// 底色 = 原贴图(或底色) × base_color × tint，边缘按掠射角压成墨线，受光做两阶硬切明暗。
// 通过 uniform 支持受击闪白 / 主题染色 / 自发光（和 enemy_model.gdshader 的接口保持同一套命名）。
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 state_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_texture = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ink : hint_range(0.0, 1.0) = 0.82;          // 轮廓墨边强度
uniform float ink_width : hint_range(0.5, 4.0) = 1.7;      // 墨边收口宽度（幂指数越小边越宽）
uniform float shade_floor : hint_range(0.0, 1.0) = 0.68;   // 背光面亮度（暗部）
uniform float sharpen : hint_range(0.0, 1.5) = 0.55;       // 贴图锐化（抵消低清贴图 mipmap 发糊）
uniform vec4 shade_tint : source_color = vec4(0.68, 0.72, 0.90, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float glow : hint_range(0.0, 6.0) = 0.0;

void fragment() {
	vec3 tex_c = vec3(1.0);
	if (use_texture) {
		vec4 t = texture(albedo_tex, UV);
		tex_c = t.rgb;
		// 反锐化掩模：4 邻域均值做模糊参考，把贴图边缘提亮/压暗，远处也不糊
		vec2 px = 1.0 / vec2(textureSize(albedo_tex, 0));
		vec3 nb = texture(albedo_tex, UV + vec2(px.x, 0.0)).rgb + texture(albedo_tex, UV - vec2(px.x, 0.0)).rgb
			+ texture(albedo_tex, UV + vec2(0.0, px.y)).rgb + texture(albedo_tex, UV - vec2(0.0, px.y)).rgb;
		nb *= 0.25;
		tex_c = clamp(tex_c + (tex_c - nb) * sharpen, vec3(0.0), vec3(1.0));
	}
	vec3 c = tex_c * base_color.rgb * tint.rgb * state_color.rgb;
	// 轮廓墨边：视线越贴近表面法线侧面，越压成墨色
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndv, ink_width);
	vec3 ink_col = vec3(0.028, 0.032, 0.052);
	ALBEDO = mix(c, ink_col, clamp(rim * ink, 0.0, 1.0));
	EMISSION = glow_color.rgb * glow;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float t = smoothstep(-0.08, 0.10, ndl);
	vec3 band = mix(shade_tint.rgb * shade_floor, vec3(1.0), t);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * band;
}