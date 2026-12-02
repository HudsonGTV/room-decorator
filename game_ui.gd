# Draws the game interface above the 3D room.
class_name GameUI
extends CanvasLayer
 
# ================== LUCIE'S CHANGE ==========================
# Create a class to hold furniture variations
class ItemType:
	var name: String
	# each array hold variations of a furniture type (e.g., styles of beds)
	var items: Array[Item] = []
	
	func _init(type_name: String) -> void:
		name = type_name
	# add a new variant
	func add_variant(item: Item) -> void:
		items.append(item)
# ================== END CHANGE ==============================
 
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
const HOME_SCENE := "res://title_screen.tscn"
 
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
# var catalog: Array[Item] = []
# ======================== LUCIE's CHANGE ========================
# An array that stores different types of furnitures (e.g., desks, lamps, beds)
var item_types: Array[ItemType] = []
var furniture_row: HBoxContainer
var selected_type_index: int = -1
# ======================== END CHANGE ============================
 
# References to labels so they can be updated after creation
var balance_label: Label
var status_label: Label
var timer_label: Label
var objectives_label: Label
var result_label: Label
 
var title_label: Label
var lighting_button: Button
const NIGHT_BLUE = Color("#3E4A7A")
 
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
 
# ======== READ ITEM FROM FILE AND CLASSIFY FURNITURE TYPE BASED ON NAME ==============
 
# Funiture path and dictionary of category keywords
const FURNITURE_PATH = "res://Assets/dorm_furniture_models/"
const ICON_PATH = "res://Assets/icons/"
 
# Models kept on disk but not sold: ceiling fixtures need ceiling placement, which the room doesn't have yet.
const EXCLUDED_ASSETS = ["DonTrippLightFixture"]
 
const CATEGORY_KEYWORDS = {
	"Lighting": ["lamp", "lightfixture"],
	"Bed": ["bed"],
	"Chair": ["chair", "sitting"],
	"Sofa": ["sofa", "loveseat", "couch"],
	"Table": ["table", "orbitalhighdining"],
	"Desk": ["desk"],
	"Shelf": ["shelf", "bookcase"],
	"Dresser": ["dresser"],
	"Ottoman": ["pouffe"],
	"Bathroom": ["lavatory", "vanity", "sink"],
	"Carpet": ["carpet", "rug"],
	"Media": ["media"],
	"Decor": ["bookends", "justalittlepeek", "mykindazen", "simpleandcleanart", "mirror"],
	"Plant": ["garden"],
	"Console": ["console"],
}
# ===========================================================
 
# Helper function to identify item category
static func get_category(file_name: String) -> String:
	var normalized = file_name.to_lower()
	normalized = normalized.replace("-", "")
	normalized = normalized.replace("_", "")
	
	for category in CATEGORY_KEYWORDS:
		for keyword in CATEGORY_KEYWORDS[category]:
			if normalized.contains(keyword):
				return category
				
	# Unidentifiable items
	return "What-is-it"
 
# Helper fucntion to find or create categories
func get_or_create_type(category: String) -> ItemType:
	# check if category alredy exists
	for item_type in item_types:
		if item_type.name == category:
			return item_type
			
	# if not existed, create a new category for that item
	var new_type = ItemType.new(category)
	
	# append newly found type to array of item types (categories)
	item_types.append(new_type)
	return new_type
 
# Pricing for each category (for the ssake of simplicity, all variations
# belonging to the same category will share the same price
const CATEGORY_PRICES = {
	"Bed": 100,
	"Desk": 75,
	"Chair": 40,
	"Lighting": 30,
	"Table": 50,
	"Sofa": 100,
	"Shelf": 60,
	"Dresser": 60,
	"Ottoman": 40,
	"Bathroom": 75,
	"Carpet": 30,
	"Media": 100,
	"Decor": 25,
	"Plant": 40,
	"Console": 50,
}
 
