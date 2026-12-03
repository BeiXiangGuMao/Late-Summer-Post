extends Control
## 微机关 12：正式盖戳（Day 6 · 手艺交接）
## 老周：「手要平，戳要正，心要稳。」
## 与 Day3 练习（cancel_stamp）的差异：每一封都要先「上墨」——
## 按住印台的时长决定墨量（55~92 为佳），太少发花、太多压糊；
## 然后拖到信封虚线圈上点一下落章。三封落完收工。
## 全程序化绘制；章印结果留在单据上（发花 / 正常 / 压糊三种质感）。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const PAD_RECT := Rect2(508, 168, 100, 66)     # 印台
const SLIP_POS := [Vector2(96, 196), Vector2(244, 186), Vector2(392, 200)]
const SLIP_SIZE := Vector2(136, 92)
const TARGET_OFF := Vector2(94, 42)            # 虚线圆心相对单据左上角
const TARGET_R := 19.0
const INK_FILL_SPEED := 88.0                   # 每秒上墨量
const INK_OK_LO := 55.0
const INK_OK_HI := 92.0

const DESK := Color(0.72, 0.55, 0.36)
const DESK_DARK := Color(0.60, 0.45, 0.28)
const PAPER := Color(1.0, 0.97, 0.90)
const PAPER_EDGE := Color(0.82, 0.72, 0.56)
const STAMP_BODY := Color(0.55, 0.32, 0.18)
const STAMP_METAL := Color(0.62, 0.58, 0.52)
const PAD_BASE := Color(0.30, 0.16, 0.14)
const PAD_INK := Color(0.72, 0.28, 0.22)

var _ink := 0.0                 # 当前墨量 0..100
var _inked := false             # 本封是否已上墨
var _ink_tier := 1              # 0 花 / 1 正常 / 2 糊
var _hold_ink := false
var _stamp_pos := Vector2(540, 120)
var _dragging := false
var _slip_done := [false, false, false]
var _marks := []                # {pos, crooked, ink_tier, wobble}
var _done := 0
var _crooked := 0
var _bad_ink := 0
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
        _hint.text = "按住印台给戳面上墨——松手的时机就是手感"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "正式信函 0 / 3"
        add_child(_prog)

        var credit := Label.new()
        credit.text = "老周：「手要平，戳要正，心要稳。」"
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
        if _hold_ink and _inked == false:
                _ink = minf(_ink + INK_FILL_SPEED * delta, 100.0)
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if _finishing:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        _dragging = true
                        # 按住且戳面已在印台上 → 立即开始上墨（原地按住也算）
                        _hold_ink = _inked == false and PAD_RECT.has_point(event.position)
                        AudioManager.play_sfx("click", -16.0)
                else:
                        _dragging = false
                        _release_stamp(event.position)
        elif event is InputEventMouseMotion and _dragging:
                _stamp_pos = event.position
                # 按住且戳面悬在印台上 → 上墨
                _hold_ink = _inked == false and PAD_RECT.has_point(event.position)

