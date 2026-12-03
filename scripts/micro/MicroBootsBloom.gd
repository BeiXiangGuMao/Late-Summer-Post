extends Control
## 微机关 20：雨靴开花（Day 12 · 雨靴开花）
## 「雨下了一整天。阿萤穿着黄雨靴从学校老路回来，一路踩了十一个水洼。」
## 玩法：点水洼，阿萤穿着黄雨靴跳过去，「啪嗒」——水花像花一样开出来，
## 涟漪一圈一圈，水洼里留下一朵小小的水做的花。十一个水洼，十一次开花。
## 全程无失败；手感 = 轻、脆、亮晶晶。雨靴黄 #FFD23F 永不褪色。
## 全程序化绘制，无美术依赖。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

## 布局（640×360）
const BOOTS_COL := Color(1.0, 0.824, 0.248)      # #FFD23F 雨靴黄（永不褪色）
const BOOTS_DARK := Color(0.82, 0.64, 0.14)
const COAT_COL := Color(0.969, 0.698, 0.404)     # 蜜糖 #F7B267
const COAT_DARK := Color(0.83, 0.57, 0.30)
const HAIR_COL := Color(0.28, 0.20, 0.14)
const TIE_COL := Color(1.0, 0.549, 0.259)        # 发绳 #FF8C42（永不褪色）
const SKIN_COL := Color(0.98, 0.87, 0.78)
const SKY_COL := Color(0.62, 0.66, 0.72)
const SKY_LOW := Color(0.68, 0.72, 0.76)
const HILL_COL := Color(0.55, 0.62, 0.55)
const ROAD_COL := Color(0.56, 0.52, 0.46)
const ROAD_DARK := Color(0.50, 0.46, 0.41)
const PUDDLE_COL := Color(0.55, 0.62, 0.70, 0.85)
const PUDDLE_LIGHT := Color(0.78, 0.84, 0.88, 0.55)
const RAIN_COL := Color(0.80, 0.85, 0.90, 0.30)
const INK := Color(0.23, 0.20, 0.16)

## 十一个水洼（x, y, w）——从家门口一路排到老路深处
const PUDDLES := [
        Vector3(206, 264, 36), Vector3(264, 246, 30), Vector3(320, 282, 44),
        Vector3(372, 238, 28), Vector3(408, 302, 50), Vector3(456, 258, 36),
        Vector3(492, 324, 46), Vector3(524, 240, 30), Vector3(558, 288, 42),
        Vector3(592, 320, 44), Vector3(358, 332, 52),
]

var _phase := 0            # 0 踩水洼 / 1 全部开完（定格）/ 2 淡出
var _t := 0.0
var _bloomed := {}         # 水洼序号 → 开花时刻（秒计，驱动涟漪）
var _droplets: Array = []  # [{pos, vel, life, col}] 水花
var _rain: Array = []      # [{x, y, spd, len}] 雨丝
var _char_pos := Vector2(96, 296)   # 阿萤（脚底锚点）
var _hop_from := Vector2.ZERO
var _hop_to := Vector2.ZERO
var _hop_t := 1.0
var _hopping := false
var _hop_target := -1
var _squash := 0.0         # 落地压扁（0→1 衰减）
var _hover := -1           # 鼠标悬停的水洼
var _hold_t := 0.0
var _chimed := false
var _hint: Label
var _prog: Label
var _scene: SceneDraw

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.05, 0.06, 0.08, 0.50)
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
        _hint.text = "点水洼——帮她把十一个水洼都踩开花"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.90, 0.84, 0.72), -30)
        _prog.text = "雨不大，但是密。老路开始积水了。"
        add_child(_prog)

        for i in 42:
                _rain.append({
                        "x": randf() * 680.0 - 20.0,
                        "y": randf() * 380.0,
                        "spd": 300.0 + 140.0 * randf(),
                        "len": 11.0 + 6.0 * randf(),
                })

        _scene.modulate.a = 0.0
        var tw := create_tween()
        tw.tween_property(_scene, "modulate:a", 1.0, 0.4)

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
        _step_rain(delta)
        _step_droplets(delta)
        _squash = maxf(0.0, _squash - delta * 6.0)
        # 跳跃插值（含抛物线在 _char_pos 里）
        if _hopping:
                _hop_t = minf(_hop_t + delta / 0.55, 1.0)
                _char_pos = _hop_from.lerp(_hop_to, _hop_t)
                _char_pos.y -= 38.0 * sin(PI * _hop_t)
                if _hop_t >= 1.0:
                        _hopping = false
                        _on_land()
        if _phase == 1:
                _hold_t += delta
                if _hold_t >= 0.4 and not _chimed:
                        AudioManager.play_sfx("chime", -8.0)
                        _chimed = true
                if _hold_t > 3.0:
                        _phase = 2
                        var tw := create_tween()
                        tw.tween_property(self, "modulate:a", 0.0, 0.55)
                        tw.tween_callback(_emit_finished)
        _scene.queue_redraw()