# ======================= WALLPAPER CATEGORY =======================
# Each wallpaper is a purchasable wall color with its own price. Unlike furniture
# it is bought once and then can be applied as often as the player likes.
const WALLPAPER_ID_START := 1000	# furniture ids start at 7; keep these well clear
const WALLPAPERS := [
	{"name": "Cloud White", "color": "#F6F3EE", "price": 15},
	{"name": "Blush Pink", "color": "#F4C6CF", "price": 20},
	{"name": "Peach Cream", "color": "#FFDDB8", "price": 20},
	{"name": "Butter Yellow", "color": "#FFF1A8", "price": 20},
	{"name": "Sage Green", "color": "#BFDDB0", "price": 25},
	{"name": "Mint", "color": "#BEEAD8", "price": 25},
	{"name": "Sky Blue", "color": "#B9DAF2", "price": 25},
	{"name": "Lavender", "color": "#D9C8F0", "price": 25},
	{"name": "Terracotta", "color": "#D98B6A", "price": 35},
	{"name": "Navy", "color": "#3F5A85", "price": 40},
	{"name": "Charcoal", "color": "#555A63", "price": 40},
	{"name": "Comet Orange", "color": "#E87500", "price": 50},
	{"name": "Temoc Green", "color": "#154734", "price": 50},
]
 
# Small solid-color picture used as the wallpaper's shop/build thumbnail.
static func make_swatch(color: Color) -> ImageTexture:
	var image := Image.create(128, 96, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)
 
# Adds the "Wallpaper" category and one Item per color.
func add_wallpaper_catalog() -> void:
	var item_type := get_or_create_type(Item.WALLPAPER_TYPE)
	var next_id := WALLPAPER_ID_START
	for entry in WALLPAPERS:
		var color := Color.html(entry["color"])
		# No model: the swatch thumbnail is all a wallpaper needs.
		var wallpaper := Item.new(entry["name"], float(entry["price"]), "NEW", color.to_html(false), next_id, null, Item.WALLPAPER_TYPE)
		wallpaper.thumbnail = make_swatch(color)
		item_type.add_variant(wallpaper)
		next_id += 1
# ==================================================================
 
# CREATE FURNITURE CATALOG: name, price, condition, color, ID, model.
func create_catalog() -> void:
	item_types.clear()
	
	# access Assets folder
	var directory = DirAccess.open(FURNITURE_PATH)
	if directory == null:
		push_error("Furniture folder not found.")
		return
	var next_id = 7
	
	# read the folder and parse each item based on their file name
	for file_name in directory.get_files():
		# ignore non .glb files
		if file_name.get_extension().to_lower() != "glb":
			continue
		
		# remove file extension
		var item_name = file_name.get_basename()
		if item_name in EXCLUDED_ASSETS:
			continue
		
		# identify category
		var category = get_category(item_name)
		var item_type = get_or_create_type(category)
		
		# load furniture model
		var model = load(FURNITURE_PATH + file_name) as PackedScene
		if model == null: continue
		
		# load matching PNG thumbnail
		var icon_path = ICON_PATH + item_name + ".png"
		var thumbnail: Texture2D = null
		if ResourceLoader.exists(icon_path):
			thumbnail = load(icon_path) as Texture2D
		
		# assign price
		var price = CATEGORY_PRICES.get(category, 50)
		
		# create furniture object
		var furniture = Item.new(item_name, price, "NEW", "", next_id, model, item_type.name)
		furniture.thumbnail = thumbnail
		furniture.footprint_blocks = Item.footprint_for_asset(item_name)
		furniture.visual_height_blocks = Item.visual_height_for_asset(item_name)
		furniture.stretch_width_to_footprint = Item.should_stretch_width(item_name)
		furniture.visual_axis_scale = Item.visual_scale_for_asset(item_name)
		furniture.render_scale_multiplier = Item.render_scale_for_asset(item_name)
		furniture.floor_contact_offset = Item.floor_offset_for_asset(item_name)
		furniture.placement_type = Item.placement_type_for_asset(item_name)
		furniture.wall_footprint = Item.wall_footprint_for_asset(item_name)
		furniture.wall_vertical_alignment = Item.wall_vertical_alignment_for_asset(item_name)
		# append item to category
		item_type.add_variant(furniture)
		
		# automatically increment id by 1
		next_id += 1
		print("Added ", item_name, " to ", category)
	
	# Wallpaper colors live in their own category, after all furniture.
	add_wallpaper_catalog()
		
