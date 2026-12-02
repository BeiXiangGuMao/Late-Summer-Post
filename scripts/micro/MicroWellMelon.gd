extends Control
## 微机关 04：吊西瓜（Day 2 · 井水西瓜）
## 「井水冰过的西瓜，切开会『噗』地冒出一口凉气。」
## 玩法：按住辘轳摇柄画圈摇动 → 西瓜沉入井底（噗通）→ 冰镇片刻
## → 反向再摇，把西瓜捞上来。全程无失败，手感 = 拧伞的镜像。
## 全程序化绘制，无美术依赖。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const CRANK_CENTER := Vector2(408, 92)     # 摇柄中心
const MELON_X := 320.0
const MELON_TOP_Y := 128.0                 # 绳放尽前西瓜最高处
const MELON_BOTTOM_Y := 176.0              # 井口内（被井沿遮住下半）
const TURNS_NEEDED := 1.7                  # 每个阶段需要的圈数

const STONE := Color(0.62, 0.60, 0.56)
const STONE_DARK := Color(0.48, 0.46, 0.43)
const WELL_HOLE := Color(0.13, 0.12, 0.11)
const WOOD := Color(0.58, 0.40, 0.24)
const WOOD_DARK := Color(0.44, 0.29, 0.16)
const MELON_GREEN := Color(0.42, 0.62, 0.34)
const MELON_DARK := Color(0.28, 0.45, 0.24)
const ROPE_COL := Color(0.78, 0.66, 0.48)

var _phase := 0            # 0 下放 / 1 冰镇 / 2 收起 / 3 完成
var _rope := 0.0           # 0..1
var _accum := 0.0
var _crank_ang := 0.6      # 摇柄当前角度（跟随玩家真实转动，不再按钟表自转）
var _dragging := false
var _last_mouse := Vector2.ZERO
var _chill_t := 0.0
var _done_t := 0.0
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
        _hint.text = "按住辘轳摇柄，一圈一圈把西瓜放进井里"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "绳长 0%"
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

func _process(delta: float) -> void:
        if _phase == 1:
                _chill_t += delta
                if _chill_t >= 1.6:
                        _phase = 2
                        _hint.text = "冰透了！再摇回来——把它捞上来"
                        _prog.text = "绳长 100%"
                        _accum = 0.0
        if _phase == 3:
                _done_t += delta
                if _done_t > 1.5:
                        var tw := create_tween()
                        tw.tween_property(self, "modulate:a", 0.0, 0.5)
                        tw.tween_callback(_emit_finished)
                        _phase = 4
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        _dragging = true
                        _last_mouse = event.position
                else:
                        _dragging = false
        elif event is InputEventMouseMotion and _dragging and _phase in [0, 2]:
                var v0 := _last_mouse - CRANK_CENTER
                var v1: Vector2 = event.position - CRANK_CENTER
                if v0.length() > 10.0 and v1.length() > 10.0:
                        var d := v1.angle() - v0.angle()
                        while d > PI:
                                d -= TAU
                        while d < -PI:
                                d += TAU
                        _accum += absf(d)
                        _crank_ang += d
                        var target := TURNS_NEEDED * TAU
                        if _phase == 0:
                                _rope = clampf(_accum / target, 0.0, 1.0)
                                _prog.text = "绳长 %d%%" % int(_rope * 100.0)
                                if _rope >= 1.0:
                                        _enter_chill()
                        else:
                                _rope = clampf(1.0 - _accum / target, 0.0, 1.0)
                                _prog.text = "绳长 %d%%" % int(_rope * 100.0)
                                if _rope <= 0.0:
                                        _on_raised()
                _last_mouse = event.position

func _enter_chill() -> void:
        _phase = 1
        _chill_t = 0.0
        AudioManager.play_sfx("plop")
        _hint.text = "噗通——西瓜自己跳进井里了"
        _prog.text = "冰镇中……"

func _on_raised() -> void:
        _phase = 3
        _done_t = 0.0
        AudioManager.play_sfx("chime", -6.0)
        _hint.text = "捞上来了！凉气扑了一脸。"
        _prog.text = "冰镇完成"
        _scene.pivot_offset = _scene.size / 2.0
        var tw := create_tween()
        tw.tween_property(_scene, "scale", Vector2(1.0, 1.02), 0.1)
        tw.tween_property(_scene, "scale", Vector2(1.0, 1.0), 0.12)

func _emit_finished() -> void:
        finished.emit()

