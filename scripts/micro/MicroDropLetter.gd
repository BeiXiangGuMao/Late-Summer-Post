extends Control
## 微机关 15：投信入筒（Day 7 · 心跳）
## 王阿婆要给考上学校的孙女寄信。把信拖到投信口，松手——
## 对得越正，落得越顺；「咕咚」一声，邮筒跳了一下。
## 全程序化绘制；阿萤在旁边看着。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const SLOT_CENTER := Vector2(430, 118)     # 投信口中心
const SLOT_SIZE := Vector2(66, 13)
const SLOT_TOLERANCE := 30.0
const LETTER_HOME := Vector2(120, 232)
const LETTER_SIZE := Vector2(64, 44)

const BOX_RED := Color(0.78, 0.26, 0.22)
const BOX_RED_DARK := Color(0.62, 0.20, 0.18)
const BOX_RED_LIGHT := Color(0.88, 0.36, 0.30)
const SLOT := Color(0.12, 0.08, 0.07)
const PAPER := Color(1.0, 0.96, 0.9)
const PAPER_EDGE := Color(0.8, 0.68, 0.52)
const GRAMA := Color(0.72, 0.6, 0.5)       # 王阿婆配色

var _letter_pos := LETTER_HOME
var _dragging := false
var _inserted := false
var _dropped := false
var _perfect := false
var _bump := 0.0            # 落底时邮筒轻震
var _heart_t := 0.0         # 心跳波纹
var _finishing := false
var _t := 0.0
var _scene: SceneDraw
var _hint: Label
var _prog: Label

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.08, 0.07, 0.06, 0.45)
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
        _hint.text = "把信拖到投信口，对准了再松手"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "王阿婆 · 给孙女的挂号信"
        add_child(_prog)

        var credit := Label.new()
        credit.text = "邮筒是邮局的心脏——阿萤语，未经医学证实"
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
        if _dropped:
                _heart_t += delta
        if _bump > 0.0:
                _bump = maxf(0.0, _bump - delta * 3.0)
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if _finishing or _inserted:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        var lp: Rect2 = Rect2(_letter_pos - LETTER_SIZE / 2.0, LETTER_SIZE)
                        if lp.has_point(event.position):
                                _dragging = true
                                AudioManager.play_sfx("paper", -14.0)
                        else:
                                _hint.text = "拿信，不是拿空气。手放在信封上。"
                else:
                        if _dragging:
                                _try_insert()
                        _dragging = false
        elif event is InputEventMouseMotion and _dragging:
                _letter_pos = event.position

