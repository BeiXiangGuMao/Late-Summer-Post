extends Control
## 预览版终幕卡片：Day 完成统计 + 内测反馈问卷（写入 user://feedback.json）+ 回到标题。
## 问卷三题对应预览版三大验证点：告知式宿命开场、微机关手感、继续游玩意愿。
## v0.2：setup(day) 按天参数化（Day1-3 通用）。

signal returned

const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"

const QUESTIONS := [
        {
                "key": "q1_opening",
                "text": "1. 开场那一分钟，你的心沉了一下吗？",
                "options": ["沉了", "还好", "没有"],
        },
        {
                "key": "q2_micro",
                "text": "2. 十五个微机关里，手感最好的是？",
                "options": ["拧伞", "喂猫", "踩水花", "盖邮戳", "数萤火虫", "投信入筒"],
        },
        {
                "key": "q3_continue",
                "text": "3. 想立刻玩到第 4 日吗？",
                "options": ["非常想", "想看看", "一般"],
        },
]

var _day := 1
var _groups: Array = []       # 每题一个 ButtonGroup
var _question_labels: Array = []
var _title_label: Label
var _submit_btn: Button
var _thanks_label: Label
var _back_btn: Button
var _answered := false

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.10, 0.09, 0.08, 0.80)
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(dim)

        var panel := PanelContainer.new()
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(1.0, 0.957, 0.878, 0.98)
        sb.border_color = Color(0.969, 0.698, 0.404)
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(12)
        sb.content_margin_left = 22
        sb.content_margin_right = 22
        sb.content_margin_top = 12
        sb.content_margin_bottom = 12
        panel.add_theme_stylebox_override("panel", sb)
        panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
        panel.offset_left = -290
        panel.offset_right = 290
        panel.offset_top = -168
        panel.offset_bottom = 168
        add_child(panel)

        var vb := VBoxContainer.new()
        vb.add_theme_constant_override("separation", 7)
        panel.add_child(vb)

        var reg: FontFile = load(FONT_REG)
        var bold: FontFile = load(FONT_BOLD)

        _title_label = Label.new()
        _title_label.text = "—— 第 %d 日 完 ——" % _day
        _title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        if bold != null:
                _title_label.add_theme_font_override("font", bold)
        _title_label.add_theme_font_size_override("font_size", 16)
        _title_label.add_theme_color_override("font_color", Color(0.24, 0.2, 0.16))
        vb.add_child(_title_label)

        var sub := Label.new()
        sub.text = "《夏末邮局》%s · 已收录对话日志 %d / %d" % [GameState.VERSION, GameState.log_count(), GameState.LOG_TOTAL]
        sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        if reg != null:
                sub.add_theme_font_override("font", reg)
        sub.add_theme_font_size_override("font_size", 11)
        sub.add_theme_color_override("font_color", Color(0.55, 0.45, 0.35))
        vb.add_child(sub)

        # ---- 问卷 ----
        for q in QUESTIONS:
                var qbox := VBoxContainer.new()
                qbox.add_theme_constant_override("separation", 4)
                vb.add_child(qbox)

                var qlabel := Label.new()
                qlabel.text = String(q.get("text", ""))
                if reg != null:
                        qlabel.add_theme_font_override("font", reg)
                qlabel.add_theme_font_size_override("font_size", 12)
                qlabel.add_theme_color_override("font_color", Color(0.3, 0.26, 0.2))
                qbox.add_child(qlabel)
                _question_labels.append(qlabel)

                var row := HBoxContainer.new()
                row.add_theme_constant_override("separation", 8)
                qbox.add_child(row)

                var group := ButtonGroup.new()
                _groups.append(group)
                for opt_text in q.get("options", []):
                        var b := Button.new()
                        b.text = String(opt_text)
                        b.toggle_mode = true
                        b.button_group = group
                        _style_toggle(b)
                        row.add_child(b)

        var spacer := Control.new()
        spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
        vb.add_child(spacer)

        _submit_btn = Button.new()
        _submit_btn.text = "封缄 · 提交反馈"
        _submit_btn.pressed.connect(_on_submit)
        _style_button(_submit_btn)
        var row_wrap := HBoxContainer.new()
        row_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
        vb.add_child(row_wrap)
        row_wrap.add_child(_submit_btn)

        _thanks_label = Label.new()
        _thanks_label.text = _thanks_text()
        _thanks_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _thanks_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        if reg != null:
                _thanks_label.add_theme_font_override("font", reg)
        _thanks_label.add_theme_font_size_override("font_size", 12)
        _thanks_label.add_theme_color_override("font_color", Color(0.35, 0.3, 0.24))
        _thanks_label.visible = false
        vb.add_child(_thanks_label)

        _back_btn = Button.new()
        _back_btn.text = "回到标题"
        _back_btn.pressed.connect(_on_back)
        _style_button(_back_btn)
        _back_btn.visible = false
        var back_wrap := HBoxContainer.new()
        back_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
        vb.add_child(back_wrap)
        back_wrap.add_child(_back_btn)

