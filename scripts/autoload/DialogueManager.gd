extends Node
## 对话引擎（autoload：DialogueManager）
##
## 轻量时间轴驱动器：读取 data/dialogue/dayN.json，逐条步进，用信号把内容
## 交给主场景渲染。选择「自研轻量引擎」而非 Dialogic 2 的理由：
##   1. 预览内测版零插件依赖，任何人拿到工程 F5 即跑；
##   2. 干预系统 / LOG 收录 / 褪色钩子需要深度定制，自研更可控；
##   3. 数据格式为纯 JSON，写手（策划/文案）无需学习 Godot。
##
## 时间轴条目类型（全字段见《开发教程》第 3 章）：
##   narrate / say / bg / tint / sat / bgm / sfx / particles / transition / set /
##   log / intervention / micro / letter / choice / ending / end
##
## 步进规则（v0.2 修正）：
##   - 每层时间轴（主线 / 分支）各自维护 index；线性条目处理完立刻 +1；
##   - say / narrate 停在当前条目，等玩家 advance() 时才 +1；
##   - micro / letter / choice 在挂起前就消费掉当前条目（+1），
##     resume() / choose() 只做 _step()——修复 v0.1 中
##     「挂起后再 +1 一次导致跳过下一条」的双重推进 Bug；
##   - v0.2 新增：choice 的 options[i].nodes 支持内联分支时间轴
##     （选完走分支，分支走完回到主线）。分支可嵌套（栈结构）。
##
## 阻塞式交互（micro / letter / choice）会挂起引擎，由场景调用
## resume() / choose() 继续推进。

signal line_started(who: String, text: String, kind: String)   # kind: "say" | "narrate"
signal choices_available(options: Array)
signal request_bg(id: String)
signal request_tint(id: String)
signal request_bgm(id: String)
signal request_sfx(id: String)
signal request_particles(id: String)                           # none / dust / fireflies / rain
signal request_saturation(v: float)                             # 中途调整褪色度（终章色彩回暖）
signal request_micro(id: String)
signal request_letter(id: String)
signal request_ending                                           # 结局卡（终章收束）
signal request_transition(kind: String)                        # reveal / cover / fade_out / fade_in
signal log_collected(id: String, text: String)
signal timeline_finished
signal day_ended

var entries: Array = []               # 主线时间轴
var index: int = 0                    # 主线位置
var _branch_stack: Array = []         # 分支栈：[{entries: Array, index: int}]，后进先出
var active: bool = false
var waiting_interactive: bool = false
var input_locked: bool = false        # 暂停菜单等系统层打开时，锁住对话推进输入
var day_title: String = ""            # 当前日 JSON 的 title（日历 / 存档用）
var day_date_text: String = ""        # 当前日 JSON 的 date_text
var day_weather: String = ""          # 当前日 JSON 的 weather（撕日历一句话）

var _pending_options: Array = []      # choice 挂起期间的选项缓存

func start_day(day: int) -> bool:
        var path := "res://data/dialogue/day%d.json" % day
        if not FileAccess.file_exists(path):
                push_warning("DialogueManager: 找不到时间轴 %s" % path)
                return false
        var f := FileAccess.open(path, FileAccess.READ)
        var data = JSON.parse_string(f.get_as_text())
        if typeof(data) != TYPE_DICTIONARY:
                push_warning("DialogueManager: 时间轴解析失败 %s" % path)
                return false
        day_title = String(data.get("title", ""))
        day_date_text = String(data.get("date_text", ""))
        day_weather = String(data.get("weather", "晴"))
        entries = data.get("entries", [])
        index = 0
        _branch_stack = []
        active = true
        waiting_interactive = false
        _pending_options = []
        _step()
        return true

func stop() -> void:
        active = false
        waiting_interactive = false
        _pending_options = []

## 当前生效的时间轴层（分支优先）与位置。
func _cur_list() -> Array:
        if _branch_stack.size() > 0:
                return _branch_stack[-1]["entries"]
        return entries

func _cur_index() -> int:
        if _branch_stack.size() > 0:
                return int(_branch_stack[-1]["index"])
        return index

