extends Node

const BACKGROUND_MUSIC: AudioStreamMP3 = preload("res://Assets/background_music.mp3")
const GAMEPLAY_MUSIC: AudioStreamMP3 = preload("res://Assets/levels_gameplay_music.mp3")
const GAMEPLAY_VOLUME_DB := -20.0

var _background_player: AudioStreamPlayer
var _gameplay_player: AudioStreamPlayer
var _gameplay_tween: Tween
var _gameplay_mode := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_background_player = _make_player("BackgroundMusic", BACKGROUND_MUSIC, -8.0)
	_gameplay_player = _make_player("LevelsGameplayMusic", GAMEPLAY_MUSIC, GAMEPLAY_VOLUME_DB)
	_gameplay_player.stream_paused = true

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

func set_gameplay_mode(enabled: bool) -> void:
	_gameplay_mode = enabled
	if _background_player == null or _gameplay_player == null:
		return
	_background_player.stream_paused = enabled
	_gameplay_player.stream_paused = not enabled
	if enabled:
		_gameplay_player.volume_db = GAMEPLAY_VOLUME_DB

func fade_gameplay_for_scare() -> void:
	_fade_gameplay_to(-60.0, 0.18)

func restore_gameplay_after_scare() -> void:
	if _gameplay_mode:
		_fade_gameplay_to(GAMEPLAY_VOLUME_DB, 1.25)

func _fade_gameplay_to(target_db: float, duration: float) -> void:
	if _gameplay_player == null:
		return
	if _gameplay_tween != null and _gameplay_tween.is_running():
		_gameplay_tween.kill()
	_gameplay_tween = create_tween()
	_gameplay_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_gameplay_tween.tween_property(_gameplay_player, "volume_db", target_db, duration)
