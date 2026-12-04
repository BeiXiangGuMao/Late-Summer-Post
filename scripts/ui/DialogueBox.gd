extends Control
## 对话框（由 Main 程序化构建，无需 tscn）
## 打字机文本（v0.2：标点自然停顿，说话有呼吸感）+ 角色名牌
## （色彩规范：阿萤 #FF8C42 / 小满 #F7B267 / 老周青灰）
## + 选项列表（渐次浮现）+ 点击/空格推进。
##
## v0.10 可读性修复：RichTextLabel 的 default_color 在 Godot 4 里默认是
## 近白色——角色台词一直以「白字」浮在奶油面板上，对比度严重不足。
## 现在显式覆盖 default_color 为墨褐色；旁白改用宋体（信纸感）+ 深墨色；
## 面板加投影，名牌加描边，整体更像压在画面上的一张信笺。
##
## 输入约定（v0.11 重做）：本控件根节点在可见时 mouse_filter = STOP，
## 鼠标点击走 _gui_input 推进；空格 / 回车走 _unhandled_input。
## （此前鼠标点击永不生效：主场景根节点 STOP 吃掉了全部点击，
##   事件根本到不了 _unhandled_input；加上根节点 IGNORE + 自身 _gui_input 双保险。）
## 全屏遮罩类控件（读信器 / 机关 / 菜单 / 扉页）都是更靠后的兄弟节点
## 或 STOP 控件，会先于本层收到点击，自然阻断推进。
## 暂停菜单类系统层由 DialogueManager.input_locked 统一锁输入。

signal choice_selected(index: int)

const FONT_REGULAR := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const NAME_COLORS := {
        "阿萤": Color("ff8c42"),
        "小满": Color("f7b267"),
        "老周": Color("8ba7ab"),
        "王阿婆": Color("c9a063"),
        "县里干事": Color("9aa5a8"),
        "温婆婆": Color("a8b5a0"),   # 邮局老局长 · 雨苔青
}

const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

const PANEL_BG := Color(1.0, 0.957, 0.878, 0.97)        # 奶油 #FFF4E0
const PANEL_BORDER := Color(0.969, 0.698, 0.404)        # 蜜糖 #F7B267
const TEXT_COLOR := Color(0.24, 0.2, 0.16)
const NARRATION_COLOR := "57504a"                        # 旁白深墨褐（奶油底上对比度 6:1+）
const TYPE_SPEED := 42.0                                 # 字/秒

## 标点停顿表（秒）：句末长停，句中短停——打字机的「呼吸」
const PAUSE_CHARS := {
        "。": 0.20, "！": 0.20, "？": 0.20, "…": 0.24, "—": 0.16,
        "，": 0.09, "、": 0.09, "；": 0.14, "：": 0.14,
        "」": 0.10, "』": 0.10, "）": 0.08,
}

var _font_reg: FontFile
var _font_bold: FontFile
var _font_serif: FontFile

var _panel: PanelContainer
var _name_label: Label
var _text_label: RichTextLabel
var _cursor: Label
var _choice_root: VBoxContainer

var _typing := false
var _acc := 0.0                 # 打字积分器
var _pause_left := 0.0          # 标点停顿剩余
var _plain := ""                # 纯文本（用于标点停顿判断）
var _chars_total := 0
var _awaiting_choice := false
var _enter_tween: Tween

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        # v0.11：可见时接住全屏点击用于推进（子按钮仍优先收点）；
        # 隐藏时 visible=false 会被 GUI 遍历自动跳过，不影响机关收点。
        mouse_filter = Control.MOUSE_FILTER_STOP
        _font_reg = load(FONT_REGULAR)
        _font_bold = load(FONT_BOLD)
        _font_serif = load(FONT_SERIF)
        _build_panel()
        _build_choices()
        visible = false

# ---------- 构建 ----------

