extends Control
## 微机关 01：拧伞
## 「昨夜落了雨。阿萤说，把伞拧干挂到门后。」
## 玩法：按住伞面拖动旋转，累计拧满 3 圈 → 再点一下 → 挂上 → 完成。
## 伞面为程序化绘制（_draw），无美术依赖，预览期手感验证用。

signal finished

const TURNS_NEEDED := 3.0
const CANOPY_A := Color("f7b267")   # 蜜糖
const CANOPY_B := Color("ff8c42")   # 阿萤发绳橙
const HANDLE := Color(0.45, 0.28, 0.10)
const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"

var _holder: Node2D
var _accum := 0.0
var _dragging := false
var _last_mouse := Vector2.ZERO
var _wrung := false
var _center := Vector2(320, 148)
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

        # 门板与挂钩（静态装饰）
        var door_hook := HookDraw.new()
        door_hook.position = Vector2(520, 96)
        door_hook.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(door_hook)

        # 伞
        _holder = Node2D.new()
        _holder.position = _center
        add_child(_holder)
        var umbrella := UmbrellaDraw.new()
        umbrella.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _holder.add_child(umbrella)

        # 提示
        var reg: FontFile = load(FONT_REG)
        var bold: FontFile = load(FONT_BOLD)

        _hint = Label.new()
        _hint.text = "按住伞面，一圈一圈拧干它"
        _hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        _hint.offset_top = -58
        _hint.offset_bottom = -34
        if bold != null:
                _hint.add_theme_font_override("font", bold)
        _hint.add_theme_font_size_override("font_size", 14)
        _hint.add_theme_color_override("font_color", Color(1.0, 0.957, 0.878))
        _hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_hint)

        _prog = Label.new()
        _prog.text = "湿漉漉 0%"
        _prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _prog.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        _prog.offset_top = -30
        _prog.offset_bottom = -10
        if reg != null:
                _prog.add_theme_font_override("font", reg)
        _prog.add_theme_font_size_override("font_size", 11)
        _prog.add_theme_color_override("font_color", Color(0.9, 0.8, 0.7))
        _prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_prog)

# ---------- 伞面绘制（内部类） ----------

class UmbrellaDraw extends Control:
        const CANOPY_A := Color("f7b267")   # 蜜糖
        const CANOPY_B := Color("ff8c42")   # 阿萤发绳橙
        const HANDLE := Color(0.45, 0.28, 0.10)
        func _draw() -> void:
                var center := Vector2(0, -26)
                var r := 54.0
                var n := 8
                for i in n:
                        var a0 := PI + PI * float(i) / float(n)
                        var a1 := PI + PI * float(i + 1) / float(n)
                        var col := CANOPY_A if i % 2 == 0 else CANOPY_B
                        var pts := PackedVector2Array([center])
                        var steps := 8
                        for s in steps + 1:
                                var aa := a0 + (a1 - a0) * float(s) / float(steps)
                                pts.append(center + Vector2(cos(aa), sin(aa)) * r)
                        draw_colored_polygon(pts, col)
                draw_arc(center, r, PI, TAU, 48, Color(0.55, 0.33, 0.10), 2.5)
                draw_line(Vector2(0, -26), Vector2(0, 42), HANDLE, 4.0)
                draw_arc(Vector2(10, 42), 10.0, PI, TAU, 24, HANDLE, 4.0)

class HookDraw extends Control:
        func _draw() -> void:
                # 门板一角
                draw_rect(Rect2(30, -40, 90, 130), Color(0.55, 0.38, 0.24), true)
                draw_rect(Rect2(30, -40, 90, 130), Color(0.4, 0.27, 0.15), false, 3.0)
                # 挂钩
                draw_line(Vector2(0, -6), Vector2(14, -6), Color(0.75, 0.68, 0.55), 4.0)
                draw_arc(Vector2(14, 0), 6.0, PI, TAU, 20, Color(0.75, 0.68, 0.55), 4.0)

# ---------- 交互 ----------

func _gui_input(event: InputEvent) -> void:
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                        if _wrung:
                                _hang_up()
                                return
                        _dragging = true
                        _last_mouse = event.position
                else:
                        _dragging = false
        elif event is InputEventMouseMotion and _dragging and not _wrung:
                var a0 := (_last_mouse - _center).angle()
                var a1: float = (event.position - _center).angle()
                var d := a1 - a0
                while d > PI:
                        d -= TAU
                while d < -PI:
                        d += TAU
                _holder.rotation += d
                _accum += absf(d)
                _last_mouse = event.position
                _update_progress()
                if _accum >= TURNS_NEEDED * TAU:
                        _on_wrung()

func _update_progress() -> void:
        var pct := int(clampf(_accum / (TURNS_NEEDED * TAU), 0.0, 1.0) * 100.0)
        _prog.text = "拧干进度 %d%%" % pct

func _on_wrung() -> void:
        _wrung = true
        AudioManager.play_sfx("chime")
        _hint.text = "拧干了！点一下伞，挂到门后去"
        _prog.text = "干爽 100%"
        var tw := create_tween()
        tw.tween_property(_holder, "scale", Vector2(1.08, 1.08), 0.12)
        tw.tween_property(_holder, "scale", Vector2(1.0, 1.0), 0.12)

func _hang_up() -> void:
        AudioManager.play_sfx("paper")
        _hint.text = "伞乖乖待在门后了。"
        var tw := create_tween()
        tw.set_parallel(true)
        tw.tween_property(_holder, "position", Vector2(520, 128), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        tw.tween_property(_holder, "rotation", 0.6, 0.5)
        tw.tween_property(self, "modulate:a", 0.0, 0.85).set_delay(0.45)
        tw.chain().tween_callback(_emit_finished)

func _emit_finished() -> void:
        finished.emit()
