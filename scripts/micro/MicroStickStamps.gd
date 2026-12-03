extends Control
## 微机关 21：贴邮票（Day 13 · 等我这个夏天结束 / 台风前夜）
## 「她坐在桌前，正在往一封信上贴邮票——一张，一张，又一张。
##   她把邮票本里攒了三年的邮票，全部贴了上去。」
## 玩法：从邮票本的最后一页把邮票一枚一枚揭下来，拖到信封上贴好；
## 七枚贴满，信封穿上三年攒下的铠甲，最后一枚是办大事的萤火虫邮票。
## 台灯光圈里完成，全程无失败；手感 = 轻、稳、郑重。
## 全程序化绘制，无美术依赖。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

## 布局（640×360）
const ENVELOPE := Rect2(196, 52, 248, 168)
const SLOTS := [Vector2(232, 82), Vector2(302, 76), Vector2(372, 82), Vector2(424, 98),
        Vector2(228, 150), Vector2(242, 196), Vector2(414, 182)]
const STRIP := Rect2(118, 284, 404, 62)
const STRIP_X0 := 150.0
const STRIP_STEP := 56.0
const STAMP_W := 42.0
const STAMP_H := 50.0

## 色板
const DESK := Color(0.42, 0.33, 0.28)
const DESK_DARK := Color(0.33, 0.25, 0.21)
const PAPER := Color(1.0, 0.957, 0.878)
const PAPER_STRIP := Color(0.96, 0.91, 0.82)
const PAPER_EDGE := Color(0.62, 0.53, 0.42)
const INK := Color(0.23, 0.20, 0.16)
const INK_SOFT := Color(0.45, 0.38, 0.30)
const RED_BOX := Color(0.80, 0.30, 0.24)
const Y1 := Color(0.55, 0.68, 0.66)     # 第一年 · 青灰绿
const Y2 := Color(0.86, 0.63, 0.36)     # 第二年 · 蜜糖
const Y3 := Color(0.80, 0.44, 0.38)     # 第三年 · 暖红
const FIREFLY_BG := Color(0.28, 0.42, 0.33)
const GLOW := Color(1.0, 0.91, 0.62)
const LAMP := Color(1.0, 0.90, 0.70)

## 每贴一枚的碎碎念（贴第 N 枚后显示）
const FLAVORS := [
        "第一年的邮票。那时她还不知道，要寄给谁。",
        "一张，一张。像在给信穿上铠甲。",
        "第二年的。背胶有点干了，多压了两遍才贴牢。",
        "信封慢慢亮了起来。",
        "第三年的。攒够三年，就能寄到任何地方。",
        "还差最后一张。",
        "最后一枚——萤火虫邮票。办大事用的，她一直没舍得。",
]

var _stamps: Array = []      # [{kind:int, year:String, val:String, state:int, pos:Vector2, home:Vector2, rot:float}]
var _slot_used := [false, false, false, false, false, false, false]
var _drag_id := -1
var _grab := Vector2.ZERO
var _count := 0
var _phase := 0              # 0 贴邮票 / 1 定格 / 2 淡出
var _t := 0.0
var _hold_t := 0.0
var _second_shown := false
var _chimed := false
var _flash := 0.0
var _hint: Label
var _prog: Label
var _scene: SceneDraw

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.04, 0.04, 0.05, 0.5)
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
        _hint = _make_label(bold, 14, Color(1.0, 0.957, 0.878), -134)
        _hint.text = "把邮票一枚一枚揭下来，贴到信封上——"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.90, 0.84, 0.72), -106)
        _prog.text = "台灯的光圈里，信封安静地等着。"
        add_child(_prog)

        _init_stamps()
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

func _init_stamps() -> void:
        # 六张年票 + 一枚萤火虫（kind：0/1 第一年山 · 2/3 第二年浪 · 4/5 第三年日 · 6 萤火虫）
        var kinds := [0, 1, 2, 3, 4, 5, 6]
        var years := ["第一年", "第一年", "第二年", "第二年", "第三年", "第三年", "第三年"]
        var vals := ["8分", "8分", "8分", "8分", "8分", "8分", "80分"]
        for i in 7:
                var home := Vector2(STRIP_X0 + float(i) * STRIP_STEP, STRIP.position.y + STRIP.size.y * 0.5 - 4.0)
                _stamps.append({
                        "kind": kinds[i],
                        "year": years[i],
                        "val": vals[i],
                        "state": 0,
                        "pos": home,
                        "home": home,
                        "rot": 0.0,
                })

