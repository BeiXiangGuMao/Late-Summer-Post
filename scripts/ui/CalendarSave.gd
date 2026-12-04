extends Control
## 撕日历存档面板：Day 结束时出现。
## 「撕下这一页，今天就装进邮包了。」→ 存档（user://save.json，按天续玩）
## 视觉：中央日历卡片，撕下时旋转 + 下坠 + 淡出，配 paper 音效。

signal save_done(saved: bool)

const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"

var _card: PanelContainer
var _hint: Label
var _date_label: Label
var _weather_label: Label
var _torn := false

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.10, 0.09, 0.08, 0.68)
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(dim)

        _card = PanelContainer.new()
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(1.0, 0.957, 0.878)
        sb.border_color = Color(0.969, 0.698, 0.404)
        sb.set_border_width_all(3)
        sb.set_corner_radius_all(12)
        sb.content_margin_left = 26
        sb.content_margin_right = 26
        sb.content_margin_top = 18
        sb.content_margin_bottom = 18
        _card.add_theme_stylebox_override("panel", sb)
        _card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
        _card.offset_left = -190
        _card.offset_right = 190
        _card.offset_top = -110
        _card.offset_bottom = 110
        add_child(_card)

        var vb := VBoxContainer.new()
        vb.add_theme_constant_override("separation", 10)
        vb.alignment = BoxContainer.ALIGNMENT_CENTER
        _card.add_child(vb)

        _date_label = Label.new()
        _date_label.text = ""
        _date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        var bold: FontFile = load(FONT_BOLD)
        if bold != null:
                _date_label.add_theme_font_override("font", bold)
        _date_label.add_theme_font_size_override("font_size", 18)
        _date_label.add_theme_color_override("font_color", Color(0.24, 0.2, 0.16))
        vb.add_child(_date_label)

        var weather := Label.new()
        weather.text = "晴"
        weather.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        var reg: FontFile = load(FONT_REG)
        if reg != null:
                weather.add_theme_font_override("font", reg)
        weather.add_theme_font_size_override("font_size", 12)
        weather.add_theme_color_override("font_color", Color(0.55, 0.45, 0.35))
        vb.add_child(weather)
        _weather_label = weather

        var tip := Label.new()
        tip.text = "撕下这一页，今天就装进邮包了。"
        tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        if reg != null:
                tip.add_theme_font_override("font", reg)
        tip.add_theme_font_size_override("font_size", 13)
        tip.add_theme_color_override("font_color", Color(0.35, 0.3, 0.24))
        vb.add_child(tip)

        var btn_row := HBoxContainer.new()
        btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
        btn_row.add_theme_constant_override("separation", 12)
        vb.add_child(btn_row)

        var tear_btn := Button.new()
        tear_btn.text = "撕下并保存"
        _style_button(tear_btn)
        tear_btn.pressed.connect(_on_tear)
        btn_row.add_child(tear_btn)

        var skip_btn := Button.new()
        skip_btn.text = "先不保存"
        _style_button(skip_btn, 12)
        skip_btn.pressed.connect(_on_skip)
        btn_row.add_child(skip_btn)

        _hint = Label.new()
        _hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _hint.text = ""
        if reg != null:
                _hint.add_theme_font_override("font", reg)
        _hint.add_theme_font_size_override("font_size", 11)
        _hint.add_theme_color_override("font_color", Color(0.65, 0.55, 0.42))
        vb.add_child(_hint)

func setup(day: int, date_text: String, weather_text := "晴") -> void:
        _date_label.text = "%s（第 %d 日）" % [date_text, day]
        _weather_label.text = weather_text

# ---------- 交互 ----------

func _on_tear() -> void:
        if _torn:
                return
        _torn = true
        AudioManager.play_sfx("paper")
        if GameState.save_game():
                _hint.text = "已撕下这一页。"
        else:
                _hint.text = "存档失败（磁盘不可写？）"
        _card.pivot_offset = _card.size / 2.0
        var tw := create_tween()
        tw.tween_interval(0.45)
        tw.set_parallel(true)
        tw.tween_property(_card, "rotation_degrees", 16.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        tw.tween_property(_card, "position:y", _card.position.y + 340.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        tw.tween_property(_card, "modulate:a", 0.0, 0.6)
        tw.chain().tween_callback(_emit_done.bind(true))

func _on_skip() -> void:
        if _torn:
                return
        _torn = true
        AudioManager.play_sfx("click", -10.0)
        var tw := create_tween()
        tw.tween_property(self, "modulate:a", 0.0, 0.35)
        tw.tween_callback(_emit_done.bind(false))

func _emit_done(saved: bool) -> void:
        save_done.emit(saved)

func _style_button(b: Button, font_size := 13) -> void:
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(1.0, 0.957, 0.878)
        sb.border_color = Color(0.969, 0.698, 0.404)
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(8)
        sb.content_margin_left = 16
        sb.content_margin_right = 16
        sb.content_margin_top = 7
        sb.content_margin_bottom = 7
        var sb_hover: StyleBoxFlat = sb.duplicate()
        sb_hover.bg_color = Color(1.0, 0.925, 0.80)
        b.add_theme_stylebox_override("normal", sb)
        b.add_theme_stylebox_override("hover", sb_hover)
        b.add_theme_stylebox_override("pressed", sb_hover)
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        var bold: FontFile = load(FONT_BOLD)
        if bold != null:
                b.add_theme_font_override("font", bold)
        b.add_theme_font_size_override("font_size", font_size)
        b.add_theme_color_override("font_color", Color(0.24, 0.2, 0.16))
        b.add_theme_color_override("font_hover_color", Color(0.24, 0.2, 0.16))
