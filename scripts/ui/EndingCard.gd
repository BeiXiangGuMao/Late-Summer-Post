extends Control
## 结局卡（终章收束 · Day16「终章 · 寄」）：
## 终章旁白走完后由时间轴 ending 条目触发，按本局干预登记次数判定三结局——
##   A《夏天结束了》（0-2 次）/ B《八月二十三日》（3-5 次）/ C《等我这个夏天结束》（6 次 · 真结局）。
## 结局判定与收录逻辑与 Web 版一致（GameState.compute_ending / record_ending）。
## 正文用 VBoxContainer 自动布局（防溢出），全程序化绘制，无美术依赖。

signal finished

const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_SERIF := "res://assets/fonts/NotoSerifSC-Regular.ttf"

const CREAM := Color(1.0, 0.957, 0.878)
const HONEY := Color(0.969, 0.698, 0.404)
const INK := Color(0.24, 0.2, 0.16)
const INK_SOFT := Color(0.45, 0.38, 0.30)
const SEAL_RED := Color(0.80, 0.30, 0.24)
const TIE_ORANGE := Color(1.0, 0.55, 0.26)   # 阿萤的发绳 #FF8C42 提亮

const PANEL_SIZE := Vector2(478, 342)

## 三结局正文（与 Web 版 ENDINGS 一字不差）
const ENDING_TITLE := {
        "A": "夏天结束了",
        "B": "八月二十三日",
        "C": "等我这个夏天结束",
}
const ENDING_SUB := {
        "A": "结局 A",
        "B": "结局 B",
        "C": "真结局 · C",
}
const ENDING_BODY := {
        "A": [
                "夏末邮局在八月三十一日按时停业。",
                "小满把最后一批信件交接给县里来的邮车，然后背起包，坐上了那班一天只有两趟的巴士。",
                "车过河边的时候他没有回头。有些事太重了，少年只能先用遗忘扛着。",
                "很多年后，他在城市的写字楼里收到过很多信。他会偶尔想起，自己曾经会盖一枚很圆的邮戳。",
                "——像小太阳的那种。",
                "夏天结束了。",
        ],
        "B": [
                "小满留在了村里。",
                "每年八月二十三日，他都会回到河边。把一封信读给河听，读完了，就把它压进石头底下。",
                "第二年石头底下空了。第三年也是。他不知道是水带走的，还是有人捡走了。",
                "他宁愿相信是邮路通了。",
                "日历一年一年地撕。他始终没有学会撕到八月二十三日就停手。",
                "——《八月二十三日》",
        ],
        "C": [
                "小满在邮局停业那天，接过了温婆婆摘下来的那枚邮戳。",
                "几年后，县邮政的名单上多了一个年轻人。他申请了这片即将撤并的乡区，一个人，一条船，一条河。",
                "他的邮包上系着一根橙色的发绳。他的雨靴是黄色的。雨天他会把信举高一点，举过头顶。",
                "这年八月二十三日，他在邮筒里发现一封信。没有寄件人，收件人写着：小满。邮编是他自己的，邮戳是空白的。",
                "信里只有一行字——",
                "「夏天还没结束哦。」",
                "——《等我这个夏天结束》",
        ],
}
const ENDING_HINT := {
        "A": "这一周，你没有伸出手。有些告别，谁也拦不住。",
        "B": "这一周，你伸出了手——但不是每一次都能坚持到底。",
        "C": "这一周，你伸出了六次手。每一次都失败了，每一次都被她记住了。",
}

var _id := "A"
var _count := 0
var _lines: Array = []
var _panel: Panel

