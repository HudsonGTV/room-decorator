class_name GameUI
extends CanvasLayer

## PURPOSE:
## The in-room HUD drawn over the 3D dorm room, and the owner of the item
## catalog.
##
## RESPONSIBILITIES:
## - Build the catalog of furniture and wallpaper (ItemCatalog) on start.
## - Header: game title and (Room Design only) the Comet Cash balance.
## - Corner buttons: Home, Build (toggles the BuildMenu), and in Room Design
##   also Save and the Day/Night toggle.
## - Keep the balance and build menu in sync after purchases and edits.
## - Complete shop purchases (ShopUI calls purchase_item).
##
## MODES:
## PlayerProperties.free_build_mode is true in Room Design (cash, shop, save,
## day/night) and false in Move-in Prep (levels; unlimited furniture).
##
## DEPENDENCIES:
## - ItemPlacer, RoomLighting (exports), ItemCatalog, BuildMenu, RoomSave,
##   PlayerProperties, AudioManager (autoload), SceneRouter, UIStyle
##
## USED BY:
## - Dorm room scene ("GameUI" node); RoomController (catalog, messages),
##   ShopUI (catalog, purchases, font)

## Placement controller whose signals drive the HUD.
@export var placer: ItemPlacer
## Day/night controller for the Night/Day button (optional).
@export var lighting: RoomLighting
## Optional font for the whole HUD (the shop uses it too).
@export var ui_font: Font

## Shown nowhere yet (the status label isn't on screen), kept for reference.
const HELP_TEXT := "Drag to move | R: rotate floor items | Delete: remove | Esc: cancel | Middle-drag: pan | Wheel: zoom | Home: reset view"

## Everything purchasable, grouped by category. Built in _ready.
var catalog := ItemCatalog.new()
var build_menu: BuildMenu

var _balance_label: Label
## Holds the latest feedback message. It is not added to the screen (the
## original HUD hid it), but update_message keeps it current.
var _status_label: Label
var _title_label: Label
var _lighting_button: Button


func _ready() -> void:
	if placer == null or placer.grid_manager == null:
		push_error("Assign ItemPlacer to GameUI's Placer field and Floor to the placer's Grid Manager.")
		return
	catalog.build()
	_create_ui()
	placer.state_changed.connect(update_balance)
	placer.message_changed.connect(update_message)
	update_balance()


## Every purchasable Item (furniture and wallpaper).
func get_catalog_items() -> Array[Item]:
	return catalog.get_all_items()


## Called by ShopUI when the player confirms a purchase.
func purchase_item(item: Item) -> bool:
	if not PlayerProperties.purchase_item(item):
		return false
	AudioManager.play_buy_sfx()
	update_balance()
	return true


## Saves furniture, Comet Cash, inventory, wallpaper and lighting (Room Design).
func save_room() -> void:
	AudioManager.play_menu_sfx()
	var night := lighting != null and lighting.is_night
	if RoomSave.save_room(placer.grid_manager, get_catalog_items(), night):
		update_message("Room saved!")
	else:
		update_message("Could not save the room.")


## Shows the current balance and refreshes owned counts in the build menu.
func update_balance() -> void:
	if _balance_label == null:
		return
	_balance_label.text = "Comet Cash: $%d" % PlayerProperties.balance
	build_menu.refresh()


## Placement, deletion and error feedback.
func update_message(message: String) -> void:
	_status_label.text = message


# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

func _create_ui() -> void:
	# Full-screen parent that ignores the mouse outside actual UI panels.
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Theme.new()
	if ui_font != null:
		root.theme.default_font = ui_font
	root.theme.default_font_size = 16

	_create_header(root)
	_create_home_button(root)

	# Build menu: hidden until the Build button is pressed. Added before the
	# corner buttons so they draw on top of it.
	build_menu = BuildMenu.new()
	root.add_child(build_menu)
	build_menu.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	build_menu.offset_left = 12
	build_menu.offset_right = -12
	build_menu.offset_top = -200
	build_menu.offset_bottom = -15
	build_menu.hide()

	var build_button := _create_build_button(root)
	if PlayerProperties.free_build_mode:
		var save_button := _create_save_button(root, build_button)
		if lighting != null:
			_create_lighting_button(root, save_button)

	build_menu.setup(placer, catalog)
	build_menu.message_requested.connect(update_message)
	_status_label = UIStyle.make_label("Choose furniture to begin.", 15)


