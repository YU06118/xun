shader_type canvas_item;
render_mode unshaded;

// 《醺》酒糟池水体（GL Compatibility / GLES3 可用）。
// 程序化噪声，不读任何外部贴图；细波流动 + 斜向扫光高光 + 浑浊酒汤底色 + 池边暗角深浅。
// 遮罩在节点矩形内按 0..1 UV 做椭圆柔边，池外全透明，不出现生硬矩形边界。
// 时间由 world_area 逐帧写入 time  uniform（与世界动画时钟 _anim_time 对齐）。

uniform vec2 pool_center = vec2(0.0, 0.0);      // 世界坐标池心（记录/对位用）
uniform vec2 water_radii = vec2(180.0, 130.0); // 世界椭圆半径（记录/对位用）
uniform float time : hint_range(0.0, 100000.0) = 0.0;

uniform vec4 wine_color : source_color = vec4(0.270, 0.200, 0.100, 1.0);   // 暗黄酒汤主色
uniform vec4 wine_light : source_color = vec4(0.380, 0.300, 0.160, 1.0);   // 酒汤受光面
uniform vec4 deep_color : source_color = vec4(0.055, 0.070, 0.070, 1.0);   // 池底/池边冷青灰暗部
uniform vec4 cold_color : source_color = vec4(0.360, 0.460, 0.470, 1.0);   // 冷青灰环境反光
uniform vec4 highlight_color : source_color = vec4(0.920, 0.820, 0.550, 1.0); // 波纹/扫光高光

uniform float wave_speed : hint_range(0.05, 3.0) = 0.55;
uniform float wave_strength : hint_range(0.0, 1.0) = 0.55;
uniform float turbidity : hint_range(0.0, 1.0) = 0.55;
uniform float highlight_strength : hint_range(0.0, 1.5) = 0.70;
uniform float edge_shade : hint_range(0.0, 1.0) = 0.50;


float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 三层分形噪声：低频浑浊团块 + 中频浮沫 + 细碎起伏。
float fbm(vec2 p) {
	float v = 0.0;
	v += value_noise(p) * 0.55;
	v += value_noise(p * 2.13 + 17.0) * 0.28;
	v += value_noise(p * 4.37 + 41.0) * 0.17;
	return v;
}


void fragment() {
	vec2 uv = UV;

	// 椭圆遮罩：节点矩形内切椭圆，rim 柔和过渡，池外透明。
	vec2 q = (uv - 0.5) * 2.0;
	float d = length(q);
	float mask = 1.0 - smoothstep(0.80, 1.0, d);

	if (mask >= 0.003) {
		float t = time;

		// 浑浊流动域：两层交叉滚动的噪声坐标。
		vec2 f1 = vec2(uv.x * 2.6, uv.y * 1.9) + vec2(t * 0.16, -t * 0.10);
		vec2 f2 = vec2(uv.x * 5.2, uv.y * 3.8) - vec2(t * 0.07, t * 0.12);
		float turb = fbm(f1) * 0.65 + fbm(f2) * 0.35;

		// 池底深浅：边缘压向冷青灰暗部，中心透出酒色。
		float rim = smoothstep(0.55, 1.0, d);
		vec3 col = mix(wine_light.rgb, wine_color.rgb, turb);
		col = mix(col, deep_color.rgb, rim * edge_shade);

		// 冷青灰环境反光：左上光源方向的弱罩染，随噪声明暗起伏。
		vec2 cold_dir = normalize(vec2(-0.55, -0.75));
		float cold = smoothstep(-0.2, 0.9, dot(uv - 0.5, cold_dir) + (fbm(f1 * 1.4) - 0.5) * 0.4);
		col = mix(col, cold_color.rgb, cold * 0.16);

		// 细碎波纹：两组交叉正弦，相位被噪声扰动，避免规则条纹。
		float rip1 = sin((uv.y + 0.16 * fbm(f2)) * 30.0 + t * wave_speed * 1.35);
		float rip2 = sin((uv.x - 0.12 * fbm(f2 + 4.0)) * 24.0 - t * wave_speed * 1.05);
		float rip = rip1 * 0.6 + rip2 * 0.4;
		float crest = pow(max(rip1, 0.0), 10.0);
		col += highlight_color.rgb * crest * 0.22 * wave_strength;
		col += highlight_color.rgb * (rip * 0.5) * 0.06 * wave_strength;

		// 斜向扫过的反光高光：一条缓慢斜移的光带，噪声打碎成碎金反光。
		vec2 diag = normalize(vec2(0.72, 0.69));
		float s = dot(uv - 0.5, diag);
		float sweep = 0.5 + 0.5 * sin(s * 7.0 - t * 0.65);
		float band = smoothstep(0.5, 0.95, sweep);
		float sparkle = 0.4 + 0.6 * fbm(f2 * 1.6 + 9.0);
		col += highlight_color.rgb * band * sparkle * highlight_strength * 0.30;

		// 轻微浑浊颗粒：低频明暗起伏，避免大面积纯色。
		col *= 1.0 + (turb - 0.5) * 0.16 * turbidity;

		COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), mask);
	} else {
		COLOR = vec4(0.0);
	}
}
