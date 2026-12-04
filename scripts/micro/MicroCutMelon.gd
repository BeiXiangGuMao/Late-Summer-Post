extends "res://scripts/micro/MicroBase.gd"
## 微机关 05：切西瓜（Day 2 · 井水西瓜）
## 「中间那块最甜。你以为我不知道。」
## 玩法：按住鼠标，沿着虚线从左划到右——划过一条线就切开一道口，
## 一刀可以连切两条。三刀切完，四瓣瓜自动摆好。无失败。
## 全程序化绘制（半个瓜、切面朝上，下缘为瓜皮弧）。

signal finished

const MELON_CENTER := Vector2(320, 150)
const MELON_R := 84.0
const LANES := [-34.0, 0.0, 34.0]          # 三条切线（相对瓜心）
const BOARD := Color(0.80, 0.62, 0.42)
const BOARD_DARK := Color(0.66, 0.49, 0.31)
const RIND := Color(0.40, 0.60, 0.32)
const RIND_DARK := Color(0.26, 0.44, 0.22)
const FLESH := Color(0.94, 0.42, 0.40)
const FLESH_DEEP := Color(0.88, 0.32, 0.32)
const SEED := Color(0.24, 0.16, 0.10)

var _cut := [false, false, false]
var _cut_count := 0
var _dragging := false
var _last_mouse := Vector2.ZERO
var _mouse := Vector2.ZERO
var _sep := 0.0             # 切完后的分瓣间距（0..1，tween）
var _finished_started := false
var _scene: SceneDraw
var _hint: Label
var _prog: Label

func _ready() -> void:
        super._ready()
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        _scene = SceneDraw.new()
        _scene.game = self
        _scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_scene)

        var reg: FontFile = load(FONT_REG)
        var bold: FontFile = load(FONT_BOLD)
        _hint = _make_label(bold, 14, Color(1.0, 0.957, 0.878), -58)
        _hint.text = "按住，沿虚线从左往右划——手起刀落"
        _apply_readable(_hint)
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "刀口 0 / 3"
        _apply_readable(_prog)
        add_child(_prog)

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

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        _dragging = true
                        _last_mouse = event.position
                        _mouse = event.position
                else:
                        _dragging = false
        elif event is InputEventMouseMotion:
                _mouse = event.position
                if _dragging and not _finished_started:
                        _check_cut(_last_mouse, event.position)
                        _last_mouse = event.position

## 线段 (a→b) 是否跨越某条切线（限定在瓜身纵向范围内）
func _check_cut(a: Vector2, b: Vector2) -> void:
        var y_min := MELON_CENTER.y + 4.0
        var y_max := MELON_CENTER.y + MELON_R - 10.0
        for i in LANES.size():
                if _cut[i]:
                        continue
                var lx: float = MELON_CENTER.x + float(LANES[i])
                var lo: float = minf(a.x, b.x)
                var hi: float = maxf(a.x, b.x)
                if lx < lo or lx > hi:
                        continue
                if absf(b.x - a.x) < 0.001:
                        continue
                var t := (lx - a.x) / (b.x - a.x)
                var y := lerpf(a.y, b.y, t)
                if y >= y_min and y <= y_max:
                        _do_cut(i)

