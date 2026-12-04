extends Control
## 主游戏场景 v0.2：背景层（交叉淡化 + 缓推镜头）→ 粒子层 → 剥落转场
## → 立绘层（滑入 + 呼吸）→ 机关层 → 对话层 → 质感层（颗粒暗角）→ 覆盖层 → 特效层
## 由 DialogueManager 信号驱动；撕日历存档、终幕卡片、暂停菜单在此装配。
##
## v0.7 修复：_make_bg_rect 创建的 ShaderMaterial 之前只存在局部变量里，
## _bg_mat_top / _bg_mat_bottom 一直是 null → _ready 里 _apply_saturation()
## 报「Cannot call method 'set_shader_parameter' on a null value」并中断，
## _begin_day() 永远不执行 → 黑屏 + 鼠标点击无响应。现已把材质回填给成员变量，
## 并在所有 shader 参数入口加了空值保护。

const DialogueBoxScript := preload("res://scripts/ui/DialogueBox.gd")
const LetterReaderScript := preload("res://scripts/ui/LetterReader.gd")
const CalendarSaveScript := preload("res://scripts/ui/CalendarSave.gd")
const PauseMenuScript := preload("res://scripts/ui/PauseMenu.gd")
const EndCardScript := preload("res://scripts/ui/EndCard.gd")
const EndingCardScript := preload("res://scripts/ui/EndingCard.gd")
const MicroUmbrella := preload("res://scripts/micro/MicroUmbrella.gd")
const MicroFeedCat := preload("res://scripts/micro/MicroFeedCat.gd")
const MicroSortLetters := preload("res://scripts/micro/MicroSortLetters.gd")
const MicroWellMelon := preload("res://scripts/micro/MicroWellMelon.gd")
const MicroCutMelon := preload("res://scripts/micro/MicroCutMelon.gd")
const MicroStampAlbum := preload("res://scripts/micro/MicroStampAlbum.gd")
const MicroCancelStamp := preload("res://scripts/micro/MicroCancelStamp.gd")
const MicroWashBag := preload("res://scripts/micro/MicroWashBag.gd")
const MicroSplashBoots := preload("res://scripts/micro/MicroSplashBoots.gd")
const MicroCountLights := preload("res://scripts/micro/MicroCountLights.gd")
const MicroFireflySign := preload("res://scripts/micro/MicroFireflySign.gd")
const MicroStampRite := preload("res://scripts/micro/MicroStampRite.gd")
const MicroPolishStamp := preload("res://scripts/micro/MicroPolishStamp.gd")
const MicroPolishBox := preload("res://scripts/micro/MicroPolishBox.gd")
const MicroDropLetter := preload("res://scripts/micro/MicroDropLetter.gd")
const MicroInkBloom := preload("res://scripts/micro/MicroInkBloom.gd")
const MicroListenCicada := preload("res://scripts/micro/MicroListenCicada.gd")
const MicroOpenBox := preload("res://scripts/micro/MicroOpenBox.gd")
const MicroTearCalendar := preload("res://scripts/micro/MicroTearCalendar.gd")
const MicroBootsBloom := preload("res://scripts/micro/MicroBootsBloom.gd")
const MicroStickStamps := preload("res://scripts/micro/MicroStickStamps.gd")

const SAT_SHADER := "res://scripts/fx/fade_sat.gdshader"
const PEEL_SHADER := "res://scripts/fx/peel.gdshader"
const GRAIN_SHADER := "res://scripts/fx/grain_vignette.gdshader"
const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

## 背景资产注册表（id → 路径）。新增场景：生成图片 → 放入 assets/art/bg → 在此登记。
const BG := {
        "bg_room": "res://assets/art/bg/bg_room.png",
        "bg_alley": "res://assets/art/bg/bg_alley.png",
        "bg_office": "res://assets/art/bg/bg_office.png",
        "bg_title": "res://assets/art/bg/bg_title.png",
        "bg_road": "res://assets/art/bg/bg_road.png",
        "bg_well": "res://assets/art/bg/bg_well.png",
        "bg_river": "res://assets/art/bg/bg_river.png",
        "bg_hill": "res://assets/art/bg/bg_hill.png",
}
## 立绘资产注册表（角色名 → 抠图立绘路径）。
const CHARS := {
        "阿萤": "res://assets/art/chars/ayin.png",
        "小满": "res://assets/art/chars/xiaoman.png",
}
## 时段染色（tint）：配合 fade_sat shader 的 uniform。
const TINTS := {
        "none": Color(1, 1, 1),
        "dusk": Color(0.88, 0.72, 0.72),
        "evening": Color(0.72, 0.62, 0.68),
        "rain": Color(0.68, 0.72, 0.82),
        "typhoon": Color8(0x1c, 0x24, 0x30),   # 台风日青蓝暗调 #1C2430（褪色 45% 叠加）
        "grey": Color8(0x9b, 0xa8, 0xab),      # 余波青灰 #9BA8AB（Day15/16 开场基调）
        "honey": Color8(0xf7, 0xb2, 0x67),     # 蜜糖 #F7B267（终章投信段色彩回暖）
}

