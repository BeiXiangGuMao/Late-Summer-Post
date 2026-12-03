extends Control
## 微机关 17：听蝉（Day 9 · 蝉声变小的日子）
## 「午后，蝉声忽然停了。整个村子安静得像被按下了暂停。三秒钟。」
## 玩法：按住屏幕闭上眼睛听——声波一圈圈从树冠荡开；听够的那一刻，
## 蝉声戛然而止，涟漪收回树里，风也放轻。三秒之后，蝉声回来（低了半度，
## 由时间轴的 cicada_low 接棒）。全程无失败；手感 = 安静地、不放手。
## 全程序化绘制，无美术依赖。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

## 场景布局（640×360）
const TREE_CENTER := Vector2(148, 96)     # 树冠中心（声源）
const SKY_TOP := Color(0.99, 0.90, 0.76)
const SKY_BOTTOM := Color(1.0, 0.957, 0.878)
const FIELD_A := Color(0.62, 0.72, 0.44)
const FIELD_B := Color(0.52, 0.64, 0.38)
const ROAD := Color(0.82, 0.74, 0.62)
const TRUNK := Color(0.42, 0.32, 0.24)
const LEAF := Color(0.36, 0.50, 0.30)
const LEAF_DARK := Color(0.28, 0.42, 0.26)
const RING := Color(0.98, 0.78, 0.42)
const WIND := Color(1.0, 0.98, 0.90, 0.5)
const GAGE_BG := Color(1.0, 0.96, 0.88, 0.22)
const GAGE_ON := Color(0.97, 0.66, 0.30)
const STILL := Color(0.16, 0.18, 0.20)    # 蝉停时的暗幕

const HOLD_TIME := 3.0                    # 听满所需秒数
const STILL_TIME := 1.9                   # 蝉停定格时长

var _phase := 0            # 0 听（按住） / 1 蝉停定格 / 2 淡出
var _t := 0.0
var _hear := 0.0           # 听见计量 0→1
var _holding := false
var _still_t := 0.0
var _fade := 0.0
var _wind_t := 0.0
var _hint: Label
var _prog: Label
var _scene: SceneDraw

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.08, 0.09, 0.11, 0.42)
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
        _hint.text = "按住屏幕，闭上眼睛听——"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.90, 0.84, 0.72), -30)
        _prog.text = "午后 · 蝉声正盛"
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
        _wind_t += delta * (0.35 if _phase == 1 else 1.0)
        if _phase == 0:
                # 按住 = 听见；松手缓缓回落（不失败，只是回到「还没听够」）
                if _holding:
                        _hear = minf(_hear + delta / HOLD_TIME, 1.0)
                else:
                        _hear = maxf(_hear - delta * 0.30, 0.0)
                _prog.text = "听见 %d%%" % int(_hear * 100.0)
                if _hear >= 1.0:
                        _phase = 1
                        _still_t = 0.0
                        _hint.text = "……"
                        _prog.text = "一秒……"
                        AudioManager.play_sfx("click", -14.0)
        elif _phase == 1:
                _still_t += delta
                if _still_t > 0.8:
                        _prog.text = "两秒……"
                if _still_t > 1.4:
                        _prog.text = "三秒……"
                if _still_t >= STILL_TIME:
                        _phase = 2
                        _hint.text = "蝉声回来了。低了半度。"
                        _prog.text = "整个村子安静了三秒钟"
                        var tw := create_tween()
                        tw.tween_property(self, "modulate:a", 0.0, 0.55)
                        tw.tween_callback(_emit_finished)
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if _phase != 0:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                _holding = event.pressed
        elif event is InputEventMouseMotion and _holding:
                pass  # 按住即可，不需要移动

func _emit_finished() -> void:
        finished.emit()

## 声波收拢系数：蝉停时涟漪被「吸」回树里
func ring_fold() -> float:
        if _phase == 0:
                return 0.0
        return clampf(_still_t / 0.5, 0.0, 1.0)

## 听见时的专注程度（按住时画面轻微收紧）
func focus() -> float:
        return _hear if _phase == 0 else 1.0

