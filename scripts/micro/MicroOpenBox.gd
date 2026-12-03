extends Control
## 微机关 18：打开饼干盒（Day 10 · 干预之日）
## 「我拉开了床板。饼干盒就在那里。里面：一叠信，封了口，没贴邮票；一本邮票本。」
## 玩法：按住床板向左拉开（没拉到位会弹回去）→ 按住盒盖慢慢向上掀
## → 盒口里的一叠信与邮票本显影，最上面那封的地址一行行浮现：
## 「十年后的爸爸妈妈 · 海上 · 000-0000」。全程无失败；手感 = 轻、慢、屏住呼吸。
## 全程序化绘制，无美术依赖。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

## 布局（640×360）
const BOX_RECT := Rect2(348, 172, 180, 104)   # 铁皮饼干盒盒身
const LID_H := 16.0                           # 盒盖厚度
const PLANK_RECT := Rect2(120, 150, 320, 42)  # 床板（初始盖住盒子左半）
const PLANK_OPEN := -262.0                    # 床板拉开的目标位移
const STAMP_BOOK := Rect2(534, 196, 38, 62)   # 邮票本（立在盒右侧）

const WOOD := Color(0.55, 0.42, 0.30)
const WOOD_DARK := Color(0.42, 0.31, 0.22)
const WOOD_GRAIN := Color(0.36, 0.26, 0.18, 0.6)
const TIN := Color(0.60, 0.27, 0.25)
const TIN_DARK := Color(0.48, 0.21, 0.20)
const TIN_LID := Color(0.66, 0.31, 0.28)
const INNER := Color(0.10, 0.085, 0.08)
const PAPER_A := Color(1.0, 0.957, 0.878)
const PAPER_B := Color(0.95, 0.90, 0.82)
const PAPER_EDGE := Color(0.55, 0.47, 0.36)
const INK := Color(0.23, 0.29, 0.36)
const BOOK_RED := Color(0.55, 0.26, 0.24)
const GLOW := Color(1.0, 0.88, 0.62)
const DUST_COL := Color(1.0, 0.94, 0.80, 0.4)

const LID_LOCK_DEG := 62.0        # 掀过这个角度就顺势完成
const LID_FULL_DEG := 96.0

var _phase := 0            # 0 拉床板 / 1 掀盖 / 2 显影 / 3 淡出
var _t := 0.0
var _plank_x := 0.0        # 床板位移（0 → PLANK_OPEN）
var _lid_deg := 0.0        # 盒盖角度（0 → LID_FULL_DEG）
var _dragging := false
var _press := Vector2.ZERO
var _revealed := 0.0       # 显影进度（信堆亮起）
var _addr := [0.0, 0.0, 0.0]   # 三行地址显影
var _done_t := 0.0
var _chimed := false
var _dust: Array = []      # [{pos: Vector2, vel: Vector2, life: float}]
var _hint: Label
var _prog: Label
var _scene: SceneDraw

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.06, 0.07, 0.09, 0.62)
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
        _hint.text = "按住床板，向左轻轻拉开——"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.90, 0.84, 0.72), -30)
        _prog.text = "床板底下，有一点点铁皮的颜色"
        add_child(_prog)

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
        _step_dust(delta)
        if _phase == 0:
                _prog.text = "床板 %d%%" % int(-_plank_x / -PLANK_OPEN * 100.0)
        elif _phase == 1:
                _prog.text = "盒盖 %d°" % int(_lid_deg)
        elif _phase == 2:
                _done_t += delta
                _revealed = minf(_done_t / 0.8, 1.0)
                _addr[0] = clampf((_done_t - 0.35) / 0.5, 0.0, 1.0)
                _addr[1] = clampf((_done_t - 0.95) / 0.5, 0.0, 1.0)
                _addr[2] = clampf((_done_t - 1.55) / 0.5, 0.0, 1.0)
                if _done_t >= 1.55 and not _chimed:
                        AudioManager.play_sfx("chime", -8.0)
                        _chimed = true
                if _done_t > 2.7:
                        _phase = 3
                        _hint.text = ""
                        var tw := create_tween()
                        tw.tween_property(self, "modulate:a", 0.0, 0.55)
                        tw.tween_callback(_emit_finished)
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        _dragging = true
                        _press = event.position
                        if _phase == 1:
                                AudioManager.play_sfx("tin", -6.0)
                else:
                        _dragging = false
                        _on_release()
        elif event is InputEventMouseMotion and _dragging:
                if _phase == 0:
                        var dx: float = event.position.x - _press.x
                        _plank_x = clampf(dx * 0.9, PLANK_OPEN, 0.0)
                elif _phase == 1:
                        var dy: float = event.position.y - _press.y
                        _lid_deg = clampf(-dy * 0.5, 0.0, LID_FULL_DEG)

