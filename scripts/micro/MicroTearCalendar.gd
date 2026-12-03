extends Control
## 微机关 19：撕日历（Day 11 · 撕掉的日历）
## 「墙上的日历停在昨天。纸页边缘翘着，撕起来几乎没有声音。」
## 玩法：按住页角向下拖，纸页绷紧 →「刺啦」一声撕下来，纸页旋转着飘落；
## 撕两页：十七 → 十八 → 十九。做完之后，日历停在八月十九日——
## 而今天，是十八日。全程无失败；手感 = 轻、脆、心虚。
## 全程序化绘制，无美术依赖。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

## 布局（640×360）
const CAL := Rect2(236, 58, 168, 196)   # 日历当前页
const TEAR_Y := 58.0                    # 撕下来的拖动阈值

const WALL := Color(0.78, 0.71, 0.62)
const WALL_SHADE := Color(0.70, 0.63, 0.55, 0.5)
const PAPER := Color(1.0, 0.957, 0.878)
const PAPER_UNDER := Color(0.93, 0.88, 0.79)
const PAPER_EDGE := Color(0.62, 0.53, 0.42)
const RED_BAND := Color(0.80, 0.30, 0.24)
const INK := Color(0.23, 0.20, 0.16)
const INK_SOFT := Color(0.45, 0.38, 0.30)
const STRING_COL := Color(0.55, 0.20, 0.16, 0.85)
const STRESS := Color(1.0, 1.0, 0.97, 0.55)

const WEEKDAY := {17: "星期日", 18: "星期一", 19: "星期二"}

var _phase := 0            # 0 撕第一页 / 1 撕第二页 / 2 定格 / 3 淡出
var _t := 0.0
var _stretch := 0.0        # 当前页被拉下来的量（0 → TEAR_Y）
var _dragging := false
var _press := Vector2.ZERO
var _cur_date := 17        # 日历停在哪一天（昨天 = 十七）
var _fallen: Array = []    # [{num:int, t:float, dir:float}] 飘落的纸页
var _scraps: Array = []    # [{pos:Vector2, vel:Vector2, life:float}] 纸屑
var _hold_t := 0.0
var _chimed := false
var _hint: Label
var _prog: Label
var _scene: SceneDraw

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.05, 0.05, 0.06, 0.55)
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
        _hint.text = "按住页角，向下轻轻撕——"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.90, 0.84, 0.72), -30)
        _prog.text = "纸页边缘翘着。撕起来几乎没有声音。"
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
        _step_fallen(delta)
        _step_scraps(delta)
        if _phase <= 1:
                _prog.text = "纸页绷紧了 %d%%" % int(_stretch / TEAR_Y * 100.0)
        elif _phase == 2:
                _hold_t += delta
                if _hold_t >= 0.6 and not _chimed:
                        AudioManager.play_sfx("chime", -8.0)
                        _chimed = true
                if _hold_t > 2.9:
                        _phase = 3
                        var tw := create_tween()
                        tw.tween_property(self, "modulate:a", 0.0, 0.55)
                        tw.tween_callback(_emit_finished)
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        if _phase <= 1:
                                _dragging = true
                                _press = event.position
                else:
                        if _dragging:
                                _dragging = false
                                _on_release()
        elif event is InputEventMouseMotion and _dragging and _phase <= 1:
                var dy: float = event.position.y - _press.y
                _stretch = clampf(dy * 0.85, 0.0, TEAR_Y)

