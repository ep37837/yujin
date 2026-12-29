shader_type spatial;
// 3D 主角（Quaternius 超级英雄男性素体）专用手绘着色：
// 在顶点阶段记录网格静止姿态坐标，片元阶段按静止部位分区上色：
//   头部/手 → 肤色（保留原贴图细节）；靴子段 → 深棕皮靴；其余躯干四肢 → 深色风衣（两阶压平）
// armor_mode = true 时整身变成黑钢甲（王国大 BOSS「堕落骑士」用），只留面部裂口一点肤色。
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 state_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = true;

uniform vec4 skin_color : source_color = vec4(1.0, 0.93, 0.87, 1.0);
uniform vec4 coat_color : source_color = vec4(0.095, 0.105, 0.155, 1.0);
uniform vec4 coat_hi : source_color = vec4(0.17, 0.185, 0.27, 1.0);
uniform vec4 boot_color : source_color = vec4(0.16, 0.10, 0.075, 1.0);
uniform vec4 accent_color : source_color = vec4(0.82, 0.20, 0.16, 1.0);
uniform bool armor_mode = false;
uniform bool full_helm = false;

uniform float skin_top : hint_range(-0.5, 2.5) = 1.52;   // 骨架空间坐标：高于此值是头（脚底 0，头顶约 1.96）
uniform float hand_x : hint_range(0.0, 1.5) = 0.50;      // 骨架空间坐标：|x| 大于此值是手掌
uniform float boot_y : hint_range(-1.0, 2.5) = 0.22;     // 骨架空间坐标：低于此值是靴子

uniform float ink : hint_range(0.0, 1.0) = 0.80;
uniform float ink_width : hint_range(0.5, 4.0) = 1.7;
uniform float shade_floor : hint_range(0.0, 1.0) = 0.58;
uniform vec4 shade_tint : source_color = vec4(0.56, 0.62, 0.86, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float glow : hint_range(0.0, 6.0) = 0.0;

varying vec3 v_rest;

void vertex() {
	v_rest = VERTEX;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	vec3 tex = t.rgb;
	float luma = dot(tex, vec3(0.299, 0.587, 0.114));
	bool is_head = v_rest.y > skin_top;
	bool is_hand = abs(v_rest.x) > hand_x;
	bool is_boot = v_rest.y < boot_y;

	vec3 col;
	if (armor_mode) {
		// 黑钢甲：两阶金属明暗（用贴图亮度当手绘笔触变化）
		float band = luma > 0.42 ? 1.0 : 0.78;
		col = coat_color.rgb * band * (0.75 + luma * 0.6);
		// 胸甲中缝 / 肩甲饰带：偏红的高光条
		if (!full_helm && is_head && v_rest.y < skin_top + 0.10) {
			col = skin_color.rgb * tex;   // 露出的下半张脸
		}
		float belt = smoothstep(0.035, 0.06, abs(v_rest.y + 0.02)) * 0.0;
		col += accent_color.rgb * belt;
	} else {
		if (is_head) {
			col = tex * skin_color.rgb;
		} else if (is_hand) {
			// 露指手套：手背近腕处是深色，指尖留肤色
			col = abs(v_rest.x) > hand_x + 0.10 ? tex * skin_color.rgb : coat_color.rgb * 1.35;
		} else if (is_boot) {
			col = boot_color.rgb * (0.85 + luma * 0.45);
		} else {
			float band = luma > 0.45 ? 1.0 : 0.8;
			col = mix(coat_color.rgb, coat_hi.rgb, band * 0.55) * (0.85 + luma * 0.35);
			// 高领内衬 / 胸前一点旧猩红布条
			if (v_rest.y > 0.34 && v_rest.y < 0.50 && abs(v_rest.x) < 0.07) {
				col = mix(col, accent_color.rgb * 0.8, 0.75);
			}
		}
	}
	col *= base_color.rgb * tint.rgb * state_color.rgb;
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndv, ink_width);
	ALBEDO = mix(col, vec3(0.028, 0.032, 0.052), clamp(rim * ink, 0.0, 1.0));
	EMISSION = glow_color.rgb * glow + state_color.rgb * max(0.0, max(state_color.r - 1.0, max(state_color.g - 1.0, state_color.b - 1.0))) * col * 1.5;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float t = smoothstep(-0.08, 0.10, ndl);
	vec3 band = mix(shade_tint.rgb * shade_floor, vec3(1.0), t);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * band;
}