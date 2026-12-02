extends Control
## 暂停菜单（Esc 呼出 / Esc 关闭）
## 继续 / 撕下这一页（保存进度） / 对话日志 / 回到标题
## 自行消费 ui_cancel，避免和下层对话框的推进输入打架。

signal closed

const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"

var _log_panel: PanelContainer
var _log_list: VBoxContainer
var _save_hint: Label

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.10, 0.09, 0.08, 0.66)
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(dim)

        var panel := PanelContainer.new()
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(1.0, 0.957, 0.878, 0.98)
        sb.border_color = Color(0.969, 0.698, 0.404)
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(12)
        sb.content_margin_left = 24
        sb.content_margin_right = 24
        sb.content_margin_top = 16
        sb.content_margin_bottom = 16
        panel.add_theme_stylebox_override("panel", sb)
        panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
        panel.offset_left = -150
        panel.offset_right = 150
        panel.offset_top = -128
        panel.offset_bottom = 128
        add_child(panel)

        var vb := VBoxContainer.new()
        vb.add_theme_constant_override("separation", 9)
        panel.add_child(vb)

        var title := Label.new()
        title.text = "—— 休息一下 ——"
        title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        var bold: FontFile = load(FONT_BOLD)
        if bold != null:
                title.add_theme_font_override("font", bold)
        title.add_theme_font_size_override("font_size", 14)
        title.add_theme_color_override("font_color", Color(0.24, 0.2, 0.16))
        vb.add_child(title)

        var reg: FontFile = load(FONT_REG)

        _save_hint = Label.new()
        _save_hint.text = ""
        _save_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        if reg != null:
                _save_hint.add_theme_font_override("font", reg)
        _save_hint.add_theme_font_size_override("font_size", 10)
        _save_hint.add_theme_color_override("font_color", Color(0.6, 0.5, 0.38))
        vb.add_child(_save_hint)

        _add_button(vb, "继续送信", _on_resume)
        _add_button(vb, "撕下这一页（保存进度）", _on_save)
        _add_button(vb, "对话日志", _on_show_log)
        _add_button(vb, "回到标题", _on_title)

        # ---- 对话日志面板 ----
        _log_panel = PanelContainer.new()
        var lsb := StyleBoxFlat.new()
        lsb.bg_color = Color(1.0, 0.957, 0.878, 0.99)
        lsb.border_color = Color(0.969, 0.698, 0.404)
        lsb.set_border_width_all(2)
        lsb.set_corner_radius_all(12)
        lsb.content_margin_left = 20
        lsb.content_margin_right = 20
        lsb.content_margin_top = 14
        lsb.content_margin_bottom = 14
        _log_panel.add_theme_stylebox_override("panel", lsb)
        _log_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
        _log_panel.offset_left = -250
        _log_panel.offset_right = 250
        _log_panel.offset_top = -140
        _log_panel.offset_bottom = 140
        _log_panel.visible = false
        add_child(_log_panel)

        var lvb := VBoxContainer.new()
        lvb.add_theme_constant_override("separation", 6)
        _log_panel.add_child(lvb)

        var ltitle := Label.new()
        ltitle.text = "对话日志（终章拼装第 15 封信的碎片）"
        if bold != null:
                ltitle.add_theme_font_override("font", bold)
        ltitle.add_theme_font_size_override("font_size", 13)
        ltitle.add_theme_color_override("font_color", Color(0.24, 0.2, 0.16))
        lvb.add_child(ltitle)

        var scroll := ScrollContainer.new()
        scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        lvb.add_child(scroll)

        _log_list = VBoxContainer.new()
        _log_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        _log_list.add_theme_constant_override("separation", 6)
        scroll.add_child(_log_list)

        var close_log := Button.new()
        close_log.text = "合上"
        close_log.pressed.connect(func():
                _log_panel.visible = false
                AudioManager.play_sfx("click", -10.0)
        )
        _style_button(close_log, 12)
        lvb.add_child(close_log)

func _add_button(parent: Control, label: String, handler: Callable) -> void:
        var b := Button.new()
        b.text = label
        _style_button(b, 13)
        b.pressed.connect(handler)
        parent.add_child(b)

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

# ---------- 行为 ----------

func _on_resume() -> void:
        AudioManager.play_sfx("click", -10.0)
        closed.emit()
        queue_free()

func _on_save() -> void:
        if GameState.save_game():
                _save_hint.text = "已撕下这一页（预览版从 Day %d 开头继续）" % GameState.current_day
        else:
                _save_hint.text = "存档失败（磁盘不可写？）"
        AudioManager.play_sfx("paper")

func _on_show_log() -> void:
        AudioManager.play_sfx("click", -10.0)
        _refresh_log()
        _log_panel.visible = true

func _refresh_log() -> void:
        for c in _log_list.get_children():
                c.queue_free()
        var reg: FontFile = load(FONT_REG)
        if GameState.log_collected.is_empty():
                var empty := Label.new()
                empty.text = "还没有收集到任何对话日志。\n多和阿萤、老周说话，碎片会落在日子里。"
                if reg != null:
                        empty.add_theme_font_override("font", reg)
                empty.add_theme_font_size_override("font_size", 12)
                empty.add_theme_color_override("font_color", Color(0.5, 0.42, 0.34))
                _log_list.add_child(empty)
                return
        for e in GameState.log_collected:
                var item := Label.new()
                item.text = "【%s】%s" % [String(e.get("id", "")), String(e.get("text", ""))]
                item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
                item.custom_minimum_size = Vector2(440, 0)
                if reg != null:
                        item.add_theme_font_override("font", reg)
                item.add_theme_font_size_override("font_size", 12)
                item.add_theme_color_override("font_color", Color(0.3, 0.26, 0.2))
                _log_list.add_child(item)

func _on_title() -> void:
        DialogueManager.input_locked = false   # 切场景前释放输入锁（DialogueManager 是 autoload，会跨场景存活）
        DialogueManager.stop()
        closed.emit()
        get_tree().change_scene_to_file("res://scenes/Title.tscn")

func _unhandled_input(event: InputEvent) -> void:
        if event.is_action_pressed("ui_cancel"):
                get_viewport().set_input_as_handled()
                closed.emit()
                queue_free()
