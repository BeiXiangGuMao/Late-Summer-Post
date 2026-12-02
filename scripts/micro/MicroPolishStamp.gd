extends Control
## 微机关 13：擦亮老铜戳（Day 6 · 铁皮盒里的 1958）
## 「五八年建局，第一任局长传下来的。」
## 玩法：按住铜面画圈擦拭——锈一层层退去，「夏末邮政」与「一九五八」刻字浮现。
## 无失败，手感 = 打磨与显影；锈去三成 / 六成 / 九成时各有一句阿萤碎碎念。
## 全程序化绘制。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

const FACE_CENTER := Vector2(320, 168)
const FACE_R := 108.0
const NEED := 1500.0              # 擦拭总距离（px）

const COPPER := Color(0.72, 0.52, 0.32)
const COPPER_LIGHT := Color(0.82, 0.64, 0.42)
const COPPER_DARK := Color(0.55, 0.38, 0.22)
const RUST := Color(0.42, 0.26, 0.16, 0.9)
const ETCH := Color(0.30, 0.20, 0.12)
const HANDLE := Color(0.42, 0.30, 0.18)
const CLOTH := Color(0.88, 0.86, 0.80)

## 锈斑：位置（相对铜心）+ 半径
const RUST_PATCHES := [
        { "off": Vector2(-44, -38), "r": 34.0 },
        { "off": Vector2(48, -18), "r": 30.0 },
        { "off": Vector2(-18, 52), "r": 30.0 },
        { "off": Vector2(38, 54), "r": 24.0 },
]

var _progress := 0.0
var _polishing := false
var _cloth_pos := Vector2(320, 168)
var _trail := []                  # 抹布轨迹（渐隐）
var _milestone := 0
var _finishing := false
var _t := 0.0
var _scene: SceneDraw
var _hint: Label
var _prog: Label

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.08, 0.07, 0.06, 0.55)
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(dim)

        _scene = SceneDraw.new()
        _scene.game = self
        _scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_scene)

        var reg: FontFile = load(FONT_REG)
        var bold: FontFile = load(FONT_BOLD)
        _hint = _make_label(bold, 14, Color(1.0, 0.957, 0.878), -58)
        _hint.text = "按住铜面，一圈一圈擦——锈下面有字"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "锈迹 100%"
        add_child(_prog)

        var credit := Label.new()
        credit.text = "老铜戳 · 睡在柜底六十七年"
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
        for tr in _trail:
                tr["life"] -= delta
        _trail = _trail.filter(func(tr): return float(tr["life"]) > 0.0)
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if _finishing:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                _polishing = event.pressed
                if event.pressed:
                        _cloth_pos = event.position
                        if _cloth_pos.distance_to(FACE_CENTER) > FACE_R + 26.0:
                                _hint.text = "擦铜面，不是擦桌子。手放进来。"
        elif event is InputEventMouseMotion and _polishing:
                var d: float = (event.position - _cloth_pos).length()
                if _cloth_pos.distance_to(FACE_CENTER) <= FACE_R + 18.0 and d > 0.5:
                        _progress = minf(_progress + d / NEED, 1.0)
                        _prog.text = "锈迹 %d%%" % int((1.0 - _progress) * 100.0)
                        _trail.append({ "pos": _cloth_pos, "life": 0.5 })
                        if int(_progress * 4.0) > _milestone:
                                _milestone = int(_progress * 4.0)
                                _on_milestone(_milestone)
                _cloth_pos = event.position

