shader_type canvas_item;

// ============================================================
// 全局褪色（色彩逐日褪去）+ 显隐 reveal（交叉淡化专用）
// saturation: 1.0 = 原色（Day1-9）→ 0.68 = Day13 青灰基调
// 数值公式见 GameState.saturation_for_day()：Day10 起每日 -8%。
// 用法：挂在背景 TextureRect 的 ShaderMaterial 上，
//       Main 场景在每日开始时 set_shader_parameter("saturation", ...)。
// reveal: 0.0 = 不可见 → 1.0 = 完全可见。背景交叉淡化时，
//       上层背景图从 0 渐变到 1（v0.2：自研 shader 不响应节点 modulate，
//       因此透明度必须走 uniform，不能动 TextureRect.modulate）。
// 注意：tint 由 shader 内部处理（自定义 shader 不响应节点 modulate）。
// ============================================================

uniform float saturation : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0); // 时段染色：dusk / evening / rain
uniform float reveal : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(vec3(g), c.rgb, saturation);
	c.rgb *= tint.rgb;
	c.a *= reveal;
	COLOR = c;
}
