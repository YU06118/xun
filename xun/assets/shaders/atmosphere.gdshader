shader_type canvas_item;
render_mode unshaded;

// 《醺》氛围后处理（契约 4.5）：暗角 + 轻颗粒/宣纸纹 + 醉意重影/边缘模糊 + 报应红边 + 低血量红晕。
// 单个全屏 pass 完成（GL Compatibility / GLES3 可用）：hint_screen_texture 读取下方画面后叠加，
// 所有强度由 scripts/fx/atmosphere.gd 逐帧写入。默认值即脚本默认档。

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.032;
uniform float paper_strength : hint_range(0.0, 0.3) = 0.045;
uniform float intox_strength : hint_range(0.0, 1.0) = 0.0;
uniform float edge_strength : hint_range(0.0, 1.0) = 0.0;
uniform float retribution_strength : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_strength : hint_range(0.0, 1.0) = 0.0;
uniform float soul_loss_strength : hint_range(0.0, 1.0) = 0.0;
uniform float exposure : hint_range(0.85, 1.15) = 1.0;

uniform vec4 vignette_tint : source_color = vec4(0.025, 0.030, 0.040, 1.0);
uniform vec4 wine_tint : source_color = vec4(0.55, 0.18, 0.20, 1.0);
uniform vec4 retribution_tint : source_color = vec4(0.78, 0.11, 0.12, 1.0);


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