func _on_milestone(m: int) -> void:
        AudioManager.play_sfx("paper", -14.0)
        match m:
                1:
                        _hint.text = "锈退了一层。铜色出来了——是暖的。"
                2:
                        _hint.text = "「夏末邮政」四个字露出来了！刻得好深。"
                3:
                        _hint.text = "「一九五八」……阿萤：「比爷爷的年纪还大。」"
        if _progress >= 1.0:
                _finishing = true
                _hint.text = "擦亮了。它睡醒了。"
                _prog.text = "铜光 100%"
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
                var c: Vector2 = game.FACE_CENTER
                var r: float = game.FACE_R
                var prog: float = game._progress
                # 木桌面底
                draw_rect(Rect2(0, 60, 640, 240), Color(0.66, 0.5, 0.33), true)
                for i in 5:
                        draw_line(Vector2(0, 112.0 + float(i) * 36.0), Vector2(640, 106.0 + float(i) * 36.0), Color(0.6, 0.45, 0.28, 0.5), 1.4)
                # 戳柄（后景）
                draw_rect(Rect2(c.x - 10.0, c.y - r - 44.0, 20.0, 46.0), game.HANDLE, true)
                draw_circle(Vector2(c.x, c.y - r - 48.0), 13.0, game.HANDLE.lightened(0.1))
                # 铜面底盘（边缘环）
                draw_circle(c, r + 10.0, game.COPPER_DARK)
                draw_circle(c, r + 6.0, game.COPPER)
                # 铜面：基础 + 磨砂纹理（同心圈）
                draw_circle(c, r, game.COPPER)
                for i in 7:
                        var rr := (r - 14.0) * (1.0 - float(i) / 7.0)
                        draw_arc(c, rr, 0, TAU, 48, game.COPPER_DARK.lerp(game.COPPER_LIGHT, 0.5 + 0.5 * sin(float(i))), 1.0)
                # 高光（随擦拭进度增强，固定左上光向）
                var shine_a := 0.10 + 0.30 * prog
                draw_circle(c + Vector2(-34, -40), 40.0, Color(1.0, 0.95, 0.85, shine_a * 0.35))
                draw_circle(c + Vector2(-48, -54), 18.0, Color(1.0, 0.97, 0.9, shine_a * 0.5))
                # 锈斑（随全局进度按序消退）
                for i in game.RUST_PATCHES.size():
                        var rp: Dictionary = game.RUST_PATCHES[i]
                        var fade := clampf(prog * 4.2 - float(i) * 0.85, 0.0, 1.0)
                        var ra := (1.0 - fade) * 0.9
                        if ra > 0.01:
                                var off: Vector2 = rp.get("off")
                                var rr2: float = rp.get("r")
                                var pts := PackedVector2Array()
                                for s in 14:
                                        var a := TAU * float(s) / 14.0
                                        var wob := 1.0 + 0.22 * sin(a * 3.0 + float(i) * 2.1)
                                        pts.append(c + off + Vector2(cos(a), sin(a)) * rr2 * wob)
                                draw_colored_polygon(pts, Color(game.RUST.r, game.RUST.g, game.RUST.b, ra))
                                draw_circle(c + off + Vector2(6, 6), rr2 * 0.5, Color(game.RUST.r, game.RUST.g, game.RUST.b, ra * 0.7))
                # 刻字（显影：alpha 随进度）
                var serif: FontFile = load("res://assets/fonts/NotoSerifSC-Regular.ttf")
                var sans: FontFile = load("res://assets/fonts/NotoSansSC-Bold.ttf")
                var ta := clampf((prog - 0.25) / 0.5, 0.0, 1.0)
                if serif != null and ta > 0.02:
                        draw_string(serif, Vector2(c.x - 62, c.y - 26), "夏 末 邮 政", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(game.ETCH.r, game.ETCH.g, game.ETCH.b, ta * 0.85))
                if sans != null and ta > 0.02:
                        draw_string(sans, Vector2(c.x - 34, c.y + 34), "1 9 5 8", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(game.ETCH.r, game.ETCH.g, game.ETCH.b, ta * 0.9))
                draw_arc(c, 62.0, 0, TAU, 64, Color(game.ETCH.r, game.ETCH.g, game.ETCH.b, ta * 0.4), 1.6)
                # 中心小圆（戳芯）
                draw_arc(c, 16.0, 0, TAU, 28, Color(game.ETCH.r, game.ETCH.g, game.ETCH.b, ta * 0.7), 2.0)
                # 抹布 + 轨迹
                for tr in game._trail:
                        var la: float = clampf(float(tr["life"]) / 0.5, 0.0, 1.0)
                        draw_circle(tr["pos"], 9.0, Color(1.0, 0.97, 0.9, 0.10 * la))
                if game._polishing:
                        var cp: Vector2 = game._cloth_pos
                        draw_circle(cp, 13.0, game.CLOTH)
                        draw_circle(cp, 13.0, Color(0.6, 0.58, 0.52, 0.5), false, 1.2)
                        for i in 3:
                                var fa: float = TAU * float(i) / 3.0 + game._t * 2.0
                                draw_line(cp + Vector2(cos(fa), sin(fa)) * 6.0, cp + Vector2(cos(fa), sin(fa)) * 12.0, Color(0.7, 0.68, 0.62, 0.6), 1.2)