func _build_panel() -> void:
        _panel = PanelContainer.new()
        var sb := StyleBoxFlat.new()
        sb.bg_color = PANEL_BG
        sb.border_color = PANEL_BORDER
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(10)
        sb.content_margin_left = 18
        sb.content_margin_right = 18
        sb.content_margin_top = 8
        sb.content_margin_bottom = 8
        # 信笺浮在画面上的投影（v0.10）
        sb.shadow_color = Color(0.22, 0.13, 0.05, 0.40)
        sb.shadow_size = 9
        _panel.add_theme_stylebox_override("panel", sb)
        _panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        _panel.offset_left = 14
        _panel.offset_right = -14
        _panel.offset_top = -112
        _panel.offset_bottom = -10
        _panel.pivot_offset = Vector2(320, 100)
        add_child(_panel)

        var vb := VBoxContainer.new()
        vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
        vb.add_theme_constant_override("separation", 2)
        _panel.add_child(vb)

        _name_label = Label.new()
        _name_label.text = ""
        _apply_font(_name_label, _font_bold, 14)
        _name_label.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.55))
        _name_label.add_theme_constant_override("shadow_offset_y", 1)
        _name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        vb.add_child(_name_label)

        _text_label = RichTextLabel.new()
        _text_label.bbcode_enabled = true
        _text_label.scroll_active = false
        _text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
        _apply_rtl_font(_text_label, 15)
        # v0.10 关键修复：Godot 4 的 RichTextLabel 默认字色是近白色，
        # 不覆盖的话角色台词就是「奶油底上的白字」。显式压成墨褐色。
        _text_label.add_theme_color_override("default_color", TEXT_COLOR)
        vb.add_child(_text_label)

        _cursor = Label.new()
        _cursor.text = "▼"
        _apply_font(_cursor, _font_reg, 11)
        _cursor.add_theme_color_override("font_color", PANEL_BORDER)
        _cursor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
        _cursor.offset_left = -24
        _cursor.offset_top = -18
        _cursor.offset_right = -6
        _cursor.offset_bottom = -2
        _cursor.grow_horizontal = Control.GROW_DIRECTION_BEGIN
        _cursor.grow_vertical = Control.GROW_DIRECTION_BEGIN
        _cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _cursor.visible = false
        _panel.add_child(_cursor)

func _build_choices() -> void:
        _choice_root = VBoxContainer.new()
        _choice_root.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
        _choice_root.grow_horizontal = Control.GROW_DIRECTION_BEGIN
        _choice_root.grow_vertical = Control.GROW_DIRECTION_BOTH
        _choice_root.offset_right = -28
        _choice_root.offset_bottom = -46
        _choice_root.add_theme_constant_override("separation", 8)
        _choice_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_choice_root)

# ---------- 字体助手 ----------

func _apply_font(label: Label, font: FontFile, size: int) -> void:
        if font != null:
                label.add_theme_font_override("font", font)
        label.add_theme_font_size_override("font_size", size)

func _apply_rtl_font(rtl: RichTextLabel, size: int) -> void:
        if _font_reg != null:
                rtl.add_theme_font_override("normal_font", _font_reg)
        if _font_bold != null:
                rtl.add_theme_font_override("bold_font", _font_bold)
        rtl.add_theme_font_size_override("normal_font_size", size)
        rtl.add_theme_font_size_override("bold_font_size", size)

func _style_button(b: Button, font_size := 14) -> void:
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(1.0, 0.957, 0.878, 0.98)
        sb.border_color = PANEL_BORDER
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(8)
        sb.content_margin_left = 16
        sb.content_margin_right = 16
        sb.content_margin_top = 7
        sb.content_margin_bottom = 7
        sb.shadow_color = Color(0.22, 0.13, 0.05, 0.35)
        sb.shadow_size = 6
        var sb_hover: StyleBoxFlat = sb.duplicate()
        sb_hover.bg_color = Color(1.0, 0.925, 0.80)
        var sb_press: StyleBoxFlat = sb.duplicate()
        sb_press.bg_color = Color(0.988, 0.855, 0.686)
        b.add_theme_stylebox_override("normal", sb)
        b.add_theme_stylebox_override("hover", sb_hover)
        b.add_theme_stylebox_override("pressed", sb_press)
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        if _font_bold != null:
                b.add_theme_font_override("font", _font_bold)
        b.add_theme_font_size_override("font_size", font_size)
        b.add_theme_color_override("font_color", TEXT_COLOR)
        b.add_theme_color_override("font_hover_color", TEXT_COLOR)
        b.add_theme_color_override("font_pressed_color", TEXT_COLOR)
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT

# ---------- 台词显示 ----------

func show_line(who: String, text: String, kind: String) -> void:
        var first_show := not visible
        visible = true
        _awaiting_choice = false
        _choice_root.visible = false
        _panel.visible = true
        if first_show:
                _play_entrance()
        if kind == "narrate" or who == "":
                # 旁白：宋体 + 深墨色，像信纸上的一行引文
                _name_label.visible = false
                if _font_serif != null:
                        _text_label.add_theme_font_override("normal_font", _font_serif)
                _text_label.text = "[color=%s]%s[/color]" % [NARRATION_COLOR, text]
        else:
                _name_label.visible = true
                _name_label.text = "◆ %s" % who
                var col: Color = NAME_COLORS.get(who, PANEL_BORDER)
                _name_label.add_theme_color_override("font_color", col)
                if _font_reg != null:
                        _text_label.add_theme_font_override("normal_font", _font_reg)
                _text_label.text = text
        _start_typing(text)