func _do_cut(i: int) -> void:
        _cut[i] = true
        _cut_count += 1
        AudioManager.play_sfx("paper", -6.0)
        _prog.text = "刀口 %d / 3" % _cut_count
        var lines := ["一刀就正。", "手起刀落，好手艺。", "阿萤：「哥哥要切出三角形的哦！」"]
        _hint.text = String(lines[mini(_cut_count - 1, 2)])
        var tw := create_tween()
        tw.tween_property(_scene, "rotation_degrees", 0.8, 0.05)
        tw.tween_property(_scene, "rotation_degrees", 0.0, 0.07)
        if _cut_count >= LANES.size():
                _finished_started = true
                var tw2 := create_tween()
                tw2.tween_property(self, "_sep", 1.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
                tw2.tween_callback(_on_all_cut)

func _on_all_cut() -> void:
        AudioManager.play_sfx("chime", -6.0)
        _hint.text = "切好了。中间那块，红瓤最完整。"
        _prog.text = "四瓣 · 摆盘完成"
        var tw := create_tween()
        tw.tween_interval(1.4)
        tw.tween_property(self, "modulate:a", 0.0, 0.5)
        tw.tween_callback(_emit_finished)

func _emit_finished() -> void:
        finished.emit()

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control

        func _draw() -> void:
                if game == null:
                        return
                var sep: float = game._sep
                # 砧板
                draw_rect(Rect2(150, 84, 340, 160), game.BOARD, true)
                draw_rect(Rect2(150, 84, 340, 160), game.BOARD_DARK, false, 2.0)
                draw_line(Vector2(160, 232), Vector2(480, 232), game.BOARD_DARK, 2.0)

                var cx: float = game.MELON_CENTER.x
                var cy: float = game.MELON_CENTER.y
                var r: float = game.MELON_R
                var gap := 8.0 * sep
                var cut: Array = game._cut

                # 四瓣瓜：瓣 p 在 [bounds[p], bounds[p+1]] 之间，随切开的线向两侧展开
                var bounds := [-r, -34.0, 0.0, 34.0, r]
                for p in 4:
                        var acc := 0.0
                        for q in p:
                                if cut[q]:
                                        acc += gap
                        for q in range(p, 3):
                                if cut[q]:
                                        acc -= gap
                        var x0: float = bounds[p]
                        var x1: float = bounds[p + 1]
                        _draw_wedge(cx + acc, cy, r, x0, x1, p)

                # 切线虚线（未切的才画）
                for i in 3:
                        if game._cut[i]:
                                continue
                        var lx: float = cx + float(game.LANES[i])
                        for s in 8:
                                var yy := cy + 6.0 + float(s) * ((r - 14.0) / 7.0)
                                draw_line(Vector2(lx - 1.2, yy), Vector2(lx + 1.2, yy + 4.0), Color(1.0, 0.957, 0.878, 0.6), 1.6)

                # 刀（拖动时跟随）
                if game._dragging:
                        var m: Vector2 = game._mouse
                        draw_rect(Rect2(m.x - 2.0, m.y - 58.0, 4.0, 52.0), Color(0.88, 0.90, 0.93), true)
                        draw_polygon(
                                PackedVector2Array([Vector2(m.x - 2.0, m.y - 58.0), Vector2(m.x + 2.0, m.y - 58.0), Vector2(m.x + 6.0, m.y - 40.0), Vector2(m.x - 6.0, m.y - 40.0)]),
                                PackedColorArray([Color(0.75, 0.78, 0.82)])
                        )
                        draw_rect(Rect2(m.x - 5.0, m.y - 6.0, 10.0, 14.0), Color(0.45, 0.28, 0.14), true)

        ## 一瓣瓜：平切面朝上（y=cy 的弦），下缘瓜皮弧。多边形：弧 → (x1, cy) → (x0, cy)
        func _draw_wedge(cx: float, cy: float, r: float, x0: float, x1: float, p: int) -> void:
                if x1 <= x0:
                        return
                var steps := 10
                # 瓜皮
                var pts := PackedVector2Array()
                var a0 := asin(clampf(x0 / r, -1.0, 1.0))
                var a1 := asin(clampf(x1 / r, -1.0, 1.0))
                for s in steps + 1:
                        var a := a0 + (a1 - a0) * float(s) / float(steps)
                        pts.append(Vector2(cx + sin(a) * r, cy + cos(a) * r))
                pts.append(Vector2(cx + x1, cy))
                pts.append(Vector2(cx + x0, cy))
                draw_colored_polygon(pts, game.RIND)
                # 瓜皮描边（下缘弧，画在皮上）
                var th0 := PI / 2.0 - a1
                var th1 := PI / 2.0 - a0
                draw_arc(Vector2(cx, cy), r - 1.5, th0, th1, 24, game.RIND_DARK, 2.4)
                # 红瓤
                var rr := r - 12.0
                var b0 := asin(clampf(x0 / rr, -1.0, 1.0))
                var b1 := asin(clampf(x1 / rr, -1.0, 1.0))
                var pts2 := PackedVector2Array()
                for s in steps + 1:
                        var a := b0 + (b1 - b0) * float(s) / float(steps)
                        pts2.append(Vector2(cx + sin(a) * rr, cy + cos(a) * rr))
                pts2.append(Vector2(cx + x1, cy))
                pts2.append(Vector2(cx + x0, cy))
                draw_colored_polygon(pts2, game.FLESH)
                # 瓤面弧线
                draw_arc(Vector2(cx, cy), rr, PI / 2.0 - b1, PI / 2.0 - b0, 24, game.FLESH_DEEP, 1.4)
                # 瓜籽（中瓣多两颗）
                var mid := (x0 + x1) / 2.0
                draw_circle(Vector2(cx + mid, cy + r * 0.34), 1.8, game.SEED)
                if p == 1 or p == 2:
                        draw_circle(Vector2(cx + mid - 6.0, cy + r * 0.5), 1.6, game.SEED)
                        draw_circle(Vector2(cx + mid + 6.0, cy + r * 0.5), 1.6, game.SEED)
