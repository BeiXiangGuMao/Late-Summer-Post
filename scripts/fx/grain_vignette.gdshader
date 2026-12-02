shader_type canvas_item;

// ============================================================
// 胶片颗粒 + 暗角（v0.2 质感层：全屏最顶覆盖，mouse_filter = IGNORE）
// 颗粒：动态噪点，模拟水彩纸面的细微起伏，让静态 AI 图「活」起来；
// 暗角：四角轻微压暗，把视线收进画面中央（镜头感）。
// strength: 总强度（0 = 关闭），调淡时两项同比例衰减。
// ============================================================

uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float grain_amount : hint_range(0.0, 0.2) = 0.05;   // 颗粒强度
uniform float vignette_amount : hint_range(0.0, 0.5) = 0.16; // 暗角强度

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void fragment() {
	// 暗角：UV 距中心的椭圆距离
	vec2 q = UV - vec2(0.5);
	q.x *= 1.15;
	float vig = 1.0 - smoothstep(0.42, 0.95, length(q));
	float vig_a = (1.0 - vig) * vignette_amount;

	// 颗粒：时间驱动的噪点，-1..1
	float g = hash21(UV * vec2(731.0, 523.0) + vec2(TIME * 61.7, TIME * 43.9)) - 0.5;
	float gr = abs(g) * 2.0;
	float gr_a = gr * grain_amount;

	// 两层取强者为输出（颗粒亮/暗，暗角黑）
	if (gr_a > vig_a) {
		COLOR = vec4(vec3(1.0), gr_a) ;
		if (g < 0.0) {
			COLOR = vec4(vec3(0.02, 0.015, 0.01), gr_a);
		}
	} else {
		COLOR = vec4(vec3(0.02, 0.015, 0.01), vig_a);
	}
	COLOR.a *= strength;
}