## Title, and Comet Cash in Room Design (level mode has its own progression).
func _create_header(root: Control) -> void:
	var top := HBoxContainer.new()
	root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18
	# Leave room for the Shop and Home buttons in Room Design.
	top.offset_right = -270 if PlayerProperties.free_build_mode else -18
	top.offset_top = 10
	top.offset_bottom = 62
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 12)

	_title_label = UIStyle.make_label("Decorating My Dorm", 22)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title_label)

	if PlayerProperties.free_build_mode:
		var cash_panel := PanelContainer.new()
		cash_panel.add_theme_stylebox_override("panel", UIStyle.make_style(UIStyle.CREAM, 18))
		cash_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cash_panel.custom_minimum_size = Vector2(0, 40)
		top.add_child(cash_panel)
		_balance_label = UIStyle.make_label("", 20)
		_balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cash_panel.add_child(_balance_label)


## Top-right Home button (both modes).
func _create_home_button(root: Control) -> void:
	var home_button := Button.new()
	home_button.name = "HomeButton"
	home_button.text = "Home"
	home_button.focus_mode = Control.FOCUS_NONE
	root.add_child(home_button)
	home_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	home_button.offset_left = -132
	home_button.offset_right = -18
	home_button.offset_top = 16
	home_button.offset_bottom = 56
	UIStyle.style_button(home_button, UIStyle.SAGE)
	UIStyle.set_button_shape(home_button, UIStyle.SAGE, 20)
	home_button.pressed.connect(_go_home)


## Round Build button on the right edge; toggles the build menu.
func _create_build_button(root: Control) -> Button:
	var build_button := Button.new()
	root.add_child(build_button)
	build_button.text = "Build"
	build_button.custom_minimum_size = Vector2(96, 96)
	build_button.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(build_button, UIStyle.SAGE)
	UIStyle.set_button_shape(build_button, UIStyle.SAGE, 48)
	build_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	build_button.offset_left = -116
	build_button.offset_right = -20
	build_button.offset_top = -378
	build_button.offset_bottom = -282
	build_button.pressed.connect(func(): build_menu.visible = not build_menu.visible)
	return build_button


## Save (Room Design only), stacked just above the Build button.
func _create_save_button(root: Control, below: Button) -> Button:
	var save_button := Button.new()
	save_button.text = "Save"
	save_button.focus_mode = Control.FOCUS_NONE
	save_button.pressed.connect(save_room)
	root.add_child(save_button)
	UIStyle.style_button(save_button, UIStyle.PINK)
	UIStyle.set_button_shape(save_button, UIStyle.PINK, 22, 0.08)
	_stack_above(save_button, below)
	return save_button


## Day/Night toggle (Room Design only), stacked above Save. Its label names the
## mode it switches to.
func _create_lighting_button(root: Control, below: Button) -> void:
	_lighting_button = Button.new()
	_lighting_button.focus_mode = Control.FOCUS_NONE
	_lighting_button.pressed.connect(func():
		AudioManager.play_menu_sfx()
		lighting.toggle())
	root.add_child(_lighting_button)
	_stack_above(_lighting_button, below)
	lighting.mode_changed.connect(_on_lighting_changed)
	_on_lighting_changed(lighting.is_night)


## Places `button` (44 px tall) 12 px above `below`, same width.
func _stack_above(button: Button, below: Button) -> void:
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	button.offset_left = below.offset_left
	button.offset_right = below.offset_right
	button.offset_bottom = below.offset_top - 12
	button.offset_top = button.offset_bottom - 44


## Restyles the Day/Night button; the title turns light against the night sky.
func _on_lighting_changed(night: bool) -> void:
	if _lighting_button != null:
		_lighting_button.text = "Day" if night else "Night"
		var color := UIStyle.PEACH if night else UIStyle.NIGHT_BLUE
		UIStyle.set_button_shape(_lighting_button, color, 22, 0.08)
		UIStyle.set_button_text_color(_lighting_button, UIStyle.INK if night else UIStyle.CREAM)
	if _title_label != null:
		_title_label.add_theme_color_override("font_color", UIStyle.CREAM if night else UIStyle.INK)


func _go_home() -> void:
	AudioManager.play_menu_sfx()
	get_tree().paused = false
	SceneRouter.go_to_title(get_tree())