# This function executes when a player clicks a category button
func select_type(index: int) -> void:
	selected_type_index = index
	var category = item_types[index]
	
	for child in furniture_row.get_children():
		furniture_row.remove_child(child)
		child.queue_free()
	
	# Wallpaper swatches behave differently from furniture (they paint the walls)
	if category.name == Item.WALLPAPER_TYPE:
		show_wallpapers(category)
		return
	
	# display every furniture vasriant
	for item in category.items:
		var button = Button.new()
		
		button.custom_minimum_size = Vector2(110, 100)
		button.icon = item.thumbnail
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		
		# display item quantity underneath item thumbnail
		var quantity = PlayerProperties.get_quantity(item.id)
		
		if PlayerProperties.has_unlimited_inventory():
			button.text = "Available"
			button.disabled = false
		elif quantity > 0:
			button.text = "x%d" % quantity
			button.disabled = false
		else:
			button.text = "Not available"
			button.disabled = true
		
		button.tooltip_text = item.name
		
		style_button(button, CREAM)
		# change color on tabs where the funiture is not available
		button.add_theme_stylebox_override("disabled", make_style(Color("#D5C5BA")))
		button.add_theme_color_override("font_disabled_color", Color("#806D62"))
 
		furniture_row.add_child(button)
		button.pressed.connect(preview_item.bind(item))
 
# shop.ui will call this  function when the player click "Yes"
# when they buy an item
func purchase_item(item: Item) -> bool:
	if not PlayerProperties.purchase_item(item):
		return false
 
	AudioManager.play_buy_sfx()
	update_balance()
	return true
 
# Fill the bottom bar with wallpaper swatches: the free original walls first,
# then every color (clickable once purchased).
func show_wallpapers(category: ItemType) -> void:
	var walls := placer.grid_manager
	var applied := walls.get_wall_color_html()
	
	add_wallpaper_button(make_swatch(walls.get_default_wall_color()), "Applied" if applied == "" else "Original",
			"Original walls (free)", true, applied == "", func(): remove_wallpaper())
	
	for item in category.items:
		var owned := PlayerProperties.get_quantity(item.id) > 0
		var is_applied := applied == item.color
		var label := "Applied" if is_applied else ("Apply" if owned else "Not available")
		add_wallpaper_button(item.thumbnail, label, "%s ($%d)" % [item.name, int(item.price)],
				owned, is_applied, apply_wallpaper.bind(item))
 
# One swatch tile in the wallpaper row (styled like the furniture tiles).
func add_wallpaper_button(icon: Texture2D, label: String, tooltip: String, enabled: bool, highlighted: bool, on_press: Callable) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(110, 100)
	button.icon = icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.text = label
	button.tooltip_text = tooltip
	button.disabled = not enabled
	style_button(button, SAGE if highlighted else CREAM)
	button.add_theme_stylebox_override("disabled", make_style(Color("#D5C5BA")))
	button.add_theme_color_override("font_disabled_color", Color("#806D62"))
	furniture_row.add_child(button)
	button.pressed.connect(on_press)
 
# Paint the room's walls with a purchased wallpaper.
func apply_wallpaper(item: Item) -> void:
	if not PlayerProperties.has_unlimited_inventory() and PlayerProperties.get_quantity(item.id) <= 0:
		update_message("Purchase this wallpaper in the Shop first!")
		return
	_drop_furniture_selection()
	AudioManager.play_ui_button_sfx()
	placer.grid_manager.set_wall_color(Color.html(item.color))
	update_message("Wallpaper: " + item.name)
	if selected_type_index >= 0:
		select_type(selected_type_index)
 
# Back to the original walls (free).
func remove_wallpaper() -> void:
	_drop_furniture_selection()
	AudioManager.play_ui_button_sfx()
	placer.grid_manager.reset_wall_color()
	update_message("Original walls restored.")
	if selected_type_index >= 0:
		select_type(selected_type_index)
 
# Picking a wallpaper shouldn't leave furniture armed for placement.
func _drop_furniture_selection() -> void:
	placer.selected_item = null
	placer.clear_selection()
	placer.selection_changed.emit(null)
 
