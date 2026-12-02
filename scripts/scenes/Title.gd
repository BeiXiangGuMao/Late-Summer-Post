extends Control
## 标题场景：首次启动播放「冷开场」（告知式宿命：死期在第 1 分钟公开），
## 之后显示主菜单。冷开场只播放一次（GameState.mark_cold_open_seen）。

const BG_TEX := "res://assets/art/bg/bg_title.png"
const SAT_SHADER := "res://scripts/fx/fade_sat.gdshader"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

## 冷开场全文（黑屏独白 + 雨声）。十六天 = Day1(8/8) → Day16(8/23)。
const COLD_OPEN := [
        "八月二十三日，星期六，傍晚。",
        "我的妹妹阿萤，会在那场暴雨里，替我把最后一封信举出水面。",
        "这是这个故事的第一句话，也是我唯一提前告诉你的事。",
        "从今天算起，还有十六天。",
        "而故事里的我们，还什么都不知道。",
        "——欢迎光临，夏末邮局。",
]

var _menu_root: Control
var _cold_root: Control
var _cold_label: Label
var _cold_index := -1
var _cold_active := false
var _bg_mat: ShaderMaterial

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

        # 背景
        var bg := TextureRect.new()
        if ResourceLoader.exists(BG_TEX):
                bg.texture = load(BG_TEX)
        bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(bg)

        _bg_mat = ShaderMaterial.new()
        var sat: Shader = load(SAT_SHADER)
        if sat != null:
                _bg_mat.shader = sat
                _bg_mat.set_shader_parameter("saturation", GameState.saturation_for_day(1))
                _bg_mat.set_shader_parameter("tint", Color(1, 1, 1))
        bg.material = _bg_mat

        _build_menu()
        _build_cold_open()

        if GameState.cold_open_seen:
                _show_menu()
        else:
                _start_cold_open()

# ---------- 主菜单 ----------

func _build_menu() -> void:
        _menu_root = Control.new()
        _menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_menu_root)

        var bold: FontFile = load(FONT_BOLD)
        var reg: FontFile = load(FONT_REG)
        var serif: FontFile = load(FONT_SERIF)

        var title := Label.new()
        title.text = "夏末邮局"
        title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        title.offset_top = 52
        title.offset_bottom = 108
        if bold != null:
                title.add_theme_font_override("font", bold)
        title.add_theme_font_size_override("font_size", 38)
        title.add_theme_color_override("font_color", Color(1.0, 0.957, 0.878))
        title.add_theme_color_override("font_shadow_color", Color(0.35, 0.18, 0.05, 0.85))
        title.add_theme_constant_override("shadow_offset_x", 2)
        title.add_theme_constant_override("shadow_offset_y", 3)
        _menu_root.add_child(title)

        var sub := Label.new()
        sub.text = "夏天结束了，信还没有寄完。"
        sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        sub.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        sub.offset_top = 110
        sub.offset_bottom = 132
        if serif != null:
                sub.add_theme_font_override("font", serif)
        sub.add_theme_font_size_override("font_size", 14)
        sub.add_theme_color_override("font_color", Color(0.988, 0.855, 0.686))
        sub.add_theme_color_override("font_shadow_color", Color(0.3, 0.15, 0.05, 0.8))
        sub.add_theme_constant_override("shadow_offset_y", 1)
        _menu_root.add_child(sub)

        var btns := VBoxContainer.new()
        btns.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
        btns.grow_horizontal = Control.GROW_DIRECTION_BOTH
        btns.grow_vertical = Control.GROW_DIRECTION_BOTH
        btns.offset_top = 30
        btns.offset_left = -70
        btns.offset_right = 70
        btns.add_theme_constant_override("separation", 10)
        _menu_root.add_child(btns)

        var start_btn := _menu_button("开始故事")
        start_btn.pressed.connect(_on_start)
        btns.add_child(start_btn)

        var continue_btn := _menu_button("继续旅程")
        var save_day := GameState.peek_save_day()
        if save_day > 0:
                continue_btn.text = "继续旅程 · 从第 %d 日开始" % save_day
        continue_btn.disabled = not GameState.has_save()
        continue_btn.pressed.connect(_on_continue)
        btns.add_child(continue_btn)

        var quit_btn := _menu_button("退出")
        quit_btn.pressed.connect(_on_quit)
        btns.add_child(quit_btn)

        var version := Label.new()
        version.text = "%s · Godot 4.3 · 内测反馈写入 user://feedback.json" % GameState.VERSION
        version.position = Vector2(10, 340)
        if reg != null:
                version.add_theme_font_override("font", reg)
        version.add_theme_font_size_override("font_size", 9)
        version.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
        version.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
        version.add_theme_constant_override("shadow_offset_y", 1)
        _menu_root.add_child(version)

