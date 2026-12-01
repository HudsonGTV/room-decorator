extends CanvasLayer

@onready var color_rect: ColorRect = $ColorRect
const HOME_SCENE := "res://title_screen.tscn"
const BUTTON_FONT: Font = preload("res://Assets/fonts/Fredoka/static/Fredoka-SemiBold.ttf")
const BUTTON_COLOR := Color("#A6CE91")
const BUTTON_INK := Color("#493832")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	color_rect.modulate.a = 0.0
	
func update_message(mesg:String) -> void:
	$Label.text = mesg

func show_restart_button() -> void:
	_add_end_button("RestartButton", "RESTART", Vector2(-100, 0), _restart_current_level)

func show_home_button(centered: bool = false) -> void:
	var center_offset := Vector2.ZERO if centered else Vector2(100, 0)
	_add_end_button("HomeButton", "HOME", center_offset, _go_home)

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

func show_winning_screen(message: String) -> void:
	color_rect.modulate.a = 0.0
	$Label.text = message
	$Label.visible = false
	$Label.offset_left = -500
	$Label.offset_right = 500
	$Label.offset_top = -120
	$Label.offset_bottom = 0
	$Label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var reward := _show_win_reward()
	reward.visible = false
	PlayerProperties.award_level_win()
	var tween := create_tween()
	tween.tween_property(color_rect, "modulate:a", 1.0, 1.0)
	await tween.finished
	$Label.visible = true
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

func hide_restart_button() -> void:
	for button_name in ["RestartButton", "HomeButton", "FinishButton"]:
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
	hide_restart_button()
	await fade_from_black(0.4)
	get_tree().change_scene_to_file(HOME_SCENE)
	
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
		var font := load("res://Assets/fonts/Fredoka/static/Fredoka_Expanded-Medium.ttf")
		if font is Font:
			settings.font = font
		settings.font_size = 48
		settings.font_color = Color("#3DDC4A")
		reward.label_settings = settings
		add_child(reward)
	reward.text = "+$%d" % int(PlayerProperties.LEVEL_WIN_REWARD)
	return reward

func _hide_win_reward() -> void:
	var reward := get_node_or_null("WinReward")
	if reward != null:
		reward.visible = false

func fade_to_black(duration: float = 0.5) -> void:
	print("FADING!")
	var tween := create_tween()
	tween.tween_property(color_rect, "modulate:a", 1.0, duration)
	await tween.finished
	$Label.visible=true

func fade_from_black(duration: float = 0.5) -> void:
	$Label.visible=false
	_hide_win_reward()
	var tween := create_tween()
	tween.tween_property(color_rect, "modulate:a", 0.0, duration)
	await tween.finished
