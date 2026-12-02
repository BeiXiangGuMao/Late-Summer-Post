extends Control
## 微机关 11：指尖签收（Day 5 · 萤火虫之夜）
## 「哥，帮我。手不许抖——我要签收它。」
## 玩法：移动鼠标，把指尖慢慢送到萤火虫旁边。动作太快它会躲开；
## 足够慢、足够近，它就会落在指尖上，亮两下——签收成功。
## 无失败；速度反馈 = 萤火虫亮度与指尖光环。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const FINGERTIP_Y := 258.0     # 指尖高度（手从画面底部伸出）
const FLEE_SPEED := 150.0      # 超过此速度 → 萤火虫躲开
const LAND_SPEED := 55.0       # 落指所需的手速上限
const LAND_DIST := 20.0        # 落指距离
const SAFE_TIME := 30.0        # 超时后加强引导

const GLOW := Color(1.0, 0.92, 0.55)
const SKIN := Color(0.94, 0.83, 0.72)
const SKIN_DARK := Color(0.78, 0.64, 0.52)
const NIGHT := Color(0.05, 0.07, 0.11)

var _fly_pos := Vector2(320, 110)
var _fly_target := Vector2(320, 110)
var _fly_alpha := 1.0
var _fly_glow := 1.0
var _retarget_t := 0.0
var _hand_x := 320.0
var _hand_speed := 0.0
var _prev_hand := Vector2(320, FINGERTIP_Y)
var _landed := false
var _land_t := 0.0
var _leaving := false
var _leave_t := 0.0
var _elapsed := 0.0
var _warn_t := 0.0
var _t := 0.0
var _scene: SceneDraw
var _hint: Label
var _prog: Label

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.03, 0.04, 0.06, 0.5)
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
        _hint.text = "把指尖慢慢送过去——动作太快，它会躲"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "慢慢来。它比你还紧张。"
        add_child(_prog)

        var credit := Label.new()
        credit.text = "签收流程：慢 → 近 → 不动 → 等它自己来"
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
        _elapsed += delta
        if not _leaving:
                _update_fly(delta)
        else:
                _leave_t += delta
        if _landed and not _leaving:
                _land_t += delta
                if _land_t >= 1.35:
                        _take_off()
        _scene.queue_redraw()

func _update_fly(delta: float) -> void:
        # 指尖跟随鼠标（x 轴平滑）
        var mx := get_global_mouse_position().x
        _hand_x = lerpf(_hand_x, mx, minf(delta * 9.0, 1.0))
        var tip := Vector2(_hand_x, FINGERTIP_Y)
        # 手速（px/s，平滑）
        var raw_speed := (tip - _prev_hand).length() / maxf(delta, 0.001)
        _hand_speed = lerpf(_hand_speed, raw_speed, 0.35)
        _prev_hand = tip

        # 漫游目标
        _retarget_t -= delta
        if _retarget_t <= 0.0:
                _retarget_t = randf_range(2.2, 3.8)
                _fly_target = Vector2(randf_range(70, 570), randf_range(56, 210))

        var to_tip := tip - _fly_pos
        var dist := to_tip.length()
        var danger := _hand_speed > FLEE_SPEED
        _fly_glow = lerpf(_fly_glow, 0.35 if danger else 1.0, minf(delta * 6.0, 1.0))

        if danger and dist < 130.0:
                # 躲开：往指尖反方向漂
                var away := (_fly_pos - tip).normalized()
                _fly_target = _fly_pos + away * 70.0
                _fly_target = _fly_target.clamp(Vector2(50, 46), Vector2(590, 230))
                _fly_pos = _fly_pos.move_toward(_fly_target, delta * 85.0)
                _warn_t -= delta
                if _warn_t <= 0.0:
                        _warn_t = 2.6
                        _hint.text = "太快了——它被吓到了。慢一点，再慢一点。"
        else:
                if dist > 26.0 and _hand_speed < 110.0:
                        # 好奇：慢慢靠近指尖上方
                        _fly_target = tip + Vector2(0, -28)
                        _fly_pos = _fly_pos.move_toward(_fly_target, delta * 26.0)
                else:
                        _fly_pos = _fly_pos.move_toward(_fly_target, delta * 22.0)
        # 悬浮呼吸
        _fly_pos += Vector2(sin(_t * 2.3) * 3.5, cos(_t * 1.7) * 2.5) * delta * 8.0

        # 落指判定
        if dist < LAND_DIST and _hand_speed < LAND_SPEED and not _landed:
                _do_land()

