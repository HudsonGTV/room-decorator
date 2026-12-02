extends CanvasLayer

## PURPOSE:
## Temoc's jumpscare when a level's timer runs out: a whoosh, Temoc lunging at
## the screen with a shake, a chomp, then black with the "eaten" message and
## the Restart / Home buttons.
##
## RESPONSIBILITIES:
## - Play the whoosh + chomp and duck the level music meanwhile.
## - Animate the Temoc image (scale up, shake) over TOTAL_DURATION seconds.
## - Hand off to the Fader for the loss screen, and pause the game.
##
## Runs while the tree is paused (PROCESS_MODE_ALWAYS).
##
## DEPENDENCIES:
## - AudioManager and Fader (autoloads)
##
## USED BY:
## - RoomController (instances Scenes/UI/jumpscare.tscn on a loss)

const LOSS_MESSAGE := "You were eaten by Temoc"
const TOTAL_DURATION := 1.0
const SHAKE_PIXELS := 12.0
const WHOOSH_STREAM: AudioStream = preload("res://Assets/audio/whoosh.mp3")
const CHOMP_STREAM: AudioStream = preload("res://Assets/audio/chomp.mp3")

@onready var temoc: TextureRect = $Temoc
@onready var black: ColorRect = $Black
@onready var whoosh: AudioStreamPlayer = $Whoosh
@onready var chomp: AudioStreamPlayer = $Chomp

var _elapsed := 0.0
var _started := false
var _visual_started := false
var _whoosh_finished := false
var _chomp_finished := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 200
	visible = false
	whoosh.process_mode = Node.PROCESS_MODE_ALWAYS
	whoosh.bus = "Master"
	whoosh.stream = WHOOSH_STREAM
	chomp.process_mode = Node.PROCESS_MODE_ALWAYS
	chomp.bus = "Master"
	chomp.stream = CHOMP_STREAM
	whoosh.finished.connect(_on_whoosh_finished)
	chomp.finished.connect(_on_chomp_finished)

## Starts the jumpscare. Safe to call more than once.
func scare() -> void:
	if _started:
		return
	_started = true
	_visual_started = false
	visible = true
	_elapsed = 0.0
	temoc.visible = false
	temoc.scale = Vector2.ONE
	temoc.position = Vector2.ZERO
	black.color.a = 0.0
	_whoosh_finished = false
	_chomp_finished = false
	AudioManager.fade_gameplay_for_scare()
	whoosh.stop()
	whoosh.volume_db = 12.0
	whoosh.play(0.0)
	var audio_tween := create_tween()
	audio_tween.tween_interval(0.1)
	audio_tween.tween_property(whoosh, "volume_db", -12.0, 0.55)
	_play_chomp_after_whoosh()
	await get_tree().create_timer(0.3, true).timeout
	if _started:
		temoc.visible = true
		_visual_started = true

func _play_chomp_after_whoosh() -> void:
	await get_tree().create_timer(0.4, true).timeout
	if _started:
		chomp.play(0.0)

func _on_whoosh_finished() -> void:
	_whoosh_finished = true
	_restore_music_if_sounds_finished()

func _on_chomp_finished() -> void:
	_chomp_finished = true
	_restore_music_if_sounds_finished()

func _restore_music_if_sounds_finished() -> void:
	if _whoosh_finished and _chomp_finished:
		AudioManager.restore_gameplay_after_scare()

## Timeline (seconds since Temoc appears): 0-0.1 fast zoom, 0.1-0.25 slow
## zoom, 0.25-0.75 shake (easing off after 0.6), 0.55 cut to black,
## TOTAL_DURATION hand off to the Fader.
func _process(delta: float) -> void:
	if not _started or not _visual_started:
		return
	_elapsed += delta
	if _elapsed < 0.1:
		temoc.scale = Vector2.ONE.lerp(Vector2.ONE * 1.65, _elapsed / 0.1)
	elif _elapsed < 0.25:
		temoc.scale = Vector2.ONE * lerpf(1.65, 1.85, (_elapsed - 0.1) / 0.15)
	else:
		temoc.scale = Vector2.ONE * 1.85

	if _elapsed >= 0.25 and _elapsed < 0.75:
		var shake_amount := SHAKE_PIXELS if _elapsed < 0.6 else lerpf(SHAKE_PIXELS, 2.0, (_elapsed - 0.6) / 0.15)
		temoc.position = Vector2(randf_range(-shake_amount, shake_amount), randf_range(-shake_amount, shake_amount))
	else:
		temoc.position = Vector2.ZERO

	if _elapsed >= 0.55:
		temoc.visible = false
		black.color.a = 1.0
	if _elapsed >= TOTAL_DURATION:
		finish_scare()

func finish_scare() -> void:
	if not _started:
		return
	_started = false
	visible = false
	Fader.update_message(LOSS_MESSAGE)
	Fader.fade_to_black(0.0)
	Fader.show_restart_button()
	Fader.show_home_button()
	get_tree().paused = true
