class_name UIStyle
extends RefCounted

## PURPOSE:
## The game's shared UTD-cute color palette and small helpers for building
## consistently styled controls in code.
##
## RESPONSIBILITIES:
## - Palette constants used across the in-game HUD, title screen and intro.
## - StyleBox / Button / Label helpers used by GameUI and BuildMenu.
##
## NOTE:
## The Shop window keeps its own softer pink palette (see ShopUI) on purpose.
##
## DEPENDENCIES:
## - None.
##
## USED BY:
## - GameUI, BuildMenu, TitleScreen, IntroSequence, Fader

const PEACH := Color("#FFC978")
const PINK := Color("#F9DEDE")
const CREAM := Color("#FFF7ED")
const SAGE := Color("#A6CE91")
const TEAL := Color("#76C8C4")
const ROSE := Color("#E6A0AA")
const NIGHT_BLUE := Color("#3E4A7A")
## Main text color for the HUD and title screen.
const INK := Color("#634039")
## Darker text used by the intro dialogue and end-screen buttons.
const DARK_INK := Color("#493832")
## Background and text of unavailable build-menu tiles.
const DISABLED_BG := Color("#D5C5BA")
const DISABLED_TEXT := Color("#806D62")

const BUTTON_FONT_STATES := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]


## Rounded background with a subtle darker outline and padding.
static func make_style(color: Color, radius: int = 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = color.darkened(0.12)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style


## Normal / hover / pressed backgrounds in `color`, with INK text.
static func style_button(button: Button, color: Color) -> void:
	button.add_theme_stylebox_override("normal", make_style(color))
	button.add_theme_stylebox_override("hover", make_style(color.lightened(0.10)))
	button.add_theme_stylebox_override("pressed", make_style(color.darkened(0.12)))
	set_button_text_color(button, INK)


## Replaces a button's backgrounds with `radius` corners. `pressed_darken`
## sets how much darker the pressed state is.
static func set_button_shape(button: Button, color: Color, radius: int, pressed_darken: float = 0.12) -> void:
	button.add_theme_stylebox_override("normal", make_style(color, radius))
	button.add_theme_stylebox_override("hover", make_style(color.lightened(0.10), radius))
	button.add_theme_stylebox_override("pressed", make_style(color.darkened(pressed_darken), radius))


static func set_button_text_color(button: Button, color: Color) -> void:
	for state in BUTTON_FONT_STATES:
		button.add_theme_color_override(state, color)


## Label in INK that ignores the mouse.
static func make_label(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Unfocusable button added to `container` that calls `action` when pressed.
static func add_button(container: Container, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	container.add_child(button)
	return button