func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_STOP

        var dim := ColorRect.new()
        dim.color = Color(0.04, 0.05, 0.06, 0.78)
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(dim)

        # 结局判定与收录（存档在撕日历时一并写入）
        _count = GameState.intervention_log.size()
        _id = GameState.compute_ending()
        GameState.record_ending(_id)

        var reg: FontFile = load(FONT_REG)
        var bold: FontFile = load(FONT_BOLD)
        var serif: FontFile = load(FONT_SERIF)

        var panel := Panel.new()
        _panel = panel
        panel.position = Vector2(320.0 - PANEL_SIZE.x * 0.5, 180.0 - PANEL_SIZE.y * 0.5)
        panel.size = PANEL_SIZE
        var sb := StyleBoxFlat.new()
        sb.bg_color = CREAM
        sb.border_color = HONEY
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(10)
        sb.shadow_color = Color(0, 0, 0, 0.35)
        sb.shadow_size = 12
        panel.add_theme_stylebox_override("panel", sb)
        add_child(panel)

        # 印章式结局标记（右上，微旋转；真结局用发绳橙）
        var seal := Label.new()
        seal.text = "结局 %s" % _id
        if bold != null:
                seal.add_theme_font_override("font", bold)
        seal.add_theme_font_size_override("font_size", 15)
        seal.add_theme_color_override("font_color", TIE_ORANGE if _id == "C" else SEAL_RED)
        seal.rotation_degrees = -8.0
        seal.position = Vector2(PANEL_SIZE.x - 88.0, 14.0)
        seal.size = Vector2(76, 24)
        seal.pivot_offset = Vector2(38, 12)
        panel.add_child(seal)
        panel.add_child(_ring(seal.position + seal.pivot_offset, 21.0))

        # 标题 / 副题
        var title := Label.new()
        title.text = String(ENDING_TITLE.get(_id, ""))
        if serif != null:
                title.add_theme_font_override("font", serif)
        title.add_theme_font_size_override("font_size", 24)
        title.add_theme_color_override("font_color", INK)
        title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        title.position = Vector2(16, 20)
        title.size = Vector2(PANEL_SIZE.x - 32, 40)
        panel.add_child(title)

        var sub := Label.new()
        sub.text = String(ENDING_SUB.get(_id, ""))
        if reg != null:
                sub.add_theme_font_override("font", reg)
        sub.add_theme_font_size_override("font_size", 12)
        sub.add_theme_color_override("font_color", INK_SOFT)
        sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        sub.position = Vector2(16, 58)
        sub.size = Vector2(PANEL_SIZE.x - 32, 20)
        panel.add_child(sub)

        # 分隔细线（蜜糖色，像信纸的横线）
        var line := ColorRect.new()
        line.color = Color(HONEY.r, HONEY.g, HONEY.b, 0.45)
        line.position = Vector2(34, 84)
        line.size = Vector2(PANEL_SIZE.x - 68, 1)
        panel.add_child(line)

        # 正文：VBox 自动布局（防溢出），逐行浮现
        var vb := VBoxContainer.new()
        vb.position = Vector2(34, 94)
        vb.size = Vector2(PANEL_SIZE.x - 68, 186)
        vb.add_theme_constant_override("separation", 4)
        panel.add_child(vb)

        var body: Array = ENDING_BODY.get(_id, [])
        for i in body.size():
                var l := Label.new()
                l.text = String(body[i])
                if reg != null:
                        l.add_theme_font_override("font", reg)
                # 真结局的关键一行用发绳橙强调
                if _id == "C" and i == body.size() - 2:
                        l.add_theme_color_override("font_color", TIE_ORANGE)
                        if bold != null:
                                l.add_theme_font_override("font", bold)
                else:
                        l.add_theme_color_override("font_color", INK)
                l.add_theme_font_size_override("font_size", 11)
                l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
                l.custom_minimum_size = Vector2(PANEL_SIZE.x - 68, 0)
                l.modulate.a = 0.0
                vb.add_child(l)
                _lines.append(l)

        # 干预回顾一行（软色）
        var hint := Label.new()
        hint.text = String(ENDING_HINT.get(_id, ""))
        if reg != null:
                hint.add_theme_font_override("font", reg)
        hint.add_theme_font_size_override("font_size", 10)
        hint.add_theme_color_override("font_color", Color(INK_SOFT.r, INK_SOFT.g, INK_SOFT.b, 0.85))
        hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        hint.position = Vector2(16, 288)
        hint.size = Vector2(PANEL_SIZE.x - 32, 18)
        panel.add_child(hint)

        # 收束按钮（v0.10：与全局同一套奶油按钮样式，不再用引擎默认灰钮）
        var btn := Button.new()
        btn.text = "合上信匣"
        if bold != null:
                btn.add_theme_font_override("font", bold)
        btn.add_theme_font_size_override("font_size", 13)
        btn.position = Vector2(PANEL_SIZE.x * 0.5 - 62.0, PANEL_SIZE.y - 36.0)
        btn.size = Vector2(124, 28)
        _style_button(btn)
        btn.pressed.connect(_on_done)
        panel.add_child(btn)

        # 入场：面板压平回弹 + 正文逐行浮现
        panel.pivot_offset = PANEL_SIZE * 0.5
        panel.scale = Vector2(0.92, 0.92)
        panel.modulate.a = 0.0
        var tw := create_tween()
        tw.set_parallel(true)
        tw.tween_property(panel, "modulate:a", 1.0, 0.35)
        tw.tween_property(panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        tw.chain()
        for i in _lines.size():
                tw.tween_interval(0.20)
                tw.tween_property(_lines[i], "modulate:a", 1.0, 0.3)

        AudioManager.play_sfx("stamp", -8.0)

func _style_button(b: Button) -> void:
        var sb := StyleBoxFlat.new()
        sb.bg_color = CREAM
        sb.border_color = HONEY
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(8)
        sb.content_margin_left = 14
        sb.content_margin_right = 14
        sb.content_margin_top = 5
        sb.content_margin_bottom = 5
        var sb_hover: StyleBoxFlat = sb.duplicate()
        sb_hover.bg_color = Color(1.0, 0.925, 0.80)
        b.add_theme_stylebox_override("normal", sb)
        b.add_theme_stylebox_override("hover", sb_hover)
        b.add_theme_stylebox_override("pressed", sb_hover)
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        b.add_theme_color_override("font_color", INK)
        b.add_theme_color_override("font_hover_color", INK)
        b.add_theme_color_override("font_pressed_color", INK)

func _ring(center: Vector2, radius: float) -> Control:
        var ring := RingDraw.new()
        ring.center = center
        ring.radius = radius
        ring.col = TIE_ORANGE if _id == "C" else SEAL_RED
        ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
        return ring

func _on_done() -> void:
        AudioManager.play_sfx("paper", -8.0)
        var tw := create_tween()
        tw.tween_property(self, "modulate:a", 0.0, 0.45)
        tw.tween_callback(func(): finished.emit())

class RingDraw extends Control:
        var center: Vector2
        var radius: float
        var col: Color

        func _draw() -> void:
                draw_arc(center, radius, 0, TAU, 40, Color(col.r, col.g, col.b, 0.85), 1.6, true)
                draw_arc(center, radius - 4.0, 0, TAU, 40, Color(col.r, col.g, col.b, 0.4), 1.0, true)
