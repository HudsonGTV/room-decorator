extends Control

const GAME_SCENE := "res://temp_scene.tscn"
const INTRO_SCENE := "res://intro_sequence.tscn"
const INK := Color("#634039")
const PEACH := Color("#FFC978")
const PINK := Color("#F9DEDE")
const CREAM := Color("#FFF7ED")
const SAGE := Color("#A6CE91")
const FONT := preload("res://Assets/fonts/Fredoka/static/Fredoka-SemiBold.ttf")

func _ready() -> void:
	AudioManager.set_gameplay_mode(false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_screen()

func _build_screen() -> void:
	var background := ColorRect.new()
	background.color = CREAM
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var accent := ColorRect.new()
	accent.color = PINK
	accent.anchor_left = 0.0
	accent.anchor_right = 1.0
	accent.anchor_top = 0.0
	accent.anchor_bottom = 0.0
	accent.offset_bottom = 22
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(accent)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(720, 550)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color.WHITE
	card_style.set_corner_radius_all(28)
	card_style.set_border_width_all(3)
	card_style.border_color = PINK.darkened(0.12)
	card_style.content_margin_left = 56
	card_style.content_margin_right = 56
	card_style.content_margin_top = 38
	card_style.content_margin_bottom = 34
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 12)
	card.add_child(content)

	var eyebrow := _label("ROOM DECORATING DEMO", 18, PEACH.darkened(0.35))
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(eyebrow)

	var title := _label("Room Decorator", 54, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)

	var subtitle := _label("Choose how you'd like to play.", 22, INK.lightened(0.18))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4
	content.add_child(spacer)

	var levels_button := _mode_button("LEVELS", _start_levels)
	content.add_child(levels_button)
	levels_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var levels_hint := _label("Follow Temoc's briefing into the level challenges.", 16, INK.lightened(0.25))
	levels_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(levels_hint)

	var free_button := _mode_button("FREE DECORATING", _start_free_decorating)
	content.add_child(free_button)
	free_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var free_hint := _label("Decorate freely, with no objectives or timer.", 16, INK.lightened(0.25))
	free_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(free_hint)

	var hint := _label("Pick a mode to start", 16, INK.lightened(0.25))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)

func _label(value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(18)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style


func _mode_button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(330, 58)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_stylebox_override("normal", _button_style(SAGE))
	button.add_theme_stylebox_override("hover", _button_style(SAGE.lightened(0.1)))
	button.add_theme_stylebox_override("pressed", _button_style(SAGE.darkened(0.1)))
	button.pressed.connect(action)
	return button

func _start_levels() -> void:
	AudioManager.play_menu_sfx()
	get_tree().set_meta("free_decorate_demo", false)
	get_tree().change_scene_to_file(INTRO_SCENE)

func _start_free_decorating() -> void:
	AudioManager.play_menu_sfx()
	get_tree().set_meta("free_decorate_demo", true)
	get_tree().change_scene_to_file(GAME_SCENE)
