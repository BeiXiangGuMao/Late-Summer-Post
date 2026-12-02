extends Control
## 微机关 14：擦邮筒（Day 7 · 红色的邮筒）
## 「掉漆的地方，我给它擦得亮一点，这样就看不出来了。」
## 玩法：按住抹布在掉漆斑上来回擦——每块斑独立进度，擦亮一块泛一次光。
## 三块全亮后，整只邮筒做一次光泽扫过。水痕拖尾渐隐。
## 全程序化绘制。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const BOX_CENTER := Vector2(330, 178)
const BOX_SIZE := Vector2(150, 224)      # 筒身
const NEED_PER_SPOT := 430.0

const BOX_RED := Color(0.78, 0.26, 0.22)
const BOX_RED_DARK := Color(0.62, 0.20, 0.18)
const BOX_RED_LIGHT := Color(0.88, 0.36, 0.30)
const CHIP_BASE := Color(0.55, 0.34, 0.24)   # 掉漆露出的旧层
const SLOT := Color(0.12, 0.08, 0.07)
const CLOTH := Color(0.9, 0.9, 0.86)
const BUCKET := Color(0.5, 0.62, 0.68)

## 掉漆斑：中心（相对筒身中心）+ 半径
const SPOTS := [
        { "off": Vector2(-34, -62), "r": 22.0 },
        { "off": Vector2(30, -10), "r": 26.0 },
        { "off": Vector2(-24, 64), "r": 24.0 },
]

var _spot_progress := [0.0, 0.0, 0.0]
var _done := 0
var _polishing := false
var _cloth_pos := Vector2(200, 250)
var _trail := []
var _gloss := 0.0               # 完成后的光泽扫过 0..1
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
        _hint.text = "按住抹布，在掉漆的地方来回擦"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "擦亮 0 / 3"
        add_child(_prog)

        var credit := Label.new()
        credit.text = "全镇最后一只红色邮筒 · 登记编号 058"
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
        elif event is InputEventMouseMotion and _polishing:
                var d: float = (event.position - _cloth_pos).length()
                if d > 0.5:
                        _trail.append({ "pos": _cloth_pos, "life": 0.55 })
                        var hit := _spot_at(event.position)
                        if hit >= 0 and _spot_progress[hit] < 1.0:
                                _spot_progress[hit] = minf(_spot_progress[hit] + d / NEED_PER_SPOT, 1.0)
                                if _spot_progress[hit] >= 1.0:
                                        _spot_done(hit)
                _cloth_pos = event.position

func _spot_at(p: Vector2) -> int:
        for i in SPOTS.size():
                var c: Vector2 = BOX_CENTER + SPOTS[i].get("off")
                if p.distance_to(c) <= float(SPOTS[i].get("r")) + 12.0:
                        return i
        return -1

