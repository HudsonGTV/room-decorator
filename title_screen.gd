extends Control

const GAME_SCENE := "res://temp_scene.tscn"
const INK := Color("#634039")
const PEACH := Color("#FFC978")
const PINK := Color("#F9DEDE")
const CREAM := Color("#FFF7ED")
const SAGE := Color("#A6CE91")
const FONT := preload("res://Assets/fonts/Fredoka/static/Fredoka-SemiBold.ttf")

func _ready() -> void:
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
	card.custom_minimum_size = Vector2(680, 470)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color.WHITE
	card_style.set_corner_radius_all(28)
	card_style.set_border_width_all(3)
	card_style.border_color = PINK.darkened(0.12)
	card_style.content_margin_left = 64
	card_style.content_margin_right = 64
	card_style.content_margin_top = 48
	card_style.content_margin_bottom = 40
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 18)
	card.add_child(content)

	var eyebrow := _label("ROOM DECORATING DEMO", 18, PEACH.darkened(0.35))
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(eyebrow)

	var title := _label("Room Decorator", 54, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)

	var subtitle := _label("Arrange your space at your own pace.", 22, INK.lightened(0.18))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 12
	content.add_child(spacer)

	var start_button := Button.new()
	start_button.text = "START DECORATING"
	start_button.custom_minimum_size = Vector2(300, 68)
	start_button.focus_mode = Control.FOCUS_NONE
	start_button.add_theme_font_override("font", FONT)
	start_button.add_theme_font_size_override("font_size", 24)
	start_button.add_theme_color_override("font_color", INK)
	start_button.add_theme_color_override("font_hover_color", INK)
	start_button.add_theme_stylebox_override("normal", _button_style(SAGE))
	start_button.add_theme_stylebox_override("hover", _button_style(SAGE.lightened(0.1)))
	start_button.add_theme_stylebox_override("pressed", _button_style(SAGE.darkened(0.1)))
	start_button.pressed.connect(_start_game)
	content.add_child(start_button)
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var hint := _label("8 × 8 room • no timer or objectives", 17, INK.lightened(0.25))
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

func _start_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)
