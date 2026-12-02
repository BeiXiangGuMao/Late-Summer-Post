extends Control
## 微机关 06：数邮票（Day 3 · 邮票本）
## 「从九岁开始攒的，一本快满了。」
## 玩法：把邮票本里的邮票一张一张点过去——每点一张，阿萤会报一句它的来历。
## 最后一张萤火虫邮票是伏笔（「办大事的那天才能用」）。无失败，纯收集手感。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const PAGE_A := Rect2(84, 66, 226, 200)
const PAGE_B := Rect2(330, 66, 226, 200)
const PAPER := Color(1.0, 0.97, 0.90)
const PAPER_EDGE := Color(0.85, 0.76, 0.62)
const BINDING := Color(0.62, 0.52, 0.40)

## 七张邮票：类型 / 页内位置 / 票面价 / 阿萤的碎碎念
const STAMPS := [
        { "kind": "flower", "pos": Vector2(128, 108), "price": "8分", "quote": "樱花这张是邻居阿婆给的。她说花会记得看花的人。" },
        { "kind": "boat", "pos": Vector2(208, 108), "price": "1角", "quote": "船！爸爸的信会不会坐船来？" },
        { "kind": "lighthouse", "pos": Vector2(288, 108), "price": "2角", "quote": "灯塔一闪一闪的，是给船发的信。" },
        { "kind": "mailbox", "pos": Vector2(128, 196), "price": "8分", "quote": "邮筒邮票！和巷口那只长得一模一样。" },
        { "kind": "goldfish", "pos": Vector2(208, 196), "price": "1角", "quote": "金鱼邮票放水里会游吗？不会。我试过，撕坏了半张。" },
        { "kind": "moon", "pos": Vector2(368, 108), "price": "2角", "quote": "月亮这张最旧，边角都摸软了。" },
        { "kind": "firefly", "pos": Vector2(448, 196), "price": "5毛", "quote": "萤火虫这张是去年在县城买的。五毛。——要办大事的时候，才能用。" },
]

var _collected := 0
var _firefly_seen := false
var _scene: SceneDraw
var _hint: Label
var _prog: Label
var _finishing := false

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

        # 邮票（可点击子控件）
        for s in STAMPS:
                var st := StampDraw.new()
                st.kind = String(s.get("kind", "flower"))
                st.price = String(s.get("price", "8分"))
                st.size = Vector2(56, 66)
                st.position = s.get("pos", Vector2.ZERO)
                st.mouse_filter = Control.MOUSE_FILTER_STOP
                st.gui_input.connect(_on_stamp_input.bind(st))
                add_child(st)

        var reg: FontFile = load(FONT_REG)
        var bold: FontFile = load(FONT_BOLD)
        _hint = _make_label(bold, 14, Color(1.0, 0.957, 0.878), -58)
        _hint.text = "把邮票一张一张点过去——听听它们的故事"
        add_child(_hint)
        _prog = _make_label(reg, 11, Color(0.9, 0.8, 0.7), -30)
        _prog.text = "已数 0 / 7"
        add_child(_prog)

        var credit := Label.new()
        credit.text = "邮票本 · 九岁那年的字迹歪歪扭扭，不许笑"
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

# ---------- 交互 ----------

func _on_stamp_input(event: InputEvent, st: StampDraw) -> void:
        if _finishing or st.picked or not (event is InputEventMouseButton):
                return
        if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
                st.pick()
                AudioManager.play_sfx("chime", -10.0)
                _collected += 1
                if st.kind == "firefly":
                        _firefly_seen = true
                        AudioManager.play_sfx("stamp", -10.0)
                _hint.text = String(STAMPS[_index_of(st)].get("quote", ""))
                _prog.text = "已数 %d / 7" % _collected
                if _collected >= STAMPS.size():
                        _finishing = true
                        var tw := create_tween()
                        tw.tween_interval(1.9)
                        tw.tween_property(self, "modulate:a", 0.0, 0.55)
                        tw.tween_callback(_emit_finished)

func _index_of(st: StampDraw) -> int:
        for i in STAMPS.size():
                if String(STAMPS[i].get("kind", "")) == st.kind:
                        return i
        return 0

func _emit_finished() -> void:
        finished.emit()

# ---------- 场景绘制 ----------

class SceneDraw extends Control:
        var game: Control
        func _draw() -> void:
                if game == null:
                        return
                # 邮票本左右两页
                draw_rect(game.PAGE_A, game.PAPER, true)
                draw_rect(game.PAGE_A, game.PAPER_EDGE, false, 2.0)
                draw_rect(game.PAGE_B, game.PAPER, true)
                draw_rect(game.PAGE_B, game.PAPER_EDGE, false, 2.0)
                # 页内浅格线（贴票的格子）
                for r in 2:
                        for c in 3:
                                var cell := Rect2(game.PAGE_A.position.x + 14.0 + float(c) * 72.0, game.PAGE_A.position.y + 20.0 + float(r) * 86.0, 62, 74)
                                draw_rect(cell, Color(0.9, 0.86, 0.78, 0.8), false, 1.0)
                # 中缝装订
                draw_rect(Rect2(314, 60, 12, 212), game.BINDING, true)
                for i in 6:
                        draw_circle(Vector2(320, 78.0 + float(i) * 32.0), 2.6, Color(0.4, 0.34, 0.26))
                # 页脚小字
                draw_line(Vector2(game.PAGE_A.position.x + 16, game.PAGE_A.position.y + 186), Vector2(game.PAGE_A.position.x + 120, game.PAGE_A.position.y + 186), game.PAPER_EDGE, 1.0)
                draw_line(Vector2(game.PAGE_B.position.x + 16, game.PAGE_B.position.y + 186), Vector2(game.PAGE_B.position.x + 120, game.PAGE_B.position.y + 186), game.PAPER_EDGE, 1.0)

