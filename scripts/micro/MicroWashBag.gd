extends Control
## 微机关 09：河沙搓邮包（Day 4 · 黄色雨靴）
## 「帆布上的邮戳墨，得用细沙搓才掉。」——老周
## 玩法：按住邮包左右来回搓动，泡沫渐起、墨渍渐淡；正面搓净后点一下翻面，
## 再搓背面。两面对净收工。无失败，手感 = 拧伞的平面版。
## 全程序化绘制；泡沫用持续 CPUParticles2D。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const BAG_RECT := Rect2(210, 128, 220, 132)   # 邮包（正面朝上时）
const NEED := 780.0                            # 每面需要的摩擦距离（px）

const CANVAS := Color(0.72, 0.58, 0.38)
const CANVAS_DARK := Color(0.58, 0.45, 0.28)
const FLAP := Color(0.66, 0.52, 0.33)
const STITCH := Color(0.88, 0.78, 0.58)
const STONE := Color(0.55, 0.57, 0.54)
const STONE_DARK := Color(0.44, 0.46, 0.44)
const SAND := Color(0.86, 0.78, 0.62)
const INK := Color(0.24, 0.21, 0.26)
const WATERLINE := Color(0.55, 0.72, 0.80, 0.5)

## 墨渍：相对邮包中心的偏移 + 半径
const STAINS := [Vector2(-52, -20), Vector2(34, 14), Vector2(6, -40)]
const STAIN_R := [17.0, 22.0, 13.0]

var _side := 0                       # 0 正面 / 1 背面
var _clean := 0.0                    # 当前摩擦进度 0..1
var _scrubbing := false
var _scrub_dir := 1.0                # 搓动方向（视觉抖动用）
var _sfx_t := 0.0
var _await_flip := false
var _flip_scale := 1.0               # 翻面动画：包宽缩放
var _flipping := false
var _finishing := false
var _t := 0.0
var _scene: SceneDraw
var _hint: Label
var _prog: Label
var _foam: CPUParticles2D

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

        _foam = _make_foam()
        add_child(_foam)

        var reg: FontFile = load(FONT_REG)
        var bold: FontFile = load(FONT_BOLD)
        _hint = _make_label(bold, 14, Color(1.0, 0.957, 0.878), -58)
        _hint.text = "按住邮包，来回搓——让细沙吃掉墨渍"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "墨渍 100%（第 1 面）"
        add_child(_prog)

        var credit := Label.new()
        credit.text = "老周：「包干净了，信住着才舒服。」"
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

func _make_foam() -> CPUParticles2D:
        var p := CPUParticles2D.new()
        p.emitting = false
        p.amount = 16
        p.lifetime = 0.8
        p.direction = Vector2(0, -1)
        p.spread = 40.0
        p.gravity = Vector2(0, 90)
        p.initial_velocity_min = 12.0
        p.initial_velocity_max = 34.0
        p.scale_amount_min = 1.2
        p.scale_amount_max = 2.6
        p.color = Color(1.0, 1.0, 0.97, 0.75)
        var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
        img.fill(Color(1, 1, 1, 1))
        p.texture = ImageTexture.create_from_image(img)
        return p

func _process(delta: float) -> void:
        _t += delta
        _sfx_t -= delta
        if _scrubbing and not _flipping:
                # 泡沫跟随手位
                _foam.position = get_global_mouse_position()
                if not _foam.emitting:
                        _foam.emitting = true
                if _sfx_t <= 0.0:
                        AudioManager.play_sfx("paper", -16.0)
                        _sfx_t = 0.24
        else:
                _foam.emitting = false
        _scene.queue_redraw()

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if _finishing:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        if _await_flip:
                                _do_flip()
                                return
                        if _bag_rect().has_point(event.position):
                                _scrubbing = true
                        else:
                                _hint.text = "搓包，不是搓空气。手放在邮包上。"
                else:
                        _scrubbing = false
        elif event is InputEventMouseMotion and _scrubbing and not _flipping:
                var dx := absf(event.velocity.x) * 0.016 + absf(event.relative.x)
                if dx > 0.2:
                        _clean = minf(_clean + dx / NEED, 1.0)
                        _scrub_dir = signf(event.relative.x) if event.relative.x != 0.0 else _scrub_dir
                        _prog.text = "墨渍 %d%%（第 %d 面）" % [int((1.0 - _clean) * 100.0), _side + 1]
                        if _clean >= 1.0:
                                _scrubbing = false
                                _on_side_clean()

func _bag_rect() -> Rect2:
        var w := BAG_RECT.size.x * _flip_scale
        var cx := BAG_RECT.get_center().x
        return Rect2(cx - w / 2.0, BAG_RECT.position.y, w, BAG_RECT.size.y)