func _menu_button(label: String) -> Button:
        var b := Button.new()
        b.text = label
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(1.0, 0.957, 0.878, 0.92)
        sb.border_color = Color(0.969, 0.698, 0.404)
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(10)
        sb.content_margin_top = 8
        sb.content_margin_bottom = 8
        var sb_hover: StyleBoxFlat = sb.duplicate()
        sb_hover.bg_color = Color(1.0, 0.925, 0.80)
        var sb_disabled: StyleBoxFlat = sb.duplicate()
        sb_disabled.bg_color = Color(0.9, 0.86, 0.8, 0.5)
        b.add_theme_stylebox_override("normal", sb)
        b.add_theme_stylebox_override("hover", sb_hover)
        b.add_theme_stylebox_override("pressed", sb_hover)
        b.add_theme_stylebox_override("disabled", sb_disabled)
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        var bold: FontFile = load(FONT_BOLD)
        if bold != null:
                b.add_theme_font_override("font", bold)
        b.add_theme_font_size_override("font_size", 14)
        b.add_theme_color_override("font_color", Color(0.24, 0.2, 0.16))
        b.add_theme_color_override("font_hover_color", Color(0.24, 0.2, 0.16))
        b.add_theme_color_override("font_disabled_color", Color(0.5, 0.45, 0.4))
        return b

func _show_menu() -> void:
        _menu_root.visible = true
        AudioManager.play_bgm("bgm_title")

# ---------- 冷开场 ----------

func _build_cold_open() -> void:
        _cold_root = Control.new()
        _cold_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _cold_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_cold_root)

        var black := ColorRect.new()
        black.color = Color(0.02, 0.02, 0.03)
        black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        black.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _cold_root.add_child(black)

        _cold_label = Label.new()
        _cold_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        _cold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _cold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        _cold_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _cold_label.offset_left = 90
        _cold_label.offset_right = -90
        _cold_label.offset_top = 60
        _cold_label.offset_bottom = -60
        var serif: FontFile = load(FONT_SERIF)
        if serif != null:
                _cold_label.add_theme_font_override("font", serif)
        _cold_label.add_theme_font_size_override("font_size", 16)
        _cold_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.8))
        _cold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _cold_root.add_child(_cold_label)

func _start_cold_open() -> void:
        _cold_active = true
        _menu_root.visible = false
        _cold_root.visible = true
        AudioManager.stop_bgm()
        AudioManager.play_bgm("amb_rain", -6.0)
        _next_cold_line()

func _next_cold_line() -> void:
        _cold_index += 1
        if _cold_index >= COLD_OPEN.size():
                _finish_cold_open()
                return
        _cold_label.text = COLD_OPEN[_cold_index]
        _cold_label.modulate.a = 0.0
        var tw := create_tween()
        tw.tween_property(_cold_label, "modulate:a", 1.0, 0.7)

func _finish_cold_open() -> void:
        _cold_active = false
        GameState.mark_cold_open_seen()
        var tw := create_tween()
        tw.tween_property(_cold_root, "modulate:a", 0.0, 1.0)
        tw.tween_callback(func():
                _cold_root.visible = false
                AudioManager.stop_bgm()
        )
        tw.tween_callback(_show_menu)

# ---------- 输入 ----------

func _unhandled_input(event: InputEvent) -> void:
        if not _cold_active:
                return
        var clicked := false
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
                clicked = true
        elif event is InputEventKey and event.pressed and not event.echo:
                if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
                        clicked = true
        if not clicked:
                return
        get_viewport().set_input_as_handled()
        _next_cold_line()

# ---------- 按钮 ----------

func _on_start() -> void:
        AudioManager.play_sfx("paper")
        GameState.new_game()
        get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _on_continue() -> void:
        AudioManager.play_sfx("paper")
        if GameState.load_game():
                get_tree().change_scene_to_file("res://scenes/Main.tscn")
        else:
                _on_start()

func _on_quit() -> void:
        get_tree().quit()