# ---------- 交互 ----------

func _puddle_rect(i: int) -> Rect2:
        var p: Vector3 = PUDDLES[i]
        return Rect2(p.x - p.z * 0.5, p.y - 5.0, p.z, 10.0)

func _gui_input(event: InputEvent) -> void:
        if _phase != 0 or _hopping:
                if event is InputEventMouseMotion:
                        _hover = -1
                return
        if event is InputEventMouseMotion:
                _hover = _pick(event.position)
        elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
                var idx := _pick(event.position)
                if idx >= 0:
                        _hop_to_puddle(idx)

func _pick(at: Vector2) -> int:
        # 拾取：点击点落在水洼椭圆外扩 10px 的范围内
        for i in PUDDLES.size():
                if _bloomed.has(i):
                        continue
                var r := _puddle_rect(i).grow(10.0)
                if r.has_point(at):
                        return i
        return -1

func _hop_to_puddle(idx: int) -> void:
        var p: Vector3 = PUDDLES[idx]
        _hop_from = _char_pos
        _hop_to = Vector2(p.x, p.y + 6.0)
        _hop_t = 0.0
        _hopping = true
        _hop_target = idx

func _on_land() -> void:
        var idx := _hop_target
        _squash = 1.0
        _bloomed[idx] = _t   # 记录开花时刻，用于涟漪年龄
        _spawn_droplets(_hop_to)
        AudioManager.play_sfx("splash", -6.0)
        var n := _bloomed.size()
        _prog.text = "开花 × %d / 11" % n
        if n >= 11:
                _phase = 1
                _hold_t = 0.0
                _hint.text = "水再大，也追不上我。"
                _prog.text = "十一个水洼，十一次开花。"

func _emit_finished() -> void:
        finished.emit()

# ---------- 粒子 ----------

func _spawn_droplets(at: Vector2) -> void:
        for i in 12:
                var ang := -PI * (0.12 + 0.76 * randf())
                var spd := 70.0 + 110.0 * randf()
                var col := Color(0.86, 0.90, 0.94) if i % 3 != 0 else BOOTS_COL
                _droplets.append({
                        "pos": at + Vector2(randf() * 10.0 - 5.0, -2.0),
                        "vel": Vector2(cos(ang), sin(ang)) * spd,
                        "life": 0.55 + 0.35 * randf(),
                        "col": col,
                })

func _step_droplets(delta: float) -> void:
        for d in _droplets:
                var p: Vector2 = d["pos"]
                var v: Vector2 = d["vel"]
                d["pos"] = p + v * delta
                d["vel"] = Vector2(v.x, v.y + 420.0 * delta)
                d["life"] = float(d["life"]) - delta
        _droplets = _droplets.filter(func(d): return float(d["life"]) > 0.0)