func _on_release() -> void:
        if _stretch >= TEAR_Y:
                _do_tear()
        else:
                # 没撕下来：纸页轻轻弹回去
                var tw := create_tween()
                tw.tween_property(self, "_stretch", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _do_tear() -> void:
        AudioManager.play_sfx("paper", -4.0)
        _spawn_scraps()
        _fallen.append({
                "num": _cur_date,
                "t": 0.0,
                "dir": -1.0 if randf() < 0.5 else 1.0,
        })
        _cur_date += 1
        _stretch = 0.0
        _phase += 1
        if _phase == 1:
                _hint.text = "再撕一页——"
                _prog.text = "撕口整齐。像什么都没发生过。"
        elif _phase == 2:
                _hint.text = ""
                _prog.text = "日历停在八月十九日。今天，是十八日。"
                _hold_t = 0.0

func _emit_finished() -> void:
        finished.emit()

# ---------- 纸页飘落 ----------

func _step_fallen(delta: float) -> void:
        for f in _fallen:
                f["t"] = float(f["t"]) + delta
        _fallen = _fallen.filter(func(f): return _fall_y(float(f["t"])) < 430.0)

func _fall_y(t: float) -> float:
        # 先轻飘后加速：纸张下坠的「失重感」
        return CAL.position.y + 210.0 * t + 150.0 * t * t

## 飘落纸页的旋转角（随时间摆动 + 缓慢翻面）
func _fall_rot(f: Dictionary) -> float:
        var t: float = float(f["t"])
        var dir: float = float(f["dir"])
        return dir * (0.35 * t + sin(t * 3.2) * 0.22)

# ---------- 纸屑 ----------

func _spawn_scraps() -> void:
        var cy: float = CAL.position.y + CAL.size.y + _stretch
        for i in 9:
                var dir := Vector2(randf() - 0.5, -randf() * 0.7)
                _scraps.append({
                        "pos": Vector2(CAL.position.x + randf() * CAL.size.x, cy),
                        "vel": dir * (40.0 + 70.0 * randf()),
                        "life": 0.8 + 0.7 * randf(),
                })

func _step_scraps(delta: float) -> void:
        for s in _scraps:
                var p: Vector2 = s["pos"]
                var v: Vector2 = s["vel"]
                s["pos"] = p + v * delta
                s["vel"] = Vector2(v.x, v.y + 180.0 * delta)
                s["life"] = float(s["life"]) - delta
        _scraps = _scraps.filter(func(s): return float(s["life"]) > 0.0)

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control

        func _draw() -> void:
                if game == null:
                        return
                _draw_wall()
                _draw_scraps()
                _draw_calendar()
                _draw_fallen()

        func _draw_wall() -> void:
                # 清晨的屋子：安静的墙面 + 一点点晨光斜进来
                draw_rect(Rect2(0, 0, 640, 360), Color(0.78, 0.71, 0.62), true)
                draw_rect(Rect2(0, 0, 640, 96), Color(0.83, 0.77, 0.68), true)
                var beam := PackedVector2Array([
                        Vector2(470, 0), Vector2(640, 0), Vector2(640, 260), Vector2(400, 40),
                ])
                draw_colored_polygon(beam, Color(1.0, 0.93, 0.78, 0.10))
                # 踢脚线，暗示这是屋内的墙
                draw_rect(Rect2(0, 322, 640, 38), Color(0.60, 0.52, 0.45), true)
                draw_rect(Rect2(0, 322, 640, 3), Color(0.52, 0.44, 0.38), true)

        func _draw_scraps() -> void:
                for s in game._scraps:
                        var p: Vector2 = s["pos"]
                        var life: float = float(s["life"])
                        draw_rect(Rect2(p.x, p.y, 4.0, 3.0),
                                Color(0.96, 0.92, 0.84, clampf(life, 0.0, 1.0)), true)

        func _draw_calendar() -> void:
                # 挂绳 + 钉子（日历有极轻的摆动）
                var sway := sin(float(game._t) * 0.9) * 0.8
                var pivot := Vector2(game.CAL.position.x + game.CAL.size.x * 0.5, game.CAL.position.y - 26.0)
                draw_circle(pivot + Vector2(0, -6.0), 2.2, Color(0.35, 0.30, 0.26))
                draw_set_transform(pivot, deg_to_rad(sway), Vector2.ONE)
                draw_line(Vector2(-14.0, -24.0), Vector2(-8.0, 4.0), game.STRING_COL, 1.2)
                draw_line(Vector2(14.0, -24.0), Vector2(8.0, 4.0), game.STRING_COL, 1.2)

                # 垫在下面的纸页边（越撕越薄的一叠）
                var under_y: float = game.CAL.position.y + game.CAL.size.y
                for i in 3:
                        var uy := under_y + 3.0 + float(i) * 2.5 - float(game._stretch) * 0.06
                        draw_line(Vector2(game.CAL.position.x + 3.0, uy),
                                Vector2(game.CAL.position.x + game.CAL.size.x - 3.0, uy),
                                Color(game.PAPER_UNDER.r, game.PAPER_UNDER.g, game.PAPER_UNDER.b, 0.85 - 0.2 * float(i)), 2.0)

                # 当前页（被拉住时整页变长 + 页面出现绷紧的白痕）
                var h: float = game.CAL.size.y + float(game._stretch)
                var page := Rect2(game.CAL.position.x, game.CAL.position.y, game.CAL.size.x, h)
                # 页影
                draw_rect(Rect2(page.position.x + 5.0, page.position.y + 6.0, page.size.x, page.size.y), Color(0, 0, 0, 0.14), true)
                draw_rect(page, game.PAPER, true)
                draw_rect(page, game.PAPER_EDGE, false, 1.4)
                # 顶部红带：八月
                var band := Rect2(page.position.x, page.position.y, page.size.x, 30.0)
                draw_rect(band, game.RED_BAND, true)
                var bold: FontFile = load(game.FONT_BOLD)
                if bold != null:
                        draw_string(bold, Vector2(page.position.x + 10.0, page.position.y + 21.0), "八月",
                                HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.957, 0.878))
                        draw_string(bold, Vector2(page.position.x + page.size.x - 52.0, page.position.y + 20.0), "AUG.",
                                HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.93, 0.82, 0.85))
                # 大字日期 + 星期
                var serif: FontFile = load(game.FONT_SERIF)
                var reg: FontFile = load(game.FONT_REG)
                var num := String.num_int64(int(game._cur_date))
                if serif != null:
                        draw_string(serif, Vector2(page.position.x + page.size.x * 0.5 - 30.0, page.position.y + 108.0), num,
                                HORIZONTAL_ALIGNMENT_CENTER, 60, 62, game.INK)
                if reg != null:
                        var wd: String = game.WEEKDAY.get(game._cur_date, "")
                        draw_string(reg, Vector2(page.position.x + page.size.x * 0.5 - 40.0, page.position.y + 136.0), "八月%d日 · %s" % [game._cur_date, wd],
                                HORIZONTAL_ALIGNMENT_CENTER, 80, 11, game.INK_SOFT)
                        draw_string(reg, Vector2(page.position.x + 10.0, page.position.y + h - 12.0), "夏末邮政 · 老黄历",
                                HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(game.INK_SOFT.r, game.INK_SOFT.g, game.INK_SOFT.b, 0.7))
                # 绷紧的白痕 + 页角翘起
                if game._stretch > 4.0:
                        var k: float = clampf(float(game._stretch) / game.TEAR_Y, 0.0, 1.0)
                        for i in 3:
                                var ly := page.position.y + h - 10.0 - float(i) * 7.0
                                draw_line(Vector2(page.position.x + 14.0 + float(i) * 6.0, ly),
                                        Vector2(page.position.x + page.size.x - 10.0, ly + 2.0),
                                        Color(game.STRESS.r, game.STRESS.g, game.STRESS.b, 0.25 + 0.3 * k), 1.0)
                        # 被拉出的新纸色（撕口预兆）
                        draw_rect(Rect2(page.position.x, page.position.y + h - game._stretch, page.size.x, game._stretch),
                                game.PAPER_UNDER, false, 1.0)
                # 页角小卷
                draw_arc(Vector2(page.position.x + page.size.x - 10.0, page.position.y + h - 8.0), 7.0, PI * 0.9, PI * 1.75, 10,
                        Color(game.PAPER_EDGE.r, game.PAPER_EDGE.g, game.PAPER_EDGE.b, 0.8), 1.2, true)
                draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

        func _draw_fallen() -> void:
                var serif: FontFile = load(game.FONT_SERIF)
                for f in game._fallen:
                        var t: float = float(f["t"])
                        var num := String.num_int64(int(f["num"]))
                        var fx: float = game.CAL.position.x + game.CAL.size.x * 0.5 + sin(t * 2.6) * 16.0 + float(f["dir"]) * 10.0 * t
                        var fy: float = game._fall_y(t)
                        var rot: float = game._fall_rot(f)
                        var a := 1.0 - clampf((fy - 260.0) / 160.0, 0.0, 1.0)
                        draw_set_transform(Vector2(fx, fy), rot, Vector2.ONE)
                        # 飘落的是半张纸页：撕了一半的碎片
                        draw_rect(Rect2(-34.0, -22.0, 68.0, 44.0),
                                Color(game.PAPER.r, game.PAPER.g, game.PAPER.b, 0.94 * a), true)
                        draw_rect(Rect2(-34.0, -22.0, 68.0, 44.0),
                                Color(game.PAPER_EDGE.r, game.PAPER_EDGE.g, game.PAPER_EDGE.b, 0.8 * a), false, 1.2)
                        draw_rect(Rect2(-34.0, -22.0, 68.0, 8.0),
                                Color(game.RED_BAND.r, game.RED_BAND.g, game.RED_BAND.b, 0.85 * a), true)
                        if serif != null:
                                draw_string(serif, Vector2(-16.0, 14.0), num,
                                        HORIZONTAL_ALIGNMENT_CENTER, 32, 24,
                                        Color(game.INK.r, game.INK.g, game.INK.b, a))
                        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
