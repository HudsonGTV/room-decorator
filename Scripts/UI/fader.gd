extends CanvasLayer

## PURPOSE:
## Full-screen overlay used for screen fades and the end-of-level screens.
## Autoloaded as "Fader" (Scenes/UI/fader.tscn) so it survives scene changes
## and draws above everything (layer 100).
##
## RESPONSIBILITIES:
## - Fade to / from black.
## - Show the big centered message ("You were eaten by Temoc", victory text).
## - Create the end buttons: RESTART and HOME after a loss, FINISH when a
##   level's objectives are met, HOME on the victory screen.
## - Award and show the level-win Comet Cash reward on the victory screen.
##
## The RESTART and FINISH buttons call restart_level() / finish_level() on
## the current scene (RoomController), so the Fader needs no reference to it.
##
## DEPENDENCIES:
## - PlayerProperties, AudioManager (autoload), SceneRouter
##
## USED BY:
## - RoomController, Jumpscare

const BUTTON_FONT: Font = preload("res://Assets/fonts/Fredoka/static/Fredoka-SemiBold.ttf")
const REWARD_FONT_PATH := "res://Assets/fonts/Fredoka/static/Fredoka_Expanded-Medium.ttf"
const BUTTON_COLOR := UIStyle.SAGE
const BUTTON_INK := UIStyle.DARK_INK
const REWARD_COLOR := Color("#3DDC4A")
const END_BUTTON_NAMES := ["RestartButton", "HomeButton", "FinishButton"]

@onready var color_rect: ColorRect = $ColorRect
@onready var message_label: Label = $Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	color_rect.modulate.a = 0.0


## Text shown when the screen fades to black.
func update_message(message: String) -> void:
	message_label.text = message

## RESTART, left of center (after a loss).
func show_restart_button() -> void:
	_add_end_button("RestartButton", "RESTART", Vector2(-100, 0), _restart_current_level)

## HOME, right of center, or centered on the victory screen.
func show_home_button(centered: bool = false) -> void:
	var center_offset := Vector2.ZERO if centered else Vector2(100, 0)
	_add_end_button("HomeButton", "HOME", center_offset, _go_home)

## FINISH, at the right edge below the HUD buttons (objectives met).
func show_finish_button() -> void:
	_add_end_button("FinishButton", "FINISH", Vector2.ZERO, _finish_current_level)
	var button: Button = get_node("FinishButton")
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.32
	button.anchor_bottom = 0.32
	button.offset_left = -220
	button.offset_right = -40
	button.offset_top = -29
	button.offset_bottom = 29

## Fades to the victory screen: message, "+$reward", HOME button. Also adds
## the reward to the player's Comet Cash.
func show_winning_screen(message: String) -> void:
	color_rect.modulate.a = 0.0
	message_label.text = message
	message_label.visible = false
	message_label.offset_left = -500
	message_label.offset_right = 500
	message_label.offset_top = -120
	message_label.offset_bottom = 0
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var reward := _show_win_reward()
	reward.visible = false
	PlayerProperties.award_level_win()
	var tween := create_tween()
	tween.tween_property(color_rect, "modulate:a", 1.0, 1.0)
	await tween.finished
	message_label.visible = true
	reward.visible = true
	show_home_button(true)
	var home_button := get_node_or_null("HomeButton") as Control
	if home_button != null:
		home_button.anchor_top = 0.74
		home_button.anchor_bottom = 0.74

func _add_end_button(button_name: String, caption: String, center_offset: Vector2, action: Callable) -> void:
	if get_node_or_null(button_name) != null:
		return
	var button := Button.new()
	button.name = button_name
	button.text = caption
	button.custom_minimum_size = Vector2(180, 58)
	button.add_theme_font_override("font", BUTTON_FONT)
	button.add_theme_font_size_override("font_size", 23)
	button.add_theme_color_override("font_color", BUTTON_INK)
	button.add_theme_stylebox_override("normal", _end_button_style(BUTTON_COLOR))
	button.add_theme_stylebox_override("hover", _end_button_style(BUTTON_COLOR.lightened(0.1)))
	button.add_theme_stylebox_override("pressed", _end_button_style(BUTTON_COLOR.darkened(0.1)))
	button.anchor_left = 0.5
	button.anchor_right = 0.5
	button.anchor_top = 0.62
	button.anchor_bottom = 0.62
	button.offset_left = center_offset.x - 90
	button.offset_right = center_offset.x + 90
	button.offset_top = center_offset.y - 29
	button.offset_bottom = center_offset.y + 29
	button.pressed.connect(action)
	add_child(button)

func _end_button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(16)
	return style

## Removes every end button.
func hide_end_buttons() -> void:
	for button_name in END_BUTTON_NAMES:
		var button := get_node_or_null(button_name)
		if button != null:
			button.queue_free()

func _restart_current_level() -> void:
	AudioManager.play_menu_sfx()
	get_tree().paused = false
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("restart_level"):
		scene.restart_level()

func _finish_current_level() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("finish_level"):
		scene.finish_level()

func _go_home() -> void:
	AudioManager.play_menu_sfx()
	get_tree().paused = false
	hide_end_buttons()
	await fade_from_black(0.4)
	SceneRouter.go_to_title(get_tree())

func _show_win_reward() -> Label:
	var reward := get_node_or_null("WinReward") as Label
	if reward == null:
		reward = Label.new()
		reward.name = "WinReward"
		reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reward.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		reward.anchor_left = 0.5
		reward.anchor_right = 0.5
		reward.anchor_top = 0.5
		reward.anchor_bottom = 0.5
		reward.offset_left = -200
		reward.offset_right = 200
		reward.offset_top = 8
		reward.offset_bottom = 72
		var settings := LabelSettings.new()
		var font := load(REWARD_FONT_PATH)
		if font is Font:
			settings.font = font
		settings.font_size = 48
		settings.font_color = REWARD_COLOR
		reward.label_settings = settings
		add_child(reward)
	reward.text = "+$%d" % int(PlayerProperties.LEVEL_WIN_REWARD)
	return reward

func _hide_win_reward() -> void:
	var reward := get_node_or_null("WinReward")
	if reward != null:
		reward.visible = false

## Fades the screen to black, then shows the message label.
func fade_to_black(duration: float = 0.5) -> void:
	var tween := create_tween()
	tween.tween_property(color_rect, "modulate:a", 1.0, duration)
	await tween.finished
	message_label.visible = true

## Hides the message and reward, then fades the black away.
func fade_from_black(duration: float = 0.5) -> void:
	message_label.visible = false
	_hide_win_reward()
	var tween := create_tween()
	tween.tween_property(color_rect, "modulate:a", 0.0, duration)
	await tween.finished