var _bg_root: Control
var _bg_bottom: TextureRect
var _bg_top: TextureRect
var _bg_mat_bottom: ShaderMaterial
var _bg_mat_top: ShaderMaterial
var _pt_root: Node2D
var _pt_dust: CPUParticles2D
var _pt_flies: CPUParticles2D
var _pt_rain: CPUParticles2D
var _portrait_l: TextureRect
var _portrait_r: TextureRect
var _portrait_base := {}
var _dialogue_box: Control
var _micro_layer: Control
var _fx_vignette: ColorRect
var _overlay_layer: Control
var _fx_fade: ColorRect
var _fx_peel: ColorRect
var _peel_mat: ShaderMaterial
var _log_toast: Label
var _log_tween: Tween
var _pause_menu: Control = null
var _day_done := false
var _time := 0.0
var _date_card: Control
var _day_chip: Label
var _next_day_started := false     # 「睡去」防连点：一次收束只翻一页

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        # v0.11 关键修复：根节点默认 mouse_filter=STOP 会把每一次鼠标点击
        # 当作自己的 GUI 输入消费掉，事件到不了对话框的推进逻辑——
        # 表现为「鼠标点不动对话，只能按空格」。根节点必须穿透。
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        _build_layers()
        _connect_signals()
        _apply_saturation()
        _begin_day()

# ---------- 构建 ----------

