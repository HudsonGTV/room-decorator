extends Node

## PURPOSE:
## Plays all music and sound effects. Autoloaded as "AudioManager" so music
## keeps playing across scene changes and anyone can call AudioManager.play_*.
##
## RESPONSIBILITIES:
## - Two looping music tracks that both run continuously: menu/Room Design
##   music and Move-in Prep music. set_gameplay_mode() pauses one and resumes
##   the other, so each keeps its place.
## - Duck the level music for the jumpscare and bring it back afterwards.
## - One-shot sound effects (each plays on its own temporary player, so they
##   can overlap and keep playing while the game is paused).
##
## DEPENDENCIES:
## - Assets/audio/*.mp3
##
## USED BY:
## - Most UI and gameplay scripts.

const BACKGROUND_MUSIC: AudioStreamMP3 = preload("res://Assets/audio/background_music.mp3")
const GAMEPLAY_MUSIC: AudioStreamMP3 = preload("res://Assets/audio/levels_gameplay_music.mp3")
const MENU_SFX: AudioStreamMP3 = preload("res://Assets/audio/menu.mp3")
const UI_BUTTON_SFX: AudioStreamMP3 = preload("res://Assets/audio/ui_button.mp3")
const CHECK_SFX: AudioStreamMP3 = preload("res://Assets/audio/check.mp3")
const ROTATE_SFX: AudioStreamMP3 = preload("res://Assets/audio/rotate.mp3")
const TRASH_SFX: AudioStreamMP3 = preload("res://Assets/audio/trash.mp3")
const BUY_SFX: AudioStreamMP3 = preload("res://Assets/audio/buy.mp3")
const BACKGROUND_VOLUME_DB := -8.0
const GAMEPLAY_VOLUME_DB := -20.0
const SCARE_DUCK_VOLUME_DB := -60.0
const MENU_SFX_VOLUME_DB := -4.0
const UI_BUTTON_SFX_VOLUME_DB := 0.0
const CHECK_SFX_VOLUME_DB := 0.0
const ROTATE_SFX_VOLUME_DB := -4.0
const TRASH_SFX_VOLUME_DB := -4.0
const BUY_SFX_VOLUME_DB := 0.0

var _background_player: AudioStreamPlayer
var _gameplay_player: AudioStreamPlayer
var _gameplay_tween: Tween
var _gameplay_mode := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_background_player = _make_player("BackgroundMusic", BACKGROUND_MUSIC, BACKGROUND_VOLUME_DB)
	_gameplay_player = _make_player("LevelsGameplayMusic", GAMEPLAY_MUSIC, GAMEPLAY_VOLUME_DB)
	_gameplay_player.stream_paused = true

## A looping music player that starts immediately.
func _make_player(player_name: String, source: AudioStreamMP3, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	var music := source.duplicate() as AudioStreamMP3
	music.loop = true
	player.stream = music
	player.volume_db = volume_db
	add_child(player)
	player.play()
	return player

## true: Move-in Prep music; false: menu / Room Design music.
func set_gameplay_mode(enabled: bool) -> void:
	_gameplay_mode = enabled
	if _background_player == null or _gameplay_player == null:
		return
	_background_player.stream_paused = enabled
	_gameplay_player.stream_paused = not enabled
	if enabled:
		_gameplay_player.volume_db = GAMEPLAY_VOLUME_DB

## Quickly silences the level music (start of the jumpscare).
func fade_gameplay_for_scare() -> void:
	_fade_gameplay_to(SCARE_DUCK_VOLUME_DB, 0.18)

## Fades the level music back in, if a level is playing.
func restore_gameplay_after_scare() -> void:
	if _gameplay_mode:
		_fade_gameplay_to(GAMEPLAY_VOLUME_DB, 1.25)

func play_menu_sfx() -> void:
	_play_sfx(MENU_SFX, MENU_SFX_VOLUME_DB)

func play_ui_button_sfx() -> void:
	_play_sfx(UI_BUTTON_SFX, UI_BUTTON_SFX_VOLUME_DB)

func play_check_sfx() -> void:
	_play_sfx(CHECK_SFX, CHECK_SFX_VOLUME_DB)

func play_rotate_sfx() -> void:
	_play_sfx(ROTATE_SFX, ROTATE_SFX_VOLUME_DB)

func play_trash_sfx() -> void:
	_play_sfx(TRASH_SFX, TRASH_SFX_VOLUME_DB)

func play_buy_sfx() -> void:
	_play_sfx(BUY_SFX, BUY_SFX_VOLUME_DB)

func _play_sfx(stream: AudioStream, volume_db: float = 0.0) -> void:
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.bus = "Master"
	player.stream = stream
	player.volume_db = volume_db
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()

func _fade_gameplay_to(target_db: float, duration: float) -> void:
	if _gameplay_player == null:
		return
	if _gameplay_tween != null and _gameplay_tween.is_running():
		_gameplay_tween.kill()
	_gameplay_tween = create_tween()
	_gameplay_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_gameplay_tween.tween_property(_gameplay_player, "volume_db", target_db, duration)
