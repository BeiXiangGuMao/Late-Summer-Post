extends Node
## 全局游戏状态（autoload：GameState）
## 管理：天数、旗标、干预登记表、对话日志（LOG-01~13）、全局褪色度、存档与元数据。
##
## 褪色规范（Art Bible）：
##   Day 1-9   饱和度 1.0（满饱和，奶油 #FFF4E0 / 蜜糖 #F7B267 全力发力）
##   Day 10 起 每日 -8%，最低 0.76（Day13 青灰 #9BA8AB 基调）
## 永不褪色例外（正式版逐资产处理，预览版由 fade_sat shader 统一近似）：
##   阿萤的发绳 #FF8C42 / 雨靴 #FFD23F

const GAME_TITLE := "夏末邮局"
const VERSION := "v0.9 预览内测版 · Day1-16 全线贯通"
const SAVE_PATH := "user://save.json"
const META_PATH := "user://meta.json"
const FEEDBACK_PATH := "user://feedback.json"

const SAT_MIN := 0.68          # 褪色下限（Day13 青灰基调 #9BA8AB，与美术圣经一致）
const FADE_START_DAY := 10     # 从第几天开始褪色
const FADE_PER_DAY := 0.08     # 每日褪色量
const LOG_TOTAL := 17          # LOG-01 ~ 13 主线 + LOG-14~17（倒计时与告别追加）

## 日程表（冷开场基准：8/23 星期六 → Day1 = 八月八日 · 星期五）。
## v0.8 收束：第十三日 = 八月二十二日（台风前夜）、第十四日 = 八月二十三日（台风过境）。
## 八月二十 / 二十一日是「空白」——被守候与失眠吞掉的两天，在 day13 开场用旁白带过。
## v0.9 终章：第十五日 = 八月二十四日（余波 · 读）、第十六日 = 八月二十五日（终章 · 寄）。
const DAY_NAMES := {
        1: "八月八日", 2: "八月九日", 3: "八月十日", 4: "八月十一日",
        5: "八月十二日", 6: "八月十三日", 7: "八月十四日", 8: "八月十五日",
        9: "八月十六日", 10: "八月十七日", 11: "八月十八日", 12: "八月十九日",
        13: "八月二十二日", 14: "八月二十三日", 15: "八月二十四日", 16: "八月二十五日",
}

func day_name(day: int) -> String:
        return String(DAY_NAMES.get(day, "夏末某日"))

var current_day: int = 1
var flags: Dictionary = {}
var intervention_log: Array = []   # 干预登记表：[{day, action, result}]
var log_collected: Array = []      # 对话日志：[{id, text}]
var ending_seen: Array = []        # 已达结局：["A"/"B"/"C"]（真结局 C 见过 → 主标题进化）
var saturation: float = 1.0
var cold_open_seen: bool = false

# ---------- 旗标 ----------

func has_flag(key: String) -> bool:
        return bool(flags.get(key, false))

func set_flag(key: String, value: Variant) -> void:
        flags[key] = value

# ---------- 对话日志 ----------

func add_log(id: String, text: String) -> bool:
        for e in log_collected:
                if String(e.get("id", "")) == id:
                        return false
        log_collected.append({"id": id, "text": text})
        return true

func log_count() -> int:
        return log_collected.size()

# ---------- 干预登记表（6 项干预全部以角色逻辑失败） ----------

func add_intervention(day: int, action: String, result: String) -> void:
        intervention_log.append({"day": day, "action": action, "result": result})

## 结局判定（与 Web 版一致）：本局登记的干预次数 ≥6 → C（真结局）/
## ≥3 → B / 否则 A。拉钩是必选事件，全程最多 6 次。
func compute_ending() -> String:
        var n := intervention_log.size()
        if n >= 6:
                return "C"
        if n >= 3:
                return "B"
        return "A"

func record_ending(id: String) -> void:
        if not ending_seen.has(id):
                ending_seen.append(id)

# ---------- 褪色公式 ----------

func saturation_for_day(day: int) -> float:
        if day < FADE_START_DAY:
                return 1.0
        if day >= 15:
                return 0.45   # 余波 / 终章：褪到 55%，青灰 #9BA8AB 基调（色彩回暖由时间轴 sat 条目接管）
        if day >= 14:
                return 0.55   # 台风日：褪到 45%，青蓝暗调（#1C2430 染色由时间轴 tint 条目接管）
        return max(SAT_MIN, 1.0 - FADE_PER_DAY * float(day - FADE_START_DAY + 1))

