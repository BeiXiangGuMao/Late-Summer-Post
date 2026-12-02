extends Control
## 微机关 07：盖邮戳（Day 3 · 学徒练习）
## 老周：「手要平，戳要正。」
## 玩法：拖动邮戳到单据的虚线圈上 → 按住不放（瞄准，戳身会轻轻发抖）
## → 松手落章。离圆心越近，章越正。三张单据盖完收工。
## 全程序化绘制；章印结果会留在单据上。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const SLIP_POS := [Vector2(120, 196), Vector2(290, 186), Vector2(460, 200)]   # 三张单据位置
const SLIP_SIZE := Vector2(150, 96)
const TARGET_OFF := Vector2(104, 44)      # 虚线圆心相对单据左上角
const TARGET_R := 20.0

const DESK := Color(0.72, 0.55, 0.36)
const DESK_DARK := Color(0.60, 0.45, 0.28)
const PAPER := Color(1.0, 0.97, 0.90)
const PAPER_EDGE := Color(0.82, 0.72, 0.56)
const STAMP_BODY := Color(0.55, 0.32, 0.18)
const STAMP_METAL := Color(0.62, 0.58, 0.52)
const INK := Color(0.72, 0.28, 0.22, 0.85)

var _dragging := false
var _hold_t := 0.0
var _stamp_pos := Vector2(320, 120)       # 戳当前位置
var _drag_off := Vector2.ZERO
var _slip_done := [false, false, false]
var _marks := []                          # 已盖章痕迹：{pos: Vector2, quality: int, wobble: float}
var _done_count := 0
var _crooked := 0
var _finishing := false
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
        _hint.text = "拖邮戳到虚线圈上，按住瞄准，松手落章"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "盖戳 0 / 3"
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
        if _dragging and _hold_t > 0.0:
                _hold_t += delta
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if _finishing:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        _dragging = true
                        _hold_t = 0.001
                        _drag_off = _stamp_pos - event.position
                        AudioManager.play_sfx("click", -14.0)
                else:
                        if _dragging:
                                _release_stamp()
                        _dragging = false
        elif event is InputEventMouseMotion and _dragging:
                _stamp_pos = event.position + _drag_off

func _release_stamp() -> void:
        # 找最近的未盖章单据
        var best := -1
        var best_d := 999.0
        for i in SLIP_POS.size():
                if _slip_done[i]:
                        continue
                var tc: Vector2 = SLIP_POS[i] + TARGET_OFF
                var d := _stamp_pos.distance_to(tc)
                if d < best_d:
                        best_d = d
                        best = i
        if best < 0 or best_d > 46.0:
                _hint.text = "盖空了……老周：「章要落在纸上，不落在桌上。」"
                AudioManager.play_sfx("click", -8.0)
                return
        var quality := 0        # 0 歪 / 1 可 / 2 正
        if best_d < 8.0:
                quality = 2
        elif best_d < 19.0:
                quality = 1
        else:
                quality = 0
        if quality == 0:
                _crooked += 1
        _audio_by_quality(quality)
        _slip_done[best] = true
        _done_count += 1
        var wobble := randf_range(-9.0, 9.0) if quality < 2 else randf_range(-2.0, 2.0)
        _marks.append({ "pos": SLIP_POS[best] + TARGET_OFF, "quality": quality, "wobble": wobble })
        _prog.text = "盖戳 %d / 3" % _done_count
        var lines := [
                "歪了。日期压到字了——重来也行，信没有第二次。",
                "差一点。老周：「手腕再稳半分。」",
                "正。圆得像一枚小太阳。",
        ]
        _hint.text = String(lines[quality])
        if _done_count >= SLIP_POS.size():
                _finishing = true
                if _crooked == 0:
                        _hint.text = "三枚全正。老周：「手稳。明天教你盖日期。」"
                else:
                        _hint.text = "歪了 %d 枚。老周：「急什么，手是慢练出来的。」" % _crooked
                AudioManager.play_sfx("chime", -6.0)
                var tw2 := create_tween()
                tw2.tween_interval(1.8)
                tw2.tween_property(self, "modulate:a", 0.0, 0.55)
                tw2.tween_callback(_emit_finished)