## 单张邮票（子控件自绘）
class StampDraw extends Control:
        var kind := "flower"
        var price := "8分"
        var picked := false
        var _font: FontFile

        func _ready() -> void:
                pivot_offset = size / 2.0
                _font = load("res://assets/fonts/NotoSansSC-Regular.ttf")

        func pick() -> void:
                picked = true
                var tw := create_tween()
                tw.tween_property(self, "scale", Vector2(1.22, 1.22), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
                tw.tween_property(self, "scale", Vector2(1.0, 1.0), 0.14)

        func _draw() -> void:
                var w := size.x
                var h := size.y
                var dimmed := 1.0 if not picked else 0.72
                var base := Color(1.0, 0.965, 0.90, dimmed)
                var edge := Color(0.72, 0.60, 0.44, dimmed)
                # 票面（锯齿边用小圆点近似）
                draw_rect(Rect2(0, 0, w, h), base, true)
                draw_rect(Rect2(0, 0, w, h), edge, false, 1.5)
                for i in 10:
                        var x := (w / 10.0) * (float(i) + 0.5)
                        draw_circle(Vector2(x, 0), 1.6, base)
                        draw_circle(Vector2(x, h), 1.6, base)
                for i in 8:
                        var y := (h / 8.0) * (float(i) + 0.5)
                        draw_circle(Vector2(0, y), 1.6, base)
                        draw_circle(Vector2(w, y), 1.6, base)
                # 内框
                draw_rect(Rect2(5, 5, w - 10, h - 18), Color(0.93, 0.88, 0.78, dimmed), true)
                var art_col := Color(0.55, 0.5, 0.45, dimmed)
                match kind:
                        "flower":
                                art_col = Color(0.92, 0.60, 0.62, dimmed)
                                for i in 6:
                                        var a := TAU * float(i) / 6.0
                                        draw_circle(Vector2(w / 2.0, 28) + Vector2(cos(a), sin(a)) * 7.0, 5.0, art_col)
                                draw_circle(Vector2(w / 2.0, 28), 4.0, Color(0.95, 0.82, 0.45, dimmed))
                        "boat":
                                art_col = Color(0.42, 0.55, 0.68, dimmed)
                                draw_polygon(PackedVector2Array([Vector2(14, 40), Vector2(42, 40), Vector2(36, 48), Vector2(20, 48)]), PackedColorArray([art_col]))
                                draw_polygon(PackedVector2Array([Vector2(28, 40), Vector2(28, 22), Vector2(40, 38)]), PackedColorArray([Color(0.85, 0.88, 0.9, dimmed)]))
                                draw_line(Vector2(10, 48), Vector2(46, 48), Color(0.55, 0.65, 0.72, dimmed), 1.5)
                        "lighthouse":
                                art_col = Color(0.80, 0.52, 0.38, dimmed)
                                draw_polygon(PackedVector2Array([Vector2(24, 18), Vector2(32, 18), Vector2(36, 44), Vector2(20, 44)]), PackedColorArray([art_col]))
                                draw_rect(Rect2(22, 12, 12, 7), Color(0.95, 0.90, 0.60, dimmed), true)
                                for i in 3:
                                        draw_line(Vector2(28, 15), Vector2(10.0 + float(i) * 18.0, 4.0 + float(i) * 6.0), Color(0.95, 0.85, 0.55, dimmed * 0.8), 1.2)
                        "mailbox":
                                art_col = Color(0.72, 0.36, 0.30, dimmed)
                                draw_rect(Rect2(18, 26, 20, 16), art_col, true)
                                draw_arc(Vector2(28, 26), 10.0, PI, TAU, 12, art_col, 4.0)
                                draw_rect(Rect2(26, 40, 4, 8), Color(0.4, 0.3, 0.2, dimmed), true)
                        "goldfish":
                                art_col = Color(0.90, 0.55, 0.35, dimmed)
                                draw_circle(Vector2(26, 30), 8.0, art_col)
                                draw_polygon(PackedVector2Array([Vector2(33, 30), Vector2(42, 24), Vector2(42, 36)]), PackedColorArray([art_col]))
                                draw_circle(Vector2(23, 28), 1.4, Color(0.2, 0.15, 0.1, dimmed))
                        "moon":
                                art_col = Color(0.85, 0.83, 0.62, dimmed)
                                draw_circle(Vector2(28, 28), 11.0, art_col)
                                draw_circle(Vector2(33, 24), 9.0, Color(0.93, 0.88, 0.78, dimmed))
                                draw_circle(Vector2(22, 33), 1.4, Color(0.7, 0.65, 0.5, dimmed))
                                draw_circle(Vector2(26, 36), 1.1, Color(0.7, 0.65, 0.5, dimmed))
                        "firefly":
                                draw_rect(Rect2(5, 5, w - 10, h - 18), Color(0.20, 0.24, 0.20, dimmed), true)
                                draw_circle(Vector2(28, 28), 3.4, Color(1.0, 0.92, 0.55, dimmed))
                                draw_circle(Vector2(28, 28), 6.5, Color(1.0, 0.92, 0.55, dimmed * 0.28))
                                draw_circle(Vector2(43, 40), 2.4, Color(1.0, 0.92, 0.55, dimmed * 0.7))
                                draw_circle(Vector2(15, 42), 2.0, Color(1.0, 0.92, 0.55, dimmed * 0.55))
                # 面值
                var f: FontFile = _font
                if f != null:
                        draw_string(f, Vector2(w - 30, h - 6), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.5, 0.42, 0.3, dimmed))
                if picked:
                        draw_rect(Rect2(0, 0, w, h), Color(1.0, 0.9, 0.6, 0.16), true)
