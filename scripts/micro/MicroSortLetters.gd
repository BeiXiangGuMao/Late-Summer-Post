extends Control
## 微机关 03：分拣信件
## 「蓝戳送近郊，红戳送本市，绿戳交乡邮班车。」——老周的教学日常。
## 玩法：把 4 封信拖进对应颜色的邮格；分错弹回并记一次失误。
## 信封与邮格程序化绘制，地址文本用中文标签。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

const BOX_DEFS := [
        {"key": "blue", "label": "蓝戳 · 近郊"},
        {"key": "red", "label": "红戳 · 本市"},
        {"key": "green", "label": "绿戳 · 乡邮"},
]
const LETTER_DEFS := [
        {"addr": "巷尾 3 号 · 王阿婆", "stamp": "red"},
        {"addr": "河沿路 12 号 · 陈老师", "stamp": "blue"},
        {"addr": "桥南诊所 · 林医生", "stamp": "red"},
        {"addr": "杏花村 · 周婆婆", "stamp": "green"},
]

var _letters: Array = []
var _boxes: Array = []
var _drag_letter: Control = null
var _drag_offset := Vector2.ZERO
var _done_count := 0
var _miss := 0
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

        # 邮格（三个）
        var bx := [70.0, 250.0, 430.0]
        for i in BOX_DEFS.size():
                var def: Dictionary = BOX_DEFS[i]
                var box := BoxDraw.new()
                box.size = Vector2(150, 74)
                box.position = Vector2(bx[i], 232)
                box.box_key = String(def.get("key", ""))
                box.mouse_filter = Control.MOUSE_FILTER_IGNORE
                add_child(box)
                var label := Label.new()
                label.text = String(def.get("label", ""))
                label.position = Vector2(0, 4)
                label.size = Vector2(150, 20)
                label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
                label.mouse_filter = Control.MOUSE_FILTER_IGNORE
                var bold: FontFile = load(FONT_BOLD)
                if bold != null:
                        label.add_theme_font_override("font", bold)
                label.add_theme_font_size_override("font_size", 12)
                label.add_theme_color_override("font_color", Color(1.0, 0.957, 0.878))
                box.add_child(label)
                _boxes.append(box)

        # 信件（4 封，位置略随机）
        var spawn := [Vector2(60, 66), Vector2(240, 96), Vector2(420, 60), Vector2(310, 140)]
        for i in LETTER_DEFS.size():
                var def: Dictionary = LETTER_DEFS[i]
                var letter := LetterDraw.new()
                letter.size = Vector2(178, 46)
                letter.position = spawn[i]
                letter.stamp_key = String(def.get("stamp", ""))
                letter.addr_text = String(def.get("addr", ""))
                letter.mouse_filter = Control.MOUSE_FILTER_STOP
                letter.gui_input.connect(_on_letter_gui_input.bind(letter))
                add_child(letter)
                _letters.append(letter)

        # 提示
        var bold: FontFile = load(FONT_BOLD)
        var reg: FontFile = load(FONT_REG)
        _hint = Label.new()
        _hint.text = "照邮戳分拣：蓝戳近郊 · 红戳本市 · 绿戳乡邮（0/4）"
        _hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        _hint.offset_top = -34
        _hint.offset_bottom = -8
        if bold != null:
                _hint.add_theme_font_override("font", bold)
        _hint.add_theme_font_size_override("font_size", 14)
        _hint.add_theme_color_override("font_color", Color(1.0, 0.957, 0.878))
        _hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_hint)

        var credit := Label.new()
        credit.text = "老周：「第一百天，出师了。」"
        credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        credit.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        credit.offset_left = -400
        credit.offset_top = 6
        credit.offset_bottom = 24
        if reg != null:
                credit.add_theme_font_override("font", reg)
        credit.add_theme_font_size_override("font_size", 10)
        credit.add_theme_color_override("font_color", Color(0.85, 0.75, 0.62))
        credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(credit)

# ---------- 信与邮格绘制（内部类） ----------

class LetterDraw extends Control:
        const STAMP_COLORS := {
                "blue": Color("6c8ea4"),
                "red": Color("d96a5b"),
                "green": Color("7fa65b"),
        }
        var stamp_key := "blue"
        var addr_text := ""
        var settled := false
        func _draw() -> void:
                var w := size.x
                var h := size.y
                draw_rect(Rect2(0, 0, w, h), Color(1.0, 0.96, 0.9), true)
                draw_rect(Rect2(0, 0, w, h), Color(0.82, 0.7, 0.55), false, 1.5)
                # 邮戳圆
                var col: Color = STAMP_COLORS.get(stamp_key, Color.BLUE)
                draw_circle(Vector2(24, h / 2.0), 13.0, col)
                draw_arc(Vector2(24, h / 2.0), 13.0, 0.0, TAU, 24, Color(1, 1, 1, 0.7), 1.5)
                # 地址线
                draw_line(Vector2(46, 16), Vector2(w - 10, 16), Color(0.75, 0.68, 0.58), 1.0)
                draw_line(Vector2(46, 30), Vector2(w - 26, 30), Color(0.75, 0.68, 0.58), 1.0)

