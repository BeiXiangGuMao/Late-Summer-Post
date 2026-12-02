extends Control
## 读信器：全屏遮罩 + 信纸 + 墨迹晕开显影 + 逐字浮现。
## 信件数据来自 data/letters/*.json：
##   { "title": str, "sub": str, "date": str, "body": str }
## 由 Main 在收到 request_letter 信号时实例化；点击画面可跳过打字动画。
## mouse_filter = STOP：阻断下层对话框的推进输入。
## v0.2：入场折叠动画 / 纸面投影 / 副标题行 / 空信兜底 / 超长信可滚动。

signal letter_finished

const INK_BLOOM_SHADER := "res://scripts/fx/ink_bloom.gdshader"
const PAPER_TEX := "res://assets/art/props/paper_letter.png"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"
const FONT_SANS_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_SANS_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"

const INK_COLOR := Color(0.23, 0.29, 0.36)             # 钢笔蓝黑
const PAPER_CREAM_A := Color(1.0, 0.957, 0.878)
const PAPER_CREAM_B := Color(0.98, 0.933, 0.843)

var _mat: ShaderMaterial
var _paper: TextureRect
var _text: RichTextLabel
var _done_btn: Button
var _title_label: Label
var _sub_label: Label
var _typing := false
var _tw: Tween
var _enter_tw: Tween

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.10, 0.09, 0.08, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	# ---- 信纸（优先用 AI 生成的纸纹，缺失时用奶油渐变兜底） ----
	# 投影：信纸右下偏移一块半透明黑，制造「纸浮在桌面上」的层次
	var shadow := ColorRect.new()
	shadow.color = Color(0.0, 0.0, 0.0, 0.30)
	shadow.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	shadow.offset_left = -226
	shadow.offset_right = 246
	shadow.offset_top = -146
	shadow.offset_bottom = 174
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shadow)

	_paper = TextureRect.new()
	if ResourceLoader.exists(PAPER_TEX):
		_paper.texture = load(PAPER_TEX)
	else:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([PAPER_CREAM_A, PAPER_CREAM_B])
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.fill_from = Vector2.ZERO
		gt.fill_to = Vector2(1.0, 1.0)
		_paper.texture = gt
	_paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper.stretch_mode = TextureRect.STRETCH_SCALE
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_paper.offset_left = -236
	_paper.offset_right = 236
	_paper.offset_top = -160
	_paper.offset_bottom = 160
	_paper.pivot_offset = Vector2(236, 160)
	add_child(_paper)

	_mat = ShaderMaterial.new()
	var sh: Shader = load(INK_BLOOM_SHADER)
	_mat.shader = sh
	_mat.set_shader_parameter("progress", 0.02)
	_paper.material = _mat

	# ---- 信纸内容 ----
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 26)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.add_child(margin)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)

	_title_label = Label.new()
	var serif: FontFile = load(FONT_SERIF)
	var bold: FontFile = load(FONT_SANS_BOLD)
	if bold != null:
		_title_label.add_theme_font_override("font", bold)
	_title_label.add_theme_font_size_override("font_size", 15)
	_title_label.add_theme_color_override("font_color", INK_COLOR)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_title_label)

	_sub_label = Label.new()
	if serif != null:
		_sub_label.add_theme_font_override("font", serif)
	_sub_label.add_theme_font_size_override("font_size", 11)
	_sub_label.add_theme_color_override("font_color", Color(0.45, 0.42, 0.38))
	_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_sub_label)

	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = false
	_text.scroll_active = true
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if serif != null:
		_text.add_theme_font_override("normal_font", serif)
	_text.add_theme_font_size_override("normal_font_size", 13)
	_text.add_theme_color_override("default_color", INK_COLOR)
	vb.add_child(_text)

	# ---- 完成按钮 ----
	_done_btn = Button.new()
	_done_btn.text = "合上这封信"
	_done_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_done_btn.offset_left = -150
	_done_btn.offset_top = -52
	_done_btn.offset_right = -22
	_done_btn.offset_bottom = -22
	_done_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_done_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_style_button(_done_btn)
	_done_btn.visible = false
	_done_btn.modulate.a = 0.0
	_done_btn.pressed.connect(_on_done)
	add_child(_done_btn)

func open(letter: Dictionary) -> void:
	_title_label.text = String(letter.get("title", "一封信"))
	var sub := String(letter.get("sub", ""))
	var date := String(letter.get("date", ""))
	if date != "" and sub != "":
		sub = "%s · %s" % [date, sub]
	elif date != "":
		sub = date
	_sub_label.text = sub
	_sub_label.visible = sub != ""
	var body := String(letter.get("body", ""))
	_text.text = body
	_done_btn.visible = true
	_typing = true
	# 入场：信纸从桌面被拿起展开（上移 + 展平 + 淡入）
	_paper.modulate.a = 0.0
	_paper.position.y += 26.0
	_paper.scale = Vector2(0.94, 0.88)
	_enter_tw = create_tween().set_parallel(true)
	_enter_tw.tween_property(_paper, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_enter_tw.tween_property(_paper, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_enter_tw.tween_property(_paper, "position:y", _paper.position.y - 26.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var total := _text.get_total_character_count()
	if total == 0 or body == "":
		# 空信兜底：直接完成，不出空转动画
		_on_reveal_done()
		return
	var dur := clampf(float(total) / 22.0, 5.0, 16.0)
	_tw = create_tween()
	_tw.tween_method(_set_reveal, 0.0, 1.0, dur)
	_tw.tween_callback(_on_reveal_done)

func _set_reveal(v: float) -> void:
	_mat.set_shader_parameter("progress", 0.02 + v * 1.03)
	var total := _text.get_total_character_count()
	_text.visible_characters = int(v * float(total))

func _on_reveal_done() -> void:
	_typing = false
	_mat.set_shader_parameter("progress", 1.05)
	_text.visible_characters = -1
	_done_btn.visible = true
	if _done_btn.modulate.a < 1.0:
		var tw := create_tween()
		tw.tween_property(_done_btn, "modulate:a", 1.0, 0.3)

## 点击画面：打字期间 = 跳过；结束期间 = 无动作（按钮收信）。
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		get_viewport().set_input_as_handled()
		if _typing and _tw != null and _tw.is_valid():
			_tw.kill()
			_on_reveal_done()

func _on_done() -> void:
	AudioManager.play_sfx("paper")
	letter_finished.emit()
	queue_free()

func _style_button(b: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.957, 0.878)
	sb.border_color = Color(0.969, 0.698, 0.404)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	var sb_hover: StyleBoxFlat = sb.duplicate()
	sb_hover.bg_color = Color(1.0, 0.925, 0.80)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_hover)
	b.add_theme_stylebox_override("pressed", sb_hover)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var bold: FontFile = load(FONT_SANS_BOLD)
	if bold != null:
		b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.24, 0.2, 0.16))
	b.add_theme_color_override("font_hover_color", Color(0.24, 0.2, 0.16))