func _on_release() -> void:
        if _phase == 0:
                if _plank_x <= PLANK_OPEN + 30.0:
                        # 拉到位：锁住，尘埃轻轻扬起来
                        var tw := create_tween()
                        tw.tween_property(self, "_plank_x", PLANK_OPEN, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
                        tw.tween_callback(_plank_done)
                else:
                        # 没拉到位：轻轻弹回去
                        var tw2 := create_tween()
                        tw2.tween_property(self, "_plank_x", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        elif _phase == 1:
                if _lid_deg >= LID_LOCK_DEG:
                        var tw3 := create_tween()
                        tw3.tween_property(self, "_lid_deg", LID_FULL_DEG, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
                        tw3.tween_callback(_lid_done)
                else:
                        var tw4 := create_tween()
                        tw4.tween_property(self, "_lid_deg", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _plank_done() -> void:
        AudioManager.play_sfx("tin", -4.0)
        _spawn_dust(Vector2(430, 210), 10)
        _phase = 1
        _hint.text = "按住盒盖，慢慢向上掀——"
        _prog.text = "铁皮盒上有一只描了一半的萤火虫"

func _lid_done() -> void:
        AudioManager.play_sfx("click", -8.0)
        AudioManager.play_sfx("paper", -8.0)
        _phase = 2
        _done_t = 0.0
        _hint.text = "……封了口，没贴邮票。"
        _prog.text = "最上面那封，写着：十年后的爸爸妈妈"

func _emit_finished() -> void:
        finished.emit()

# ---------- 尘埃 ----------

func _spawn_dust(at: Vector2, count: int) -> void:
        for i in count:
                var dir: Vector2 = Vector2(randf() - 0.5, randf() * 0.4 - 0.2)
                _dust.append({
                        "pos": Vector2(at) + Vector2(sin(float(i) * 2.3) * 22.0, cos(float(i) * 1.7) * 8.0),
                        "vel": dir * (18.0 + 26.0 * randf()),
                        "life": 0.9 + 0.8 * randf(),
                })

func _step_dust(delta: float) -> void:
        for d in _dust:
                var p: Vector2 = d["pos"]
                var v: Vector2 = d["vel"]
                d["pos"] = p + v * delta
                d["vel"] = Vector2(v.x, v.y + 26.0 * delta)
                d["life"] = float(d["life"]) - delta
        _dust = _dust.filter(func(d): return float(d["life"]) > 0.0)

## 盒口透出的暖光（掀开后呼吸）
func glow_a() -> float:
        if _phase < 2:
                return 0.0
        return _revealed * (0.30 + 0.10 * sin(_t * 2.0))

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control

        func _draw() -> void:
                if game == null:
                        return
                _draw_room()
                _draw_dust()
                _draw_box_shadow()
                _draw_box_body()
                _draw_lid()
                _draw_plank()
                _draw_letters_risen()

        func _draw_room() -> void:
                # 床底幽暗：地面 + 一束从左上斜进来的微光
                draw_rect(Rect2(0, 250, 640, 110), Color(0.16, 0.13, 0.11), true)
                draw_rect(Rect2(0, 244, 640, 8), Color(0.12, 0.10, 0.09), true)
                var beam := PackedVector2Array([
                        Vector2(40, 0), Vector2(190, 0), Vector2(430, 320), Vector2(180, 320),
                ])
                draw_colored_polygon(beam, Color(1.0, 0.92, 0.78, 0.07))
                # 床沿（画面右侧，未拉开的床板之后还有床的暗影）
                draw_rect(Rect2(0, 96, 120, 168), Color(0.22, 0.18, 0.15), true)

        func _draw_dust() -> void:
                for d in game._dust:
                        var p: Vector2 = d["pos"]
                        var life: float = float(d["life"])
                        draw_circle(p, 1.6, Color(game.DUST_COL.r, game.DUST_COL.g, game.DUST_COL.b, 0.5 * clampf(life, 0.0, 1.0)))

        func _draw_box_shadow() -> void:
                var bx: float = game.BOX_RECT.position.x
                var by: float = game.BOX_RECT.position.y
                var bw: float = game.BOX_RECT.size.x
                var bh: float = game.BOX_RECT.size.y
                draw_rect(Rect2(bx + 4.0, by + bh, bw, 6.0), Color(0, 0, 0, 0.30), true)
                # 盒口暖光
                var ga: float = float(game.glow_a())
                if ga > 0.01:
                        draw_rect(Rect2(bx, by, bw, bh), Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, ga * 0.35), true)

        func _draw_box_body() -> void:
                var r: Rect2 = game.BOX_RECT
                # 盒身（铁皮红，越旧越好）
                draw_rect(r, game.TIN, true)
                draw_rect(Rect2(r.position.x, r.position.y, r.size.x, r.size.y * 0.4), game.TIN_LID, true)
                draw_rect(r, game.TIN_DARK, false, 1.6)
                # 铁皮磨损：左下角缺漆
                draw_circle(Vector2(r.position.x + 16.0, r.position.y + r.size.y - 12.0), 9.0, game.TIN_DARK)
                draw_circle(Vector2(r.position.x + 160.0, r.position.y + 30.0), 6.0, Color(game.TIN.r, game.TIN.g, game.TIN.b, 0.8))
                # 萤火虫漆画（描了一半）：小小的黄点 + 一条翅膀弧线
                var fc := Vector2(r.position.x + 90.0, r.position.y + 62.0)
                var glow: float = 0.55 + 0.2 * sin(float(game._t) * 1.6)
                draw_circle(fc, 4.0, Color(1.0, 0.84, 0.42, glow))
                draw_arc(fc + Vector2(7.0, -6.0), 6.0, PI * 0.9, PI * 1.9, 14, Color(1.0, 0.84, 0.42, 0.6 * glow), 1.4, true)
                draw_line(fc + Vector2(-3.0, 5.0), fc + Vector2(-9.0, 10.0), Color(1.0, 0.84, 0.42, 0.4), 1.0)

        func _draw_lid() -> void:
                var bx: float = game.BOX_RECT.position.x
                var by: float = game.BOX_RECT.position.y
                var bw: float = game.BOX_RECT.size.x
                var deg: float = float(game._lid_deg)
                if game._phase == 0:
                        # 未掀：平放的盒盖
                        draw_rect(Rect2(bx, by - 16.0, bw, 16.0), game.TIN_LID, true)
                        draw_rect(Rect2(bx, by - 16.0, bw, 16.0), game.TIN_DARK, false, 1.4)
                        return
                # 掀起：以盒口后沿为轴，盖面高度按 cos 收缩（掀到 90° 变一条立起的薄线）
                var rad: float = deg_to_rad(deg)
                var h: float = maxf(16.0 * cos(rad), 2.0)
                var lift: float = -14.0 * sin(rad) * 0.35
                var lid_col: Color = game.TIN_LID if deg < 70.0 else game.TIN_DARK
                var lid_rect := Rect2(bx, by - 16.0 + lift - h, bw, h)
                draw_rect(lid_rect, lid_col, true)
                draw_rect(lid_rect, game.TIN_DARK, false, 1.4)
                # 掀开后：盒口内的暗 + 信堆
                if deg > 40.0:
                        var open_k: float = clampf((deg - 40.0) / 40.0, 0.0, 1.0)
                        draw_rect(Rect2(bx + 6.0, by + 4.0, bw - 12.0, 26.0 * open_k), game.INNER, true)
                        if open_k > 0.5:
                                _draw_stack(bx + 14.0, by + 6.0, bw - 28.0, open_k)

        func _draw_stack(x: float, y: float, w: float, k: float) -> void:
                # 盒口里的一叠信：错位的一小摞
                var a: float = clampf(k, 0.0, 1.0)
                for i in 5:
                        var oy: float = float(i) * 3.4
                        var ox: float = sin(float(i) * 2.1) * 3.0
                        var col: Color = game.PAPER_A if i % 2 == 0 else game.PAPER_B
                        draw_rect(Rect2(x + ox, y + 18.0 - oy, w - 8.0, 9.0),
                                Color(col.r, col.g, col.b, 0.9 * a), true)
                draw_rect(Rect2(x - 2.0, y + 4.0, w - 4.0, 22.0),
                        Color(game.PAPER_EDGE.r, game.PAPER_EDGE.g, game.PAPER_EDGE.b, 0.7 * a), false, 1.2)

        func _draw_letters_risen() -> void:
                # 显影阶段：最上面那封信「浮」起来，地址一行行浮现
                if game._phase < 2:
                        return
                var k: float = float(game._revealed)
                var bx: float = game.BOX_RECT.position.x
                var by: float = game.BOX_RECT.position.y
                var bw: float = game.BOX_RECT.size.x
                # 信封（微倾斜）
                var ex: float = bx + 12.0
                var ey: float = by - 58.0 - 8.0 * (1.0 - k)
                draw_set_transform(Vector2(ex + bw * 0.5, ey + 44.0), deg_to_rad(-3.0), Vector2.ONE)
                var env := Rect2(-bw * 0.5 + 2.0, -44.0, bw - 8.0, 88.0)
                draw_rect(env, game.PAPER_A, true)
                draw_rect(env, game.PAPER_EDGE, false, 1.4)
                # 封口折线
                draw_line(Vector2(env.position.x, env.position.y), Vector2(env.position.x + env.size.x * 0.5, env.position.y + 26.0), Color(game.PAPER_EDGE.r, game.PAPER_EDGE.g, game.PAPER_EDGE.b, 0.6), 1.0)
                draw_line(Vector2(env.position.x + env.size.x, env.position.y), Vector2(env.position.x + env.size.x * 0.5, env.position.y + 26.0), Color(game.PAPER_EDGE.r, game.PAPER_EDGE.g, game.PAPER_EDGE.b, 0.6), 1.0)
                # 三行地址
                var f: FontFile = load(game.FONT_SERIF)
                if f != null:
                        var a1: float = float(game._addr[0])
                        var a2: float = float(game._addr[1])
                        var a3: float = float(game._addr[2])
                        draw_string(f, Vector2(env.position.x + 12.0, env.position.y + 44.0), "十年后的爸爸妈妈　收",
                                HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(game.INK.r, game.INK.g, game.INK.b, a1))
                        draw_string(f, Vector2(env.position.x + 12.0, env.position.y + 62.0), "地址：海上",
                                HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(game.INK.r, game.INK.g, game.INK.b, a2))
                        draw_string(f, Vector2(env.position.x + 12.0, env.position.y + 78.0), "邮编：000-0000",
                                HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(game.INK.r, game.INK.g, game.INK.b, a3))
                draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
                # 邮票本（显影后半段出现）
                var bk: float = clampf((float(game._revealed) - 0.5) / 0.5, 0.0, 1.0)
                if bk > 0.01:
                        var b: Rect2 = game.STAMP_BOOK
                        var brect := Rect2(b.position.x, b.position.y + 20.0 * (1.0 - bk), b.size.x, b.size.y)
                        draw_rect(brect, game.BOOK_RED, true)
                        draw_rect(brect, Color(0.36, 0.16, 0.15), false, 1.2)
                        for r2 in 3:
                                for c2 in 2:
                                        var cell := Rect2(brect.position.x + 6.0 + float(c2) * 14.0, brect.position.y + 8.0 + float(r2) * 17.0, 11.0, 13.0)
                                        draw_rect(cell, Color(0.86, 0.78, 0.62, 0.9 * bk), true)
                                        draw_rect(cell, Color(0.5, 0.42, 0.3, 0.8 * bk), false, 0.8)

        func _draw_plank() -> void:
                var r: Rect2 = game.PLANK_RECT
                var off: float = float(game._plank_x)
                # 拖动中的 stick-slip 微颤
                if game._dragging and game._phase == 0:
                        off += sin(float(game._t) * 42.0) * 0.8
                var pr := Rect2(r.position.x + off, r.position.y, r.size.x, r.size.y)
                draw_rect(pr, game.WOOD, true)
                draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 8.0), game.WOOD_DARK, true)
                draw_rect(pr, Color(0.30, 0.22, 0.15), false, 1.6)
                # 木纹
                for i in 4:
                        var gy: float = pr.position.y + 10.0 + float(i) * 8.0
                        draw_line(Vector2(pr.position.x + 6.0, gy), Vector2(pr.position.x + pr.size.x - 6.0, gy + sin(float(i)) * 2.0), game.WOOD_GRAIN, 1.0)
                # 板缝钉子
                draw_circle(Vector2(pr.position.x + 24.0, pr.position.y + 21.0), 1.8, Color(0.24, 0.20, 0.18))
                draw_circle(Vector2(pr.position.x + pr.size.x - 24.0, pr.position.y + 21.0), 1.8, Color(0.24, 0.20, 0.18))
