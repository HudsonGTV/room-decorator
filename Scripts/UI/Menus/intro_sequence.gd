extends Control

## PURPOSE:
## The Move-in Prep briefing shown before the first level: a backdrop photo,
## Temoc, and typewriter-style dialogue the player clicks through.
##
## RESPONSIBILITIES:
## - Build the briefing screen in code.
## - Reveal each line TYPE_SPEED characters per second; Continue / Space /
##   Enter skips the typing, then advances.
## - Start the first level after the last line.
##
## To change the dialogue, edit LINES; the layout adapts.
##
## DEPENDENCIES:
## - SceneRouter, UIStyle, AudioManager (autoload)
##
## USED BY:
## - Scenes/Main/intro_sequence.tscn (opened by the title screen)

const UTD_HALL: Texture2D = preload("res://Assets/intro/utd_residence_hall.png")
const TEMOC_ART: Texture2D = preload("res://Assets/intro/temoc_wave.png")
const FONT: Font = preload("res://Assets/fonts/Fredoka/static/Fredoka-SemiBold.ttf")
const INK := UIStyle.DARK_INK
const CREAM := UIStyle.CREAM
const PEACH := UIStyle.PEACH
const PINK := UIStyle.PINK
const SAGE := UIStyle.SAGE
## Characters revealed per second.
const TYPE_SPEED := 48.0

const LINES: Array[Dictionary] = [
	{"speaker": "UTD RESIDENCE LIFE", "text": "Welcome to UTD move-in day, new RA! Your job is to get each dorm ready before students arrive, so move-in feels easy and their first day feels like home."},
	{"speaker": "TEMOC", "text": "I'm Temoc, your mascot and move-in supervisor! Set up the rooms with what our incoming Comets need. Less furniture chaos, more smooth move-in! Easy peasy."},
	{"speaker": "TEMOC", "text": "One small detail: my lunch appointment is soon, and I am STARVING. Get those rooms ready in time and everyone wins. Run late, though, and this RA badge might make a lovely garnish. Ready? Let's make move-in orbit!"}
]

var _line_index := 0
var _typing := false
var _revealed := 0
var _type_accumulator := 0.0
var _dialogue: RichTextLabel
var _speaker: Label
var _continue_button: Button
var _portrait: TextureRect
var _backdrop: TextureRect
var _progress: Label

func _ready() -> void:
	_build_ui()
	_show_line()