func _build_layers() -> void:
        # 背景双层（交叉淡化）+ 缓推镜头容器
        _bg_root = Control.new()
        _bg_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _bg_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _bg_root.pivot_offset = Vector2(320, 180)
        add_child(_bg_root)

        var sat: Shader = load(SAT_SHADER)
        _bg_bottom = _make_bg_rect(sat)
        _bg_top = _make_bg_rect(sat)
        # v0.7 关键修复：材质必须回填给成员变量，否则后续所有
        # set_shader_parameter 调用都会落在 null 上（黑屏根因）。
        _bg_mat_bottom = _bg_bottom.material
        _bg_mat_top = _bg_top.material

        # Ken Burns 缓推镜头：极慢的呼吸式放大缩小（11s 单程）
        var kb := create_tween().set_loops()
        kb.tween_property(_bg_root, "scale", Vector2(1.05, 1.05), 11.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        kb.tween_property(_bg_root, "scale", Vector2(1.0, 1.0), 11.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

        # 粒子层（光尘 / 萤火虫 / 雨）
        _pt_root = Node2D.new()
        add_child(_pt_root)
        _build_particles()

        # 剥落转场（初始全揭开）
        _fx_peel = ColorRect.new()
        _fx_peel.color = Color(1, 1, 1, 0)
        _fx_peel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _fx_peel.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_fx_peel)
        _peel_mat = ShaderMaterial.new()
        var peel: Shader = load(PEEL_SHADER)
        if peel != null:
                _peel_mat.shader = peel
        _peel_mat.set_shader_parameter("progress", 1.2)
        _fx_peel.material = _peel_mat

        # 立绘（左：小满 / 右：阿萤）
        _portrait_base = {
                "l": Vector2(18, 130),
                "r": Vector2(502, 130),
        }
        _portrait_l = _make_portrait(_portrait_base["l"], Vector2(120, 216))
        _portrait_r = _make_portrait(_portrait_base["r"], Vector2(120, 216))

        # 机关层
        _micro_layer = Control.new()
        _micro_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _micro_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_micro_layer)

        # 对话框
        _dialogue_box = DialogueBoxScript.new()
        add_child(_dialogue_box)

        # 质感层：胶片颗粒 + 暗角（只覆盖「戏」的部分，覆盖层之下 → 菜单/读信保持干净）
        _fx_vignette = ColorRect.new()
        _fx_vignette.color = Color(0, 0, 0, 0)   # 兜底：shader 缺失时不至于白屏
        _fx_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _fx_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var gm := ShaderMaterial.new()
        var gs: Shader = load(GRAIN_SHADER)
        if gs != null:
                gm.shader = gs
        _fx_vignette.material = gm
        # v0.11：颗粒与暗角减淡（默认 0.05/0.16 在实机上把画面压得发脏发暗）
        gm.set_shader_parameter("strength", 0.6)
        gm.set_shader_parameter("grain_amount", 0.035)
        gm.set_shader_parameter("vignette_amount", 0.10)
        add_child(_fx_vignette)

        # 黑场（v0.8 层序修复：黑场在覆盖层之下——fade_out 转场盖住「戏」，
        # 但不许把撕日历存档 / 读信器 / 终幕卡片 / 暂停菜单一并盖成黑屏）
        _fx_fade = ColorRect.new()
        _fx_fade.color = Color(0, 0, 0, 0)
        _fx_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _fx_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_fx_fade)

        # 覆盖层（读信器 / 撕日历 / 终幕 / 暂停）
        _overlay_layer = Control.new()
        _overlay_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_overlay_layer)

        # 日记扉页层（v0.11 跨日过场）：奶油纸面 +「第 X 天」日期卡，
        # 每天开始时淡入淡出，像翻开日记新的一页。
        _date_card = Control.new()
        _date_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _date_card.mouse_filter = Control.MOUSE_FILTER_STOP
        _date_card.visible = false
        add_child(_date_card)

        # 日期角标（v0.11）：常驻左上角的「第 X 天 · 日期 · 天气」
        _day_chip = Label.new()
        _day_chip.text = ""
        _day_chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
        _day_chip.offset_left = 12
        _day_chip.offset_top = 8
        _day_chip.offset_right = 420
        _day_chip.offset_bottom = 26
        var chip_font: FontFile = load(FONT_REG)
        if chip_font != null:
                _day_chip.add_theme_font_override("font", chip_font)
        _day_chip.add_theme_font_size_override("font_size", 11)
        _day_chip.add_theme_color_override("font_color", Color(1.0, 0.95, 0.86, 0.95))
        _day_chip.add_theme_color_override("font_shadow_color", Color(0.18, 0.11, 0.06, 0.8))
        _day_chip.add_theme_constant_override("shadow_offset_y", 1)
        _day_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _day_chip.visible = false
        add_child(_day_chip)

        # LOG 收录提示
        _log_toast = Label.new()
        _log_toast.text = ""
        _log_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _log_toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        _log_toast.offset_top = 10
        _log_toast.offset_bottom = 30
        _log_toast.visible = false
        _log_toast.pivot_offset = Vector2(320, 10)
        var reg: FontFile = load(FONT_REG)
        if reg != null:
                _log_toast.add_theme_font_override("font", reg)
        _log_toast.add_theme_font_size_override("font_size", 12)
        _log_toast.add_theme_color_override("font_color", Color(1.0, 0.925, 0.80))
        _log_toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
        _log_toast.add_theme_constant_override("shadow_offset_y", 1)
        _log_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_log_toast)

func _make_bg_rect(sat: Shader) -> TextureRect:
        var tr := TextureRect.new()
        tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var m := ShaderMaterial.new()
        if sat != null:
                m.shader = sat
        tr.material = m
        tr.modulate.a = 0.0
        _bg_root.add_child(tr)
        return tr

