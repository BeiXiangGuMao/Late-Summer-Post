extends Control
## 标题场景 v0.5：首次启动播放「冷开场」（告知式宿命：死期在第 1 分钟公开），
## 之后显示主菜单。冷开场只播放一次（GameState.mark_cold_open_seen）。
##
## v0.5 主界面美化：
##   - 背景 Ken Burns 缓呼吸 + 光尘/萤火虫粒子
##   - 主标题「盖章式」入场（回弹 + 落章音），副标题与按钮组渐次浮现
##   - 按钮 hover 缩放手感 + 点击音
##   - 程序化装饰：右侧摇摆的小信封 / 右下角旋转邮戳
##   - 冷开场：黑底雨丝 + 文字浮现动效

const BG_TEX := "res://assets/art/bg/bg_title.png"
const SAT_SHADER := "res://scripts/fx/fade_sat.gdshader"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

const CREAM := Color(1.0, 0.957, 0.878)
const HONEY := Color(0.969, 0.698, 0.404)
const SUN_SUB := Color(0.988, 0.855, 0.686)

## 冷开场全文（黑屏独白 + 雨声）。日历口径 8/8 → 8/23 共十六天，
## 可玩日 Day1(8/8) → Day14(8/23)（八月二十 / 二十一日并入台风前夜的空白）。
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
var _bg: TextureRect
var _title_label: Label
var _sub_label: Label
var _btns: VBoxContainer
var _time := 0.0

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

        # 背景
        _bg = TextureRect.new()
        if ResourceLoader.exists(BG_TEX):
                _bg.texture = load(BG_TEX)
        _bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        _bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        _bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_bg)

        _bg_mat = ShaderMaterial.new()
        var sat: Shader = load(SAT_SHADER)
        if sat != null:
                _bg_mat.shader = sat
                _bg_mat.set_shader_parameter("saturation", GameState.saturation_for_day(1))
                _bg_mat.set_shader_parameter("tint", Color(1, 1, 1))
        _bg.material = _bg_mat

        _build_particles()
        _build_menu()
        _build_cold_open()

        if GameState.cold_open_seen:
                _show_menu()
        else:
                _start_cold_open()

# ---------- 背景氛围 ----------

