# Draws the game interface above the 3D room.
extends CanvasLayer

# Connect camera w furniture scenes
@export var placer: ItemPlacer
@export var bed_model: PackedScene
@export var desk_model: PackedScene
@export var chair_model: PackedScene
@export var lamp_model: PackedScene
@export var coffee_table_model: PackedScene
@export var armchair_model: PackedScene

# furniture icons for inventory
@export var bed_icon: Texture2D
@export var desk_icon: Texture2D
@export var chair_icon: Texture2D
@export var lamp_icon: Texture2D
@export var coffee_table_icon: Texture2D
@export var armchair_icon: Texture2D
@export var ui_font: Font

# COLOR PALETTE!! utd-cutesy themed
const PEACH = Color("#FFC978")
const PINK = Color("#F9DEDE")
const CREAM = Color("#FFF7ED")
const SAGE = Color("#A6CE91")
const TEAL = Color("#76C8C4")
const ROSE = Color("#E6A0AA")
const INK = Color("#634039")

# ============ CHANGE THIS ===================
# TEMPORARY, TURN ON AFTER INTEGREATING ObjectiveManager.
@export var use_simple_challenge: bool = false			# this is a temporary variable referring to turning on/off objectives

# Backup challenge settings (seconds and required furniture IDs).
# OBJETIVE UI STATS FOR DISPLAY
const GAME_DURATION = 120.0
const REQUIRED_ITEMS = {1: "Bed", 2: "Desk", 3: "Chair"}
# ============ END CHANGE THIS ===================

# Track current challenge state
var time_left: float = GAME_DURATION
var game_running: bool = false

# Furniture available for purchase
var catalog: Array[Item] = []

# References to labels so they can be updated after creation
var balance_label: Label
var status_label: Label
var timer_label: Label
var objectives_label: Label
var result_label: Label

# SETUP: build the interface and connect backend signals.
func _ready() -> void:
	# Stop setup early if required scene references are missing
	if placer == null or placer.grid_manager == null:
		push_error("Assign Camera3D to GameUI's Placer field and Floor to the camera's Grid Manager.")
		return
	
	# instantiate
	create_catalog()
	create_ui()
	
	# refresh UI whenever placement controller reports changes
	placer.state_changed.connect(update_balance)
	placer.message_changed.connect(update_message)
	update_balance()
	
	# Only use  backup challenge when explicitly enabled
	if use_simple_challenge:
		placer.grid_manager.grid_changed.connect(update_objectives)
		update_objectives(placer.grid_manager.grid)
		placer.input_enabled = false
		timer_label.text = "Time: 120s"
		result_label.text = "Press Start to begin."

# CREATE FURNITURE CATALOG: name, price, condition, color, ID, model.
func create_catalog() -> void:
	# Confirm IDs match with objective manager ids
	catalog = [
		Item.new("Bed", 100, "NEW", "", 1, bed_model),
		Item.new("Desk", 75, "NEW", "", 2, desk_model),
		Item.new("Chair", 40, "NEW", "", 3, chair_model),
		Item.new("Lamp", 30, "NEW", "", 4, lamp_model),
		Item.new("Coffee Table", 50, "NEW", "", 5, coffee_table_model),
		Item.new("Armchair", 60, "NEW", "", 6, armchair_model)
	]

