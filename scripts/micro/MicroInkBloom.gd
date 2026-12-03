extends Control
## 微机关 15：晕开的字（Day 8 · 吹干信纸）
## 「窗缝里飘进来一滴雨，正落在信纸上。『想』字的三点水洇开了。」
## 玩法：雨滴落下把「想」字泡开 → 按住信纸轻轻哈气，把三处水痕吹干
## → 字迹回来了大半，但主晕痕留成一朵小小的花——「晕开的部分，就当是说不出口的部分」。
## 全程无失败；手感 = 慢慢地、轻轻地。全程序化绘制，无美术依赖。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

const PAPER_RECT := Rect2(180, 54, 300, 216)
const CHAR_BASELINE := Vector2(338, 162)      # 「想」字基线（serif 40px）
const DROP_LAND := Vector2(352, 144)          # 雨滴落点（盖住三点水）
const DROP_START_Y := -12.0

## 三处水痕：主痕盖住「想」，另两处是纸角溅上的小水点
const BLOOMS := [
        { "pos": Vector2(352, 144), "r": 26.0 },
        { "pos": Vector2(438, 242), "r": 14.0 },
        { "pos": Vector2(206, 78), "r": 10.0 },
]

const INK := Color(0.23, 0.29, 0.36)
const PAPER_A := Color(1.0, 0.957, 0.878)
const PAPER_B := Color(0.975, 0.93, 0.845)
const PAPER_EDGE := Color(0.55, 0.47, 0.36)
const GRID_BLUE := Color(0.62, 0.72, 0.82, 0.30)
const FOLD := Color(0.52, 0.44, 0.33, 0.35)
const WATER := Color(0.52, 0.63, 0.75)
const WATER_EDGE := Color(0.30, 0.42, 0.54)
const FLOWER := Color(0.33, 0.47, 0.60)
const BREATH := Color(1.0, 0.98, 0.94)
const RAIN_LINE := Color(0.72, 0.78, 0.85, 0.5)