class BoxDraw extends Control:
        const STAMP_COLORS := {
                "blue": Color("6c8ea4"),
                "red": Color("d96a5b"),
                "green": Color("7fa65b"),
        }
        var box_key := "blue"
        func _draw() -> void:
                var col: Color = STAMP_COLORS.get(box_key, Color.GRAY)
                draw_rect(Rect2(0, 24, size.x, size.y - 24), Color(0.16, 0.14, 0.12, 0.85), true)
                draw_rect(Rect2(0, 24, size.x, size.y - 24), col, false, 2.5)
                # 投信口
                draw_rect(Rect2(size.x / 2.0 - 40, 30, 80, 8), col, true)

# ---------- 拖拽 ----------

func _on_letter_gui_input(event: InputEvent, letter: Control) -> void:
        if _busy or (letter as LetterDraw).settled:
                return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        _drag_letter = letter
                        _drag_offset = letter.position - get_global_mouse_position()
                        letter.z_index = 10
                        letter.scale = Vector2(1.05, 1.05)
                        AudioManager.play_sfx("paper", -12.0)
                else:
                        _release_letter(letter)
        elif event is InputEventMouseMotion and _drag_letter == letter:
                letter.position = get_global_mouse_position() + _drag_offset

func _release_letter(letter: Control) -> void:
        _drag_letter = null
        letter.scale = Vector2(1.0, 1.0)
        var center: Vector2 = letter.position + letter.size / 2.0
        var target_box := _box_at(center)
        if target_box != null:
                var want: String = (letter as LetterDraw).stamp_key
                var got: String = (target_box as BoxDraw).box_key
                if want == got:
                        _settle(letter, target_box)
                else:
                        _miss += 1
                        AudioManager.play_sfx("click", -6.0)
                        _hint.text = "分错了。老周：「急什么，信又不是风。」（%d/4）" % _done_count
                        var tw := create_tween()
                        tw.tween_property(letter, "position", letter.position + Vector2(0, -6), 0.07)
                        tw.tween_property(letter, "position", letter.position + Vector2(0, 6), 0.07)
                        tw.tween_property(letter, "position", _letters_home_for(letter), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        else:
                var tw2 := create_tween()
                tw2.tween_property(letter, "position", _letters_home_for(letter), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _letters_home_for(letter: Control) -> Vector2:
        # 弹回出生点（按当前数组顺序保存的 home）
        var idx := _letters.find(letter)
        var homes := [Vector2(60, 66), Vector2(240, 96), Vector2(420, 60), Vector2(310, 140)]
        if idx >= 0 and idx < homes.size():
                return homes[idx]
        return letter.position

func _box_at(center: Vector2) -> Control:
        for b in _boxes:
                var r := Rect2(b.position + Vector2(0, 24), (b as Control).size - Vector2(0, 24))
                if r.has_point(center):
                        return b
        return null

func _settle(letter: Control, box: Control) -> void:
        _busy = true
        _done_count += 1
        _hint.text = "照邮戳分拣：蓝戳近郊 · 红戳本市 · 绿戳乡邮（%d/4）" % _done_count
        AudioManager.play_sfx("stamp")
        var tw := create_tween()
        tw.set_parallel(true)
        tw.tween_property(letter, "position", box.position + Vector2(box.size.x / 2.0 - letter.size.x / 2.0, 30), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        tw.tween_property(letter, "modulate:a", 0.0, 0.28)
        tw.chain().tween_callback(_after_settle)

func _after_settle() -> void:
        _busy = false
        if _done_count >= LETTER_DEFS.size():
                _busy = true
                if _miss == 0:
                        _hint.text = "四封全对。老周：「手稳。盖章。」"
                else:
                        _hint.text = "分拣完毕（失误 %d 次）。老周：「手稳了，就行。」" % _miss
                AudioManager.play_sfx("chime", -6.0)
                var tw := create_tween()
                tw.tween_interval(1.2)
                tw.tween_property(self, "modulate:a", 0.0, 0.5)
                tw.tween_callback(_emit_finished)

func _emit_finished() -> void:
        finished.emit()