# CREATE INTERFACE: top header, bottom catalog and action buttons.
func create_ui() -> void:
	# full-screen parent ignores mouse input outside actual UI panels.
	var root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	root.theme = Theme.new()

	# font
	if ui_font != null:
		root.theme.default_font = ui_font
	root.theme.default_font_size = 16

	# top header: title, optional challenge timer and Comet Cash.
	var header = PanelContainer.new()
	root.add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 18
	header.offset_right = -18
	header.offset_top = 10
	header.offset_bottom = 62
	header.add_theme_stylebox_override("panel", make_style(CREAM, 18))
	var top = HBoxContainer.new()
	header.add_child(top)
	
	# header title
	var title = make_label("Decorating My Dorm", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	
	# header timer 
	if use_simple_challenge:
		timer_label = make_label("Time: 120s", 20)
		top.add_child(timer_label)
		
	# header balance
	balance_label = make_label("", 20)
	balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	balance_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(balance_label)

	# Bottom ivnentory: furniture cards and editing buttons.
	var panel = PanelContainer.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 12
	panel.offset_right = -12
	panel.offset_top = -190
	panel.offset_bottom = -12
	panel.add_theme_stylebox_override("panel", make_style(PEACH, 18))
	
	# create bottom inventory fird
	var column = VBoxContainer.new()
	panel.add_child(column)
	column.add_theme_constant_override("separation", 6)
	var toolbar = HBoxContainer.new()
	column.add_child(toolbar)
	
	# create bottom inventory title
	var catalog_title = make_label("Furniture Catalog", 20)
	catalog_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(catalog_title)
	
	# add buttons to bottom inventory
	style_button(add_button(toolbar, "Rotate", placer.rotate_selected), TEAL)
	style_button(add_button(toolbar, "Delete", placer.delete_selected), ROSE)
	if use_simple_challenge:
		style_button(add_button(toolbar, "Start / Restart", start_game), SAGE)
		style_button(add_button(toolbar, "Finish", finish_game), SAGE)
	else:
		style_button(add_button(toolbar, "Reset Room", placer.reset_room), SAGE)

	# png icons
	var icons: Array[Texture2D] = [bed_icon, desk_icon, chair_icon,
		lamp_icon, coffee_table_icon, armchair_icon]
	var cards = HBoxContainer.new()
	column.add_child(cards)
	cards.add_theme_constant_override("separation", 8)
	
	for i in range(catalog.size()):
		var item = catalog[i]
		var button = add_button(cards, "%s\n$%d" % [item.name, item.price], placer.choose_item.bind(item))
		
		button.custom_minimum_size = Vector2(0, 94)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		
		button.icon = icons[i]
		button.expand_icon = true
		
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		
		button.add_theme_constant_override("icon_max_width", 54)
		style_button(button, CREAM)

	# Status feedback and keyboard controls
	status_label = make_label("Choose furniture to begin.", 15)
	column.add_child(status_label)
	var help = make_label("Drag near the base to move | R: rotate | Delete: remove | Esc: cancel", 13)
	column.add_child(help)

	# Only create backup objective labels if the backup challenge is enabled
	if use_simple_challenge:
		var goals = PanelContainer.new()
		root.add_child(goals)
		
		goals.offset_left = 14
		goals.offset_top = 76
		goals.offset_right = 250
		goals.add_theme_stylebox_override("panel", make_style(PINK, 16))
		
		var goal_column = VBoxContainer.new()
		goals.add_child(goal_column)
		objectives_label = make_label("", 16)
		goal_column.add_child(objectives_label)
		
		result_label = make_label("", 16)
		result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		result_label.custom_minimum_size.x = 200
		
		goal_column.add_child(result_label)

# HELPER FXN: MAKE STYLE - rounded backgrounds with a subtle outline and padding
func make_style(color: Color, radius: int = 12) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	
	style.bg_color = color
	
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = color.darkened(0.12)
	
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	
	return style

# BUTTON STYLE: normal, hover and pressed appearances.
func style_button(button: Button, color: Color) -> void:
	button.add_theme_stylebox_override("normal", make_style(color))
	button.add_theme_stylebox_override("hover", make_style(color.lightened(0.10)))
	button.add_theme_stylebox_override("pressed", make_style(color.darkened(0.12)))
	
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, INK)

# LABEL HELPER: keep font size and text color consistent.
func make_label(value: String, font_size: int) -> Label:
	var label = Label.new()
	
	label.text = value
	
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	return label

# BUTTON HELPER: create a button and connect its pressed signal.
func add_button(container: Container, label: String, action: Callable) -> Button:
	var button = Button.new()
	
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	
	container.add_child(button)
	
	return button

# UPDATE BALANCE: display current player funds.
func update_balance() -> void:
	balance_label.text = "Comet Cash: $%d" % PlayerProperties.balance

# UPDATE STATUS: show placement, deletion and error messages.
func update_message(message: String) -> void:
	status_label.text = message

# START CHALLENGE: clear the room, restore money and restart the timer.
func start_game() -> void:
	placer.reset_room()
	time_left = GAME_DURATION
	game_running = true
	placer.input_enabled = true
	
	timer_label.text = "Time: 120s"
	result_label.text = "Decorate before Temoc arrives!"

# COUNTDOWN: subtract elapsed time each frame, not one second per frame.
func _process(delta: float) -> void:
	if not game_running:
		return
		
	time_left = maxf(0.0, time_left - delta)
	timer_label.text = "Time: %ds" % ceili(time_left)
	
	if time_left <= 0.0:
		finish_game()

# FIND ITEMS: collect unique IDs of placed furniture.
func get_placed_ids(grid_data: Array) -> Array:
	var found: Array = []
	
	for row in grid_data:
		for item in row:
			if item != null and item.id not in found:
				found.append(item.id)
				
	return found

# UPDATE BACKUP OBJECTIVES: show which required items are present.
func update_objectives(grid_data: Array) -> void:
	var found = get_placed_ids(grid_data)
	var objective_text = "Required furniture:\n"
	
	for id in REQUIRED_ITEMS:
		objective_text += ("[X] " if id in found else "[ ] ") + REQUIRED_ITEMS[id] + "\n"
		
	objectives_label.text = objective_text

# END CHALLENGE: disable placement and evaluate the final room.
func finish_game() -> void:
	if not game_running:
		return
		
	game_running = false
	placer.input_enabled = false
	placer.selected_item = null
	placer.clear_selection()
	
	var found = get_placed_ids(placer.grid_manager.grid)
	var completed = 0
	
	for id in REQUIRED_ITEMS:
		if id in found:
			completed += 1
			
	if completed == REQUIRED_ITEMS.size():
		result_label.text = "YOU SURVIVED TEMOC!"
	else:
		result_label.text = "TEMOC GOT YOU! %d/%d objectives" % [completed, REQUIRED_ITEMS.size()]