var _phase := 0            # 0 雨滴演出 / 1 吹干 / 2 定格 / 3 淡出
var _t := 0.0
var _drop_y := DROP_START_Y
var _bloom_grow := 0.0     # 主晕痕扩散（落地后 0→1）
var _dry := [0.0, 0.0, 0.0]
var _dragging := false
var _mouse := Vector2.ZERO
var _trail: Array = []     # [{pos: Vector2, life: float}]
var _done_t := 0.0
var _stamp_a := 0.0
var _drip_t := 0.0
var _hint: Label
var _prog: Label
var _scene: SceneDraw

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.08, 0.09, 0.11, 0.58)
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
        _hint.text = ""
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.88, 0.82, 0.72), -30)
        _prog.text = "一张被雨溅到的信"
        add_child(_prog)

        # 入场：信纸轻轻浮起
        _scene.modulate.a = 0.0
        var tw := create_tween()
        tw.tween_property(_scene, "modulate:a", 1.0, 0.35)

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
        if _phase == 0:
                # 雨滴坠落（加速），落到「想」字上
                var k := clampf(_t / 0.9, 0.0, 1.0)
                _drop_y = lerpf(DROP_START_Y, DROP_LAND.y, k * k)
                if _t >= 0.9:
                        _phase = 1
                        AudioManager.play_sfx("plop", -4.0)
                        var tw := create_tween()
                        tw.tween_property(self, "_bloom_grow", 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
                        _hint.text = "按住信纸，轻轻地哈气——把晕开的水痕吹干"
        elif _phase == 1:
                _step_trail(delta)
                if _dragging:
                        _blow_at(_mouse, delta)
                _drip_t += delta
                _prog.text = "水痕 %d%%" % int((_dry[0] + _dry[1] + _dry[2]) / 3.0 * 100.0)
                if _dry[0] >= 1.0 and _dry[1] >= 1.0 and _dry[2] >= 1.0:
                        _phase = 2
                        _done_t = 0.0
                        AudioManager.play_sfx("chime", -6.0)
                        _hint.text = "晕开的花留下了。收信的人，看得懂。"
                        _prog.text = "吹干完成"
        elif _phase == 2:
                _step_trail(delta)
                _done_t += delta
                _stamp_a = clampf((_done_t - 0.3) / 0.8, 0.0, 1.0)
                if _done_t > 1.9:
                        _phase = 3
                        var tw2 := create_tween()
                        tw2.tween_property(self, "modulate:a", 0.0, 0.5)
                        tw2.tween_callback(_emit_finished)
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if _phase != 1:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                _dragging = event.pressed
                if event.pressed:
                        _mouse = event.position
                        _trail.append({ "pos": Vector2(event.position), "life": 0.55 })
        elif event is InputEventMouseMotion and _dragging:
                _mouse = event.position
                var last: Vector2 = _trail[-1]["pos"] if _trail.size() > 0 else _mouse
                if Vector2(last).distance_to(event.position) > 5.0:
                        _trail.append({ "pos": Vector2(event.position), "life": 0.55 })
                        if _trail.size() > 48:
                                _trail.pop_front()

func _step_trail(delta: float) -> void:
        for tr in _trail:
                tr["life"] = float(tr["life"]) - delta
        _trail = _trail.filter(func(tr): return float(tr["life"]) > 0.0)

func _blow_at(at: Vector2, delta: float) -> void:
        for i in BLOOMS.size():
                if _dry[i] >= 1.0:
                        continue
                var b: Dictionary = BLOOMS[i]
                var bp: Vector2 = b["pos"]
                var br: float = b["r"]
                if Vector2(bp).distance_to(at) < br * 2.3:
                        _dry[i] = minf(_dry[i] + delta * 0.5, 1.0)

func _emit_finished() -> void:
        finished.emit()

## 「想」字当前浓度：被泡开 → 吹干过程中慢慢回来
func char_alpha() -> float:
        var wash: float = _bloom_grow * (1.0 - float(_dry[0]))
        return 0.9 - 0.56 * wash

func water_alpha(i: int) -> float:
        var grow: float = _bloom_grow if i == 0 else 1.0
        return (1.0 - float(_dry[i])) * 0.5 * grow

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control
        var _seed := 3.7

        func _draw() -> void:
                if game == null:
                        return
                var phase: int = game._phase
                _draw_paper()
                _draw_body_text()
                # 雨滴（演出期）
                if phase == 0:
                        draw_line(Vector2(350, game._drop_y - 10.0), Vector2(352, game._drop_y), Color(0.78, 0.85, 0.92, 0.8), 2.0)
                        draw_circle(Vector2(352, game._drop_y + 2.0), 2.0, Color(0.85, 0.9, 0.95, 0.7))
                # 落地涟漪
                if game._bloom_grow > 0.0 and game._bloom_grow < 1.0:
                        var rr: float = 6.0 + 42.0 * float(game._bloom_grow)
                        draw_arc(Vector2(352, 148), rr, 0, TAU, 30, Color(0.7, 0.8, 0.88, 0.5 * (1.0 - float(game._bloom_grow))), 1.4)
                # 「想」字（被水泡开时带一圈假模糊）
                _draw_main_char()
                # 水痕 + 晕花
                for i in 3:
                        _draw_bloom(i)
                # 信纸下方的小水珠（主痕未干时）
                if phase == 1 and float(game._dry[0]) < 1.0:
                        _draw_drip()
                # 气流（哈气）
                _draw_breath()
                # 完成邮戳
                if float(game._stamp_a) > 0.01:
                        _draw_stamp()

        func _draw_paper() -> void:
                var pr: Rect2 = game.PAPER_RECT
                # 纸底 + 微渐变
                draw_rect(pr, game.PAPER_B, true)
                draw_rect(Rect2(pr.position, Vector2(pr.size.x, pr.size.y * 0.45)), game.PAPER_A, true)
                # 竖格线
                for c in 8:
                        var gx: float = pr.position.x + 22.0 + float(c) * 32.0
                        draw_line(Vector2(gx, pr.position.y + 14.0), Vector2(gx, pr.position.y + pr.size.y - 12.0), game.GRID_BLUE, 1.0)
                # 横向折痕
                draw_line(Vector2(pr.position.x, pr.position.y + 72.0), Vector2(pr.position.x + pr.size.x, pr.position.y + 72.0), game.FOLD, 1.0)
                draw_line(Vector2(pr.position.x, pr.position.y + 168.0), Vector2(pr.position.x + pr.size.x, pr.position.y + 168.0), game.FOLD, 1.0)
                # 描边
                draw_rect(pr, game.PAPER_EDGE, false, 1.6)
                # 纸影
                draw_line(Vector2(pr.position.x + 2.0, pr.position.y + pr.size.y + 2.0), Vector2(pr.position.x + pr.size.x, pr.position.y + pr.size.y + 2.0), Color(0, 0, 0, 0.18), 3.0)

        func _draw_body_text() -> void:
                var f: FontFile = load(game.FONT_SERIF)
                if f == null:
                        return
                var pr: Rect2 = game.PAPER_RECT
                var ink_a := Color(game.INK.r, game.INK.g, game.INK.b, 0.78)
                var ink_b := Color(game.INK.r, game.INK.g, game.INK.b, 0.62)
                draw_string(f, Vector2(pr.position.x + 20.0, pr.position.y + 34.0), "十年后的爸爸妈妈：", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_a)
                draw_string(f, Vector2(pr.position.x + 20.0, pr.position.y + 190.0), "今天下了小雨。雨点溅到了信纸——", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_b)

        func _draw_main_char() -> void:
                var f: FontFile = load(game.FONT_SERIF)
                if f == null:
                        return
                var a: float = game.char_alpha()
                var wash: float = float(game._bloom_grow) * (1.0 - float(game._dry[0]))
                var base: Vector2 = game.CHAR_BASELINE
                # 泡开时：三份错位低透明度叠出「模糊」
                if wash > 0.02:
                        var fa: float = 0.14 * wash
                        draw_string(f, base + Vector2(2.0, 1.0), "想", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(game.INK.r, game.INK.g, game.INK.b, fa))
                        draw_string(f, base + Vector2(-2.0, 0.0), "想", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(game.INK.r, game.INK.g, game.INK.b, fa))
                        draw_string(f, base + Vector2(0.0, -2.0), "想", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(game.INK.r, game.INK.g, game.INK.b, fa))
                draw_string(f, base, "想", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(game.INK.r, game.INK.g, game.INK.b, a))

        func _draw_bloom(i: int) -> void:
                var b: Dictionary = game.BLOOMS[i]
                var bp: Vector2 = b["pos"]
                var r0: float = b["r"]
                var a: float = game.water_alpha(i)
                var dry: float = float(game._dry[i])
                if a < 0.01 and dry <= 0.0:
                        return
                var grow: float = float(game._bloom_grow) if i == 0 else 1.0
                var r: float = r0 * (0.4 + 0.6 * grow) * (1.0 - 0.12 * dry)
                # 不规则水痕（顶点半径扰动）
                var pts := PackedVector2Array()
                for s in 16:
                        var ang: float = TAU * float(s) / 16.0
                        var wob: float = 1.0 + 0.16 * sin(ang * 3.0 + game._seed + float(i) * 1.7 + game._t * 0.6)
                        pts.append(Vector2(bp) + Vector2(cos(ang), sin(ang)) * r * wob)
                if a > 0.01:
                        draw_colored_polygon(pts, Color(game.WATER.r, game.WATER.g, game.WATER.b, a))
                        draw_polyline(_close_pts(pts), Color(game.WATER_EDGE.r, game.WATER_EDGE.g, game.WATER_EDGE.b, a * 0.8), 1.4, true)
                        draw_circle(Vector2(bp) + Vector2(-r * 0.25, -r * 0.3), r * 0.22, Color(1, 1, 1, a * 0.5))
                # 干透后留下的晕花（五瓣）
                if dry > 0.02:
                        var fl_a: float = 0.10 + 0.14 * dry
                        for p in 5:
                                var ang2: float = TAU * float(p) / 5.0 + 0.35
                                var pet_c: Vector2 = Vector2(bp) + Vector2(cos(ang2), sin(ang2)) * r0 * 0.42
                                var pet := PackedVector2Array()
                                for s2 in 10:
                                        var ang3: float = TAU * float(s2) / 10.0
                                        pet.append(pet_c + Vector2(cos(ang3), sin(ang3)) * r0 * 0.30 * (1.0 + 0.2 * sin(ang3 * 2.0)))
                                draw_colored_polygon(pet, Color(game.FLOWER.r, game.FLOWER.g, game.FLOWER.b, fl_a * dry))
                        draw_circle(Vector2(bp), r0 * 0.16, Color(game.FLOWER.r, game.FLOWER.g, game.FLOWER.b, (0.16 + 0.2 * dry) * dry))
                        # 花瓣尖的小墨点（晕出去的墨）
                        for p2 in 5:
                                var ang4: float = TAU * float(p2) / 5.0 + 0.35 + 0.28
                                var dot: Vector2 = Vector2(bp) + Vector2(cos(ang4), sin(ang4)) * r0 * 0.78
                                draw_circle(dot, 1.4, Color(game.FLOWER.r, game.FLOWER.g, game.FLOWER.b, 0.35 * dry))

        func _draw_drip() -> void:
                # 主痕未干时：一颗小水珠从主痕下沿慢慢滑下来
                var cyc: float = fmod(float(game._drip_t), 1.4) / 1.4
                var start: Vector2 = Vector2(352, 158)
                var pos := start + Vector2(0.0, cyc * 26.0)
                var da: float = 0.55 * (1.0 - cyc)
                draw_circle(pos, 1.6 + 1.0 * cyc, Color(game.WATER.r, game.WATER.g, game.WATER.b, da))
                draw_line(start, start + Vector2(0.0, cyc * 12.0), Color(game.WATER.r, game.WATER.g, game.WATER.b, da * 0.5), 1.0)

        func _draw_breath() -> void:
                var trail: Array = game._trail
                for idx in trail.size():
                        var tr: Dictionary = trail[idx]
                        var p: Vector2 = tr["pos"]
                        var life: float = tr["life"]
                        var a: float = clampf(life / 0.55, 0.0, 1.0)
                        if idx > 0:
                                var prev: Vector2 = trail[idx - 1]["pos"]
                                var d := p - prev
                                if d.length() > 1.0:
                                        var n := Vector2(-d.y, d.x).normalized()
                                        # 三条并行细线，像一缕哈出的气
                                        for w in [-3.0, 0.0, 3.0]:
                                                draw_line(prev + n * w, p + n * w, Color(game.BREATH.r, game.BREATH.g, game.BREATH.b, 0.38 * a), 1.6)
                        # 头部的小雾圈
                        if idx == trail.size() - 1:
                                draw_circle(p, 7.0, Color(game.BREATH.r, game.BREATH.g, game.BREATH.b, 0.10 * a))
                                draw_circle(p, 13.0, Color(game.BREATH.r, game.BREATH.g, game.BREATH.b, 0.05 * a))

        func _draw_stamp() -> void:
                var a: float = float(game._stamp_a)
                var c := Vector2(442, 238)
                draw_set_transform(c, deg_to_rad(-9.0), Vector2.ONE)
                draw_arc(Vector2.ZERO, 15.0, 0, TAU, 26, Color(0.85, 0.45, 0.28, 0.65 * a), 1.8)
                draw_arc(Vector2.ZERO, 11.0, 0, TAU, 24, Color(0.85, 0.45, 0.28, 0.5 * a), 1.2)
                var f: FontFile = load(game.FONT_REG)
                if f != null:
                        draw_string(f, Vector2(-12, 3.0), "夏末", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.85, 0.45, 0.28, 0.75 * a))
                        draw_string(f, Vector2(-12, 11.0), "邮政", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.85, 0.45, 0.28, 0.75 * a))
                draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

        func _close_pts(pts: PackedVector2Array) -> PackedVector2Array:
                var out := pts.duplicate()
                out.append(pts[0])
                return out