func preview_item(item: Item) -> void:
	if not PlayerProperties.has_unlimited_inventory() and PlayerProperties.get_quantity(item.id) <= 0:
		update_message("Purchase this furniture in the Shop first!")
		return
	AudioManager.play_ui_button_sfx()
	placer.choose_item(item)
	status_label.text = "Selected: " + item.name
	print("Selected: ", item.name)
		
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
	var top = HBoxContainer.new()
	root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18
	top.offset_right = -270 if PlayerProperties.free_build_mode else -18
	top.offset_top = 10
	top.offset_bottom = 62
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 12)
 
	# standalone game title
	var title = make_label("Decorating My Dorm", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	title_label = title
 
	# optional challenge timer
	if use_simple_challenge:
		timer_label = make_label("Time: 120s", 20)
		top.add_child(timer_label)
 
	# Comet Cash is only part of free decorating; level mode has its own progression.
	if PlayerProperties.free_build_mode:
		var cash_panel = PanelContainer.new()
		cash_panel.add_theme_stylebox_override("panel", make_style(CREAM, 18))
		cash_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cash_panel.custom_minimum_size = Vector2(0, 40)
		top.add_child(cash_panel)
 
		balance_label = make_label("", 20)
		balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cash_panel.add_child(balance_label)
 
	# Home button (top right) in both Room Design and Move-in Prep.
	var home_button = Button.new()
	home_button.name = "HomeButton"
	home_button.text = "Home"
	home_button.focus_mode = Control.FOCUS_NONE
	root.add_child(home_button)
	home_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	home_button.offset_left = -132
	home_button.offset_right = -18
	home_button.offset_top = 16
	home_button.offset_bottom = 56
	style_button(home_button, SAGE)
	home_button.add_theme_stylebox_override("normal", make_style(SAGE, 20))
	home_button.add_theme_stylebox_override("hover", make_style(SAGE.lightened(0.10), 20))
	home_button.add_theme_stylebox_override("pressed", make_style(SAGE.darkened(0.12), 20))
	home_button.pressed.connect(_go_home)
 
	# ====================== FURNITURE SELECTION BAR =================
	# Bottom ivnentory: furniture cards and editing buttons.
	var panel = PanelContainer.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 12
	panel.offset_right = -12
	panel.offset_top = -200
	panel.offset_bottom = -15
	panel.add_theme_stylebox_override("panel", make_style(PEACH, 18))
	
	# ======================= BUILD BUTTON ===========================
	# hide iventory panel
	panel.hide()
	
	# create "Build" button
	var build_button = Button.new()
	root.add_child(build_button)
	
	# button's layout and shape
	build_button.text = "Build"
	build_button.custom_minimum_size = Vector2(96, 96)
	build_button.focus_mode = Control.FOCUS_NONE
	
	style_button(build_button, SAGE)
	build_button.add_theme_stylebox_override("normal", make_style(SAGE, 48))
	build_button.add_theme_stylebox_override("hover", make_style(SAGE.lightened(0.10), 48))
	build_button.add_theme_stylebox_override("pressed", make_style(SAGE.darkened(0.12), 48))
	
	# Build Button position
	build_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	build_button.offset_left = -116
	build_button.offset_right = -20
	build_button.offset_top = -378
	build_button.offset_bottom = -282
	
	# show/hide inventory when "Build" is clicked
	build_button.pressed.connect(func(): panel.visible = not panel.visible)
 
	# Save Room (Room Design only): sits just above the Build button.
	if PlayerProperties.free_build_mode:
		var save_button := Button.new()
		save_button.text = "Save"
		save_button.focus_mode = Control.FOCUS_NONE
		save_button.pressed.connect(save_room)
		root.add_child(save_button)
		style_button(save_button, PINK)
		save_button.add_theme_stylebox_override("normal", make_style(PINK, 22))
		save_button.add_theme_stylebox_override("hover", make_style(PINK.lightened(0.10), 22))
		save_button.add_theme_stylebox_override("pressed", make_style(PINK.darkened(0.08), 22))
		save_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		save_button.offset_left = build_button.offset_left
		save_button.offset_right = build_button.offset_right
		save_button.offset_bottom = build_button.offset_top - 12
		save_button.offset_top = save_button.offset_bottom - 44

		# Day/Night lighting toggle sits above Save.
		var lighting := _get_lighting()
		if lighting != null:
			lighting_button = Button.new()
			lighting_button.focus_mode = Control.FOCUS_NONE
			lighting_button.pressed.connect(func():
				AudioManager.play_menu_sfx()
				lighting.toggle())
			root.add_child(lighting_button)
			lighting_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			lighting_button.offset_left = build_button.offset_left
			lighting_button.offset_right = build_button.offset_right
			lighting_button.offset_bottom = save_button.offset_top - 12
			lighting_button.offset_top = lighting_button.offset_bottom - 44
			lighting.mode_changed.connect(_on_lighting_changed)
			_on_lighting_changed(lighting.is_night)
	
	# =========================================================================
	
	# create bottom inventory fird
	var column = VBoxContainer.new()
	panel.add_child(column)
	column.add_theme_constant_override("separation", 6)
	var toolbar = HBoxContainer.new()
	column.add_child(toolbar)
	
	# ========================================
	# create bottom inventory title
	var catalog_title = make_label("Furniture Catalog", 20)
	catalog_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(catalog_title)
	
	# add buttons to bottom inventory
	var rotate_button := add_button(toolbar, "Rotate", placer.rotate_selected)
	placer.selection_changed.connect(func(item: Item):
		rotate_button.visible = item == null or item.placement_type != "wall"
	)
	style_button(rotate_button, TEAL)
	style_button(add_button(toolbar, "Delete", placer.delete_selected), ROSE)
	if use_simple_challenge:
		style_button(add_button(toolbar, "Start / Restart", start_game), SAGE)
		style_button(add_button(toolbar, "Finish", finish_game), SAGE)
	else:
		style_button(add_button(toolbar, "Reset Room", placer.reset_room), SAGE)
	
	# ============================= LUCIE's CHANGE =============================
	# Create a tab for each item category
	var tabs = HBoxContainer.new()
	column.add_child(tabs)
	tabs.add_theme_constant_override("separation", 6)
			
	# Create category buttons
	for i in range(item_types.size()):
		
		# tabs
		var tab_buttons: Array[Button] = []
		
		var category = item_types[i]
		var tab = add_button(tabs, category.name, select_type.bind(i))
		
		tab.custom_minimum_size.y = 38
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		style_button(tab, CREAM)
		
		tab_buttons.append(tab)
	
	# Scrollable furniture thumbnail container
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size.y = 110
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	
	furniture_row = HBoxContainer.new()
	furniture_row.add_theme_color_override("saperation", 8)
	scroll.add_child(furniture_row)
	
	# Status feedback and keyboard controls
	status_label = make_label("Choose furniture to begin.", 15)
	# column.add_child(status_label)
	var help = make_label("Drag to move | R: rotate floor items | Delete: remove | Esc: cancel | Middle-drag: pan | Wheel: zoom | Home: reset view", 13)
	# column.add_child(help)
 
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
 
# Every purchasable furniture Item across all categories.
func get_catalog_items() -> Array[Item]:
	var result: Array[Item] = []
	for item_type in item_types:
		for item in item_type.items:
			result.append(item)
	return result
 
func _get_lighting() -> RoomLighting:
	return get_parent().get_node_or_null("RoomLighting") as RoomLighting
 
# The button names the mode it switches to; the title turns light on the night sky.
func _on_lighting_changed(night: bool) -> void:
	if lighting_button != null:
		lighting_button.text = "Day" if night else "Night"
		var color := PEACH if night else NIGHT_BLUE
		var text_color := INK if night else CREAM
		lighting_button.add_theme_stylebox_override("normal", make_style(color, 22))
		lighting_button.add_theme_stylebox_override("hover", make_style(color.lightened(0.10), 22))
		lighting_button.add_theme_stylebox_override("pressed", make_style(color.darkened(0.08), 22))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			lighting_button.add_theme_color_override(state, text_color)
	if title_label != null:
		title_label.add_theme_color_override("font_color", CREAM if night else INK)
 
# SAVE ROOM (Room Design only): store furniture, Comet Cash, inventory and lighting.
func save_room() -> void:
	AudioManager.play_menu_sfx()
	var lighting := _get_lighting()
	var night := lighting != null and lighting.is_night
	if RoomSave.save_room(placer.grid_manager, get_catalog_items(), night):
		update_message("Room saved!")
	else:
		update_message("Could not save the room.")
 
# UPDATE BALANCE: display current player funds.
func update_balance() -> void:
	if balance_label == null:
		return
	balance_label.text = "Comet Cash: $%d" % PlayerProperties.balance
	if selected_type_index >= 0:
		select_type(selected_type_index)
# UPDATE STATUS: show placement, deletion and error messages.
func update_message(message: String) -> void:
	status_label.text = message
 
# Return to the title screen from free decorating mode.
func _go_home() -> void:
	AudioManager.play_menu_sfx()
	get_tree().paused = false
	get_tree().change_scene_to_file(HOME_SCENE)
 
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
 