func _build_particles() -> void:
        # 光尘：室内/晴天，暖色微尘缓慢漂移
        _pt_dust = CPUParticles2D.new()
        _pt_dust.position = Vector2(320, 120)
        _pt_dust.amount = 22
        _pt_dust.lifetime = 9.0
        _pt_dust.preprocess = 6.0
        _pt_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
        _pt_dust.emission_rect_extents = Vector2(300, 80)
        _pt_dust.direction = Vector2(0.15, 1)
        _pt_dust.spread = 12.0
        _pt_dust.gravity = Vector2(1.5, 2.5)
        _pt_dust.initial_velocity_min = 3.0
        _pt_dust.initial_velocity_max = 9.0
        _pt_dust.scale_amount_min = 1.2
        _pt_dust.scale_amount_max = 2.4
        _pt_dust.color = Color(1.0, 0.93, 0.78, 0.32)
        _setup_emitter(_pt_dust)

        # 萤火虫：夏夜草丛，暖黄光点带明灭
        _pt_flies = CPUParticles2D.new()
        _pt_flies.position = Vector2(320, 252)
        _pt_flies.amount = 18
        _pt_flies.lifetime = 8.0
        _pt_flies.preprocess = 6.0
        _pt_flies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
        _pt_flies.emission_rect_extents = Vector2(320, 66)
        _pt_flies.direction = Vector2(0, -1)
        _pt_flies.spread = 40.0
        _pt_flies.gravity = Vector2(0, -4)
        _pt_flies.initial_velocity_min = 6.0
        _pt_flies.initial_velocity_max = 16.0
        _pt_flies.scale_amount_min = 1.6
        _pt_flies.scale_amount_max = 2.8
        var blink := Gradient.new()
        blink.offsets = PackedFloat32Array([0.0, 0.18, 0.42, 0.62, 1.0])
        blink.colors = PackedColorArray([
                Color(1.0, 0.92, 0.55, 0.0), Color(1.0, 0.92, 0.55, 0.85),
                Color(1.0, 0.88, 0.50, 0.25), Color(1.0, 0.92, 0.55, 0.8), Color(1.0, 0.92, 0.55, 0.0),
        ])
        _pt_flies.color_ramp = blink
        _setup_emitter(_pt_flies)

        # 雨：斜向雨丝（自绘 2×14 白条纹理），Day4+ 雨天备用
        _pt_rain = CPUParticles2D.new()
        _pt_rain.position = Vector2(320, -24)
        _pt_rain.amount = 110
        _pt_rain.lifetime = 1.5
        _pt_rain.preprocess = 1.6
        var img := Image.create(2, 14, false, Image.FORMAT_RGBA8)
        img.fill(Color(0.85, 0.90, 0.95, 0.5))
        _pt_rain.texture = ImageTexture.create_from_image(img)
        _pt_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
        _pt_rain.emission_rect_extents = Vector2(360, 8)
        _pt_rain.direction = Vector2(0.16, 1)
        _pt_rain.spread = 2.0
        _pt_rain.gravity = Vector2(0, 220)
        _pt_rain.initial_velocity_min = 200.0
        _pt_rain.initial_velocity_max = 260.0
        _pt_rain.angle_min = 9.0
        _pt_rain.angle_max = 9.0
        _setup_emitter(_pt_rain)

func _setup_emitter(p: CPUParticles2D) -> void:
        p.emitting = false
        p.visible = false
        _pt_root.add_child(p)

func _make_portrait(pos: Vector2, box_size: Vector2) -> TextureRect:
        var tr := TextureRect.new()
        tr.position = pos
        tr.size = box_size
        tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        tr.pivot_offset = Vector2(box_size.x / 2.0, box_size.y)
        tr.modulate.a = 0.0
        tr.visible = false
        tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(tr)
        return tr

# ---------- 信号 ----------

func _connect_signals() -> void:
        DialogueManager.line_started.connect(_on_line_started)
        DialogueManager.choices_available.connect(_on_choices)
        DialogueManager.request_bg.connect(_on_request_bg)
        DialogueManager.request_tint.connect(_on_request_tint)
        DialogueManager.request_bgm.connect(_on_request_bgm)
        DialogueManager.request_sfx.connect(_on_request_sfx)
        DialogueManager.request_particles.connect(_on_request_particles)
        DialogueManager.request_saturation.connect(_on_request_saturation)
        DialogueManager.request_transition.connect(_on_request_transition)
        DialogueManager.request_micro.connect(_on_request_micro)
        DialogueManager.request_letter.connect(_on_request_letter)
        DialogueManager.request_ending.connect(_on_request_ending)
        DialogueManager.log_collected.connect(_on_log_collected)
        DialogueManager.timeline_finished.connect(_on_timeline_finished)
        DialogueManager.day_ended.connect(_on_day_ended)
        _dialogue_box.choice_selected.connect(_on_choice_selected)

# ---------- 每帧：立绘呼吸 ----------

func _process(delta: float) -> void:
        _time += delta
        for pair in [["l", _portrait_l, 0.0], ["r", _portrait_r, 1.7]]:
                var rect: TextureRect = pair[1]
                if rect.visible and rect.modulate.a > 0.05:
                        var base: Vector2 = _portrait_base[pair[0]]
                        rect.position.y = base.y + sin(_time * 1.25 + pair[2]) * 2.2

# ---------- 台词 / 选项 ----------

func _on_line_started(who: String, text: String, kind: String) -> void:
        _dialogue_box.show_line(who, text, kind)
        _update_portraits(who)

func _on_choices(options: Array) -> void:
        _dialogue_box.show_choices(options)

