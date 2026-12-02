shader_type canvas_item;

// ============================================================
// 墨迹晕开（读信器专用）
// 字迹与信纸按水彩噪波逐步显影，显影边缘带一圈"晕边"（墨水在纸上洇开的 feel）。
// progress: 0.0 = 全部未显影  →  1.05 = 完全显影
// 用法：挂到信纸 TextureRect 的 ShaderMaterial 上，
//       配合 tween_method 同步推进 progress 与正文 visible_characters。
// ============================================================

uniform float progress : hint_range(0.0, 1.05) = 1.05;
uniform vec4 edge_color : source_color = vec4(0.29, 0.42, 0.55, 1.0); // 钢笔蓝黑

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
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
	vec4 tex = texture(TEXTURE, UV);
	float n = vnoise(UV * 7.0) * 0.72 + vnoise(UV * 16.0) * 0.28;
	// 主显影遮罩：n 低于 progress 的区域可见，边缘柔化
	float m = 1.0 - smoothstep(progress - 0.06, progress + 0.06, n);
	// 晕边：略超前于主遮罩的窄带，染上墨色
	float band = (1.0 - smoothstep(progress - 0.14, progress + 0.10, n)) - m;
	vec4 col = tex;
	col.rgb = mix(col.rgb, edge_color.rgb, clamp(band, 0.0, 1.0) * 0.4);
	col.a *= m;
	COLOR = col;
}
