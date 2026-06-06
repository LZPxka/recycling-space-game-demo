class_name AudioManager
extends Node

const AUDIO_PATHS := {
	"ui_click": "res://assets/audio/ui_click.wav",
	"buy": "res://assets/audio/buy.wav",
	"sell": "res://assets/audio/sell.wav",
	"drop": "res://assets/audio/drop.wav",
	"scrub": "res://assets/audio/scrub.wav",
	"cut": "res://assets/audio/cut.wav",
	"upgrade": "res://assets/audio/upgrade.wav",
	"unlock": "res://assets/audio/unlock.wav",
	"scratch": "res://assets/audio/scratch.wav",
	"ending": "res://assets/audio/ending.wav",
}

const BGM_PATH := "res://assets/audio/bgm_loop.wav"
const ROBOT_LOOP_PATH := "res://assets/audio/robot_loop.wav"

var bgm_player: AudioStreamPlayer
var robot_player: AudioStreamPlayer
var robot_looping := false


func _ready() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.stream = load(BGM_PATH)
	bgm_player.volume_db = -18.0
	bgm_player.finished.connect(_on_bgm_finished)
	add_child(bgm_player)

	robot_player = AudioStreamPlayer.new()
	robot_player.stream = load(ROBOT_LOOP_PATH)
	robot_player.volume_db = -20.0
	robot_player.finished.connect(_on_robot_loop_finished)
	add_child(robot_player)


func start_bgm() -> void:
	if bgm_player.stream != null and not bgm_player.playing:
		bgm_player.play()


func play_sfx(name: String) -> void:
	if not AUDIO_PATHS.has(name):
		return

	var stream = load(String(AUDIO_PATHS[name]))
	if stream == null:
		return

	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = _get_sfx_volume(name)
	player.finished.connect(func(): player.queue_free())
	add_child(player)
	player.play()


func start_robot_loop() -> void:
	robot_looping = true
	if robot_player.stream != null and not robot_player.playing:
		robot_player.play()


func stop_robot_loop() -> void:
	robot_looping = false
	if robot_player.playing:
		robot_player.stop()


func _on_bgm_finished() -> void:
	start_bgm()


func _on_robot_loop_finished() -> void:
	if robot_looping:
		robot_player.play()


func _get_sfx_volume(name: String) -> float:
	match name:
		"scrub", "cut", "scratch":
			return -12.0
		"robot_loop":
			return -20.0
		"ending":
			return -10.0
	return -8.0