func _try_insert() -> void:
        var d := _letter_pos.distance_to(SLOT_CENTER)
        if d > SLOT_TOLERANCE:
                # 弹回
                _hint.text = "没对准。信不怕重投，怕投歪——再来一次。"
                var tw := create_tween()
                tw.tween_property(self, "_letter_pos", LETTER_HOME, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
                return
        _inserted = true
        _perfect = d < 10.0
        # 信滑入投信口
        var tw2 := create_tween().set_parallel(true)
        tw2.tween_property(self, "_letter_pos", SLOT_CENTER + Vector2(0, 4), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        tw2.tween_property(self, "_letter_rot", -18.0, 0.28)
        tw2.chain().tween_callback(_on_swallowed)

var _letter_rot := 0.0

func _set_letter_rot(v: float) -> void:
        _letter_rot = v

func _on_swallowed() -> void:
        # 停顿半秒，然后落底
        var tw := create_tween()
        tw.tween_interval(0.55)
        tw.tween_callback(func():
                _dropped = true
                _heart_t = 0.0
                _bump = 1.0
                AudioManager.play_sfx("plop", -8.0)
                AudioManager.play_sfx("stamp", -16.0)
        )
        tw.tween_interval(1.0)
        tw.tween_callback(func():
                if _perfect:
                        _hint.text = "正中。一次到位——阿萤：「听到了吗！咕咚！心跳！」"
                else:
                        _hint.text = "歪着挤进去的……也响了。阿萤：「它跳了一下！它跳了一下！」"
                _prog.text = "已投递 · 待邮车取件"
        )
        tw.tween_interval(1.8)
        tw.tween_property(self, "modulate:a", 0.0, 0.55)
        tw.tween_callback(func(): finished.emit())

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control

        func _draw() -> void:
                if game == null:
                        return
                # 巷子
                draw_rect(Rect2(0, 300, 640, 60), Color(0.32, 0.28, 0.24, 0.9), true)
                draw_rect(Rect2(0, 0, 640, 70), Color(0.42, 0.5, 0.6, 0.35), true)
                # 树荫
                draw_circle(Vector2(150, 60), 70.0, Color(0.25, 0.35, 0.22, 0.30))
                draw_circle(Vector2(230, 40), 50.0, Color(0.25, 0.35, 0.22, 0.25))

                # 王阿婆（简笔）
                _draw_grama(Vector2(120, 236))

                # 邮筒
                var bump: float = sin(game._bump * 10.0) * 3.0 * game._bump
                var bx := Vector2(430, 190 + bump)
                var sz := Vector2(140, 208)
                var body := Rect2(bx - sz / 2.0, sz)
                draw_rect(Rect2(body.position.x - 9.0, body.position.y - 16.0, body.size.x + 18.0, 18.0), game.BOX_RED_DARK, true)
                var stripes := 6
                for i in stripes:
                        var k := float(i) / float(stripes)
                        var col: Color = game.BOX_RED_DARK.lerp(game.BOX_RED_LIGHT, 0.35 + 0.65 * sin(k * PI))
                        draw_rect(Rect2(body.position.x + body.size.x * k, body.position.y, body.size.x / stripes + 1.0, body.size.y), col, true)
                draw_line(Vector2(body.position.x, body.position.y + body.size.y * 0.62), Vector2(body.position.x + body.size.x, body.position.y + body.size.y * 0.62), game.BOX_RED_DARK, 2.5)
                draw_rect(Rect2(body.position.x - 10.0, body.position.y + body.size.y, body.size.x + 20.0, 12.0), Color(0.3, 0.28, 0.26), true)
                # 投信口 + 目标提示
                var slot := Rect2(game.SLOT_CENTER.x - game.SLOT_SIZE.x / 2.0, game.SLOT_CENTER.y - game.SLOT_SIZE.y / 2.0, game.SLOT_SIZE.x, game.SLOT_SIZE.y)
                draw_rect(slot, game.SLOT, true)
                draw_rect(slot, game.BOX_RED_DARK, false, 2.0)
                if not game._inserted:
                        var pulse := 0.2 + 0.12 * sin(game._t * 2.4)
                        draw_arc(game.SLOT_CENTER, 26.0, 0, TAU, 30, Color(1.0, 0.957, 0.878, pulse), 1.4)
                # 落底心跳波纹
                if game._dropped:
                        var ht := fmod(game._heart_t, 0.9) / 0.9
                        var hr := 10.0 + ht * 44.0
                        draw_arc(game.SLOT_CENTER, hr, 0, TAU, 30, Color(1.0, 0.6, 0.5, 0.5 * (1.0 - ht)), 2.0)

                # 信封（跟随 / 已插入则隐藏）
                if not game._inserted:
                        _draw_letter(game._letter_pos, 0.0)
                elif game._letter_rot < -10.0 and game._heart_t < 0.15:
                        _draw_letter(game.SLOT_CENTER + Vector2(0, 2), game._letter_rot)

        func _draw_grama(p: Vector2) -> void:
                # 身体
                draw_circle(p + Vector2(0, -26), 15.0, game.GRAMA)          # 头
                draw_circle(p + Vector2(-4, -30), 3.0, Color(0.35, 0.3, 0.26))
                draw_circle(p + Vector2(4, -30), 3.0, Color(0.35, 0.3, 0.26))
                draw_arc(p + Vector2(0, -22), 5.0, PI * 0.15, PI * 0.85, 10, Color(0.4, 0.32, 0.28), 1.4)
                draw_polygon(
                        PackedVector2Array([p + Vector2(-14, -10), p + Vector2(14, -10), p + Vector2(18, 34), p + Vector2(-18, 34)]),
                        PackedColorArray([Color(0.45, 0.42, 0.5)])
                )
                draw_line(p + Vector2(-10, 34), p + Vector2(-10, 52), Color(0.35, 0.32, 0.3), 4.0)
                draw_line(p + Vector2(10, 34), p + Vector2(10, 52), Color(0.35, 0.32, 0.3), 4.0)
                # 拐杖
                draw_line(p + Vector2(24, -14), p + Vector2(28, 50), Color(0.4, 0.28, 0.16), 3.0)
                draw_circle(p + Vector2(24, -16), 3.5, Color(0.4, 0.28, 0.16))
                # 招手的另一只手
                draw_line(p + Vector2(14, -6), p + Vector2(30, -18), game.GRAMA.darkened(0.1), 4.0)

        func _draw_letter(pos: Vector2, rot: float) -> void:
                draw_set_transform(pos, deg_to_rad(rot), Vector2.ONE)
                var sz: Vector2 = game.LETTER_SIZE
                draw_rect(Rect2(-sz.x / 2.0, -sz.y / 2.0, sz.x, sz.y), game.PAPER, true)
                draw_rect(Rect2(-sz.x / 2.0, -sz.y / 2.0, sz.x, sz.y), game.PAPER_EDGE, false, 1.5)
                draw_line(Vector2(-sz.x / 2.0 + 4, -sz.y / 2.0 + 12), Vector2(sz.x / 2.0 - 4, -sz.y / 2.0 + 12), game.PAPER_EDGE, 1.0)
                draw_line(Vector2(-sz.x / 2.0 + 4, -sz.y / 2.0 + 18), Vector2(sz.x / 2.0 - 10, -sz.y / 2.0 + 18), game.PAPER_EDGE, 1.0)
                # 邮票角
                draw_rect(Rect2(sz.x / 2.0 - 14, -sz.y / 2.0 + 4, 10, 10), Color(0.72, 0.36, 0.30, 0.9), true)
                draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