## 面板入场：上浮 + 淡入（只在从隐藏到显示时播一次）
func _play_entrance() -> void:
        if _enter_tween != null and _enter_tween.is_valid():
                _enter_tween.kill()
        _panel.modulate.a = 0.0
        _panel.scale = Vector2(0.97, 0.96)
        _enter_tween = create_tween().set_parallel(true)
        _enter_tween.tween_property(_panel, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        _enter_tween.tween_property(_panel, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _start_typing(plain: String) -> void:
        _plain = plain
        _text_label.visible_characters = 0
        _chars_total = _text_label.get_total_character_count()
        _acc = 0.0
        _pause_left = 0.0
        _typing = true
        _cursor.visible = false
        if _chars_total == 0:
                _finish_typing()

func _finish_typing() -> void:
        _typing = false
        _text_label.visible_characters = -1
        _cursor.visible = true

func _pause_for(ch: String) -> float:
        if PAUSE_CHARS.has(ch):
                return float(PAUSE_CHARS[ch])
        return 0.0

func _process(delta: float) -> void:
        if _cursor.visible:
                _cursor.modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 180.0))
        if not _typing:
                return
        # 标点停顿期间不吐字
        if _pause_left > 0.0:
                _pause_left -= delta
                return
        _acc += delta * TYPE_SPEED
        while _acc >= 1.0 and _typing:
                _acc -= 1.0
                var shown := _text_label.visible_characters
                if shown >= _chars_total:
                        _finish_typing()
                        return
                _text_label.visible_characters = shown + 1
                # 命中标点 → 停顿（bbcode 标签不计入可见字符，_plain 一一对应）
                if shown < _plain.length():
                        var p := _pause_for(_plain[shown])
                        if p > 0.0:
                                _pause_left = p
                                return

# ---------- 选项 ----------

func show_choices(options: Array) -> void:
        visible = true
        _awaiting_choice = true
        _panel.visible = false
        for c in _choice_root.get_children():
                c.queue_free()
        for i in options.size():
                var opt: Dictionary = options[i]
                var b := Button.new()
                b.text = "  %s" % String(opt.get("text", ""))
                _style_button(b)
                b.modulate.a = 0.0
                b.pressed.connect(_on_choice_pressed.bind(i))
                _choice_root.add_child(b)
        _choice_root.visible = true
        # 等容器完成一次排序，再从右往左渐次浮现
        await get_tree().process_frame
        var idx := 0
        for b in _choice_root.get_children():
                var btn := b as Button
                if btn == null:
                        continue
                var target_x := btn.position.x
                btn.position.x = target_x + 22.0
                var tw := create_tween()
                tw.tween_interval(0.06 * float(idx))
                tw.tween_callback(func(): btn.modulate.a = 1.0)
                tw.tween_property(btn, "position:x", target_x, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
                idx += 1

func _on_choice_pressed(i: int) -> void:
        AudioManager.play_sfx("click", -8.0)
        _awaiting_choice = false
        _choice_root.visible = false
        _panel.visible = true
        choice_selected.emit(i)

# ---------- 推进输入 ----------

## 鼠标点击推进（v0.11）：本层可见时全屏接点；点击在打字中 → 立即显示全文，
## 已显示完 → 下一句。子按钮（选项）优先收点，不受影响。
func _gui_input(event: InputEvent) -> void:
        if not visible or _awaiting_choice:
                return
        if DialogueManager.input_locked:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
                accept_event()
                if _typing:
                        _finish_typing()
                else:
                        DialogueManager.advance()

func _unhandled_input(event: InputEvent) -> void:
        if not visible or _awaiting_choice:
                return
        if DialogueManager.input_locked:
                return
        # 鼠标走 _gui_input；键盘不经 GUI，仍从这里推进
        if event is InputEventKey and event.pressed and not event.echo:
                if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
                        get_viewport().set_input_as_handled()
                        if _typing:
                                _finish_typing()
                        else:
                                DialogueManager.advance()

# ---------- 开关 ----------

func hide_box() -> void:
        visible = false

func show_box() -> void:
        visible = true