func set_day(day: int) -> void:
        current_day = day
        saturation = saturation_for_day(day)

# ---------- 新游戏 ----------

func new_game() -> void:
        current_day = 1
        flags = {}
        intervention_log = []
        log_collected = []
        # ending_seen 不清空：真结局的记忆跨周目保留（主标题进化为「等我这个夏天结束」）
        saturation = 1.0

# ---------- 存档：撕日历（按天存档，撕下 = 保存） ----------

func has_save() -> bool:
        return FileAccess.file_exists(SAVE_PATH)

func save_game() -> bool:
        var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
        if f == null:
                return false
        var data := {
                "day": current_day,
                "flags": flags,
                "intervention_log": intervention_log,
                "log_collected": log_collected,
                "ending_seen": ending_seen,
                "saturation": saturation,
                "version": VERSION,
        }
        f.store_string(JSON.stringify(data, "  "))
        return true

func load_game() -> bool:
        if not FileAccess.file_exists(SAVE_PATH):
                return false
        var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
        if f == null:
                return false
        var data = JSON.parse_string(f.get_as_text())
        if typeof(data) != TYPE_DICTIONARY:
                # v0.7 自愈：存档损坏（半截写入 / 磁盘异常）就删掉脏文件，
                # 避免每次重进都读到坏档卡死；标题界面会自动回退到新游戏。
                DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
                push_warning("GameState: save.json 损坏，已删除（重新开始）")
                return false
        current_day = clampi(int(data.get("day", 1)), 1, 16)
        var fl = data.get("flags", {})
        flags = fl if typeof(fl) == TYPE_DICTIONARY else {}
        var iv = data.get("intervention_log", [])
        intervention_log = iv if typeof(iv) == TYPE_ARRAY else []
        var lg = data.get("log_collected", [])
        log_collected = lg if typeof(lg) == TYPE_ARRAY else []
        var es = data.get("ending_seen", [])
        ending_seen = es if typeof(es) == TYPE_ARRAY else []
        saturation = clampf(float(data.get("saturation", saturation_for_day(current_day))), 0.0, 1.0)
        return true

# ---------- 存档预览（标题界面显示撕到第几页） ----------

func peek_save_day() -> int:
        if not FileAccess.file_exists(SAVE_PATH):
                return 0
        var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
        if f == null:
                return 0
        var data = JSON.parse_string(f.get_as_text())
        if typeof(data) != TYPE_DICTIONARY:
                return 0
        return clampi(int(data.get("day", 0)), 0, 16)

# ---------- 元数据（冷开场是否看过） ----------

func _ready() -> void:
        _load_meta()

func _load_meta() -> void:
        if not FileAccess.file_exists(META_PATH):
                return
        var f := FileAccess.open(META_PATH, FileAccess.READ)
        if f == null:
                return
        var data = JSON.parse_string(f.get_as_text())
        if typeof(data) != TYPE_DICTIONARY:
                # v0.7 自愈：meta.json 损坏时直接删除，游戏回到「首次启动」状态，
                # 不再需要玩家手动去 %APPDATA% 里删文件才能重进。
                DirAccess.remove_absolute(ProjectSettings.globalize_path(META_PATH))
                push_warning("GameState: meta.json 损坏，已删除（重播冷开场）")
                return
        cold_open_seen = bool(data.get("cold_open_seen", false))

func mark_cold_open_seen() -> void:
        cold_open_seen = true
        var f := FileAccess.open(META_PATH, FileAccess.WRITE)
        if f != null:
                f.store_string(JSON.stringify({"cold_open_seen": true}))

# ---------- 内测反馈（预览版内置问卷，写入 user://feedback.json） ----------

func save_feedback(answers: Dictionary) -> bool:
        var f := FileAccess.open(FEEDBACK_PATH, FileAccess.WRITE)
        if f == null:
                return false
        var data := {
                "version": VERSION,
                "day": current_day,
                "log_count": log_count(),
                "answers": answers,
                "time": Time.get_datetime_string_from_system(false, true),
        }
        f.store_string(JSON.stringify(data, "  "))
        return true