func _on_choice_selected(i: int) -> void:
        DialogueManager.choose(i)

func _update_portraits(who: String) -> void:
        _set_portrait(_portrait_l, "l", "小满", who)
        _set_portrait(_portrait_r, "r", "阿萤", who)

func _set_portrait(rect: TextureRect, side: String, char_name: String, speaker: String) -> void:
        var path: String = CHARS.get(char_name, "")
        if path == "" or not ResourceLoader.exists(path):
                rect.visible = false
                return
        if rect.texture == null:
                rect.texture = load(path)
        rect.visible = true
        var speaking := speaker == char_name
        var target_a := 1.0 if speaking else 0.5
        var base: Vector2 = _portrait_base[side]
        # 首次出场：从画面外侧滑入
        if rect.modulate.a <= 0.02:
                var dir := -1.0 if side == "l" else 1.0
                rect.position.x = base.x + dir * 26.0
        var tw := create_tween().set_parallel(true)
        tw.tween_property(rect, "modulate:a", target_a, 0.3)
        tw.tween_property(rect, "position:x", base.x, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        tw.tween_property(rect, "scale", Vector2(1.02, 1.02) if speaking else Vector2(0.98, 0.98), 0.3)

func _hide_portraits() -> void:
        for r in [_portrait_l, _portrait_r]:
                var tw := create_tween()
                tw.tween_property(r, "modulate:a", 0.0, 0.25)
                tw.tween_callback(func(): r.visible = false)

# ---------- 资产请求 ----------

func _on_request_bg(id: String) -> void:
        var path: String = BG.get(id, "")
        if path == "" or not ResourceLoader.exists(path):
                push_warning("Main: 缺少背景资产 %s（检查 BG 注册表与 assets/art/bg/）" % id)
                return
        var tex: Texture2D = load(path)
        if _bg_top.texture == tex:
                return
        # 交叉淡化：旧图沉底，新图自上淡入（fade_sat shader 的 reveal uniform）
        _bg_bottom.texture = _bg_top.texture
        _bg_mat_bottom.set_shader_parameter("reveal", 1.0)
        _bg_mat_bottom.set_shader_parameter("saturation", _bg_mat_top.get_shader_parameter("saturation"))
        _bg_mat_bottom.set_shader_parameter("tint", _bg_mat_top.get_shader_parameter("tint"))
        _bg_top.texture = tex
        _bg_mat_top.set_shader_parameter("reveal", 0.0)
        var tw := create_tween()
        tw.tween_method(_set_top_reveal, 0.0, 1.0, 0.9)

func _set_top_reveal(v: float) -> void:
        if _bg_mat_top != null:
                _bg_mat_top.set_shader_parameter("reveal", v)

func _on_request_tint(id: String) -> void:
        var col: Color = TINTS.get(id, Color(1, 1, 1))
        if _bg_mat_top != null:
                _bg_mat_top.set_shader_parameter("tint", col)
        if _bg_mat_bottom != null:
                _bg_mat_bottom.set_shader_parameter("tint", col)

func _on_request_particles(id: String) -> void:
        _pt_dust.emitting = id == "dust"
        _pt_dust.visible = id == "dust"
        _pt_flies.emitting = id == "fireflies"
        _pt_flies.visible = id == "fireflies"
        _pt_rain.emitting = id == "rain"
        _pt_rain.visible = id == "rain"

## 中途调整褪色度（终章色彩回暖：0.45 青灰 → 0.5 → 0.6 蜜糖）。
## 空值保护 + 1.2s 缓动补间，两层背景同步过渡。
func _on_request_saturation(v: float) -> void:
        var from_top: float = _bg_mat_top.get_shader_parameter("saturation") if _bg_mat_top != null else v
        var from_bottom: float = _bg_mat_bottom.get_shader_parameter("saturation") if _bg_mat_bottom != null else v
        var tw := create_tween()
        tw.set_parallel(true)
        tw.tween_method(_set_mat_sat_top, float(from_top), v, 1.2)
        tw.tween_method(_set_mat_sat_bottom, float(from_bottom), v, 1.2)

func _set_mat_sat_top(v: float) -> void:
        if _bg_mat_top != null:
                _bg_mat_top.set_shader_parameter("saturation", v)

func _set_mat_sat_bottom(v: float) -> void:
        if _bg_mat_bottom != null:
                _bg_mat_bottom.set_shader_parameter("saturation", v)

## 结局卡（终章收束）：挂覆盖层，选完后交还时间轴继续走 fade_out / end。
func _on_request_ending() -> void:
        _dialogue_box.hide_box()
        _hide_portraits()
        var card := EndingCardScript.new()
        _overlay_layer.add_child(card)
        card.finished.connect(_on_ending_finished.bind(card))

func _on_ending_finished(card) -> void:
        card.queue_free()
        _dialogue_box.show_box()
        DialogueManager.resume()

func _on_request_bgm(id: String) -> void:
        AudioManager.play_bgm(id)

func _on_request_sfx(id: String) -> void:
        AudioManager.play_sfx(id)

func _on_request_transition(kind: String) -> void:
        match kind:
                "reveal":
                        _tween_peel(1.2, 1.4)
                "cover":
                        _tween_peel(0.0, 1.4)
                "fade_out":
                        _tween_fade(1.0, 0.6)
                "fade_in":
                        _tween_fade(0.0, 0.6)
                _:
                        push_warning("Main: 未知转场「%s」" % kind)

func _tween_peel(to: float, dur: float) -> void:
        var from := float(_peel_mat.get_shader_parameter("progress"))
        var tw := create_tween()
        tw.tween_method(_set_peel_progress, from, to, dur)

func _set_peel_progress(v: float) -> void:
        _peel_mat.set_shader_parameter("progress", v)

func _tween_fade(to: float, dur: float) -> void:
        var tw := create_tween()
        tw.tween_property(_fx_fade, "color:a", to, dur)

func _on_log_collected(id: String, _text: String) -> void:
        _log_toast.text = "「对话日志 · %s」已收录（终章拼装素材 +1）" % id
        _log_toast.visible = true
        if _log_tween != null and _log_tween.is_valid():
                _log_tween.kill()
        _log_toast.modulate.a = 1.0
        # 盖章式入场：从 1.5 倍缩到原位，带一点回弹
        _log_toast.scale = Vector2(1.5, 1.5)
        _log_toast.rotation_degrees = -5.0
        _log_tween = create_tween()
        _log_tween.set_parallel(true)
        _log_tween.tween_property(_log_toast, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        _log_tween.tween_property(_log_toast, "rotation_degrees", 0.0, 0.24)
        _log_tween.chain().tween_interval(1.7)
        _log_tween.chain().tween_property(_log_toast, "modulate:a", 0.0, 0.6)
        _log_tween.chain().tween_callback(func(): _log_toast.visible = false)

# ---------- 微机关 ----------

func _on_request_micro(id: String) -> void:
        _dialogue_box.hide_box()
        _hide_portraits()
        var m := _make_micro(id)
        if m == null:
                DialogueManager.resume()
                return
        _micro_layer.add_child(m)
        m.finished.connect(_on_micro_finished.bind(m))

func _make_micro(id: String) -> Control:
        match id:
                "umbrella":
                        return MicroUmbrella.new()
                "feed_cat":
                        return MicroFeedCat.new()
                "sort_letters":
                        return MicroSortLetters.new()
                "well_melon":
                        return MicroWellMelon.new()
                "cut_melon":
                        return MicroCutMelon.new()
                "stamp_album":
                        return MicroStampAlbum.new()
                "cancel_stamp":
                        return MicroCancelStamp.new()
                "wash_bag":
                        return MicroWashBag.new()
                "splash_boots":
                        return MicroSplashBoots.new()
                "count_lights":
                        return MicroCountLights.new()
                "firefly_sign":
                        return MicroFireflySign.new()
                "stamp_rite":
                        return MicroStampRite.new()
                "polish_stamp":
                        return MicroPolishStamp.new()
                "polish_box":
                        return MicroPolishBox.new()
                "drop_letter":
                        return MicroDropLetter.new()
                "ink_bloom":
                        return MicroInkBloom.new()
                "listen_cicada":
                        return MicroListenCicada.new()
                "open_box":
                        return MicroOpenBox.new()
                "tear_calendar":
                        return MicroTearCalendar.new()
                "boots_bloom":
                        return MicroBootsBloom.new()
                "stick_stamps":
                        return MicroStickStamps.new()
        push_warning("Main: 未知机关「%s」，已跳过" % id)
        return null

func _on_micro_finished(m) -> void:
        m.queue_free()
        _dialogue_box.show_box()
        DialogueManager.resume()

# ---------- 读信 ----------

func _on_request_letter(id: String) -> void:
        _dialogue_box.hide_box()
        var path := "res://data/letters/%s.json" % id
        var letter := {}
        if FileAccess.file_exists(path):
                var f := FileAccess.open(path, FileAccess.READ)
                var data = JSON.parse_string(f.get_as_text())
                if typeof(data) == TYPE_DICTIONARY:
                        letter = data
        else:
                push_warning("Main: 缺少信件数据 %s" % path)
        var lr := LetterReaderScript.new()
        _overlay_layer.add_child(lr)
        lr.open(letter)
        lr.letter_finished.connect(_on_letter_finished.bind(lr))

func _on_letter_finished(lr) -> void:
        lr.queue_free()
        _dialogue_box.show_box()
        DialogueManager.resume()

# ---------- 日子开始 / 结束 ----------

func _begin_day() -> void:
        _next_day_started = false
        _day_done = false
        GameState.set_day(GameState.current_day)
        _apply_saturation()
        _on_request_particles("none")
        _dialogue_box.hide_box()
        # 跨日状态清零：上一日的时段染色（evening / dusk）不许带进新的一天
        if _bg_mat_top != null:
                _bg_mat_top.set_shader_parameter("tint", Color(1, 1, 1))
        if _bg_mat_bottom != null:
                _bg_mat_bottom.set_shader_parameter("tint", Color(1, 1, 1))
        # 开场（v0.11 重做）：奶油纸面全覆盖 → 解析当日剧本 →「第 X 天」扉页
        # → 扉页淡出、纸面剥开 → 日期角标浮现。像翻开日记新的一页。
        _peel_mat.set_shader_parameter("progress", 0.0)
        _day_chip.visible = false
        var tw := create_tween()
        tw.tween_interval(0.3)
        tw.tween_callback(_start_dialogue)
        tw.tween_callback(_show_date_card.bind(GameState.current_day))
        tw.tween_interval(1.5)          # 扉页淡入 0.4 + 端详 1.1
        tw.tween_callback(_hide_date_card)
        tw.tween_method(_set_peel_progress, 0.0, 1.2, 1.6)
        tw.tween_callback(_show_day_chip)

## 日记扉页：奶油纸面 + 日期，跨日 / 冷开场统一使用
func _show_date_card(day: int) -> void:
        for c in _date_card.get_children():
                c.queue_free()
        var paper := ColorRect.new()
        paper.color = Color(1.0, 0.957, 0.878)
        paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _date_card.add_child(paper)

        var vb := VBoxContainer.new()
        vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
        vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
        vb.grow_vertical = Control.GROW_DIRECTION_BOTH
        vb.add_theme_constant_override("separation", 7)
        vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _date_card.add_child(vb)

        var bold: FontFile = load(FONT_BOLD)
        var serif: FontFile = load(FONT_SERIF)
        var reg: FontFile = load(FONT_REG)

        var day_label := Label.new()
        day_label.text = "第 %d 天" % day
        day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        if bold != null:
                day_label.add_theme_font_override("font", bold)
        day_label.add_theme_font_size_override("font_size", 26)
        day_label.add_theme_color_override("font_color", Color(0.24, 0.2, 0.16))
        vb.add_child(day_label)

        var date_text := DialogueManager.day_date_text
        if date_text == "":
                date_text = GameState.day_name(day)
        var date_label := Label.new()
        date_label.text = date_text
        date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        if serif != null:
                date_label.add_theme_font_override("font", serif)
        date_label.add_theme_font_size_override("font_size", 14)
        date_label.add_theme_color_override("font_color", Color(0.45, 0.38, 0.30))
        vb.add_child(date_label)

        # 蜜糖短横线（居中的信纸分隔线）
        var line_wrap := HBoxContainer.new()
        line_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
        line_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
        vb.add_child(line_wrap)
        var rule := ColorRect.new()
        rule.color = Color(0.969, 0.698, 0.404, 0.65)
        rule.custom_minimum_size = Vector2(110, 1)
        line_wrap.add_child(rule)

        var w_head := _weather_head()
        var w_label := Label.new()
        w_label.text = w_head
        w_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        if reg != null:
                w_label.add_theme_font_override("font", reg)
        w_label.add_theme_font_size_override("font_size", 12)
        w_label.add_theme_color_override("font_color", Color(0.55, 0.47, 0.38))
        vb.add_child(w_label)

        _date_card.modulate.a = 0.0
        _date_card.visible = true
        var tw := create_tween()
        tw.tween_property(_date_card, "modulate:a", 1.0, 0.4)

func _hide_date_card() -> void:
        var out := create_tween()
        out.tween_property(_date_card, "modulate:a", 0.0, 0.5)
        out.tween_callback(_reset_date_card)

func _reset_date_card() -> void:
        _date_card.visible = false
        _date_card.modulate.a = 1.0

func _weather_head() -> String:
        var w := DialogueManager.day_weather
        var cut := w.find(" ·")
        if cut >= 0:
                w = w.substr(0, cut)
        return w

func _show_day_chip() -> void:
        var date_text := DialogueManager.day_date_text
        if date_text == "":
                date_text = GameState.day_name(GameState.current_day)
        _day_chip.text = "第 %d 天 · %s · %s" % [GameState.current_day, date_text, _weather_head()]
        _day_chip.modulate.a = 0.0
        _day_chip.visible = true
        var tw := create_tween()
        tw.tween_property(_day_chip, "modulate:a", 1.0, 0.6)

func _start_dialogue() -> void:
        if not DialogueManager.start_day(GameState.current_day):
                push_warning("Main: Day %d 剧本缺失，返回标题" % GameState.current_day)
                get_tree().change_scene_to_file("res://scenes/Title.tscn")

func _apply_saturation() -> void:
        # 空值保护：shader 加载失败时也不许在这里中断 _ready（否则 _begin_day
        # 不会执行，游戏变成黑屏且点不动）。
        if _bg_mat_top != null:
                _bg_mat_top.set_shader_parameter("saturation", GameState.saturation)
        if _bg_mat_bottom != null:
                _bg_mat_bottom.set_shader_parameter("saturation", GameState.saturation)

func _on_timeline_finished() -> void:
        _on_day_ended()

func _on_day_ended() -> void:
        if _day_done:
                return
        _day_done = true
        _dialogue_box.hide_box()
        _hide_portraits()
        _on_request_particles("none")
        AudioManager.stop_bgm()
        var cal := CalendarSaveScript.new()
        _overlay_layer.add_child(cal)
        var date_text: String = DialogueManager.day_date_text
        if date_text == "":
                date_text = "%s · 第 %d 日" % [GameState.day_name(GameState.current_day), GameState.current_day]
        cal.setup(GameState.current_day, date_text, DialogueManager.day_weather)
        cal.save_done.connect(_on_save_done.bind(cal))

func _on_save_done(saved: bool, cal) -> void:
        cal.queue_free()
        var finished_day := GameState.current_day
        if saved:
                # 撕下的这一页已经装进邮包：存档推进到次日，
                # 「继续旅程」从新的一天开始，不再重玩刚通关的日子。
                # 第 16 日（终章）通关后停在 16：「继续旅程」= 重温终章与三结局。
                GameState.current_day = mini(finished_day + 1, 16)
                GameState.save_game()
        var endcard := EndCardScript.new()
        endcard.has_next = GameState.current_day > finished_day
        _overlay_layer.add_child(endcard)
        endcard.setup(finished_day)
        endcard.next_day.connect(_on_next_day.bind(endcard))
        endcard.returned.connect(_on_return_title)

## 「睡去 · 迎来下一日」：收束卡淡出，直接翻开新的一页日记（不再回标题绕一圈）
func _on_next_day(card: Control) -> void:
        if _next_day_started:
                return
        _next_day_started = true
        AudioManager.play_sfx("paper", -6.0)
        var tw := create_tween()
        tw.tween_property(card, "modulate:a", 0.0, 0.45)
        tw.tween_callback(card.queue_free)
        tw.tween_callback(_begin_day)

func _on_return_title() -> void:
        get_tree().change_scene_to_file("res://scenes/Title.tscn")

# ---------- 暂停 ----------

func _unhandled_input(event: InputEvent) -> void:
        if not event.is_action_pressed("ui_cancel"):
                return
        if DialogueManager.input_locked:
                return
        if _pause_menu != null and is_instance_valid(_pause_menu):
                return  # 暂停菜单自己处理 Esc
        # 机关 / 覆盖层活动时不弹暂停
        if _micro_layer.get_child_count() > 0:
                return
        if _overlay_layer.get_child_count() > 0:
                return
        if not DialogueManager.active:
                return
        _pause_menu = PauseMenuScript.new()
        _overlay_layer.add_child(_pause_menu)
        DialogueManager.input_locked = true
        _pause_menu.closed.connect(_on_pause_closed)

func _on_pause_closed() -> void:
        DialogueManager.input_locked = false
        if _pause_menu != null and is_instance_valid(_pause_menu):
                _pause_menu = null