func _do_land() -> void:
        _landed = true
        _land_t = 0.0
        AudioManager.play_sfx("chime", -8.0)
        var tw := create_tween()
        tw.tween_property(self, "_fly_pos", Vector2(_hand_x, FINGERTIP_Y - 7.0), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        _hint.text = "……别动。"
        var tw2 := create_tween()
        tw2.tween_interval(0.7)
        tw2.tween_callback(func():
                _hint.text = "签收成功。它在你指尖上盖了个章。"
                _prog.text = "第 1 件 · 已签收"
        )

func _take_off() -> void:
        _leaving = true
        _hint.text = "它走了。去送下一封。"
        var tw := create_tween()
        tw.set_parallel(true)
        tw.tween_property(self, "_fly_pos", _fly_pos + Vector2(30, -140), 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        tw.tween_property(self, "_fly_glow", 0.0, 1.2)
        tw.chain().tween_interval(0.25)
        tw.chain().tween_callback(_finish)

func _finish() -> void:
        _hint.text = "签收成功。全世界只有你们两个人知道这件事。"
        var tw := create_tween()
        tw.tween_interval(1.4)
        tw.tween_property(self, "modulate:a", 0.0, 0.55)
        tw.tween_callback(func(): finished.emit())

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control

        func _draw() -> void:
                if game == null:
                        return
                # 远山与草
                var ridge := PackedVector2Array()
                for i in 12:
                        var x := 640.0 * float(i) / 11.0
                        ridge.append(Vector2(x, 190.0 + sin(float(i) * 1.1) * 20.0))
                ridge.append(Vector2(640, 360))
                ridge.append(Vector2(0, 360))
                draw_colored_polygon(ridge, Color(0.09, 0.12, 0.10))
                var ground := PackedVector2Array([
                        Vector2(0, 268), Vector2(160, 258), Vector2(340, 270),
                        Vector2(520, 256), Vector2(640, 266), Vector2(640, 360), Vector2(0, 360),
                ])
                draw_colored_polygon(ground, Color(0.06, 0.09, 0.07))
                # 草叶剪影
                for i in 12:
                        var gx := 20.0 + float(i) * 55.0
                        var gy := 282.0 + sin(float(i) * 2.3) * 10.0
                        draw_line(Vector2(gx, gy), Vector2(gx + sin(game._t + float(i)) * 3.0, gy - 22.0), Color(0.13, 0.18, 0.13, 0.9), 1.6)

                # 路人萤火虫（远处小点，营造山坡氛围）
                for i in 5:
                        var a: float = game._t * 0.5 + float(i) * 1.3
                        var px := 80.0 + float(i) * 110.0 + sin(a) * 30.0
                        var py := 120.0 + cos(a * 0.8) * 26.0 + float(i) * 14.0
                        draw_circle(Vector2(px, py), 1.8, Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.30))

                # 主角萤火虫（游标上方光球）
                if game._fly_glow > 0.02:
                        var fp: Vector2 = game._fly_pos
                        var g: float = game._fly_glow
                        # 落指后的两次闪烁
                        var bright := g
                        if game._landed:
                                bright *= _blink_pattern(game._land_t)
                        draw_circle(fp, 12.0, Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.14 * bright))
                        draw_circle(fp, 6.5, Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.34 * bright))
                        draw_circle(fp, 3.2, Color(1.0, 0.98, 0.85, 0.95 * bright))
                        # 飞行轨迹微光
                        draw_line(fp + Vector2(-7, 3), fp + Vector2(-2, 1), Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.12 * bright), 1.0)

                # 手（从画面底部伸出，指尖跟随鼠标 x）
                var hx: float = game._hand_x
                var tip := Vector2(hx, game.FINGERTIP_Y)
                # 指尖光环：手速越低越亮——「慢」的可视化反馈
                var calm := clampf(1.0 - game._hand_speed / game.FLEE_SPEED, 0.0, 1.0)
                var ring_r := 14.0 + sin(game._t * 2.0) * 1.5
                draw_arc(tip, ring_r, 0, TAU, 28, Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, 0.12 + 0.30 * calm), 1.4)
                if calm > 0.7:
                        draw_arc(tip, ring_r + 5.0, 0, TAU, 28, Color(game.GLOW.r, game.GLOW.g, game.GLOW.b, (calm - 0.7) * 0.5), 1.0)
                # 食指
                draw_polygon(
                        PackedVector2Array([
                                Vector2(hx - 5.0, 360), Vector2(hx + 5.0, 360),
                                Vector2(hx + 5.0, game.FINGERTIP_Y + 6.0), Vector2(hx - 5.0, game.FINGERTIP_Y + 6.0),
                        ]),
                        PackedColorArray([game.SKIN])
                )
                draw_circle(tip + Vector2(0, 4), 5.5, game.SKIN)
                draw_arc(tip + Vector2(0, 4), 5.5, PI, TAU, 14, game.SKIN_DARK, 1.2)
                # 手背 / 袖口
                draw_polygon(
                        PackedVector2Array([
                                Vector2(hx - 18.0, 360), Vector2(hx + 18.0, 360),
                                Vector2(hx + 12.0, 312), Vector2(hx - 12.0, 312),
                        ]),
                        PackedColorArray([game.SKIN])
                )
                draw_rect(Rect2(hx - 16.0, 296, 32.0, 16.0), Color(0.55, 0.42, 0.30))
                draw_line(Vector2(hx - 12.0, 312), Vector2(hx + 12.0, 312), game.SKIN_DARK, 1.4)
                # 指甲
                draw_circle(tip, 2.2, Color(0.98, 0.92, 0.86, 0.8))

        func _blink_pattern(t: float) -> float:
                # 落指后亮两下：亮-灭-亮-长亮
                if t < 0.15:
                        return 1.0
                elif t < 0.40:
                        return 0.18
                elif t < 0.58:
                        return 1.0
                elif t < 0.86:
                        return 0.18
                return 1.0