func _cur_advance() -> void:
        if _branch_stack.size() > 0:
                _branch_stack[-1]["index"] = int(_branch_stack[-1]["index"]) + 1
        else:
                index += 1

## 处理当前条目；线性条目处理完立刻 +1 继续扫描，
## 直到遇到 say / narrate（等待玩家推进）或阻塞交互（等待 resume/choose）。
func _step() -> void:
        if not active:
                return
        while true:
                var list := _cur_list()
                var idx := _cur_index()
                if idx >= list.size():
                        if _branch_stack.size() > 0:
                                _branch_stack.pop_back()   # 分支走完，回到上一层继续
                                continue
                        active = false
                        timeline_finished.emit()
                        return
                var e: Dictionary = list[idx]
                var t := String(e.get("type", ""))
                match t:
                        "say":
                                line_started.emit(String(e.get("who", "")), String(e.get("text", "")), "say")
                                return
                        "narrate":
                                line_started.emit("", String(e.get("text", "")), "narrate")
                                return
                        "bg":
                                request_bg.emit(String(e.get("id", "")))
                                _cur_advance()
                        "tint":
                                request_tint.emit(String(e.get("id", "")))
                                _cur_advance()
                        "sat":
                                request_saturation.emit(clampf(float(e.get("v", 1.0)), 0.0, 1.0))
                                _cur_advance()
                        "bgm":
                                request_bgm.emit(String(e.get("id", "")))
                                _cur_advance()
                        "sfx":
                                request_sfx.emit(String(e.get("id", "")))
                                _cur_advance()
                        "particles":
                                request_particles.emit(String(e.get("id", "none")))
                                _cur_advance()
                        "transition":
                                request_transition.emit(String(e.get("kind", "")))
                                _cur_advance()
                        "set":
                                var fl: Dictionary = e.get("flags", {})
                                for k in fl.keys():
                                        GameState.set_flag(String(k), fl[k])
                                _cur_advance()
                        "intervention":
                                GameState.add_intervention(
                                        int(e.get("day", GameState.current_day)),
                                        String(e.get("action", "")),
                                        String(e.get("result", ""))
                                )
                                _cur_advance()
                        "log":
                                GameState.add_log(String(e.get("id", "")), String(e.get("text", "")))
                                log_collected.emit(String(e.get("id", "")), String(e.get("text", "")))
                                _cur_advance()
                        "micro":
                                _cur_advance()
                                waiting_interactive = true
                                request_micro.emit(String(e.get("id", "")))
                                return
                        "letter":
                                _cur_advance()
                                waiting_interactive = true
                                request_letter.emit(String(e.get("id", "")))
                                return
                        "ending":
                                _cur_advance()
                                waiting_interactive = true
                                request_ending.emit()
                                return
                        "choice":
                                _cur_advance()
                                waiting_interactive = true
                                _pending_options = e.get("options", [])
                                choices_available.emit(_pending_options)
                                return
                        "end":
                                active = false
                                _branch_stack = []
                                day_ended.emit()
                                return
                        _:
                                push_warning("DialogueManager: 未知条目类型「%s」，已跳过" % t)
                                _cur_advance()

## 玩家点击推进当前台词：走过当前条目，再处理下一条。
func advance() -> void:
        if not active or waiting_interactive or input_locked:
                return
        _cur_advance()
        _step()

## 玩家选择了某个选项（由主场景的对话框回调）。
## 选项可带 flags（写旗标）与 nodes（内联分支时间轴，走完回主线）。
func choose(option_index: int) -> void:
        if not waiting_interactive:
                return
        waiting_interactive = false
        if option_index >= 0 and option_index < _pending_options.size():
                var opt: Dictionary = _pending_options[option_index]
                var fl: Dictionary = opt.get("flags", {})
                for k in fl.keys():
                        GameState.set_flag(String(k), fl[k])
                var nodes = opt.get("nodes", [])
                if nodes is Array and nodes.size() > 0:
                        _branch_stack.append({ "entries": nodes, "index": 0 })
        _pending_options = []
        _step()

## 微机关 / 读信器完成后由主场景调用，继续时间轴。
func resume() -> void:
        if not waiting_interactive:
                return
        waiting_interactive = false
        _step()
