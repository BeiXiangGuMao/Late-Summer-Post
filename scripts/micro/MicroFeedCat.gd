extends Control
## 微机关 02：喂猫
## 「邮票来了！」——邮票是邮局的橘猫，每天巡逻完整条巷子，第一站是小满家。
## 玩法：把 3 罐猫粮拖到碗边，邮票会一口一口吃掉；喂完打嗝收工。
## 猫用 AI 生成图（assets/art/props/cat.png，已抠除白底）；罐与碗程序化绘制。

signal finished

const CAT_TEX := "res://assets/art/props/cat.png"
const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const BOWL_CENTER := Vector2(300, 258)
const FED_NEEDED := 3

var _cat: Control
var _cans: Array = []
var _cans_home: Array = []
var _fed := 0
var _drag_can: Control = null
var _drag_offset := Vector2.ZERO
var _hint: Label
var _busy := false

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.08, 0.07, 0.06, 0.55)
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(dim)

        # 地板提示圈（碗）
        var bowl := BowlDraw.new()
        bowl.position = BOWL_CENTER
        bowl.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(bowl)

        # 猫
        _cat = _make_cat()
        _cat.position = Vector2(140, 150)
        _cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_cat)

        # 三罐猫粮
        var homes := [Vector2(452, 196), Vector2(516, 210), Vector2(580, 190)]
        for i in FED_NEEDED:
                var can := CanDraw.new()
                can.index = i
                can.size = Vector2(46, 56)
                can.position = homes[i]
                can.mouse_filter = Control.MOUSE_FILTER_STOP
                can.gui_input.connect(_on_can_gui_input.bind(can))
                add_child(can)
                _cans.append(can)
                _cans_home.append(homes[i])

        # 提示
        var bold: FontFile = load(FONT_BOLD)
        var reg: FontFile = load(FONT_REG)
        _hint = Label.new()
        _hint.text = "把猫粮拖到碗边，喂饱邮票（0/3）"
        _hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        _hint.offset_top = -46
        _hint.offset_bottom = -20
        if bold != null:
                _hint.add_theme_font_override("font", bold)
        _hint.add_theme_font_size_override("font_size", 14)
        _hint.add_theme_color_override("font_color", Color(1.0, 0.957, 0.878))
        _hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_hint)

        var credit := Label.new()
        credit.text = "邮票 · 邮局常驻猫，工龄比小满长"
        credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        credit.offset_top = -20
        credit.offset_bottom = -4
        if reg != null:
                credit.add_theme_font_override("font", reg)
        credit.add_theme_font_size_override("font_size", 10)
        credit.add_theme_color_override("font_color", Color(0.85, 0.75, 0.62))
        credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(credit)

func _make_cat() -> Control:
        if ResourceLoader.exists(CAT_TEX):
                var tr := TextureRect.new()
                tr.texture = load(CAT_TEX)
                tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
                tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
                tr.custom_minimum_size = Vector2(150, 116)
                tr.size = Vector2(150, 116)
                return tr
        # 兜底：程序化小猫
        var fb := CatFallback.new()
        fb.size = Vector2(150, 116)
        return fb

class CatFallback extends Control:
        func _draw() -> void:
                var body := Color("e8a35c")
                draw_circle(Vector2(75, 74), 34, body)
                draw_circle(Vector2(58, 42), 16, body)
                draw_circle(Vector2(92, 42), 16, body)
                draw_polygon(PackedVector2Array([Vector2(46, 32), Vector2(58, 28), Vector2(54, 44)]), PackedColorArray([body]))
                draw_polygon(PackedVector2Array([Vector2(80, 28), Vector2(92, 32), Vector2(96, 44)]), PackedColorArray([body]))
                draw_circle(Vector2(52, 40), 2.5, Color(0.2, 0.15, 0.1))
                draw_circle(Vector2(84, 40), 2.5, Color(0.2, 0.15, 0.1))
                draw_line(Vector2(60, 50), Vector2(70, 50), Color(0.4, 0.25, 0.12), 1.5)

class BowlDraw extends Control:
        func _draw() -> void:
                var pts := PackedVector2Array()
                for i in 24:
                        var a := TAU * float(i) / 24.0
                        pts.append(Vector2(cos(a) * 34.0, sin(a) * 14.0))
                draw_colored_polygon(pts, Color(0.72, 0.5, 0.3))
                var inner := PackedVector2Array()
                for i in 24:
                        var a := TAU * float(i) / 24.0
                        inner.append(Vector2(cos(a) * 24.0, sin(a) * 9.0))
                draw_colored_polygon(inner, Color(0.5, 0.34, 0.2))

class CanDraw extends Control:
        var index := 0
        var eaten := false
        func _draw() -> void:
                draw_rect(Rect2(0, 0, 46, 56), Color("8ba7ab"), true)
                draw_rect(Rect2(0, 0, 46, 10), Color("f7b267"), true)
                draw_rect(Rect2(6, 20, 34, 16), Color(1, 0.96, 0.9), true)
                draw_rect(Rect2(0, 0, 46, 56), Color(0.5, 0.55, 0.58), false, 1.5)

# ---------- 拖拽 ----------

func _on_can_gui_input(event: InputEvent, can: Control) -> void:
        if _busy or (can as CanDraw).eaten:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        _drag_can = can
                        _drag_offset = can.position - get_global_mouse_position()
                        can.z_index = 10
                        can.scale = Vector2(1.06, 1.06)
                        AudioManager.play_sfx("click", -14.0)
                else:
                        _release_can(can)
        elif event is InputEventMouseMotion and _drag_can == can:
                can.position = get_global_mouse_position() + _drag_offset

func _release_can(can: Control) -> void:
        _drag_can = null
        can.z_index = 0
        can.scale = Vector2(1.0, 1.0)
        var can_center: Vector2 = can.position + can.size / 2.0
        if can_center.distance_to(BOWL_CENTER) < 58.0:
                _feed(can)
        else:
                # 弹回原位
                var tw := create_tween()
                tw.tween_property(can, "position", _cans_home[(can as CanDraw).index], 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _feed(can: Control) -> void:
        (can as CanDraw).eaten = true   # 标记已吃完，防止淡出后的「隐形罐头」还能被抓取
        _busy = true
        _fed += 1
        _hint.text = "把猫粮拖到碗边，喂饱邮票（%d/3）" % _fed
        AudioManager.play_sfx("chime", -8.0)
        var tw := create_tween()
        tw.set_parallel(true)
        tw.tween_property(can, "position", BOWL_CENTER + Vector2(40, -34), 0.2)
        tw.tween_property(can, "modulate:a", 0.0, 0.3)
        # 猫吃一口：squash & squash
        var ct := create_tween()
        ct.tween_property(_cat, "scale", Vector2(1.05, 0.95), 0.14)
        ct.tween_property(_cat, "scale", Vector2(0.97, 1.03), 0.14)
        ct.tween_property(_cat, "scale", Vector2(1.0, 1.0), 0.1)
        ct.tween_callback(_after_bite)

func _after_bite() -> void:
        _busy = false
        if _fed >= FED_NEEDED:
                _busy = true
                _hint.text = "邮票打了个饱嗝，用尾巴拍了两下地。"
                AudioManager.play_sfx("paper", -6.0)
                var tw := create_tween()
                tw.tween_interval(1.1)
                tw.tween_property(self, "modulate:a", 0.0, 0.5)
                tw.tween_callback(_emit_finished)

func _emit_finished() -> void:
        finished.emit()