func _stamp_rect(p: Vector2) -> Rect2:
        return Rect2(p.x - STAMP_W * 0.5, p.y - STAMP_H * 0.5, STAMP_W, STAMP_H)

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if _phase != 0:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        var pos: Vector2 = event.position
                        for i in 7:
                                var st: Dictionary = _stamps[i]
                                if int(st["state"]) != 0:
                                        continue
                                var r := _stamp_rect(st["pos"]).grow(6.0)
                                if r.has_point(pos):
                                        _drag_id = i
                                        st["state"] = 1
                                        _grab = pos - st["pos"]
                                        break
                else:
                        if _drag_id >= 0:
                                _on_release()
        elif event is InputEventMouseMotion and _drag_id >= 0:
                var st: Dictionary = _stamps[_drag_id]
                st["pos"] = event.position - _grab

func _on_release() -> void:
        var st: Dictionary = _stamps[_drag_id]
        var pos: Vector2 = st["pos"]
        var inside := ENVELOPE.grow(10.0).has_point(pos)
        if inside:
                var best := -1
                var best_d := 1e9
                for s in SLOTS.size():
                        if bool(_slot_used[s]):
                                continue
                        var d: float = Vector2(SLOTS[s]).distance_to(pos)
                        if d < best_d:
                                best_d = d
                                best = s
                if best >= 0:
                        _stick(best)
                        _drag_id = -1
                        return
        # 没贴到信封上：邮票轻轻飘回邮票本
        st["state"] = 0
        var tw := create_tween()
        var from: Vector2 = st["pos"]
        var home: Vector2 = st["home"]
        tw.tween_method(func(v: Vector2): st["pos"] = v, from, home, 0.4)\
                .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        _drag_id = -1

func _stick(slot_i: int) -> void:
        var st: Dictionary = _stamps[_drag_id]
        st["state"] = 2
        st["rot"] = deg_to_rad(randf_range(-5.0, 5.0))
        _slot_used[slot_i] = true
        var tw := create_tween()
        var from: Vector2 = st["pos"]
        var target: Vector2 = SLOTS[slot_i]
        tw.tween_method(func(v: Vector2): st["pos"] = v, from, target, 0.22)\
                .set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        AudioManager.play_sfx("paper", -6.0)
        _count += 1
        _prog.text = String(FLAVORS[_count - 1]) + ("（贴上 × %d / 7）" % _count)
        if _count >= 7:
                _begin_finale()

func _begin_finale() -> void:
        _phase = 1
        _hold_t = 0.0
        _flash = 1.0
        _hint.text = ""
        _prog.text = "邮资够了。三年的邮票，给信穿上了一整件铠甲。"

func _emit_finished() -> void:
        finished.emit()

# ---------- 每帧 ----------

