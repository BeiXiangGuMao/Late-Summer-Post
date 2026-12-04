extends Control
## 终幕卡片（v0.11 重做）：Day 完成统计 + 下一段旅程的预告 + 两个去向。
## v0.10 起移除内置反馈问卷——收束画面只留故事本身。
## v0.11 衔接修复：新增主按钮「睡去 · 迎来第 X+1 日」（信号 next_day），
## 主场景原地翻开新的一天，不再强制回标题绕一圈；
## 「回到标题」降为次按钮。终章（Day16）无下一日，只留回味回题。

signal returned
signal next_day

const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

const CREAM := Color(1.0, 0.957, 0.878)
const HONEY := Color(0.969, 0.698, 0.404)
const INK := Color(0.24, 0.2, 0.16)
const INK_SOFT := Color(0.45, 0.38, 0.30)
const SEAL_RED := Color(0.80, 0.30, 0.24)

## 是否还有下一天（主场景在 add_child 之前赋值；默认 true）
var has_next := true

var _day := 1
var _title_label: Label
var _flavor_label: Label

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.10, 0.09, 0.08, 0.72)
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(dim)

        var panel := PanelContainer.new()
        var sb := StyleBoxFlat.new()
        sb.bg_color = CREAM
        sb.border_color = HONEY
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(12)
        sb.content_margin_left = 26
        sb.content_margin_right = 26
        sb.content_margin_top = 16
        sb.content_margin_bottom = 16
        sb.shadow_color = Color(0, 0, 0, 0.4)
        sb.shadow_size = 12
        panel.add_theme_stylebox_override("panel", sb)
        panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
        panel.offset_left = -270
        panel.offset_right = 270
        panel.offset_top = -140
        panel.offset_bottom = 140
        add_child(panel)

        var vb := VBoxContainer.new()
        vb.add_theme_constant_override("separation", 8)
        panel.add_child(vb)

        var reg: FontFile = load(FONT_REG)
        var bold: FontFile = load(FONT_BOLD)
        var serif: FontFile = load(FONT_SERIF)

        _title_label = Label.new()
        _title_label.text = "—— 第 %d 日 完 ——" % _day
        _title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        if bold != null:
                _title_label.add_theme_font_override("font", bold)
        _title_label.add_theme_font_size_override("font_size", 17)
        _title_label.add_theme_color_override("font_color", INK)
        vb.add_child(_title_label)

        var sub := Label.new()
        sub.text = "《夏末邮局》%s · 已收录对话日志 %d / %d" % [GameState.VERSION, GameState.log_count(), GameState.LOG_TOTAL]
        sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        if reg != null:
                sub.add_theme_font_override("font", reg)
        sub.add_theme_font_size_override("font_size", 11)
        sub.add_theme_color_override("font_color", INK_SOFT)
        vb.add_child(sub)

        # 分隔细线：像信纸的横线
        var line := ColorRect.new()
        line.color = Color(HONEY.r, HONEY.g, HONEY.b, 0.45)
        line.custom_minimum_size = Vector2(0, 1)
        vb.add_child(line)

        # 这一天的话（按天参数化，setup 里刷新）
        _flavor_label = Label.new()
        _flavor_label.text = _flavor_text()
        _flavor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _flavor_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        if serif != null:
                _flavor_label.add_theme_font_override("font", serif)
        _flavor_label.add_theme_font_size_override("font_size", 12)
        _flavor_label.add_theme_color_override("font_color", Color(0.35, 0.3, 0.24))
        vb.add_child(_flavor_label)

        var spacer := Control.new()
        spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
        vb.add_child(spacer)

        # 去向（v0.11）：主按钮「睡去 · 迎来下一日」+ 次按钮「回到标题」
        var wrap := HBoxContainer.new()
        wrap.alignment = BoxContainer.ALIGNMENT_CENTER
        wrap.add_theme_constant_override("separation", 12)
        vb.add_child(wrap)
        if has_next:
                var next_btn := Button.new()
                next_btn.text = "睡去 · 迎来第 %d 日" % (_day + 1)
                next_btn.pressed.connect(_on_next)
                _style_button(next_btn, true)
                wrap.add_child(next_btn)
                var back_btn := Button.new()
                back_btn.text = "回到标题"
                back_btn.pressed.connect(_on_back)
                _style_button(back_btn, false)
                wrap.add_child(back_btn)
        else:
                var back_btn := Button.new()
                back_btn.text = "回味这个夏天 · 回到标题"
                back_btn.pressed.connect(_on_back)
                _style_button(back_btn, true)
                wrap.add_child(back_btn)

        # 入场：落章式（回弹 + 邮戳音），与标题界面同一语汇
        panel.pivot_offset = Vector2(270, 140)
        panel.modulate.a = 0.0
        panel.scale = Vector2(1.15, 1.15)
        panel.rotation_degrees = -3.0
        var tw := create_tween()
        tw.set_parallel(true)
        tw.tween_property(panel, "modulate:a", 1.0, 0.20)
        tw.tween_property(panel, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        tw.tween_property(panel, "rotation_degrees", 0.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        tw.chain().tween_callback(func(): AudioManager.play_sfx("stamp", -8.0))

## 按天参数化（Main 在挂到场景树之前调用）
func setup(day: int) -> void:
        _day = day
        if _title_label != null:
                if day >= 16:
                        _title_label.text = "—— 全线贯通 · 寄出 ——"
                else:
                        _title_label.text = "—— 第 %d 日 完 ——" % day
                _flavor_label.text = _flavor_text()

## 每日收束的一句话（v0.10：问卷移除后，只留下故事自己的声音）
func _flavor_text() -> String:
        match _day:
                11:
                        return "撕掉的那一页不会回来了。可是后面的日子还空着——\n下一版预告：第 12 日 · 雨靴开花。"
                12:
                        return "下一版预告：第 13 日 · 台风前夜「等我这个夏天结束」。"
                13:
                        return "第 14 日 · 八月二十三日，台风过境。记得，举高一点。"
                14:
                        return "下一版预告：第 15-16 日 · 余波「读」，与终章「寄」。"
                15:
                        return "明日终章：温婆婆的钥匙、三句她说过的话，与镇口的红色邮筒。"
                16:
                        var seen: String = "、".join(PackedStringArray(GameState.ending_seen))
                        if seen == "":
                                seen = "——"
                        return "夏天寄出去了。谢谢你替小满走完这十六天。\n已抵达的结局：%s · 换一种选择再走一遍，会遇见另一种夏天。" % seen
                _:
                        return "这一天也稳稳收进了邮包。明天，邮局还会开门。\n多跟阿萤和老周说说话——有些碎片只落在日子里。"

func _on_next() -> void:
        AudioManager.play_sfx("click", -8.0)
        next_day.emit()

func _on_back() -> void:
        AudioManager.play_sfx("click", -10.0)
        returned.emit()

## primary：蜜糖实心（主行动）；否则奶油描边（次行动）
func _style_button(b: Button, primary := false) -> void:
        var sb := StyleBoxFlat.new()
        sb.set_corner_radius_all(8)
        sb.content_margin_left = 18
        sb.content_margin_right = 18
        sb.content_margin_top = 7
        sb.content_margin_bottom = 7
        sb.shadow_color = Color(0, 0, 0, 0.3)
        sb.shadow_size = 5
        var font_col := INK
        if primary:
                sb.bg_color = HONEY
                sb.border_color = Color(0.85, 0.58, 0.28)
                sb.set_border_width_all(2)
                font_col = CREAM
        else:
                sb.bg_color = CREAM
                sb.border_color = HONEY
                sb.set_border_width_all(2)
        var sb_hover: StyleBoxFlat = sb.duplicate()
        if primary:
                sb_hover.bg_color = Color(1.0, 0.76, 0.48)
        else:
                sb_hover.bg_color = Color(1.0, 0.925, 0.80)
        b.add_theme_stylebox_override("normal", sb)
        b.add_theme_stylebox_override("hover", sb_hover)
        b.add_theme_stylebox_override("pressed", sb_hover)
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        var bold: FontFile = load(FONT_BOLD)
        if bold != null:
                b.add_theme_font_override("font", bold)
        b.add_theme_font_size_override("font_size", 13)
        b.add_theme_color_override("font_color", font_col)
        b.add_theme_color_override("font_hover_color", font_col)
        b.add_theme_color_override("font_pressed_color", font_col)