void fragment() {
	vec2 uv = SCREEN_UV;

	// 超椭圆半径：四条边 r=1，四角 r≈1.33，暗角/红边沿屏幕外框走，不随宽高比变形。
	vec2 q = abs(uv - 0.5) * 2.0;
	float r = pow(pow(q.x, 2.6) + pow(q.y, 2.6), 1.0 / 2.6);
	float edge = smoothstep(0.52, 1.14, r);

	// ---------- 醉意：呼吸波动（中心也有小幅晃动，边缘更明显） ----------
	if (intox_strength > 0.001) {
		vec2 wobble = vec2(
			sin(uv.y * 16.0 + TIME * 1.30) + 0.5 * sin(uv.y * 29.0 - TIME * 0.85),
			cos(uv.x * 12.5 + TIME * 1.05) + 0.4 * sin(uv.x * 23.0 + TIME * 0.70)
		);
		uv += wobble * (0.0011 + 0.0019 * edge) * intox_strength;
	}

	vec3 col = texture(screen_texture, uv).rgb;

	// ---------- 醉意：轻模糊 + 酒红重影 + 双通道错位 + 色差 + 酒色暖调 ----------
	// 中心画面也带轻度异变，边缘随半径加重；不再把大部分效果门控在 edge 上。
	if (intox_strength > 0.02) {
		float blur = 0.35 + 0.65 * edge;
		if (blur > 0.01) {
			vec2 step_px = SCREEN_PIXEL_SIZE * mix(1.4, 5.0, intox_strength) * blur;
			vec3 b = col * 0.28;
			b += texture(screen_texture, uv + step_px * vec2(1.0, 0.0)).rgb * 0.09;
			b += texture(screen_texture, uv + step_px * vec2(-1.0, 0.0)).rgb * 0.09;
			b += texture(screen_texture, uv + step_px * vec2(0.0, 1.0)).rgb * 0.09;
			b += texture(screen_texture, uv + step_px * vec2(0.0, -1.0)).rgb * 0.09;
			b += texture(screen_texture, uv + step_px * vec2(0.72, 0.72)).rgb * 0.09;
			b += texture(screen_texture, uv + step_px * vec2(-0.72, 0.72)).rgb * 0.09;
			b += texture(screen_texture, uv + step_px * vec2(0.72, -0.72)).rgb * 0.09;
			b += texture(screen_texture, uv + step_px * vec2(-0.72, -0.72)).rgb * 0.09;
			col = b;
		}

		vec2 from_center = uv - 0.5;
		vec2 radial = from_center / max(length(from_center), 0.0001);
		// 酒红重影：中心也有小幅错位，边缘错位幅度更大
		vec2 ghost_off = (radial * 5.0 + vec2(4.0, 1.2)) * SCREEN_PIXEL_SIZE
			* (0.45 + 0.55 * intox_strength) * (0.55 + 0.45 * edge);
		vec3 g1 = texture(screen_texture, uv + ghost_off).rgb;
		vec3 g2 = texture(screen_texture, uv - ghost_off * 0.65).rgb;
		col += (g1 + g2) * 0.5 * wine_tint.rgb * (0.14 + 0.22 * edge) * intox_strength;

		// 色差：中心带轻微红/蓝错位，边缘拉开
		vec2 ca = radial * SCREEN_PIXEL_SIZE * (1.2 + 3.4 * intox_strength) * (0.5 + 0.5 * edge);
		col.r = mix(col.r, texture(screen_texture, uv + ca).r, 0.5 * intox_strength * (0.5 + 0.5 * edge));
		col.b = mix(col.b, texture(screen_texture, uv - ca).b, 0.5 * intox_strength * (0.5 + 0.5 * edge));

		float cast = intox_strength * (0.30 + 0.30 * edge);
		col = mix(col, col * vec3(1.07, 0.93, 0.90) + wine_tint.rgb * 0.03, cast * 0.55);
	}

	// ---------- 报应暗记：四周朱砂红边脉动 + 轻微泛红 ----------
	if (retribution_strength > 0.001) {
		float pulse = 0.60 + 0.40 * sin(TIME * 4.2);
		float organic = (value_noise(vec2(uv.y * 7.0, TIME * 0.40)) - 0.5) * 0.10;
		float rim = smoothstep(0.76, 1.14, r + organic);
		float a = retribution_strength * pulse;
		col += retribution_tint.rgb * rim * a * 0.40;
		col = mix(col, col * vec3(1.05, 0.86, 0.85), a * 0.22);
	}

	// ---------- 低血量红晕（柔和、慢脉动，弱于报应） ----------
	if (low_hp_strength > 0.001) {
		float pulse_low = 0.72 + 0.28 * sin(TIME * 2.2 + 0.6);
		float rim_low = smoothstep(0.50, 1.12, r);
		col += vec3(0.50, 0.05, 0.055) * rim_low * low_hp_strength * pulse_low * 0.30;
		col = mix(col, col * vec3(1.03, 0.92, 0.91), low_hp_strength * 0.20);
	}

	// ---------- 失魂 / 祟醒：去饱和 + 冷灰压暗 + 一重轻错位重影，保留人物可读 ----------
	if (soul_loss_strength > 0.001) {
		float gray = dot(col, vec3(0.299, 0.587, 0.114));
		// 先压饱和度，再往冷灰偏移；明度只轻微下压，避免压成全黑
		vec3 desat = mix(col, vec3(gray), soul_loss_strength * 0.72);
		desat = mix(desat, vec3(gray) * vec3(0.92, 0.94, 1.05), soul_loss_strength * 0.35);
		// 轻错位重影 + 冷灰压暗，表现脱力/失控时的晃动感
		vec2 soul_off = vec2(0.003, 0.0015) * soul_loss_strength;
		vec3 sg = texture(screen_texture, uv + soul_off).rgb;
		desat = mix(desat, desat * 0.82 + sg * 0.18, soul_loss_strength * 0.35);
		col = mix(col, desat, soul_loss_strength);
	}

	// ---------- 边缘提示（M3-3）：滤镜强度拉到最低时仍保留的轻微暖边/暗角，不做模糊与双影 ----------
	if (edge_strength > 0.001) {
		col = mix(col, col * vec3(1.04, 0.95, 0.92), edge_strength * 0.16 * edge);
		col *= mix(vec3(1.0), vignette_tint.rgb, edge_strength * 0.30 * edge);
	}

	// ---------- 暗角（常驻，冷墨色压边） ----------
	float vig = smoothstep(0.52, 1.18, r);
	col *= mix(vec3(1.0), vignette_tint.rgb, vig * vignette_strength);

	// ---------- 轻颗粒（每帧微动但不闪烁，保持旧胶片式的细） ----------
	float frame = floor(TIME * 22.0);
	float grain = hash21(floor(FRAGCOORD.xy * 0.85) + frame * vec2(17.0, 29.0)) - 0.5;
	col += grain * grain_strength;

	// ---------- 宣纸纤维 / 纸纹（静止低频，轻微明度起伏） ----------
	float paper = value_noise(FRAGCOORD.xy / 6.0) * 0.55 + value_noise(FRAGCOORD.xy / 23.0) * 0.45;
	col *= 1.0 + (paper - 0.5) * paper_strength * 2.0;

	col *= exposure;
	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