func _release_stamp(at: Vector2) -> void:
        _hold_ink = false
        # 1) 在印台上松手：锁定墨量
        if not _inked and PAD_RECT.has_point(at):
                if _ink < 20.0:
                        _hint.text = "墨太少了。按住印台，让戳面吃饱墨。"
                        return
                _inked = true
                _ink_tier = 1
                if _ink < INK_OK_LO:
                        _ink_tier = 0
                        _hint.text = "墨少了，字会发花——将就着盖吧，老周在看着呢。"
                        _bad_ink += 1
                elif _ink > INK_OK_HI:
                        _ink_tier = 2
                        _hint.text = "墨压多了，会糊。拖到信封上，轻一点。"
                        _bad_ink += 1
                else:
                        _hint.text = "墨正好。拖到信封的虚线圈上，点一下落章。"
                        AudioManager.play_sfx("click", -10.0)
                return
        # 2) 在未盖章单据上松手：落章
        var best := -1
        var best_d := 999.0
        for i in SLIP_POS.size():
                if _slip_done[i]:
                        continue
                var tc: Vector2 = SLIP_POS[i] + TARGET_OFF
                var d := at.distance_to(tc)
                if d < best_d:
                        best_d = d
                        best = i
        if best < 0:
                return
        if not _inked:
                _hint.text = "戳面还是干的。先去印台上墨。"
                return
        if best_d > 44.0:
                _hint.text = "盖空了。老周：「章要落在纸上，不落在桌上。」"
                return
        var crooked := best_d >= 15.0
        if crooked:
                _crooked += 1
        _slip_done[best] = true
        _done += 1
        AudioManager.play_sfx("stamp", -4.0)
        if not crooked and _ink_tier == 1:
                AudioManager.play_sfx("chime", -14.0)
        var wobble := randf_range(-8.0, 8.0) if crooked else randf_range(-1.5, 1.5)
        _marks.append({ "pos": SLIP_POS[best] + TARGET_OFF, "crooked": crooked, "ink_tier": _ink_tier, "wobble": wobble })
        _prog.text = "正式信函 %d / 3" % _done
        if crooked:
                _hint.text = "歪了。日期压到字了——下一枚，手腕再稳半分。"
        elif _ink_tier == 0:
                _hint.text = "位置正，但墨发花。老周：「先喂饱章，再谈手稳。」"
        elif _ink_tier == 2:
                _hint.text = "墨压多了，边线糊了。老周：「章不贪墨。」"
        else:
                _hint.text = "正。圆得像一枚小太阳。"
        # 本封完成，重置上墨状态
        _inked = false
        _ink = 0.0
        if _done >= SLIP_POS.size():
                _finishing = true
                if _crooked == 0 and _bad_ink == 0:
                        _hint.text = "三枚全正，墨量全对。老周：「出师了。手是慢练出来的，你的手不慢。」"
                elif _crooked == 0:
                        _hint.text = "位置全正。老周：「墨性还生，盖两天就熟了。」"
                else:
                        _hint.text = "歪了 %d 枚。老周：「急什么。信没有第二次，所以慢一点。」" % _crooked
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
                # 桌面
                draw_rect(Rect2(0, 60, 640, 240), game.DESK, true)
                draw_rect(Rect2(0, 60, 640, 8), game.DESK_DARK, true)
                for i in 5:
                        draw_line(Vector2(0, 110.0 + float(i) * 38.0), Vector2(640, 104.0 + float(i) * 38.0), Color(0.66, 0.5, 0.32, 0.5), 1.4)

                # 印台（盒 + 墨面）
                var pr: Rect2 = game.PAD_RECT
                draw_rect(Rect2(pr.position.x - 6, pr.position.y - 10, pr.size.x + 12, pr.size.y + 16), Color(0.24, 0.20, 0.18), true)
                draw_rect(Rect2(pr.position.x - 6, pr.position.y - 10, pr.size.x + 12, pr.size.y + 16), Color(0.15, 0.13, 0.12), false, 1.5)
                var ink_col: Color = game.PAD_INK
                if game._ink > 0.0:
                        ink_col = game.PAD_INK.lightened(0.25 * (1.0 - game._ink / 100.0) + (0.15 if game._ink > game.INK_OK_HI else 0.0))
                draw_rect(pr, ink_col, true)
                draw_rect(pr, Color(0.5, 0.3, 0.26, 0.6), false, 1.2)
                # 印台标签
                var f: FontFile = load("res://assets/fonts/NotoSansSC-Regular.ttf")
                if f != null:
                        draw_string(f, pr.position + Vector2(14, -18), "印  台", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.957, 0.878, 0.75))
                # 上墨进度条（按住时显示）
                if game._hold_ink:
                        var bw := 120.0
                        var bx := pr.get_center().x - bw / 2.0
                        var by := pr.position.y - 34.0
                        draw_rect(Rect2(bx, by, bw, 8), Color(0, 0, 0, 0.5), true)
                        draw_rect(Rect2(bx + bw * game.INK_OK_LO / 100.0, by, bw * (game.INK_OK_HI - game.INK_OK_LO) / 100.0, 8), Color(0.45, 0.7, 0.4, 0.5), true)
                        draw_rect(Rect2(bx, by, bw * game._ink / 100.0, 8), Color(0.95, 0.6, 0.45, 0.9), true)

                # 三张单据
                for i in game.SLIP_POS.size():
                        var p: Vector2 = game.SLIP_POS[i]
                        draw_rect(Rect2(p, game.SLIP_SIZE), game.PAPER, true)
                        draw_rect(Rect2(p, game.SLIP_SIZE), game.PAPER_EDGE, false, 1.5)
                        draw_line(p + Vector2(12, 18), p + Vector2(game.SLIP_SIZE.x - 12, 18), game.PAPER_EDGE, 1.0)
                        draw_line(p + Vector2(12, 30), p + Vector2(game.SLIP_SIZE.x - 38, 30), game.PAPER_EDGE, 1.0)
                        draw_line(p + Vector2(12, game.SLIP_SIZE.y - 14), p + Vector2(game.SLIP_SIZE.x - 12, game.SLIP_SIZE.y - 14), game.PAPER_EDGE, 1.0)
                        # 信函编号
                        if f != null:
                                draw_string(f, p + Vector2(12, game.SLIP_SIZE.y - 20), "挂号 No.%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.55, 0.48, 0.4))
                        # 虚线目标圈
                        if not game._slip_done[i]:
                                var tc: Vector2 = p + game.TARGET_OFF
                                for s in 14:
                                        var a := TAU * float(s) / 14.0
                                        var p1: Vector2 = tc + Vector2(cos(a), sin(a)) * game.TARGET_R
                                        var p2: Vector2 = tc + Vector2(cos(a), sin(a)) * (game.TARGET_R - 3.0)
                                        draw_line(p1, p2, Color(0.8, 0.45, 0.3, 0.65), 1.6)
                                draw_circle(tc, 2.0, Color(0.8, 0.45, 0.3, 0.5))

                # 已盖的章
                for m in game._marks:
                        var mp: Vector2 = m.get("pos")
                        var crooked: bool = m.get("crooked")
                        var tier: int = m.get("ink_tier")
                        var wb: float = m.get("wobble")
                        var alpha := 0.55 if tier == 0 else (0.95 if tier == 1 else 0.85)
                        var col := Color(game.PAD_INK.r, game.PAD_INK.g, game.PAD_INK.b, alpha)
                        draw_set_transform(mp, deg_to_rad(wb), Vector2.ONE)
                        if tier == 2:
                                # 糊：外圈晕染
                                draw_arc(Vector2.ZERO, 19.0, 0, TAU, 26, Color(col.r, col.g, col.b, alpha * 0.35), 5.0)
                        draw_arc(Vector2.ZERO, 15.5, 0, TAU, 26, col, 2.2)
                        draw_arc(Vector2.ZERO, 10.5, 0, TAU, 22, col, 1.4)
                        draw_line(Vector2(-12, 0), Vector2(12, 0), col, 1.4)
                        draw_line(Vector2(-8, 4), Vector2(8, 4), col, 1.0)
                        if tier == 1 and not crooked:
                                draw_arc(Vector2.ZERO, 13.0, 0, TAU, 24, Color(1.0, 0.85, 0.5, 0.35), 1.2)
                        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

                # 邮戳（跟随鼠标；戳面带墨色）
                _draw_stamp(game._stamp_pos)

        func _draw_stamp(pos: Vector2) -> void:
                var inked: bool = game._inked
                # 手柄
                draw_rect(Rect2(pos.x - 4.0, pos.y - 46.0, 8.0, 30.0), game.STAMP_BODY, true)
                draw_circle(Vector2(pos.x, pos.y - 48.0), 7.0, game.STAMP_BODY)
                # 戳身
                draw_rect(Rect2(pos.x - 16.0, pos.y - 16.0, 32.0, 12.0), game.STAMP_METAL, true)
                draw_rect(Rect2(pos.x - 16.0, pos.y - 16.0, 32.0, 12.0), Color(0.4, 0.37, 0.33), false, 1.2)
                # 底座 + 章面（有墨时显红）
                draw_rect(Rect2(pos.x - 18.0, pos.y - 4.0, 36.0, 6.0), Color(0.35, 0.32, 0.28), true)
                var face := Color(0.55, 0.52, 0.48)
                if inked:
                        var a := 0.5 if game._ink_tier == 0 else 0.9
                        face = Color(game.PAD_INK.r, game.PAD_INK.g, game.PAD_INK.b, a)
                draw_rect(Rect2(pos.x - 18.0, pos.y - 4.0, 36.0, 3.0), face, true)