func _audio_by_quality(quality: int) -> void:
        AudioManager.play_sfx("stamp", -4.0 if quality == 2 else -8.0)
        if quality == 2:
                AudioManager.play_sfx("chime", -14.0)

func _emit_finished() -> void:
        finished.emit()

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control
        var _t := 0.0

        func _process(delta: float) -> void:
                _t += delta

        func _draw() -> void:
                if game == null:
                        return
                # 桌面
                draw_rect(Rect2(0, 60, 640, 240), game.DESK, true)
                draw_rect(Rect2(0, 60, 640, 8), game.DESK_DARK, true)
                for i in 5:
                        draw_line(Vector2(0, 110.0 + float(i) * 38.0), Vector2(640, 104.0 + float(i) * 38.0), Color(0.66, 0.5, 0.32, 0.5), 1.4)

                # 三张单据
                for i in 3:
                        var p: Vector2 = game.SLIP_POS[i]
                        draw_rect(Rect2(p, game.SLIP_SIZE), game.PAPER, true)
                        draw_rect(Rect2(p, game.SLIP_SIZE), game.PAPER_EDGE, false, 1.5)
                        # 单据抬头的横线
                        draw_line(p + Vector2(12, 18), p + Vector2(game.SLIP_SIZE.x - 12, 18), game.PAPER_EDGE, 1.0)
                        draw_line(p + Vector2(12, 30), p + Vector2(game.SLIP_SIZE.x - 34, 30), game.PAPER_EDGE, 1.0)
                        # 虚线目标圈（未盖章才画）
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
                        var q: int = m.get("quality")
                        var wb: float = m.get("wobble")
                        var col: Color = game.INK
                        if q == 0:
                                col = Color(0.72, 0.28, 0.22, 0.6)
                        draw_set_transform(mp, deg_to_rad(wb), Vector2.ONE)
                        draw_arc(Vector2.ZERO, 16.0, 0, TAU, 26, col, 2.2)
                        draw_arc(Vector2.ZERO, 11.0, 0, TAU, 22, col, 1.4)
                        draw_line(Vector2(-13, 0), Vector2(13, 0), col, 1.4)
                        draw_line(Vector2(-9, 4), Vector2(9, 4), col, 1.0)
                        if q == 2:
                                draw_arc(Vector2.ZERO, 13.5, 0, TAU, 24, Color(1.0, 0.85, 0.5, 0.35), 1.2)
                        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

                # 邮戳（跟随 / 瞄准发抖）
                var sp: Vector2 = game._stamp_pos
                if game._dragging:
                        var aiming: bool = game._hold_t > 0.0
                        var jitter := Vector2.ZERO
                        if aiming:
                                var k := clampf((game._hold_t - HOLD_WAIT) * 3.0, 0.0, 1.0)
                                jitter = Vector2(sin(_t * 34.0), cos(_t * 29.0)) * 1.6 * k
                        _draw_stamp(sp + jitter, aiming)
                else:
                        _draw_stamp(sp, false)

        const HOLD_WAIT := 0.12

        func _draw_stamp(pos: Vector2, aiming: bool) -> void:
                # 手柄
                draw_rect(Rect2(pos.x - 4.0, pos.y - 46.0, 8.0, 30.0), game.STAMP_BODY, true)
                draw_circle(Vector2(pos.x, pos.y - 48.0), 7.0, game.STAMP_BODY)
                # 戳身
                draw_rect(Rect2(pos.x - 16.0, pos.y - 16.0, 32.0, 12.0), game.STAMP_METAL, true)
                draw_rect(Rect2(pos.x - 16.0, pos.y - 16.0, 32.0, 12.0), Color(0.4, 0.37, 0.33), false, 1.2)
                # 底座 + 章面
                var face_y := pos.y - 4.0 + (2.0 if aiming else 0.0)
                draw_rect(Rect2(pos.x - 18.0, face_y, 36.0, 6.0), Color(0.35, 0.32, 0.28), true)
                if aiming:
                        draw_arc(Vector2(pos.x, pos.y), 15.0, 0, TAU, 22, Color(1.0, 0.85, 0.5, 0.4), 1.5)