func melon_y() -> float:
        return lerpf(MELON_TOP_Y, MELON_BOTTOM_Y, _rope)

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control
        var _t := 0.0

        func _process(delta: float) -> void:
                _t += delta

        func _draw() -> void:
                if game == null:
                        return
                var rope: float = game._rope
                var phase: int = game._phase
                var my: float = game.melon_y()

                # 井（先画井身与洞口，西瓜画在洞口与井沿之间 → 有「落进去」的层次）
                draw_rect(Rect2(255, 168, 130, 122), game.STONE, true)
                draw_rect(Rect2(255, 168, 130, 122), game.STONE_DARK, false, 2.0)
                for i in 5:
                        draw_line(Vector2(258, 186 + 24.0 * float(i)), Vector2(382, 186 + 24.0 * float(i)), game.STONE_DARK, 1.2)
                # 洞口（暗）
                draw_rect(Rect2(279, 172, 82, 116), game.WELL_HOLE, true)

                # 水面涟漪（冰镇后）
                if phase >= 1:
                        var ripple := fmod(_t, 1.2) / 1.2
                        var rr := 8.0 + ripple * 40.0
                        var a := 0.5 * (1.0 - ripple)
                        draw_arc(Vector2(320, 170), rr, 0, TAU, 28, Color(0.75, 0.85, 0.9, a * 0.6), 1.6)

                # 西瓜（网兜）—— 先画西瓜，井沿后画 → 下沉时被沿口遮住，有「落进去」的层次
                if phase < 4 or game._done_t < 1.2:
                        _draw_melon(Vector2(game.MELON_X, my), rope)

                # 井沿（前景，压在西瓜上）
                draw_rect(Rect2(247, 158, 146, 16), game.STONE, true)
                draw_rect(Rect2(247, 158, 146, 16), game.STONE_DARK, false, 2.5)

                # 支架 + 辘轳
                draw_line(Vector2(252, 158), Vector2(270, 78), game.WOOD_DARK, 5.0)
                draw_line(Vector2(388, 158), Vector2(370, 78), game.WOOD_DARK, 5.0)
                draw_line(Vector2(266, 92), Vector2(374, 92), game.WOOD, 8.0)
                # 摇柄（角度跟随玩家真实转动，不再按钟表自转）
                draw_circle(game.CRANK_CENTER, 7.0, game.WOOD_DARK)
                var hx: Vector2 = game.CRANK_CENTER + Vector2(cos(game._crank_ang), sin(game._crank_ang)) * 24.0
                draw_line(game.CRANK_CENTER, hx, game.WOOD_DARK, 5.0)
                draw_circle(hx, 6.0, game.WOOD)

                # 绳：从辘轳到西瓜
                var melon := Vector2(game.MELON_X, my)
                draw_line(Vector2(320, 92), melon + Vector2(0, -20), game.ROPE_COL, 2.2)

                # 冰镇中气泡
                if phase == 1:
                        for i in 3:
                                var bt := fmod(_t * 0.7 + float(i) * 0.33, 1.0)
                                var by := 250.0 - bt * 80.0
                                draw_circle(Vector2(302.0 + 14.0 * float(i), by), 2.2, Color(0.8, 0.9, 0.95, 0.6 * (1.0 - bt)))

                # 捞上来后：水珠
                if phase == 3:
                        var da := clampf(1.0 - game._done_t * 0.8, 0.0, 1.0)
                        for i in 6:
                                var dx := sin(float(i) * 2.7) * 20.0
                                var dy: float = -(fmod(float(i * 13), 22.0) + 6.0 + _t * 30.0)
                                draw_circle(melon + Vector2(dx, dy), 1.8, Color(0.72, 0.84, 0.9, da * 0.8))

        func _draw_melon(pos: Vector2, rope: float) -> void:
                # 网兜绳（六瓣交叉）
                for i in 6:
                        var a := TAU * float(i) / 6.0 + 0.3
                        var p1 := pos + Vector2(cos(a), sin(a)) * 24.0 + Vector2(0, -20)
                        var p2 := pos + Vector2(cos(a), sin(a)) * 26.0
                        draw_line(p1, p2, game.ROPE_COL, 1.4)
                draw_circle(pos + Vector2(0, -20), 2.5, game.ROPE_COL)
                # 瓜身
                draw_circle(pos, 25.0, game.MELON_GREEN)
                # 深色条纹
                for i in 4:
                        var a0 := -0.9 + float(i) * 0.55
                        var pts := PackedVector2Array()
                        for s in 10:
                                var a := a0 + (0.16 * float(s)) / 9.0
                                pts.append(pos + Vector2(cos(a), sin(a)) * 24.5)
                        draw_polyline(pts, game.MELON_DARK, 4.0, true)
                # 瓜蒂
                draw_line(pos + Vector2(0, -25), pos + Vector2(3, -31), game.MELON_DARK, 3.0)