func _process(delta: float) -> void:
        _t += delta
        if _phase == 1:
                _flash = maxf(0.0, _flash - delta * 0.55)
                _hold_t += delta
                if _hold_t >= 0.55 and not _chimed:
                        AudioManager.play_sfx("chime", -8.0)
                        _chimed = true
                if _hold_t >= 1.4 and not _second_shown:
                        _second_shown = true
                        _prog.text = "寄到天上的信，要贴很多很多邮票哦。"
                if _hold_t > 3.2:
                        _phase = 2
                        var tw := create_tween()
                        tw.tween_property(self, "modulate:a", 0.0, 0.55)
                        tw.tween_callback(_emit_finished)
        _scene.queue_redraw()

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control

        func _draw() -> void:
                if game == null:
                        return
                _draw_desk()
                _draw_strip()
                _draw_envelope()
                # 贴好的邮票（在信封之上）
                for i in 7:
                        var st: Dictionary = game._stamps[i]
                        if int(st["state"]) == 2:
                                _draw_stamp(st, false)
                # 定格暖光
                if float(game._flash) > 0.01:
                        var fa: float = float(game._flash)
                        draw_rect(Rect2(0, 0, 640, 360), Color(game.LAMP.r, game.LAMP.g, game.LAMP.b, 0.16 * fa), true)
                # 拖拽中的邮票画在最上层
                for i in 7:
                        var st: Dictionary = game._stamps[i]
                        if int(st["state"]) == 1:
                                _draw_stamp(st, true)

        func _draw_desk() -> void:
                # 深夜书桌 + 台灯光圈（同心暖圆由亮到暗）
                draw_rect(Rect2(0, 0, 640, 360), game.DESK_DARK, true)
                draw_rect(Rect2(0, 320, 640, 40), game.DESK, true)
                var center := Vector2(320, 128)
                for i in 9:
                        var r := 250.0 - float(i) * 26.0
                        var a := 0.045 + 0.012 * float(i)
                        draw_circle(center, r, Color(game.LAMP.r, game.LAMP.g, game.LAMP.b, a))
                # 桌面木纹
                for i in 4:
                        var wy := 332.0 + float(i) * 8.0
                        draw_line(Vector2(0, wy), Vector2(640, wy),
                                Color(0.0, 0.0, 0.0, 0.10), 1.0)

        func _draw_strip() -> void:
                # 邮票本最后一页
                draw_rect(Rect2(game.STRIP.position + Vector2(4, 5), game.STRIP.size), Color(0, 0, 0, 0.18), true)
                draw_rect(game.STRIP, game.PAPER_STRIP, true)
                draw_rect(game.STRIP, game.PAPER_EDGE, false, 1.2)
                var reg: FontFile = load(game.FONT_REG)
                if reg != null:
                        draw_string(reg, Vector2(game.STRIP.position.x + 10.0, game.STRIP.position.y + 14.0),
                                "邮票本 · 最后一页", HORIZONTAL_ALIGNMENT_LEFT, -1, 9,
                                Color(game.INK_SOFT.r, game.INK_SOFT.g, game.INK_SOFT.b, 0.75))

        func _draw_envelope() -> void:
                var e: Rect2 = game.ENVELOPE
                draw_rect(Rect2(e.position + Vector2(6, 8), e.size), Color(0, 0, 0, 0.30), true)
                draw_rect(e, game.PAPER, true)
                draw_rect(e, game.PAPER_EDGE, false, 1.4)
                # 左上：邮编红框（六个小方格）
                for i in 6:
                        var bx := e.position.x + 12.0 + float(i) * 16.0
                        draw_rect(Rect2(bx, e.position.y + 12.0, 12.0, 13.0),
                                Color(game.RED_BOX.r, game.RED_BOX.g, game.RED_BOX.b, 0.85), false, 1.0)
                # 中央：地址三行
                var serif: FontFile = load(game.FONT_SERIF)
                if serif != null:
                        draw_string(serif, Vector2(e.position.x + e.size.x * 0.5 - 62.0, e.position.y + 84.0),
                                "十年后的爸爸妈妈", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, game.INK)
                        draw_string(serif, Vector2(e.position.x + e.size.x * 0.5 - 34.0, e.position.y + 118.0),
                                "海  上", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, game.INK)
                        draw_string(serif, Vector2(e.position.x + e.size.x * 0.5 - 52.0, e.position.y + 146.0),
                                "0 0 0 - 0 0 0 0", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, game.INK)
                # 右下：寄件人
                var reg: FontFile = load(game.FONT_REG)
                if reg != null:
                        draw_string(reg, Vector2(e.position.x + e.size.x - 86.0, e.position.y + e.size.y - 12.0),
                                "夏末镇 · 阿萤 寄", HORIZONTAL_ALIGNMENT_LEFT, -1, 9,
                                Color(game.INK_SOFT.r, game.INK_SOFT.g, game.INK_SOFT.b, 0.85))

        func _draw_stamp(st: Dictionary, dragging: bool) -> void:
                var pos: Vector2 = st["pos"]
                var rot: float = float(st["rot"])
                var kind := int(st["kind"])
                var base: Color = game.Y1
                if kind == 2 or kind == 3:
                        base = game.Y2
                elif kind == 4 or kind == 5:
                        base = game.Y3
                elif kind == 6:
                        base = game.FIREFLY_BG
                var w: float = game.STAMP_W
                var h: float = game.STAMP_H
                var lift := 0.0
                if dragging:
                        lift = 6.0
                        # 萤火虫邮票被揭起时的光
                        if kind == 6:
                                draw_circle(pos + Vector2(3, 5), 30.0,
                                        Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.16))
                # 阴影
                draw_set_transform(pos, rot, Vector2.ONE)
                draw_rect(Rect2(-w * 0.5 + 3.0, -h * 0.5 + 4.0 + lift * 0.4, w, h),
                        Color(0, 0, 0, 0.25), true)
                # 票面
                draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), base, true)
                draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h),
                        Color(game.PAPER.r, game.PAPER.g, game.PAPER.b, 0.35), true)
                draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), game.PAPER_EDGE, false, 1.0)
                # 齿孔（四边小圆，用底色 punch 出来）
                var hole: Color = Color(0.30, 0.24, 0.20, 0.9)
                var nx := int(w / 7.0)
                var ny := int(h / 7.0)
                for cx in nx:
                        var hx: float = -w * 0.5 + 3.5 + float(cx) * 7.0
                        draw_circle(Vector2(hx, -h * 0.5), 1.6, hole)
                        draw_circle(Vector2(hx, h * 0.5), 1.6, hole)
                for cy in ny:
                        var hy: float = -h * 0.5 + 3.5 + float(cy) * 7.0
                        draw_circle(Vector2(-w * 0.5, hy), 1.6, hole)
                        draw_circle(Vector2(w * 0.5, hy), 1.6, hole)
                # 票面图案
                var inner := Rect2(-w * 0.5 + 5.0, -h * 0.5 + 5.0, w - 10.0, h - 18.0)
                _draw_motif(kind, inner, base)
                # 面值 + 年份
                var bold: FontFile = load(game.FONT_BOLD)
                var reg: FontFile = load(game.FONT_REG)
                if bold != null:
                        draw_string(bold, Vector2(-w * 0.5 + 4.0, -h * 0.5 + 12.0), String(st["val"]),
                                HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.957, 0.878, 0.95))
                if reg != null:
                        draw_string(reg, Vector2(-w * 0.5, h * 0.5 - 6.0), String(st["year"]),
                                HORIZONTAL_ALIGNMENT_CENTER, w, 7,
                                Color(1.0, 0.957, 0.878, 0.9))
                # 萤火虫邮票的常亮微光（贴好后也保留）
                if kind == 6:
                        var pulse: float = 0.16 + 0.07 * sin(float(game._t) * 2.3)
                        draw_circle(Vector2(0, 0), 26.0,
                                Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, pulse))
                draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

        func _draw_motif(kind: int, r: Rect2, base: Color) -> void:
                var ink: Color = Color(1.0, 0.957, 0.878, 0.85)
                if kind <= 1:
                        # 第一年 · 山
                        var tri := PackedVector2Array([
                                Vector2(r.position.x, r.position.y + r.size.y),
                                Vector2(r.position.x + r.size.x * 0.5, r.position.y + 3.0),
                                Vector2(r.position.x + r.size.x, r.position.y + r.size.y),
                        ])
                        draw_colored_polygon(tri, ink)
                elif kind <= 3:
                        # 第二年 · 浪
                        for k in 3:
                                var wy := r.position.y + 6.0 + float(k) * 6.0
                                draw_arc(Vector2(r.position.x + r.size.x * 0.5, wy),
                                        r.size.x * 0.30, PI, PI * 2.0, 12, ink, 1.4, true)
                elif kind <= 5:
                        # 第三年 · 太阳
                        var c := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.45)
                        draw_circle(c, 6.0, ink)
                        for k in 6:
                                var ang := PI * 2.0 * float(k) / 6.0
                                draw_line(c + Vector2(cos(ang), sin(ang)) * 9.0,
                                        c + Vector2(cos(ang), sin(ang)) * 13.0, ink, 1.2)
                else:
                        # 萤火虫 · 提灯笼的邮递员
                        var c := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5)
                        var pulse: float = 0.5 + 0.5 * sin(float(game._t) * 2.3)
                        draw_circle(c, 8.0 + 2.0 * pulse,
                                Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.28))
                        draw_circle(c, 3.4, Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.95))
                        draw_line(c, c + Vector2(5.0, 6.0), ink, 1.2)