func _on_side_clean() -> void:
        if _side == 0:
                _await_flip = true
                _hint.text = "这一面净了。点一下邮包，翻个面。"
                AudioManager.play_sfx("chime", -12.0)
        else:
                _finishing = true
                _hint.text = "两面都净了。帆布上留了一层河水的光。"
                _prog.text = "墨渍 0%（晾干待取）"
                AudioManager.play_sfx("chime", -6.0)
                var tw := create_tween()
                tw.tween_interval(1.8)
                tw.tween_property(self, "modulate:a", 0.0, 0.55)
                tw.tween_callback(func(): finished.emit())

func _do_flip() -> void:
        _await_flip = false
        _flipping = true
        AudioManager.play_sfx("paper", -8.0)
        var tw := create_tween()
        tw.tween_property(self, "_flip_scale", 0.08, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        tw.tween_callback(func():
                _side = 1
                _clean = 0.0
                _prog.text = "墨渍 100%（第 2 面）"
                _hint.text = "背面也来一遍——快了，邮车不等人。"
        )
        tw.tween_property(self, "_flip_scale", 1.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        tw.tween_callback(func(): _flipping = false)

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control

        func _draw() -> void:
                if game == null:
                        return
                # 河石台
                draw_rect(Rect2(90, 108, 460, 180), game.STONE, true)
                draw_rect(Rect2(90, 108, 460, 180), game.STONE_DARK, false, 2.5)
                for i in 4:
                        draw_line(Vector2(110, 140.0 + float(i) * 36.0), Vector2(530, 136.0 + float(i) * 36.0), Color(0.47, 0.49, 0.47, 0.6), 1.2)
                # 水光
                var wl := sin(game._t * 1.6) * 6.0
                draw_line(Vector2(60 + wl, 300), Vector2(580 + wl, 296), game.WATERLINE, 2.0)
                # 细沙堆
                draw_circle(Vector2(556, 262), 20.0, game.SAND)
                draw_circle(Vector2(542, 268), 12.0, game.SAND.lightened(0.1))
                draw_circle(Vector2(566, 250), 4.0, game.SAND)

                _draw_bag()

        func _draw_bag() -> void:
                var r: Rect2 = game._bag_rect()
                var jx := 0.0
                if game._scrubbing:
                        jx = sin(game._t * 30.0) * 1.6 * game._scrub_dir
                # 包身（宽度按翻面进度收缩）
                var body := Rect2(r.position.x + jx, r.position.y, r.size.x, r.size.y)
                draw_rect(body, game.CANVAS, true)
                draw_rect(body, game.CANVAS_DARK, false, 2.2)
                # 盖布
                var flap := Rect2(body.position.x, body.position.y, body.size.x, 34.0)
                draw_rect(flap, game.FLAP, true)
                draw_line(Vector2(flap.position.x, flap.position.y + 34.0), Vector2(flap.position.x + flap.size.x, flap.position.y + 34.0), game.CANVAS_DARK, 2.0)
                # 扣带 + 木扣
                draw_rect(Rect2(body.get_center().x - 9.0, flap.position.y + 30.0, 18.0, 16.0), game.CANVAS_DARK, true)
                draw_circle(Vector2(body.get_center().x, flap.position.y + 38.0), 4.5, game.CANVAS)
                # 缝线
                for i in 8:
                        var sx := body.position.x + 10.0 + float(i) * ((body.size.x - 20.0) / 7.0)
                        draw_line(Vector2(sx, body.position.y + body.size.y - 12.0), Vector2(sx + 5.0, body.position.y + body.size.y - 12.0), game.STITCH, 1.0)
                # 邮包字样（正面才有）
                if game._side == 0 and game._flip_scale > 0.5:
                        var f: FontFile = load("res://assets/fonts/NotoSansSC-Regular.ttf")
                        if f != null:
                                draw_string(f, Vector2(body.get_center().x - 24.0, body.position.y + 78.0), "夏末邮政", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.35, 0.26, 0.14, 0.85))
                # 墨渍（随进度淡出）
                var ink_a: float = (1.0 - game._clean) * 0.75
                if ink_a > 0.01:
                        for i in game.STAINS.size():
                                var off: Vector2 = game.STAINS[i]
                                var rad: float = game.STAIN_R[i]
                                var c: Vector2 = Vector2(body.get_center().x, body.get_center().y) + off * (body.size.x / game.BAG_RECT.size.x)
                                draw_circle(c, rad, Color(game.INK.r, game.INK.g, game.INK.b, ink_a))
                                draw_circle(c + Vector2(rad * 0.5, rad * 0.4), rad * 0.45, Color(game.INK.r, game.INK.g, game.INK.b, ink_a * 0.7))
                # 搓净进度微光
                if game._clean > 0.05:
                        draw_rect(Rect2(body.position.x, body.position.y + body.size.y - 4.0, body.size.x * game._clean, 3.0), Color(0.9, 0.85, 0.6, 0.5), true)
