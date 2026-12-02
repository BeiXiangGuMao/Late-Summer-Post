extends Control
## 微机关 08：踩水花（Day 4 · 黄色雨靴）
## 「雨靴是要准备好的。万一它突然想开花了呢？」
## 玩法：点水洼，雨靴跳过去踩下去。踩中水洼中心的亮核 = 「开花」大水花，
## 踩到边缘 = 小水花「哧啦」。三滩踩满收工；白鹭会被大水花惊飞。
## 全程序化绘制；水花用一次性 CPUParticles2D。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const PUDDLES := [Vector2(150, 178), Vector2(322, 152), Vector2(480, 182)]
const PUDDLE_R := Vector2(54, 25)      # 水洼椭圆半径
const CORE_R := Vector2(22, 12)        # 中心亮核（大水花判定区）

const SHALLOW := Color(0.52, 0.70, 0.78, 0.40)
const SHALLOW_EDGE := Color(0.44, 0.62, 0.72, 0.55)
const WATER := Color(0.60, 0.78, 0.85, 0.95)
const WATER_CORE := Color(0.80, 0.91, 0.95, 0.98)
const RIM := Color(0.38, 0.52, 0.58, 0.8)
const BOOT := Color("ffd23f")          # 雨靴黄（永不褪色例外）
const BOOT_DARK := Color(0.62, 0.48, 0.06)
const SOLE := Color(0.34, 0.24, 0.12)
const EGRET_WHITE := Color(0.96, 0.96, 0.93)

const EGRET_SPOTS := [Vector2(78, 132), Vector2(110, 124)]

var _boot_pos := Vector2(320, 268)     # 靴组锚点（底部中心）
var _boot_scale := Vector2.ONE
var _busy := false
var _splashed := [false, false, false]
var _done := 0
var _blooms := 0
var _finishing := false
var _ripples := []                     # {pos: Vector2, t: float, big: bool}
var _egret_t := 0.0                    # 白鹭惊飞进度 0..1
var _t := 0.0
var _scene: SceneDraw
var _hint: Label
var _prog: Label
var _splash_pt: CPUParticles2D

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

        _splash_pt = _make_splash_particles()
        add_child(_splash_pt)

        var reg: FontFile = load(FONT_REG)
        var bold: FontFile = load(FONT_BOLD)
        _hint = _make_label(bold, 14, Color(1.0, 0.957, 0.878), -58)
        _hint.text = "点水洼，踩下去——踩中亮核，开出的花最大"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "水花 0 / 3"
        add_child(_prog)

        var credit := Label.new()
        credit.text = "雨靴 · 第一个月工钱买的，全村最亮"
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

func _make_splash_particles() -> CPUParticles2D:
        var p := CPUParticles2D.new()
        p.one_shot = true
        p.emitting = false
        p.amount = 34
        p.lifetime = 0.72
        p.explosiveness = 0.92
        p.direction = Vector2(0, -1)
        p.spread = 58.0
        p.gravity = Vector2(0, 520)
        p.initial_velocity_min = 90.0
        p.initial_velocity_max = 200.0
        p.scale_amount_min = 1.4
        p.scale_amount_max = 3.2
        p.color = Color(0.84, 0.93, 0.96, 0.92)
        var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
        img.fill(Color(1, 1, 1, 1))
        p.texture = ImageTexture.create_from_image(img)
        return p

func _process(delta: float) -> void:
        _t += delta
        for r in _ripples:
                r["t"] += delta
        _ripples = _ripples.filter(func(r): return float(r["t"]) < 0.95)
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if _finishing or _busy:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
                for i in PUDDLES.size():
                        if _splashed[i]:
                                continue
                        var c: Vector2 = PUDDLES[i]
                        var dx: float = (event.position.x - c.x) / PUDDLE_R.x
                        var dy: float = (event.position.y - c.y) / PUDDLE_R.y
                        if dx * dx + dy * dy <= 1.0:
                                _stomp(i, event.position)
                                return

