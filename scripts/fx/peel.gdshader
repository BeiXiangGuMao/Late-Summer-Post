shader_type canvas_item;

// ============================================================
// 剥落转场（记忆会剥落 / 日历撕页）
// 全屏奶油色纸面按水彩噪波"剥落"，剥落边缘带蜜糖色晕边。
// progress: 0.0 = 完全覆盖  →  1.2 = 完全揭开
// 用法：全屏 ColorRect + ShaderMaterial，鼠标穿透（mouse_filter = IGNORE）。
//   揭开（进入场景）：progress 0.0 → 1.2
//   覆盖（离开场景）：progress 1.2 → 0.0
// ============================================================

uniform float progress : hint_range(0.0, 1.2) = 0.0;
uniform vec4 cover_color : source_color = vec4(1.0, 0.957, 0.878, 1.0); // 奶油 #FFF4E0
uniform vec4 edge_color : source_color = vec4(0.969, 0.698, 0.404, 1.0); // 蜜糖 #F7B267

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
	float n = vnoise(UV * 5.0) * 0.7 + vnoise(UV * 11.0) * 0.3;
	float cover = 1.0 - smoothstep(progress - 0.08, progress + 0.08, n);
	float band = (1.0 - smoothstep(progress - 0.18, progress + 0.14, n)) - cover;
	vec4 col = cover_color;
	col.rgb = mix(col.rgb, edge_color.rgb, clamp(band, 0.0, 1.0) * 0.65);
	col.a *= cover;
	COLOR = col;
}
