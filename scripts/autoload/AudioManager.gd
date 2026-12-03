extends Node
## 音频管理（autoload：AudioManager）
## BGM 单通道 + finished 自动重播（占位 wav 循环）；SFX 6 通道池。
##
## BGM《萤》四态变奏规划（正式版）：
##   态 A「日常」  —— bgm_ying_a，木吉他 + 钢琴小样（当前为合成占位）
##   态 B「倒计时」—— bgm_ying_b，Day10-12：同旋律降速 66→54bpm + 琶音下移八度 +
##                   抽离低频持续音（v0.6 已入库）
##   态 C「雨」    —— bgm_ying_c，8 月 23 日：同一进行只剩钢琴单音 + 雨声垫
##                   + 低频持续音（v0.8 已入库）
##   态 D「寄出」  —— bgm_ying_d，终章变奏：回到 66bpm，琶音回到原位 +
##                   高八度应答句 + 暖铃收尾——夏天寄出去了（v0.9 已入库）
const BGM := {
        "bgm_title": "res://assets/audio/bgm/bgm_title.wav",
        "bgm_ying_a": "res://assets/audio/bgm/bgm_ying_a.wav",
        "bgm_ying_b": "res://assets/audio/bgm/bgm_ying_b.wav",
        "bgm_ying_c": "res://assets/audio/bgm/bgm_ying_c.wav",
        "bgm_ying_d": "res://assets/audio/bgm/bgm_ying_d.wav",
        "amb_rain": "res://assets/audio/bgm/amb_rain.wav",
}

const SFX := {
        "bell": "res://assets/audio/sfx/sfx_bell.wav",
        "stamp": "res://assets/audio/sfx/sfx_stamp.wav",
        "paper": "res://assets/audio/sfx/sfx_paper.wav",
        "click": "res://assets/audio/sfx/sfx_click.wav",
        "chime": "res://assets/audio/sfx/sfx_chime.wav",
        "plop": "res://assets/audio/sfx/sfx_plop.wav",
        "radio": "res://assets/audio/sfx/sfx_radio.wav",
        "splash": "res://assets/audio/sfx/sfx_splash.wav",
        "cicada": "res://assets/audio/sfx/sfx_cicada.wav",
        "cicada_low": "res://assets/audio/sfx/sfx_cicada_low.wav",
        "tin": "res://assets/audio/sfx/sfx_tin.wav",
        "thunder": "res://assets/audio/sfx/sfx_thunder.wav",
        "water": "res://assets/audio/sfx/sfx_water.wav",
}

var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var current_bgm: String = ""
var _bgm_tween: Tween

func _ready() -> void:
        _bgm_player = AudioStreamPlayer.new()
        _bgm_player.volume_db = -8.0
        _bgm_player.finished.connect(_on_bgm_finished)
        add_child(_bgm_player)
        for i in 6:
                var p := AudioStreamPlayer.new()
                p.volume_db = -4.0
                add_child(p)
                _sfx_pool.append(p)

## 切歌时交叉淡入淡出（v0.2 质感优化）：旧曲 0.5s 退场 → 新曲 0.9s 进场。
func play_bgm(id: String, volume_db := -8.0) -> void:
        if current_bgm == id and _bgm_player.playing:
                return
        if not BGM.has(id):
                push_warning("AudioManager: 未知的 BGM id「%s」" % id)
                return
        var path: String = BGM[id]
        if not ResourceLoader.exists(path):
                push_warning("AudioManager: 缺少音频文件 %s（可先继续游戏，音效后补）" % path)
                current_bgm = id
                return
        current_bgm = id
        var stream: AudioStream = load(path)
        _kill_bgm_tween()
        if _bgm_player.playing:
                _bgm_tween = create_tween()
                _bgm_tween.tween_property(_bgm_player, "volume_db", -40.0, 0.5)
                _bgm_tween.tween_callback(func():
                        _bgm_player.stream = stream
                        _bgm_player.volume_db = -40.0
                        _bgm_player.play())
                _bgm_tween.tween_property(_bgm_player, "volume_db", volume_db, 0.9)
        else:
                _bgm_player.stream = stream
                _bgm_player.volume_db = -40.0
                _bgm_player.play()
                _bgm_tween = create_tween()
                _bgm_tween.tween_property(_bgm_player, "volume_db", volume_db, 1.1)

func stop_bgm() -> void:
        current_bgm = ""
        _kill_bgm_tween()
        if _bgm_player.playing:
                _bgm_tween = create_tween()
                _bgm_tween.tween_property(_bgm_player, "volume_db", -40.0, 0.7)
                _bgm_tween.tween_callback(_bgm_player.stop)

func _kill_bgm_tween() -> void:
        if _bgm_tween != null and _bgm_tween.is_valid():
                _bgm_tween.kill()
        _bgm_tween = null

func _on_bgm_finished() -> void:
        if current_bgm != "" and _bgm_player.stream != null:
                _bgm_player.play()

func play_sfx(id: String, volume_db := -4.0) -> void:
        if not SFX.has(id):
                push_warning("AudioManager: 未知的 SFX id「%s」" % id)
                return
        var path: String = SFX[id]
        if not ResourceLoader.exists(path):
                return
        var stream: AudioStream = load(path)
        for p in _sfx_pool:
                if not p.playing:
                        p.stream = stream
                        p.volume_db = volume_db
                        p.play()
                        return