## 蝉停暗幕浓度
func stillness() -> float:
        if _phase == 0:
                return 0.0
        return clampf(_still_t / 0.6, 0.0, 1.0)

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control
        var _seed := 5.1

        func _draw() -> void:
                if game == null:
                        return
                _draw_sky()
                _draw_field()
                _draw_tree()
                _draw_rings()
                _draw_wind()
                _draw_gauge()
                _draw_breath()

        func _draw_sky() -> void:
                # 暖色天空：上深下浅两个色带 + 午后的太阳
                draw_rect(Rect2(0, 0, 640, 210), game.SKY_TOP, true)
                draw_rect(Rect2(0, 110, 640, 100), game.SKY_BOTTOM, true)
                draw_circle(Vector2(548, 58), 26.0, Color(1.0, 0.90, 0.66, 0.85))
                draw_circle(Vector2(548, 58), 34.0, Color(1.0, 0.90, 0.66, 0.22))

        func _draw_field() -> void:
                # 稻田两色带 + 稻穗短线的摇曳
                var sway: float = sin(float(game._wind_t) * 1.4) * 2.2
                draw_rect(Rect2(0, 210, 640, 92), game.FIELD_A, true)
                draw_rect(Rect2(0, 250, 640, 52), game.FIELD_B, true)
                var t: float = float(game._wind_t)
                for i in 46:
                        var gx: float = 8.0 + float(i) * 14.0 + sin(float(i) * 2.7) * 4.0
                        var gy: float = 218.0 + fmod(float(i) * 13.7, 34.0)
                        var lean: float = sway + sin(t * 2.0 + float(i)) * 1.2
                        draw_line(Vector2(gx, gy), Vector2(gx + lean, gy - 9.0),
                                Color(0.38, 0.52, 0.30, 0.7), 1.2)
                # 路面
                draw_rect(Rect2(0, 302, 640, 58), game.ROAD, true)
                draw_line(Vector2(0, 302), Vector2(640, 302), Color(0.55, 0.46, 0.36, 0.55), 1.4)

        func _draw_tree() -> void:
                var c: Vector2 = game.TREE_CENTER
                # 树干 + 三团树冠（被暗幕压暗）
                var still_a: float = float(game.stillness())
                var leaf_col := Color(game.LEAF.r, game.LEAF.g, game.LEAF.b, 1.0 - 0.35 * still_a)
                var dark_col := Color(game.LEAF_DARK.r, game.LEAF_DARK.g, game.LEAF_DARK.b, 1.0 - 0.35 * still_a)
                draw_line(Vector2(c.x - 7.0, 262.0), Vector2(c.x, c.y + 22.0), game.TRUNK, 10.0)
                draw_line(Vector2(c.x + 2.0, 250.0), Vector2(c.x + 20.0, c.y + 34.0), game.TRUNK, 5.0)
                # 树冠：三团圆错位，轻微呼吸
                var br: float = 1.0 + 0.02 * sin(float(game._t) * 1.1)
                draw_circle(c + Vector2(-30, 8), 34.0 * br, dark_col)
                draw_circle(c + Vector2(30, 2), 30.0 * br, dark_col)
                draw_circle(c + Vector2(0, -12), 38.0 * br, leaf_col)

        func _draw_rings() -> void:
                # 蝉声涟漪：从树冠一圈圈荡开；蝉停时全部收回
                var fold: float = float(game.ring_fold())
                var focus: float = float(game.focus())
                var t: float = float(game._t)
                var base_speed: float = 0.5 + 0.35 * focus
                for i in 5:
                        var cyc: float = fmod(t * base_speed + float(i) * 0.23, 1.0)
                        var r: float = (14.0 + cyc * 150.0) * (1.0 - fold)
                        var a: float = (1.0 - cyc) * (0.42 - 0.10 * float(i) * 0.18) * (1.0 - fold)
                        if a < 0.01 or r < 1.0:
                                continue
                        var w: float = 1.2 + 1.6 * (1.0 - cyc)
                        var pts := PackedVector2Array()
                        for s in 26:
                                var ang: float = TAU * float(s) / 26.0
                                var wob: float = 1.0 + 0.05 * sin(ang * 3.0 + float(i) + t * 2.0)
                                pts.append(Vector2(game.TREE_CENTER) + Vector2(cos(ang), sin(ang)) * r * wob)
                        draw_polyline(_close_pts(pts), Color(game.RING.r, game.RING.g, game.RING.b, a), w, true)

        func _draw_wind() -> void:
                # 风从稻田上滚过去：三条流动虚线，蝉停时放轻
                var still_a: float = float(game.stillness())
                var t: float = float(game._wind_t)
                for row in 3:
                        var y: float = 226.0 + float(row) * 22.0
                        var off: float = fmod(t * (26.0 - 16.0 * float(row) * 0.4), 240.0)
                        var a: float = 0.42 - 0.30 * still_a
                        for seg in 5:
                                var x0: float = -120.0 + off + float(seg) * 150.0 + float(row) * 34.0
                                draw_line(Vector2(x0, y), Vector2(x0 + 44.0, y),
                                        Color(game.WIND.r, game.WIND.g, game.WIND.b, a), 1.4)

        func _draw_gauge() -> void:
                # 底部「听见」圆环计量
                if game._phase != 0:
                        return
                var c := Vector2(320, 296)
                var hear: float = float(game._hear)
                draw_arc(c, 20.0, 0, TAU, 36, game.GAGE_BG, 3.0, true)
                if hear > 0.005:
                        var from := -PI / 2.0
                        draw_arc(c, 20.0, from, from + TAU * hear, 40,
                                Color(game.GAGE_ON.r, game.GAGE_ON.g, game.GAGE_ON.b, 0.9), 3.0, true)
                        draw_circle(c, 5.0 + 2.0 * hear,
                                Color(game.GAGE_ON.r, game.GAGE_ON.g, game.GAGE_ON.b, 0.55 + 0.3 * hear))

        func _draw_breath() -> void:
                # 蝉停的三秒：中央三颗呼吸点，一颗一颗亮起来
                if game._phase != 1:
                        return
                var still: float = float(game._still_t)
                var c := Vector2(320, 132)
                for i in 3:
                        var on_at: float = 0.25 + float(i) * 0.55
                        var k: float = clampf((still - on_at) / 0.45, 0.0, 1.0)
                        if k <= 0.0:
                                continue
                        var p := c + Vector2(float(i) * 30.0 - 30.0, 0)
                        var pulse: float = 0.75 + 0.25 * sin(float(game._t) * 3.0 + float(i))
                        draw_circle(p, 4.5 * (0.6 + 0.4 * k), Color(1.0, 0.957, 0.878, 0.85 * k * pulse))
                # 安静不是死寂：一条极轻的风线还在飘
                var off: float = fmod(float(game._wind_t) * 14.0, 200.0)
                draw_line(Vector2(220 + off, 160), Vector2(268 + off, 160),
                        Color(game.WIND.r, game.WIND.g, game.WIND.b, 0.20), 1.2)

        func _close_pts(pts: PackedVector2Array) -> PackedVector2Array:
                var out := pts.duplicate()
                out.append(pts[0])
                return out
