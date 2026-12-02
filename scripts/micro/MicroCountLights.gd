extends Control
## 微机关 10：数萤火虫（Day 5 · 萤火虫之夜）
## 「然后是第二盏，第十盏，第一百盏。」
## 玩法：草丛里的光点一盏一盏点过去——每点亮一盏，阿萤会小声数一句。
## 无失败，纯收集手感（邮票本的同型变奏）。点满十盏收工。
## 全程序化绘制。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const GLOW := Color(1.0, 0.92, 0.55)

## 十盏：位置 + 阿萤的碎碎念（最后一盏按亮度「进位」为一百盏）
const LIGHTS := [
        { "pos": Vector2(96, 196), "quote": "第一盏！在狗尾巴草上面。" },
        { "pos": Vector2(186, 132), "quote": "第二盏。它比第一盏胆小，躲得远。" },
        { "pos": Vector2(282, 214), "quote": "第三盏，落在蒲公英上。借宿的。" },
        { "pos": Vector2(352, 96), "quote": "第四盏在飞——不对，停住了。它在找队伍。" },
        { "pos": Vector2(238, 246), "quote": "第五盏……等等，我数到哪儿了？四……五！对，五。" },
        { "pos": Vector2(430, 176), "quote": "第六盏最亮，像一颗随身的小太阳。" },
        { "pos": Vector2(516, 120), "quote": "第七盏，和石头缝里的朋友换班了。" },
        { "pos": Vector2(318, 160), "quote": "第八盏落在草尖上。草尖说它很荣幸。" },
        { "pos": Vector2(146, 86), "quote": "第九盏有点远，我踮脚了。" },
        { "pos": Vector2(474, 240), "quote": "第十盏！……按亮度算，是第一百盏。就当一百盏吧。" },
]

const GRASS_DARK := Color(0.10, 0.13, 0.10)
const GRASS_MID := Color(0.16, 0.20, 0.15)

var _lit: Array = []
var _lit_t: Array = []
var _count := 0
var _finishing := false
var _t := 0.0
var _scene: SceneDraw
var _hint: Label
var _prog: Label

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.03, 0.04, 0.06, 0.55)
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(dim)

        _scene = SceneDraw.new()
        _scene.game = self
        _scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_scene)

        for i in LIGHTS.size():
                _lit.append(false)
                _lit_t.append(0.0)

        var reg: FontFile = load(FONT_REG)
        var bold: FontFile = load(FONT_BOLD)
        _hint = _make_label(bold, 14, Color(1.0, 0.957, 0.878), -58)
        _hint.text = "草丛里有一盏亮了。把它一盏一盏点过去"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "已数 1 / 10"
        add_child(_prog)

        var credit := Label.new()
        credit.text = "萤火虫 · 全宇宙最守时的邮递员（阿萤考据）"
        credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        credit.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        credit.offset_top = 8
        credit.offset_bottom = 26
        if reg != null:
                credit.add_theme_font_override("font", reg)
        credit.add_theme_font_size_override("font_size", 10)
        credit.add_theme_color_override("font_color", Color(0.85, 0.75, 0.62))
        credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(credit)

func _make_label(font: FontFile, size: int, col: Color, bottom: int) -> Label:
        var l := Label.new()
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        l.offset_top = bottom
        l.offset_bottom = bottom + 26
        if font != null:
                l.add_theme_font_override("font", font)
        l.add_theme_font_size_override("font_size", size)
        l.add_theme_color_override("font_color", col)
        l.mouse_filter = Control.MOUSE_FILTER_IGNORE
        return l

func _process(delta: float) -> void:
        _t += delta
        for i in _lit_t.size():
                if _lit[i] and _lit_t[i] < 1.0:
                        _lit_t[i] = minf(_lit_t[i] + delta * 3.0, 1.0)
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if _finishing:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
                for i in LIGHTS.size():
                    if _lit[i]:
                        continue
                    var pos: Vector2 = LIGHTS[i].get("pos")
                    if event.position.distance_to(pos) <= 26.0:
                            _light_up(i)
                            return

func _light_up(i: int) -> void:
        _lit[i] = true
        _count += 1
        AudioManager.play_sfx("chime", -12.0)
        _hint.text = String(LIGHTS[i].get("quote", ""))
        _prog.text = "已数 %d / 10" % _count
        if _count >= LIGHTS.size():
                _finishing = true
                _hint.text = "整个山坡，像被谁撒了一把低低的星星。"
                _prog.text = "一百盏（按亮度）"
                AudioManager.play_sfx("chime", -6.0)
                var tw := create_tween()
                tw.tween_interval(2.0)
                tw.tween_property(self, "modulate:a", 0.0, 0.55)
                tw.tween_callback(func(): finished.emit())

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control

        func _draw() -> void:
                if game == null:
                        return
                # 山坡草丛剪影（两层）
                var ridge := PackedVector2Array()
                for i in 16:
                        var x := 640.0 * float(i) / 15.0
                        var y := 150.0 + sin(float(i) * 1.3) * 26.0 + sin(float(i) * 0.6) * 14.0
                        ridge.append(Vector2(x, y))
                ridge.append(Vector2(640, 360))
                ridge.append(Vector2(0, 360))
                draw_colored_polygon(ridge, game.GRASS_MID)
                var ridge2 := PackedVector2Array()
                for i in 16:
                        var x := 640.0 * float(i) / 15.0
                        var y := 210.0 + sin(float(i) * 0.9 + 2.0) * 22.0
                        ridge2.append(Vector2(x, y))
                ridge2.append(Vector2(640, 360))
                ridge2.append(Vector2(0, 360))
                draw_colored_polygon(ridge2, game.GRASS_DARK)
                # 草叶
                for i in 14:
                        var gx := 30.0 + float(i) * 46.0
                        var gy := 258.0 + sin(float(i) * 2.1) * 14.0
                        var sway := sin(game._t * 1.4 + float(i)) * 2.5
                        draw_line(Vector2(gx, gy), Vector2(gx + sway, gy - 20.0), Color(0.20, 0.26, 0.19, 0.8), 1.6)
                        draw_line(Vector2(gx + sway, gy - 20.0), Vector2(gx + sway * 1.6 + 4.0, gy - 30.0), Color(0.20, 0.26, 0.19, 0.8), 1.2)

                # 萤火虫（未点亮的极微光 + 已点亮的光晕）
                for i in game.LIGHTS.size():
                        var pos: Vector2 = game.LIGHTS[i].get("pos")
                        var bob := sin(game._t * 1.8 + float(i) * 1.7) * 3.0
                        var p := pos + Vector2(0, bob)
                        if game._lit[i]:
                                var k: float = game._lit_t[i]
                                var pulse := 0.62 + 0.38 * sin(game._t * 2.4 + float(i) * 2.2)
                                # 光晕（点亮瞬间的展开动画）
                                var halo_r := lerpf(2.0, 13.0, k)
                                draw_circle(p, halo_r + 6.0, Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.10 * pulse * k))
                                draw_circle(p, halo_r, Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.30 * pulse * k))
                                draw_circle(p, 3.6, Color(1.0, 0.98, 0.82, (0.75 + 0.25 * pulse) * k))
                                # 光柱提示（点亮后的竖直微光）
                                draw_line(p, p + Vector2(0, -18.0 - pulse * 6.0), Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.22 * k), 1.4)
                        else:
                                # 未点亮：极微的呼吸微光，隐约可见
                                var faint := 0.10 + 0.07 * sin(game._t * 0.9 + float(i) * 3.1)
                                draw_circle(p, 2.2, Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, faint))