func _spot_done(i: int) -> void:
        _done += 1
        _prog.text = "擦亮 %d / 3" % _done
        AudioManager.play_sfx("chime", -14.0)
        var lines := [
                "亮了！这一块，一点都看不出来了。",
                "又亮一块。邮筒自己知道。",
                "三块全亮了。它以为自己是新的了。",
        ]
        _hint.text = String(lines[mini(_done - 1, 2)])
        if _done >= SPOTS.size():
                _finishing = true
                var tw := create_tween()
                tw.tween_property(self, "_gloss", 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
                tw.tween_interval(0.4)
                tw.tween_property(self, "modulate:a", 0.0, 0.55)
                tw.tween_callback(func(): finished.emit())

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control

        func _draw() -> void:
                if game == null:
                        return
                var c: Vector2 = game.BOX_CENTER
                var sz: Vector2 = game.BOX_SIZE
                var body := Rect2(c - sz / 2.0, sz)
                # 巷子地面
                draw_rect(Rect2(0, 290, 640, 70), Color(0.32, 0.28, 0.24, 0.9), true)
                # 顶盖
                draw_rect(Rect2(body.position.x - 10.0, body.position.y - 18.0, body.size.x + 20.0, 20.0), game.BOX_RED_DARK, true)
                draw_rect(Rect2(body.position.x - 14.0, body.position.y - 22.0, body.size.x + 28.0, 8.0), game.BOX_RED_DARK.darkened(0.15), true)
                # 筒身（纵向渐变模拟圆柱）
                var stripes := 6
                for i in stripes:
                        var k := float(i) / float(stripes)
                        var col: Color = game.BOX_RED_DARK.lerp(game.BOX_RED_LIGHT, 0.35 + 0.65 * sin(k * PI))
                        draw_rect(Rect2(body.position.x + body.size.x * k, body.position.y, body.size.x / stripes + 1.0, body.size.y), col, true)
                # 腰线
                draw_line(Vector2(body.position.x, body.position.y + body.size.y * 0.62), Vector2(body.position.x + body.size.x, body.position.y + body.size.y * 0.62), game.BOX_RED_DARK, 2.5)
                # 投信口
                var slot := Rect2(body.get_center().x - 34.0, body.position.y + 26.0, 68.0, 13.0)
                draw_rect(slot, game.SLOT, true)
                draw_rect(slot, game.BOX_RED_DARK, false, 2.0)
                # 底座
                draw_rect(Rect2(body.position.x - 12.0, body.position.y + body.size.y, body.size.x + 24.0, 14.0), Color(0.3, 0.28, 0.26), true)
                # 掉漆斑（擦亮进度）
                for i in game.SPOTS.size():
                        var sp: Dictionary = game.SPOTS[i]
                        var sc: Vector2 = c + sp.get("off")
                        var sr: float = sp.get("r")
                        var prog: float = game._spot_progress[i]
                        var pts := PackedVector2Array()
                        for s in 12:
                                var a := TAU * float(s) / 12.0
                                var wob := 1.0 + 0.3 * sin(a * 2.4 + float(i) * 1.7)
                                pts.append(sc + Vector2(cos(a), sin(a)) * sr * wob)
                        var base: Color = game.CHIP_BASE.lerp(game.BOX_RED_LIGHT, prog)
                        draw_colored_polygon(pts, base)
                        if prog > 0.0:
                                # 擦亮后的高光点
                                draw_circle(sc + Vector2(-sr * 0.3, -sr * 0.35), sr * 0.22 * prog, Color(1.0, 0.85, 0.7, 0.5 * prog))
                        # 未完成提示虚圈
                        if prog < 1.0:
                                draw_arc(sc, sr + 7.0, 0, TAU, 26, Color(1.0, 0.957, 0.878, 0.22 + 0.1 * sin(game._t * 2.0 + float(i))), 1.2)
                # 完成后的光泽扫过（斜向亮带）
                if game._gloss > 0.0:
                        var gx := lerpf(-200.0, 700.0, game._gloss)
                        for i in 3:
                                draw_line(Vector2(gx + float(i) * 16.0, 40.0), Vector2(gx - 90.0 + float(i) * 16.0, 310.0), Color(1.0, 0.9, 0.85, 0.16 - float(i) * 0.04), 10.0)
                # 水桶 + 抹布轨迹 + 抹布
                draw_rect(Rect2(70, 240, 52, 44), game.BUCKET, true)
                draw_rect(Rect2(70, 240, 52, 44), Color(0.35, 0.45, 0.5), false, 2.0)
                draw_arc(Vector2(96, 236), 16.0, PI, TAU, 20, Color(0.6, 0.6, 0.58), 2.0)
                for tr in game._trail:
                        var la: float = clampf(float(tr["life"]) / 0.55, 0.0, 1.0)
                        draw_circle(tr["pos"], 8.0, Color(0.95, 0.97, 1.0, 0.10 * la))
                var cp: Vector2 = game._cloth_pos
                draw_circle(cp, 12.0, game.CLOTH)
                draw_circle(cp, 12.0, Color(0.65, 0.63, 0.58, 0.5), false, 1.2)
                draw_line(cp + Vector2(-6, 8), cp + Vector2(6, 8), Color(0.7, 0.68, 0.62, 0.6), 1.4)
