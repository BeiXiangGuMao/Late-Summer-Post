extends Control
## 微机关舞台基类（v0.10）：所有微机关共同的水彩舞台。
##
## 之前每个机关各自糊一块 55% 死黑 ColorRect 当背景，画面被压成「深夜说明书」，
## 程序化图形浮在黑幕上——不唯美也不沉浸。现在由基类统一提供：
##   1. 暖褐薄纱（代替死黑）：场景透出来，世界还在身后继续；
##   2. 径向暗角：视线自然聚到舞台中央；
##   3. 环境浮尘：缓慢漂移的暖色微粒，画面永远是「活的」；
##   4. _apply_readable()：提示文字加墨色描边 + 柔影，任何背景下都读得清；
##   5. finish_sparkle()：完成时刻的柔光星屑（各机关在收束点自行调用）。
##
## 子类约定：_ready() 第一行调用 super._ready()（舞台先铺，机关内容后叠）；
## 如需调整压暗强度，在 super._ready() 之前给 stage_dim / stage_warm 赋值。

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

## 舞台参数（子类可在 super._ready() 前覆盖）
var stage_dim := 0.34            # 暖褐薄纱浓度（旧版死黑是 0.5+）
var stage_warm := Color(0.16, 0.10, 0.05)   # 纱的颜色：暖褐，不抢戏

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP
        _build_stage()

# ---------- 舞台 ----------

func _build_stage() -> void:
        # 1) 暖褐薄纱：世界还在身后，只是退到了远处
        var wash := ColorRect.new()
        wash.color = Color(stage_warm.r, stage_warm.g, stage_warm.b, stage_dim)
        wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(wash)

        # 2) 径向暗角：中央透亮，四角渐深（水彩纸压在桌上的感觉）
        var vig := TextureRect.new()
        var grad := Gradient.new()
        grad.offsets = PackedFloat32Array([0.35, 0.72, 1.0])
        grad.colors = PackedColorArray([
                Color(0.07, 0.05, 0.03, 0.0),
                Color(0.07, 0.05, 0.03, 0.16),
                Color(0.07, 0.05, 0.03, 0.42),
        ])
        var gt := GradientTexture2D.new()
        gt.gradient = grad
        gt.fill = GradientTexture2D.FILL_RADIAL
        gt.fill_from = Vector2(0.5, 0.46)
        gt.fill_to = Vector2(0.5, 1.05)
        gt.width = 320
        gt.height = 180
        vig.texture = gt
        vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        vig.stretch_mode = TextureRect.STRETCH_SCALE
        vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(vig)

        # 3) 环境浮尘：极缓慢的暖色微粒（少量，够呼吸就好）
        var motes := CPUParticles2D.new()
        motes.position = Vector2(320, 180)
        motes.amount = 14
        motes.lifetime = 11.0
        motes.preprocess = 9.0
        motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
        motes.emission_rect_extents = Vector2(320, 170)
        motes.direction = Vector2(0.1, -1)
        motes.spread = 14.0
        motes.gravity = Vector2(0.4, -1.5)
        motes.initial_velocity_min = 2.0
        motes.initial_velocity_max = 6.0
        motes.scale_amount_min = 1.0
        motes.scale_amount_max = 2.0
        motes.color = Color(1.0, 0.92, 0.72, 0.16)
        add_child(motes)

# ---------- 可读性：提示文字描边 ----------

## 给任意 Label 加墨色描边 + 柔影：水彩亮底、暗底都读得清。
func _apply_readable(l: Label, outline := 4) -> void:
        l.add_theme_color_override("font_outline_color", Color(0.16, 0.11, 0.06, 0.85))
        l.add_theme_constant_override("outline_size", outline)
        l.add_theme_color_override("font_shadow_color", Color(0.10, 0.06, 0.03, 0.45))
        l.add_theme_constant_override("shadow_offset_y", 1)

# ---------- 完成时刻：柔光星屑 ----------

## 在某处绽放一小撮上飘的暖色星屑（机关完成 / 关键瞬间调用）。
func finish_sparkle(center: Vector2, col := Color(1.0, 0.9, 0.62)) -> void:
        var sp := CPUParticles2D.new()
        sp.position = center
        sp.amount = 26
        sp.lifetime = 1.5
        sp.one_shot = true
        sp.explosiveness = 0.92
        sp.direction = Vector2(0, -1)
        sp.spread = 55.0
        sp.gravity = Vector2(0, -26)
        sp.initial_velocity_min = 34.0
        sp.initial_velocity_max = 92.0
        sp.scale_amount_min = 1.4
        sp.scale_amount_max = 3.0
        var g := Gradient.new()
        g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
        g.colors = PackedColorArray([
                Color(col.r, col.g, col.b, 0.95),
                Color(col.r, col.g, col.b, 0.55),
                Color(col.r, col.g, col.b, 0.0),
        ])
        sp.color_ramp = g
        add_child(sp)
        sp.emitting = true
        # 粒子放完即回收
        var tw := create_tween()
        tw.tween_interval(2.0)
        tw.tween_callback(sp.queue_free)