func _process(delta: float) -> void:
	if not _typing:
		return
	_type_accumulator += delta * TYPE_SPEED
	var next_visible := mini(int(_type_accumulator), _dialogue.get_total_character_count())
	if next_visible > _revealed:
		_revealed = next_visible
		_dialogue.visible_characters = _revealed
	if _revealed >= _dialogue.get_total_character_count():
		_finish_typing()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_select"):
		_advance()
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = CREAM
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var top := ColorRect.new()
	top.color = PINK
	top.anchor_right = 1.0
	top.offset_bottom = 18
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)

	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 80
	layout.offset_top = 48
	layout.offset_right = -80
	layout.offset_bottom = -38
	layout.add_theme_constant_override("separation", 18)
	add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var campus_tag := _label("UTD  •  MOVE-IN DAY", 17, INK.lightened(0.22))
	header.add_child(campus_tag)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_progress = _label("BRIEFING 1 / %d" % LINES.size(), 16, INK.lightened(0.22))
	header.add_child(_progress)

	var scene_card := PanelContainer.new()
	scene_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scene_style := StyleBoxFlat.new()
	scene_style.bg_color = Color("#F2E9DC")
	scene_style.set_corner_radius_all(28)
	scene_style.content_margin_left = 34
	scene_style.content_margin_right = 34
	scene_style.content_margin_top = 24
	scene_style.content_margin_bottom = 24
	scene_card.add_theme_stylebox_override("panel", scene_style)
	layout.add_child(scene_card)

	var stage := Control.new()
	stage.custom_minimum_size = Vector2(600, 270)
	stage.clip_contents = true
	scene_card.add_child(stage)
	_backdrop = TextureRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_backdrop)
	var photo_tint := ColorRect.new()
	photo_tint.color = Color(0.16, 0.12, 0.1, 0.16)
	photo_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(photo_tint)
	_portrait = TextureRect.new()
	_portrait.texture = TEMOC_ART
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.anchor_left = 0.5
	_portrait.anchor_right = 0.5
	_portrait.anchor_top = 1.0
	_portrait.anchor_bottom = 1.0
	_portrait.offset_left = -270
	_portrait.offset_right = 270
	_portrait.offset_top = -270
	_portrait.offset_bottom = 0
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_portrait)

	var dialogue_card := PanelContainer.new()
	var dialogue_style := StyleBoxFlat.new()
	dialogue_style.bg_color = Color.WHITE
	dialogue_style.set_corner_radius_all(24)
	dialogue_style.set_border_width_all(2)
	dialogue_style.border_color = PINK.darkened(0.12)
	dialogue_style.content_margin_left = 28
	dialogue_style.content_margin_right = 28
	dialogue_style.content_margin_top = 22
	dialogue_style.content_margin_bottom = 22
	dialogue_card.add_theme_stylebox_override("panel", dialogue_style)
	layout.add_child(dialogue_card)

	var dialogue_column := VBoxContainer.new()
	dialogue_column.add_theme_constant_override("separation", 8)
	dialogue_card.add_child(dialogue_column)
	_speaker = _label("", 16, PEACH.darkened(0.5))
	dialogue_column.add_child(_speaker)
	_dialogue = RichTextLabel.new()
	_dialogue.bbcode_enabled = false
	_dialogue.fit_content = true
	_dialogue.scroll_active = false
	_dialogue.add_theme_font_override("normal_font", FONT)
	_dialogue.add_theme_font_size_override("normal_font_size", 22)
	_dialogue.add_theme_color_override("default_color", INK)
	dialogue_column.add_child(_dialogue)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(footer)
	_continue_button = Button.new()
	_continue_button.custom_minimum_size = Vector2(230, 58)
	_continue_button.focus_mode = Control.FOCUS_ALL
	_continue_button.add_theme_font_override("font", FONT)
	_continue_button.add_theme_font_size_override("font_size", 20)
	_continue_button.add_theme_color_override("font_color", INK)
	_continue_button.add_theme_stylebox_override("normal", _button_style(SAGE))
	_continue_button.add_theme_stylebox_override("hover", _button_style(SAGE.lightened(0.1)))
	_continue_button.add_theme_stylebox_override("pressed", _button_style(SAGE.darkened(0.1)))
	_continue_button.pressed.connect(_advance)
	footer.add_child(_continue_button)

func _show_line() -> void:
	var line: Dictionary = LINES[_line_index]
	_speaker.text = str(line["speaker"])
	_dialogue.text = str(line["text"])
	_dialogue.visible_characters = 0
	_revealed = 0
	_type_accumulator = 0.0
	_typing = true
	_progress.text = "BRIEFING %d / %d" % [_line_index + 1, LINES.size()]
	_continue_button.text = "SKIP AHEAD  ▸"
	_backdrop.texture = UTD_HALL
	_portrait.visible = _line_index > 0
	if _line_index == LINES.size() - 1:
		_continue_button.text = "READ THE LAST NOTE  ▸"
		_continue_button.disabled = false

func _advance() -> void:
	AudioManager.play_ui_button_sfx()
	if _typing:
		_dialogue.visible_characters = -1
		_revealed = _dialogue.get_total_character_count()
		_finish_typing()
		return
	if _line_index >= LINES.size() - 1:
		SceneRouter.start_levels(get_tree())
		return
	_line_index += 1
	_show_line()

func _finish_typing() -> void:
	_typing = false
	_dialogue.visible_characters = -1
	_continue_button.text = "CONTINUE  ▸"
	if _line_index == LINES.size() - 1:
		_continue_button.text = "BEGIN YOUR SHIFT  →"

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
	style.set_corner_radius_all(16)
	return style