func _step_rain(delta: float) -> void:
        for r in _rain:
                var y: float = r["y"]
                var spd: float = r["spd"]
                r["y"] = y + spd * delta
                r["x"] = float(r["x"]) + spd * 0.16 * delta
                if float(r["y"]) > 372.0:
                        r["y"] = -16.0
                        r["x"] = randf() * 680.0 - 20.0

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control

        func _draw() -> void:
                if game == null:
                        return
                _draw_sky()
                _draw_road()
                _draw_puddles()
                _draw_droplets()
                _draw_rain()
                _draw_ying()

        func _draw_sky() -> void:
                # 雨天的天：灰蓝，远处山影被雨洗淡
                draw_rect(Rect2(0, 0, 640, 208), game.SKY_COL, true)
                draw_rect(Rect2(0, 150, 640, 58), game.SKY_LOW, true)
                var hill := PackedVector2Array([
                        Vector2(0, 196), Vector2(90, 158), Vector2(210, 178),
                        Vector2(340, 150), Vector2(470, 174), Vector2(640, 156), Vector2(640, 208), Vector2(0, 208),
                ])
                draw_colored_polygon(hill, Color(game.HILL_COL.r, game.HILL_COL.g, game.HILL_COL.b, 0.75))
                # 村子屋影
                draw_rect(Rect2(430, 168, 54, 30), Color(0.52, 0.50, 0.50, 0.8), true)
                draw_polygon(PackedVector2Array([Vector2(424, 170), Vector2(457, 152), Vector2(490, 170)]), PackedColorArray([Color(0.47, 0.45, 0.46, 0.85)]))
                draw_rect(Rect2(508, 178, 34, 20), Color(0.55, 0.53, 0.52, 0.75), true)

        func _draw_road() -> void:
                draw_rect(Rect2(0, 208, 640, 152), game.ROAD_COL, true)
                draw_rect(Rect2(0, 208, 640, 6), game.ROAD_DARK, true)
                # 车辙与湿痕
                draw_line(Vector2(40, 360), Vector2(300, 216), Color(game.ROAD_DARK.r, game.ROAD_DARK.g, game.ROAD_DARK.b, 0.5), 3.0)
                draw_line(Vector2(620, 356), Vector2(360, 220), Color(game.ROAD_DARK.r, game.ROAD_DARK.g, game.ROAD_DARK.b, 0.4), 2.4)
                for i in 6:
                        var gy := 224.0 + float(i) * 22.0
                        draw_line(Vector2(30.0 + float(i) * 14.0, gy), Vector2(600.0 - float(i) * 10.0, gy + 6.0),
                                Color(game.ROAD_DARK.r, game.ROAD_DARK.g, game.ROAD_DARK.b, 0.22), 1.0)

        func _draw_puddles() -> void:
                for i in game.PUDDLES.size():
                        var p: Vector3 = game.PUDDLES[i]
                        var w: float = p.z
                        var h: float = 5.0 + w * 0.09
                        var c := Vector2(p.x, p.y)
                        var bloomed: bool = game._bloomed.has(i)
                        # 水洼本体
                        var col: Color = game.PUDDLE_COL
                        if game._hover == i and not bloomed:
                                col = Color(0.62, 0.70, 0.78, 0.95)
                        _draw_ellipse(c, Vector2(w * 0.5, h), col)
                        # 天光反射
                        _draw_ellipse(c + Vector2(0, -h * 0.25), Vector2(w * 0.30, h * 0.4), game.PUDDLE_LIGHT)
                        if bloomed:
                                # 涟漪：一圈一圈往外开
                                var age: float = game._t - float(game._bloomed[i])
                                for k in 3:
                                        var rk := clampf((age - float(k) * 0.28) / 0.9, 0.0, 1.0)
                                        if rk <= 0.0 or rk >= 1.0:
                                                continue
                                        draw_arc(c, w * 0.5 * (0.3 + 0.8 * rk), 0, TAU, 26,
                                                Color(0.88, 0.93, 0.96, 0.5 * (1.0 - rk)), 1.4, true)
                                # 水做的花：五瓣
                                var fk := clampf(age / 0.6, 0.0, 1.0)
                                for k2 in 5:
                                        var a2 := TAU * float(k2) / 5.0 - PI * 0.5
                                        var pd := c + Vector2(cos(a2), sin(a2) * 0.45) * w * 0.30 * fk
                                        draw_circle(pd, 2.6 * fk, Color(1.0, 0.96, 0.86, 0.9 * fk))
                                draw_circle(c, 2.2 * fk, Color(game.BOOTS_COL.r, game.BOOTS_COL.g, game.BOOTS_COL.b, 0.95 * fk))
                        # 悬停提示圈
                        if game._hover == i and not bloomed:
                                draw_arc(c, w * 0.5 + 5.0, 0, TAU, 24, Color(1.0, 0.90, 0.70, 0.5 + 0.15 * sin(game._t * 5.0)), 1.2, true)

        func _draw_ellipse(c: Vector2, r: Vector2, col: Color) -> void:
                var pts := PackedVector2Array()
                for i in 28:
                        var a := TAU * float(i) / 28.0
                        pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
                draw_colored_polygon(pts, col)

        func _draw_rain() -> void:
                for r in game._rain:
                        var x: float = r["x"]
                        var y: float = r["y"]
                        var l: float = r["len"]
                        draw_line(Vector2(x, y), Vector2(x - l * 0.16, y - l), game.RAIN_COL, 1.0)

        func _draw_droplets() -> void:
                for d in game._droplets:
                        var p: Vector2 = d["pos"]
                        var life: float = float(d["life"])
                        var c: Color = d["col"]
                        draw_circle(p, 2.0, Color(c.r, c.g, c.b, clampf(life * 1.6, 0.0, 1.0)))

        func _draw_ying() -> void:
                # 阿萤：黄雨靴 + 蜜糖雨衣 + 橙发绳（永不褪色的三件套）
                var bob: float = sin(game._t * 2.2) * 1.2 if not game._hopping else 0.0
                var sq: float = game._squash
                var pos := Vector2(game._char_pos.x, game._char_pos.y + bob)
                draw_set_transform(pos, 0.0, Vector2(1.0 + 0.07 * sq, 1.0 - 0.09 * sq))
                # 影子
                _draw_ellipse(Vector2(0, 2), Vector2(16, 4), Color(0, 0, 0, 0.18))
                # 雨靴（黄，永不褪色）
                draw_rect(Rect2(-12, -15, 10, 15), game.BOOTS_COL, true)
                draw_rect(Rect2(2, -15, 10, 15), game.BOOTS_COL, true)
                draw_rect(Rect2(-13, -3, 12, 3), game.BOOTS_DARK, true)
                draw_rect(Rect2(1, -3, 12, 3), game.BOOTS_DARK, true)
                # 靴口
                draw_line(Vector2(-12, -15), Vector2(-2, -15), game.BOOTS_DARK, 1.2)
                draw_line(Vector2(2, -15), Vector2(12, -15), game.BOOTS_DARK, 1.2)
                # 雨衣
                draw_rect(Rect2(-13, -42, 26, 28), game.COAT_COL, true)
                draw_circle(Vector2(-13, -40), 4.0, game.COAT_COL)
                draw_circle(Vector2(13, -40), 4.0, game.COAT_COL)
                draw_rect(Rect2(-13, -42, 26, 28), game.COAT_DARK, false, 1.2)
                # 扣子与口袋
                draw_circle(Vector2(0, -34), 1.3, game.COAT_DARK)
                draw_circle(Vector2(0, -27), 1.3, game.COAT_DARK)
                draw_rect(Rect2(4, -22, 7, 6), Color(game.COAT_DARK.r, game.COAT_DARK.g, game.COAT_DARK.b, 0.55), false, 1.0)
                # 头 + 头发（低马尾在脑后）
                draw_circle(Vector2(-10, -52), 5.0, game.HAIR_COL)
                draw_circle(Vector2(0, -51), 10.5, game.HAIR_COL)
                draw_circle(Vector2(2.2, -49), 8.6, game.SKIN_COL)
                # 发绳（橙，永不褪色，微微发亮）
                var glow := 0.75 + 0.2 * sin(game._t * 1.8)
                draw_circle(Vector2(-8.6, -52.5), 2.4, Color(game.TIE_COL.r, game.TIE_COL.g, game.TIE_COL.b, glow))
                # 表情（面向右）
                draw_circle(Vector2(4.2, -50), 1.0, game.INK)
                draw_circle(Vector2(7.4, -50), 1.0, game.INK)
                draw_arc(Vector2(5.6, -46.5), 2.6, PI * 0.15, PI * 0.85, 10, game.INK, 1.0, true)
                draw_circle(Vector2(0.4, -46.5), 1.6, Color(1.0, 0.62, 0.56, 0.35))
                # 兜帽边
                draw_arc(Vector2(-1, -52), 11.5, PI * 0.55, PI * 1.45, 16, game.COAT_DARK, 1.6, true)
                draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