## 按天参数化（Main 在挂到场景树之前调用）
func setup(day: int) -> void:
        _day = day
        if _title_label != null:
                _title_label.text = "—— 第 %d 日 完 ——" % _day
                if day >= 16:
                        _title_label.text = "—— 全线贯通 · 寄出 ——"
                _thanks_label.text = _thanks_text()
                var q3: Label = _question_labels[2]
                if day >= 16:
                        q3.text = "3. 把这个故事，推荐给一个会好好保管它的人。"
                else:
                        q3.text = "3. 想立刻玩到第 %d 日吗？" % (_day + 1)

func _thanks_text() -> String:
        match _day:
                12:
                        return "反馈已封缄，寄往开发组。谢谢你陪着小满走到这里。\n下一版预告：第 13-14 日 · 台风前夜「等我这个夏天结束」，与台风过境。"
                13:
                        return "反馈已封缄，寄往开发组。谢谢你陪着小满走到这里。\n下一版预告：第 14 日 · 八月二十三日，台风过境。记得，举高一点。"
                14:
                        return "反馈已封缄，寄往开发组。谢谢你陪着小满走到这里。\n下一版预告：第 15-16 日 · 余波「读」，与终章「寄」。"
                15:
                        return "反馈已封缄，寄往开发组。谢谢你陪着小满走到这里。\n明日终章：温婆婆的钥匙、三句她说过的话，与镇口的红色邮筒。"
                16:
                        var seen: String = "、".join(PackedStringArray(GameState.ending_seen))
                        if seen == "":
                                seen = "——"
                        return "夏天寄出去了。谢谢你替小满走完这十六天。\n已抵达的结局：%s · 换一种选择再走一遍，会遇见另一种夏天。" % seen
                _:
                        return "反馈已封缄，寄往开发组。谢谢你陪着小满走到这里。\n下一版预告：第 11-15 日 · 撕掉的日历、雨靴开花，与「等我这个夏天结束」。"

# ---------- 交互 ----------

func _on_submit() -> void:
        var answers := {}
        for i in QUESTIONS.size():
                var group: ButtonGroup = _groups[i]
                var picked := ""
                for b in group.get_buttons():
                        if b.button_pressed:
                                picked = String(b.text)
                                break
                answers[String(QUESTIONS[i].get("key", ""))] = picked
        GameState.save_feedback(answers)
        AudioManager.play_sfx("stamp")
        _answered = true
        _submit_btn.visible = false
        _thanks_label.visible = true
        _back_btn.visible = true
        for l in _question_labels:
                l.modulate = Color(1, 1, 1, 0.5)

func _on_back() -> void:
        AudioManager.play_sfx("click", -10.0)
        returned.emit()

func _style_toggle(b: Button) -> void:
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(0.98, 0.93, 0.86)
        sb.border_color = Color(0.85, 0.7, 0.5)
        sb.set_border_width_all(1)
        sb.set_corner_radius_all(6)
        sb.content_margin_left = 12
        sb.content_margin_right = 12
        sb.content_margin_top = 5
        sb.content_margin_bottom = 5
        var sb_on: StyleBoxFlat = sb.duplicate()
        sb_on.bg_color = Color(0.969, 0.698, 0.404)
        sb_on.border_color = Color(0.75, 0.45, 0.15)
        b.add_theme_stylebox_override("normal", sb)
        b.add_theme_stylebox_override("hover", sb)
        b.add_theme_stylebox_override("pressed", sb_on)
        b.add_theme_stylebox_override("hover_pressed", sb_on)
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        var reg: FontFile = load(FONT_REG)
        if reg != null:
                b.add_theme_font_override("font", reg)
        b.add_theme_font_size_override("font_size", 11)
        b.add_theme_color_override("font_color", Color(0.3, 0.26, 0.2))
        b.add_theme_color_override("font_hover_color", Color(0.3, 0.26, 0.2))
        b.add_theme_color_override("font_pressed_color", Color(1.0, 0.957, 0.878))
        b.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.957, 0.878))

func _style_button(b: Button) -> void:
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(1.0, 0.957, 0.878)
        sb.border_color = Color(0.969, 0.698, 0.404)
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(8)
        sb.content_margin_left = 18
        sb.content_margin_right = 18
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
        b.add_theme_font_size_override("font_size", 13)
        b.add_theme_color_override("font_color", Color(0.24, 0.2, 0.16))
        b.add_theme_color_override("font_hover_color", Color(0.24, 0.2, 0.16))