func _build_particles() -> void:
        # Ken Burns：极慢的呼吸式缩放（14s 单程），标题背景也有「活着」的感觉
        _bg.pivot_offset = Vector2(320, 180)
        var kb := create_tween().set_loops()
        kb.tween_property(_bg, "scale", Vector2(1.06, 1.06), 14.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        kb.tween_property(_bg, "scale", Vector2(1.0, 1.0), 14.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

        # 光尘：暖色微尘缓慢漂移
        var dust := CPUParticles2D.new()
        dust.position = Vector2(320, 130)
        dust.amount = 16
        dust.lifetime = 10.0
        dust.preprocess = 8.0
        dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
        dust.emission_rect_extents = Vector2(320, 90)
        dust.direction = Vector2(0.12, 1)
        dust.spread = 10.0
        dust.gravity = Vector2(1.2, 2.0)
        dust.initial_velocity_min = 3.0
        dust.initial_velocity_max = 8.0
        dust.scale_amount_min = 1.0
        dust.scale_amount_max = 2.2
        dust.color = Color(1.0, 0.93, 0.78, 0.22)
        add_child(dust)

        # 萤火虫：低频明灭的暖黄光点，夏末黄昏
        var flies := CPUParticles2D.new()
        flies.position = Vector2(320, 270)
        flies.amount = 7
        flies.lifetime = 9.0
        flies.preprocess = 7.0
        flies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
        flies.emission_rect_extents = Vector2(320, 50)
        flies.direction = Vector2(0, -1)
        flies.spread = 30.0
        flies.gravity = Vector2(0, -3)
        flies.initial_velocity_min = 5.0
        flies.initial_velocity_max = 12.0
        flies.scale_amount_min = 1.4
        flies.scale_amount_max = 2.4
        var blink := Gradient.new()
        blink.offsets = PackedFloat32Array([0.0, 0.2, 0.45, 0.65, 1.0])
        blink.colors = PackedColorArray([
                Color(1.0, 0.92, 0.55, 0.0), Color(1.0, 0.92, 0.55, 0.5),
                Color(1.0, 0.88, 0.50, 0.12), Color(1.0, 0.92, 0.55, 0.45), Color(1.0, 0.92, 0.55, 0.0),
        ])
        flies.color_ramp = blink
        add_child(flies)

# ---------- 主菜单 ----------

func _build_menu() -> void:
        _menu_root = Control.new()
        _menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_menu_root)

        var bold: FontFile = load(FONT_BOLD)
        var reg: FontFile = load(FONT_REG)
        var serif: FontFile = load(FONT_SERIF)

        # 主标题（盖章式入场在 _show_menu 触发）
        _title_label = Label.new()
        # 真结局 C 达成后，主标题进化为她的最后一句话（与 Web 版 mainTitle 一致）
        if GameState.ending_seen.has("C"):
                _title_label.text = "等我这个夏天结束"
        else:
                _title_label.text = "夏末邮局"
        _title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _title_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        _title_label.offset_top = 52
        _title_label.offset_bottom = 108
        if bold != null:
                _title_label.add_theme_font_override("font", bold)
        _title_label.add_theme_font_size_override("font_size", 38)
        _title_label.add_theme_color_override("font_color", CREAM)
        _title_label.add_theme_color_override("font_shadow_color", Color(0.35, 0.18, 0.05, 0.85))
        _title_label.add_theme_constant_override("shadow_offset_x", 2)
        _title_label.add_theme_constant_override("shadow_offset_y", 3)
        _title_label.pivot_offset = Vector2(320, 28)
        _menu_root.add_child(_title_label)

        # 副标题（两行：中文一句 + 英文小字）
        _sub_label = Label.new()
        _sub_label.text = "夏天结束了，信还没有寄完。\nSUMMER END POST OFFICE"
        _sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _sub_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        _sub_label.offset_top = 108
        _sub_label.offset_bottom = 144
        if serif != null:
                _sub_label.add_theme_font_override("font", serif)
        _sub_label.add_theme_font_size_override("font_size", 13)
        _sub_label.add_theme_color_override("font_color", SUN_SUB)
        _sub_label.add_theme_color_override("font_shadow_color", Color(0.3, 0.15, 0.05, 0.8))
        _sub_label.add_theme_constant_override("shadow_offset_y", 1)
        _menu_root.add_child(_sub_label)

        # 按钮组
        _btns = VBoxContainer.new()
        _btns.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
        _btns.grow_horizontal = Control.GROW_DIRECTION_BOTH
        _btns.grow_vertical = Control.GROW_DIRECTION_BOTH
        _btns.offset_top = 34
        _btns.offset_left = -78
        _btns.offset_right = 78
        _btns.add_theme_constant_override("separation", 10)
        _menu_root.add_child(_btns)

        var start_btn := _menu_button("开始故事")
        start_btn.pressed.connect(_on_start)
        _btns.add_child(start_btn)

        var continue_btn := _menu_button("继续旅程")
        var save_day := GameState.peek_save_day()
        if save_day > 0:
                continue_btn.text = "继续旅程 · 从第 %d 日开始" % save_day
        continue_btn.disabled = not GameState.has_save()
        continue_btn.pressed.connect(_on_continue)
        _btns.add_child(continue_btn)

        var quit_btn := _menu_button("退出")
        quit_btn.pressed.connect(_on_quit)
        _btns.add_child(quit_btn)

        # 装饰：右侧摇摆的小信封 + 右下角旋转邮戳
        var env := EnvDeco.new()
        env.position = Vector2(500, 92)
        _menu_root.add_child(env)

        var deco := StampDeco.new()
        deco.position = Vector2(592, 300)
        deco.rotation_degrees = -8.0
        _menu_root.add_child(deco)
        # 邮戳极慢自转（90s 一圈，360° 回到起点无缝循环）
        var spin := create_tween().set_loops()
        spin.tween_property(deco, "rotation_degrees", 352.0, 90.0).set_trans(Tween.TRANS_LINEAR)

        var version := Label.new()
        version.text = "%s · Godot 4.3+ · 内测反馈写入 user://feedback.json" % GameState.VERSION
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
        sb.border_color = HONEY
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(10)
        sb.content_margin_top = 8
        sb.content_margin_bottom = 8
        var sb_hover: StyleBoxFlat = sb.duplicate()
        sb_hover.bg_color = Color(1.0, 0.925, 0.80)
        var sb_pressed: StyleBoxFlat = sb.duplicate()
        sb_pressed.bg_color = Color(0.984, 0.859, 0.71)
        var sb_disabled: StyleBoxFlat = sb.duplicate()
        sb_disabled.bg_color = Color(0.9, 0.86, 0.8, 0.5)
        b.add_theme_stylebox_override("normal", sb)
        b.add_theme_stylebox_override("hover", sb_hover)
        b.add_theme_stylebox_override("pressed", sb_pressed)
        b.add_theme_stylebox_override("disabled", sb_disabled)
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        var bold: FontFile = load(FONT_BOLD)
        if bold != null:
                b.add_theme_font_override("font", bold)
        b.add_theme_font_size_override("font_size", 14)
        b.add_theme_color_override("font_color", Color(0.24, 0.2, 0.16))
        b.add_theme_color_override("font_hover_color", Color(0.24, 0.2, 0.16))
        b.add_theme_color_override("font_pressed_color", Color(0.3, 0.22, 0.14))
        b.add_theme_color_override("font_disabled_color", Color(0.5, 0.45, 0.4))
        # hover 手感：轻微放大 + 轻点击音
        b.mouse_entered.connect(func():
                b.pivot_offset = b.size / 2.0
                var tw := create_tween()
                tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
                AudioManager.play_sfx("click", -16.0)
        )
        b.mouse_exited.connect(func():
                var tw := create_tween()
                tw.tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        )
        return b

func _show_menu() -> void:
        _menu_root.visible = true
        AudioManager.play_bgm("bgm_title")
        # 盖章式入场：标题从上方重重落下（回弹），副标题与按钮组渐次浮现
        _title_label.modulate.a = 0.0
        _title_label.scale = Vector2(1.7, 1.7)
        _title_label.rotation_degrees = -5.0
        var sub_y := _sub_label.position.y
        _sub_label.modulate.a = 0.0
        _sub_label.position.y = sub_y + 8.0
        # 按钮组只做淡入（CENTER+grow 布局的 position 由容器管理，不做位移以免与布局冲突）
        _btns.modulate.a = 0.0

        var tw := create_tween()
        tw.tween_property(_title_label, "modulate:a", 1.0, 0.18)
        tw.set_parallel(true)
        tw.tween_property(_title_label, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        tw.tween_property(_title_label, "rotation_degrees", 0.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        tw.chain().tween_callback(func(): AudioManager.play_sfx("stamp", -6.0))
        tw.chain().tween_callback(func():
                var st := create_tween()
                st.tween_property(_title_label, "scale", Vector2(1.03, 1.03), 0.07)
                st.tween_property(_title_label, "scale", Vector2.ONE, 0.09)
        )
        tw.chain().tween_interval(0.12)
        tw.chain().tween_property(_sub_label, "modulate:a", 1.0, 0.5)
        tw.chain().tween_property(_sub_label, "position:y", sub_y, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        tw.chain().tween_property(_btns, "modulate:a", 1.0, 0.55)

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

        # 黑底雨丝：冷开场的「雨声」有了形状
        var rain := CPUParticles2D.new()
        rain.position = Vector2(320, -24)
        rain.amount = 70
        rain.lifetime = 2.2
        rain.preprocess = 2.5
        var img := Image.create(2, 14, false, Image.FORMAT_RGBA8)
        img.fill(Color(0.75, 0.79, 0.85, 0.16))
        rain.texture = ImageTexture.create_from_image(img)
        rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
        rain.emission_rect_extents = Vector2(360, 8)
        rain.direction = Vector2(0.14, 1)
        rain.spread = 2.0
        rain.gravity = Vector2(0, 180)
        rain.initial_velocity_min = 150.0
        rain.initial_velocity_max = 190.0
        rain.angle_min = 8.0
        rain.angle_max = 8.0
        _cold_root.add_child(rain)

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
        # 文字浮现：淡入 + 轻微上移
        var y0 := _cold_label.position.y
        _cold_label.position.y = y0 + 7.0
        _cold_label.modulate.a = 0.0
        var tw := create_tween().set_parallel(true)
        tw.tween_property(_cold_label, "modulate:a", 1.0, 0.7)
        tw.tween_property(_cold_label, "position:y", y0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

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

# ---------- 程序化装饰 ----------

## 小信封：随夏夜的风轻轻摇摆
class EnvDeco extends Control:
        var _t := 0.0
        var _base_y := 0.0

        func _ready() -> void:
                _base_y = position.y

        func _process(delta: float) -> void:
                _t += delta
                position.y = _base_y + sin(_t * 1.1) * 3.5
                rotation_degrees = sin(_t * 0.7) * 3.0

        func _draw() -> void:
                var body := Rect2(-19.0, -13.0, 38.0, 26.0)
                var paper := Color(1.0, 0.957, 0.878, 0.85)
                var edge := Color(0.55, 0.44, 0.30, 0.9)
                var flap := Color(0.85, 0.76, 0.62, 0.9)
                draw_rect(Rect2(body.position + Vector2(1.5, 2.0), body.size), Color(0.2, 0.12, 0.05, 0.25), true)
                draw_rect(body, paper, true)
                # 封口折线
                draw_line(body.position + Vector2(0, 1), Vector2(0.0, 4.0), flap, 1.4)
                draw_line(Vector2(0.0, 4.0), body.position + Vector2(body.size.x, 1), flap, 1.4)
                # 右上角小邮票
                var st := Rect2(body.position + Vector2(body.size.x - 12.0, 3.0), Vector2(7.0, 8.0))
                draw_rect(st, Color(0.988, 0.71, 0.31, 0.9), true)
                draw_rect(st, Color(1, 1, 1, 0.7), false, 1.0)
                # 三条地址线
                for i in 2:
                        draw_line(Vector2(body.position.x + 5.0, body.position.y + 16.0 + float(i) * 5.0), Vector2(body.position.x + 20.0, body.position.y + 16.0 + float(i) * 5.0), Color(0.62, 0.5, 0.36, 0.55), 1.0)
                draw_rect(body, edge, false, 1.4)

## 旋转邮戳：双圈 + 刻度 + 「夏末邮政」
class StampDeco extends Control:
        func _draw() -> void:
                var col := Color(1.0, 0.92, 0.78, 0.32)
                draw_arc(Vector2.ZERO, 26.0, 0, TAU, 40, col, 2.0)
                draw_arc(Vector2.ZERO, 20.0, 0, TAU, 36, col, 1.2)
                for i in 8:
                        var a := TAU * float(i) / 8.0 + 0.2
                        draw_line(Vector2(cos(a), sin(a)) * 22.0, Vector2(cos(a), sin(a)) * 26.0, col, 1.0)
                var f: FontFile = load("res://assets/fonts/NotoSansSC-Bold.ttf")
                if f != null:
                        draw_string(f, Vector2(-17.0, 4.0), "夏末邮政", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)