func _stomp(i: int, at: Vector2) -> void:
        _busy = true
        var c: Vector2 = PUDDLES[i]
        var ddx := (at.x - c.x) / CORE_R.x
        var ddy := (at.y - c.y) / CORE_R.y
        var big := ddx * ddx + ddy * ddy <= 1.0
        var apex := Vector2(c.x, c.y - 64.0)
        var tw := create_tween()
        tw.tween_method(_set_boot_pos, _boot_pos, apex, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        tw.tween_method(_set_boot_pos, apex, c, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        tw.tween_callback(_on_land.bind(i, big))

func _set_boot_pos(v: Vector2) -> void:
        _boot_pos = v

func _on_land(i: int, big: bool) -> void:
        _splashed[i] = true
        _done += 1
        if big:
                _blooms += 1
        # 落地挤压 + 回弹
        var sq := create_tween()
        sq.tween_property(self, "_boot_scale", Vector2(1.16, 0.80), 0.07)
        sq.tween_property(self, "_boot_scale", Vector2(0.94, 1.08), 0.09)
        sq.tween_property(self, "_boot_scale", Vector2.ONE, 0.10)
        # 水花
        _ripples.append({ "pos": _boot_pos, "t": 0.0, "big": big })
        _splash_pt.position = _boot_pos
        _splash_pt.restart()
        AudioManager.play_sfx("plop", -6.0 if big else -10.0)
        if big:
                AudioManager.play_sfx("splash", -4.0)
                AudioManager.play_sfx("chime", -14.0)
        # 白鹭被大水花惊飞（只飞一次）
        if big and _egret_t == 0.0:
                var et := create_tween()
                et.tween_property(self, "_egret_t", 1.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        _prog.text = "水花 %d / 3" % _done
        if big:
                _hint.text = "开花了！！水花比她还高！"
        else:
                _hint.text = "哧啦——小小的、害羞的水花。"
        if _done >= PUDDLES.size():
                _finishing = true
                var home := create_tween()
                home.tween_method(_set_boot_pos, _boot_pos, Vector2(320, 268), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
                home.tween_interval(0.3)
                home.tween_callback(_finish)
        else:
                # 停在当前水洼边，等待下一次点击
                var idle := create_tween()
                idle.tween_interval(0.45)
                idle.tween_callback(func(): _busy = false)

func _finish() -> void:
        if _blooms >= 3:
                _hint.text = "三踩三开！全村最吵的雨，实至名归。"
        elif _blooms >= 1:
                _hint.text = "开了 %d 次花。裤脚全湿了——值。" % _blooms
        else:
                _hint.text = "水花小小的。她说，明天再来开大的。"
        AudioManager.play_sfx("chime", -6.0)
        var tw := create_tween()
        tw.tween_interval(1.8)
        tw.tween_property(self, "modulate:a", 0.0, 0.55)
        tw.tween_callback(func(): finished.emit())

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control
        var _wave_t := 0.0

        func _process(delta: float) -> void:
                _wave_t += delta

        func _draw() -> void:
                if game == null:
                        return
                # 浅滩水面
                draw_rect(Rect2(0, 108, 640, 202), Color(0.42, 0.60, 0.68, 0.35), true)
                for i in 7:
                        var wy := 130.0 + float(i) * 26.0
                        var wx := sin(_wave_t * 1.2 + float(i) * 1.7) * 10.0
                        draw_line(Vector2(wx, wy), Vector2(wx + 640.0, wy - 3.0), Color(0.85, 0.93, 0.95, 0.10), 1.4)

                # 水洼（椭圆 + 亮核）
                for i in game.PUDDLES.size():
                        var c: Vector2 = game.PUDDLES[i]
                        var r: Vector2 = game.PUDDLE_R
                        var pts := _ellipse_pts(c, r, 26)
                        draw_colored_polygon(pts, game.WATER if game._splashed[i] else game.WATER.darkened(0.08))
                        draw_polyline(pts + PackedVector2Array([pts[0]]), game.RIM, 1.8)
                        # 中心亮核（未踩才提示）
                        if not game._splashed[i]:
                                var core := _ellipse_pts(c, game.CORE_R, 18)
                                var pulse := 0.55 + 0.30 * sin(_wave_t * 2.6 + float(i))
                                draw_colored_polygon(core, Color(game.WATER_CORE.r, game.WATER_CORE.g, game.WATER_CORE.b, pulse))
                        # 涟漪
                        for rp in game._ripples:
                                var rt: float = rp.get("t")
                                var rr := 8.0 + rt * (58.0 if rp.get("big") else 34.0)
                                var ra := maxf(0.0, (1.0 - rt / 0.9)) * (0.65 if rp.get("big") else 0.4)
                                draw_arc(rp.get("pos"), rr, 0, TAU, 30, Color(0.9, 0.96, 0.98, ra), 1.6)
                                if rp.get("big"):
                                        draw_arc(rp.get("pos"), rr * 0.6, 0, TAU, 24, Color(0.9, 0.96, 0.98, ra * 0.7), 1.2)

                # 白鹭（惊飞前站在石头上，之后飞向右上）
                for j in game.EGRET_SPOTS.size():
                        _draw_egret(game.EGRET_SPOTS[j], j)

                # 雨靴
                _draw_boots(game._boot_pos, game._boot_scale)

        func _ellipse_pts(c: Vector2, r: Vector2, n: int) -> PackedVector2Array:
                var pts := PackedVector2Array()
                for i in n:
                        var a := TAU * float(i) / float(n)
                        pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
                return pts

        func _draw_egret(base: Vector2, idx: int) -> void:
                var t: float = game._egret_t
                var pos := base
                var flap := 0.0
                if t > 0.0:
                        var tt := clampf(t * 1.15 - float(idx) * 0.12, 0.0, 1.0)
                        if tt >= 1.0:
                                return
                        pos = base + Vector2(tt * 150.0, -tt * 130.0)
                        flap = sin(_wave_t * 16.0) * 6.0
                # 身体
                var body := PackedVector2Array([
                        pos + Vector2(-10, 0), pos + Vector2(-4, -7), pos + Vector2(6, -8),
                        pos + Vector2(12, -2), pos + Vector2(10, 4), pos + Vector2(-6, 5),
                ])
                draw_colored_polygon(body, game.EGRET_WHITE)
                # 脖子与头
                draw_line(pos + Vector2(8, -4), pos + Vector2(15, -14), game.EGRET_WHITE, 3.0)
                draw_circle(pos + Vector2(16, -16), 3.4, game.EGRET_WHITE)
                draw_line(pos + Vector2(19, -16), pos + Vector2(26, -14), Color(0.9, 0.62, 0.3), 1.8)
                # 翅膀（起飞时扇动）
                draw_line(pos + Vector2(-2, -5), pos + Vector2(-12, -12 - flap), game.EGRET_WHITE, 2.6)
                # 腿
                draw_line(pos + Vector2(-2, 4), pos + Vector2(-2, 12), Color(0.8, 0.7, 0.5), 1.4)
                draw_line(pos + Vector2(4, 4), pos + Vector2(4, 12), Color(0.8, 0.7, 0.5), 1.4)

        func _draw_boots(p: Vector2, scl: Vector2) -> void:
                # 影子
                draw_set_transform(p, 0.0, scl)
                var sh := PackedVector2Array()
                for i in 14:
                        var a := TAU * float(i) / 14.0
                        sh.append(Vector2(cos(a) * 22.0, sin(a) * 5.0) + Vector2(0, 2))
                draw_colored_polygon(sh, Color(0.05, 0.08, 0.10, 0.35))
                # 左右两只靴（简化侧面：靴筒 + 靴头）
                for side in [-1.0, 1.0]:
                        var ox: float = side * 11.0
                        var leg_top := Vector2(ox - 6.0, -40.0)
                        var leg_bot := Vector2(ox + 6.0, -12.0)
                        # 靴筒
                        draw_polygon(
                                PackedVector2Array([leg_top, leg_top + Vector2(12, 0), leg_bot, leg_bot + Vector2(-12, 0)]),
                                PackedColorArray([game.BOOT])
                        )
                        # 靴头（横向圆角矩形）
                        var fy := -12.0
                        draw_rect(Rect2(ox - 6.0, fy, 13.0, 10.0), game.BOOT, true)
                        draw_circle(Vector2(ox + 8.0, fy + 5.0), 5.0, game.BOOT)
                        # 描边与鞋底
                        draw_rect(Rect2(ox - 6.0, fy, 13.0, 10.0), game.BOOT_DARK, false, 1.2)
                        draw_line(Vector2(ox - 6.0, fy + 10.0), Vector2(ox + 11.0, fy + 10.0), game.SOLE, 2.6)
                        draw_line(leg_top, leg_top + Vector2(12, 0), game.BOOT_DARK, 1.4)
                        draw_line(leg_top, Vector2(ox - 6.0, fy), game.BOOT_DARK, 1.2)
                        # 高光条
                        draw_line(Vector2(ox + 2.0, -36.0), Vector2(ox + 2.0, -16.0), Color(1.0, 1.0, 0.9, 0.6), 1.6)
                # 靴口沿
                draw_line(Vector2(-18.0, -40.0), Vector2(18.0, -40.0), game.BOOT_DARK, 1.8)
                draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
