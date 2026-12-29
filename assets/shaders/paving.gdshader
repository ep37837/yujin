shader_type spatial;
// 手绘中世纪石板地（全程序化，无贴图）：不规则多边形大石板 + 墨线石缝 + 倒角高光 + 苔藓 / 裂隙余烬
// 用世界坐标 xz 直接算 Voronoi，石缝用 fwidth 抗锯齿，任何距离都保持锐利，替代低清贴图地砖。
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec4 stone_color : source_color = vec4(0.58, 0.62, 0.76, 1.0);
uniform vec4 stone_color_b : source_color = vec4(0.74, 0.70, 0.62, 1.0);
uniform vec4 grout_color : source_color = vec4(0.055, 0.06, 0.095, 1.0);
uniform vec4 moss_color : source_color = vec4(0.25, 0.40, 0.22, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.42, 0.14, 1.0);
uniform float stone_size = 0.94;                 // 每块石板平均边长（米）
uniform float grout = 0.036;                     // 石缝宽度（米）
uniform float moss : hint_range(0.0, 1.0) = 0.0; // 苔藓覆盖
uniform float ember : hint_range(0.0, 1.0) = 0.0; // 裂隙余烬发光
uniform float shade_floor : hint_range(0.0, 1.0) = 0.64;
uniform float brightness = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

void voronoi_edge(vec2 p, out float edge, out float f2, out vec2 cell_id, out vec2 to_edge) {
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 r1 = vec2(0.0);
	vec2 r2 = vec2(0.0);
	vec2 sid = vec2(0.0);
	vec2 base = floor(p);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(base + g);
			vec2 r = g + 0.12 + o * 0.76 - fract(p);
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				r2 = r1;
				d1 = d;
				r1 = r;
				sid = base + g;
			} else if (d < d2) {
				d2 = d;
				r2 = r;
			}
		}
	}
	float len = sqrt(max(d2 + d1 - 2.0 * dot(r1, r2), 0.00001));
	edge = (d2 - d1) / (2.0 * len);
	f2 = sqrt(d2);
	cell_id = sid;
	to_edge = normalize(r2 - r1 + vec2(0.00001));
}

void fragment() {
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wpos.xz / stone_size;
	// 轻微扭曲，让 Voronoi 边界像手绘一样有自然起伏
	vec2 wob = vec2(vnoise(p * 1.6 + 3.7), vnoise(p * 1.6 + 21.3)) - 0.5;
	p += wob * 0.07;

	float edge;
	float f2;
	vec2 cid;
	vec2 to_edge;
	voronoi_edge(p, edge, f2, cid, to_edge);
	float aa = min(fwidth(edge), 0.012) + 0.002;
	float g = grout / stone_size * 0.42;

	float h = hash12(cid * 1.37 + 3.11);
	vec3 c = mix(stone_color.rgb, stone_color_b.rgb, h * 0.42);
	c *= 0.93 + 0.14 * hash12(cid + 17.3);
	// 石面云斑
	float mot = vnoise(wpos.xz * 4.6 + cid * 3.3) - 0.5;
	c *= 1.0 + mot * 0.07;
	// 倒角：靠近石缝压暗，内缘一条高光
	float bevel = smoothstep(g, g + 0.10, edge);
	c *= mix(0.82, 1.0, bevel);
	float hl = smoothstep(g + 0.012, g + 0.05, edge) * (1.0 - smoothstep(g + 0.05, g + 0.14, edge));
	c += stone_color_b.rgb * hl * 0.10 * (0.55 + 0.45 * to_edge.y);
	// 细碎磨损斑点
	float speck = step(0.985, hash12(floor(wpos.xz * 42.0))) * 0.16;
	c *= 1.0 - speck;

	// 石缝墨线
	float ink = 1.0 - smoothstep(g - aa, g + aa, edge);
	vec3 grout_c = grout_color.rgb * (0.85 + 0.3 * hash12(cid + 5.0));
	c = mix(c, grout_c, ink * 0.92);

	// 苔藓：石缝里更密，石面上成片
	float moss_n = vnoise(wpos.xz * 1.25 + 7.0) * 0.65 + vnoise(wpos.xz * 3.7 + 1.3) * 0.35;
	float mm = smoothstep(0.50, 0.74, moss_n);
	vec3 moss_c = moss_color.rgb * (0.72 + 0.5 * vnoise(wpos.xz * 6.5 + 3.0));
	c = mix(c, moss_c, clamp(mm * moss * (0.42 + ink * 0.78), 0.0, 1.0));

	// 裂隙余烬（魔王城 / 矮人炉火）
	float em_n = vnoise(wpos.xz * 0.85 + 41.0);
	float em_gap = smoothstep(0.55, 0.78, em_n);
	float em_line = 1.0 - smoothstep(g * 0.35 - aa, g * 0.35 + aa, edge);
	float em_mask = ember * em_gap * em_line;
	c = mix(c, ember_color.rgb * 0.9, clamp(em_mask * 1.4, 0.0, 1.0));

	ALBEDO = c * brightness;
	EMISSION = ember_color.rgb * em_mask * 1.5;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float t = smoothstep(-0.08, 0.10, ndl);
	float band = mix(shade_floor, 0.88, t);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * band;
}