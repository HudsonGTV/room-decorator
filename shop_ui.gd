extends Control
 
# GameUI.purchase_item(item) will handle the purchase transaction.
var purchase_dialog: ConfirmationDialog
var pending_item: Item
 
# Assign in the Inspector only if ShopUI is not a direct child of GameUI.
@export var game_ui: Node
var shop_window: CenterContainer
var open_button: Button
var status_label: Label
 
const BG_COLOR = Color("#FFD5D5")
const CARD_COLOR = Color("#FFF0EF")
const BUTTON_COLOR = Color("#FFE8AF")
const TEXT_COLOR = Color("#9C6666")
 
const ITEMS_PER_PAGE = 6
 
var current_page: int = 0
var current_category: String = "All"
 
var item_grid: GridContainer
var cash_label: Label
var page_label: Label
var category_row: HBoxContainer
var prev_button: Button
var next_button: Button
 
var items: Array[Dictionary] = []
 
func _ready() -> void:
	create_shop()
	create_purchase_dialog()
	# do not show the Shop interface unless clicked on
	shop_window.hide()
	open_button.show()
 
	finish_setup.call_deferred()
 
func is_game_ui(node: Node) -> bool:
	return is_instance_valid(node) and node.has_method("create_catalog") and node.has_method("preview_item")
 
# search recursively in the tree hierrarchy to find node GameUI
func find_game_ui(node: Node) -> Node:
	if is_game_ui(node):
		return node
	for child in node.get_children():
		var found := find_game_ui(child)
		if found != null:
			return found
	return null
 
# Locate GameUI node in game scene
func resolve_game_ui() -> bool:
	if is_game_ui(game_ui):
		return true
	var ancestor := get_parent()
	while ancestor != null:
		if is_game_ui(ancestor):
			game_ui = ancestor
			return true
		ancestor = ancestor.get_parent()
	game_ui = find_game_ui(get_tree().root)
	return is_game_ui(game_ui)
 
# Print error msg if GameUI is not found
func finish_setup() -> void:
	# The shop launcher is only available in free decorating mode.
	if not PlayerProperties.free_build_mode:
		open_button.hide()
	if not resolve_game_ui():
		push_warning("ShopUI: GameUI not found. Assign Game UI in the Inspector.")
		return
	# Keep the shop above the other controls without changing their visibility.
	z_index = 10
	var shared_font = game_ui.get("ui_font")
	if shared_font is Font:
		theme = Theme.new()
		theme.default_font = shared_font
	update_balance()
 
# Displays  ShopUI when the player presses the Shop button
func open_shop() -> void:
	if not resolve_game_ui():
		push_warning("ShopUI: Cannot open shop because GameUI was not found.")
		return
	items.clear()
	current_category = "All"
	current_page = 0
	var categories: Array[String] = ["All"]
	for item_type in game_ui.get("item_types"):
		if item_type.items.is_empty():
			continue
		categories.append(item_type.name)
		for furniture in item_type.items:
			items.append({
				"name": furniture.name,
				"category": item_type.name,
				"price": furniture.price,
				"thumbnail": furniture.thumbnail,
				"item": furniture
			})
	# crate category buttons
	create_category_buttons(categories)
	status_label.text = "Choose an item to purchase." if not items.is_empty() else "No furniture loaded in GameUI."
	update_balance()
	refresh_items()
	open_button.hide()
	shop_window.show()
 
func close_shop() -> void:
	shop_window.hide()
	open_button.show()
 
# Update comet cash balance
func update_balance() -> void:
	var text_value := "Comet Cash: $%d" % PlayerProperties.balance
	if cash_label.text != text_value:
		cash_label.text = text_value
 
func _process(_delta: float) -> void:
	if shop_window != null and shop_window.visible:
		update_balance()
 
# Category tabs
func create_category_buttons(categories: Array[String]) -> void:
	for child in category_row.get_children():
		category_row.remove_child(child)
		child.queue_free()
	for category in categories:
		var button := make_button(category)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(select_category.bind(category))
		category_row.add_child(button)
 
# Styling
func make_style(color: Color, radius: int) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
 
	style.bg_color = color
	style.set_corner_radius_all(radius)
 
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
 
	return style
 
 
func make_label(value: String, font_size: int) -> Label:
	var label = Label.new()
 
	label.text = value
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.add_theme_font_size_override("font_size", font_size)
 
	return label
 
 
func make_button(value: String) -> Button:
	var button = Button.new()
 
	button.text = value
 
	button.add_theme_stylebox_override("normal", make_style(BUTTON_COLOR, 20))
	button.add_theme_stylebox_override("hover", make_style(Color("#F5CE94"), 20))
 
	button.add_theme_stylebox_override("pressed", make_style(Color("#EDBD85"), 20))
 
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, TEXT_COLOR)
 
	return button
 
func create_shop():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# center the shop on the screen
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The small launcher is visible while the shop is closed
	open_button = make_button("Shop")
	add_child(open_button)
	open_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	open_button.offset_left = -258
	open_button.offset_right = -144
	open_button.offset_top = 16
	open_button.offset_bottom = 56
	open_button.focus_mode = Control.FOCUS_NONE
	open_button.pressed.connect(open_shop)
 
	shop_window = CenterContainer.new()
	add_child(shop_window)
	shop_window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shop_window.mouse_filter = Control.MOUSE_FILTER_STOP
 
	# main pink background
	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(500, 540)
	panel.add_theme_stylebox_override("panel", make_style(BG_COLOR, 8))
 
	shop_window.add_child(panel)
 
	# vertical layout
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	panel.add_child(layout)
 
	# header
	var header = HBoxContainer.new()
	layout.add_child(header)
 
	var title = make_label("Shop", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
 
	# comet cash bar
	cash_label = make_label("Comet Cash: --", 16)
	header.add_child(cash_label)
 
	var close_button = make_button("X")
	close_button.pressed.connect(close_shop)
	header.add_child(close_button)
 
	# Actual categories can be scrolled horizontally.
	var category_scroll := ScrollContainer.new()
	category_scroll.custom_minimum_size = Vector2(0, 52)
	category_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	category_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(category_scroll)
	category_row = HBoxContainer.new()
	category_row.add_theme_constant_override("separation", 8)
	category_scroll.add_child(category_row)
 
	# furniture grid
	item_grid = GridContainer.new()
	item_grid.columns = 3
 
	item_grid.add_theme_constant_override("h_separation", 12)
	item_grid.add_theme_constant_override("v_separation", 12)
 
	item_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(item_grid)
	
	var navigation := HBoxContainer.new()
	navigation.alignment = BoxContainer.ALIGNMENT_CENTER
	navigation.add_theme_constant_override("separation", 20)
	layout.add_child(navigation)
	
	# Previous page button
	prev_button = make_button("<")
	prev_button.pressed.connect(change_page.bind(-1))
	navigation.add_child(prev_button)
	
	# page label
	page_label = make_label("1 / 1", 16)
	navigation.add_child(page_label)
	
	# Next page button
	next_button = make_button(">")
	next_button.pressed.connect(change_page.bind(1))
	navigation.add_child(next_button)
 
	status_label = make_label("", 13)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(status_label)
 
# Make each Item tile in the shop
func create_item_card(item: Dictionary) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(140, 115)
	card.focus_mode = Control.FOCUS_NONE
	card.tooltip_text = str(item["name"])
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	card.add_theme_stylebox_override("normal", make_style(CARD_COLOR, 4))
	card.add_theme_stylebox_override("hover", make_style(Color("#FFE2E2"), 4))
	card.add_theme_stylebox_override("pressed", make_style(Color("#F4BFC0"), 4))
 
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	content.offset_left = 5
	content.offset_right = -5
	content.offset_top = 4
	content.offset_bottom = -4
 
	var name_label := make_label(str(item["name"]), 14)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(name_label)
	
	# Thumbnail of the item
	var thumbnail := TextureRect.new()
	thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumbnail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumbnail.custom_minimum_size = Vector2(80, 55)
	thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if item.get("thumbnail") is Texture2D:
		thumbnail.texture = item["thumbnail"]
	content.add_child(thumbnail)
	
	# Price and owned count of the item
	var furniture_item: Item = item.get("item") as Item
	var owned := PlayerProperties.get_quantity(furniture_item.id) if is_instance_valid(furniture_item) else 0
	var price_text := "$%s  •  Owned: %d" % [format_price(float(item["price"])), owned]
	# Wallpaper is bought once, so show owned/not owned instead of a count.
	if is_instance_valid(furniture_item) and furniture_item.is_wallpaper():
		price_text = "$%s  •  %s" % [format_price(float(item["price"])), "Owned" if owned > 0 else "Wallpaper"]
	var price := make_label(price_text, 13)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(price)
	card.pressed.connect(on_item_clicked.bind(item))
	return card
 
# Price formatter
func format_price(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return "%.2f" % value
 
# Pops up confirmation screen before purchasing
func create_purchase_dialog() -> void:
	purchase_dialog = ConfirmationDialog.new()
	purchase_dialog.title = "Purchase furniture?"
	
	# Yes/No purchase confirmation 
	purchase_dialog.ok_button_text = "Yes"
	purchase_dialog.cancel_button_text = "No"
	add_child(purchase_dialog)
	purchase_dialog.confirmed.connect(confirm_purchase)
	purchase_dialog.canceled.connect(cancel_purchase)
 
# Mouse click listener
func on_item_clicked(item: Dictionary) -> void:
	pending_item = item["item"]
	if not is_instance_valid(pending_item):
		return
	var owned: int = PlayerProperties.get_quantity(pending_item.id)
	if pending_item.is_wallpaper() and owned > 0:
		status_label.text = "You already own this wallpaper. Apply it from Build > Wallpaper."
		pending_item = null
		return
	purchase_dialog.title = "Purchase wallpaper?" if pending_item.is_wallpaper() else "Purchase furniture?"
	var remaining: float = float(PlayerProperties.balance) - pending_item.price
	purchase_dialog.dialog_text = "%s\nPrice: $%s\nOwned: %d\nRemaining Comet Cash: $%s" % [pending_item.name, format_price(pending_item.price), owned, format_price(remaining)]
	
	# Player is broke and can't afford another furniture 
	if remaining < 0:
		purchase_dialog.dialog_text += "\nNot enough Comet Cash."
	purchase_dialog.get_ok_button().disabled = remaining < 0
	purchase_dialog.popup_centered(Vector2i(360, 180))
 
 
func cancel_purchase() -> void:
	pending_item = null
 
# Purchase confirmation
func confirm_purchase() -> void:
	var furniture: Item = pending_item
	pending_item = null
	if not is_instance_valid(furniture):
		return
	if not resolve_game_ui() or not game_ui.has_method("purchase_item"):
		status_label.text = "Purchase system not connected yet. No cash spent."
		return
	
	# Player is broke because of tuition, bills, etc. and can't afford the item
	if furniture.price > float(PlayerProperties.balance):
		status_label.text = "Not enough Comet Cash."
		return
	
	# Purchased successfully
	if game_ui.call("purchase_item", furniture) == true:
		status_label.text = "Purchased! Open Build > Wallpaper to paint your walls." if furniture.is_wallpaper() else "Purchased! Open Build to use your furniture."
		
		# deduct $$$ from the player's balance
		update_balance()
		refresh_items()
	else:
		status_label.text = "Purchase could not be completed."
 
# Returns a list of items belonging to a specific category or all
func get_filtered_items() -> Array[Dictionary]:
	var filtered: Array[Dictionary] = []
	for item in items:
		if current_category == "All" or item["category"] == current_category:
			filtered.append(item)
	return filtered
 
# Refresh furnitures dispplayed in Shop UI
func refresh_items() -> void:
	# clear old furniture cards to display new ones when 
	# player navigates to another page
	for child in item_grid.get_children():
		item_grid.remove_child(child)
		child.queue_free()
	
	# Retrieve furniture belonging to the selcted category
	var filtered := get_filtered_items()
	
	# calculate total no. of pages
	var total_pages := maxi(1, ceili(float(filtered.size()) / ITEMS_PER_PAGE))
	current_page = clampi(current_page, 0, total_pages - 1)
	
	# determine which furnitures to display and create cards for them
	var start := current_page * ITEMS_PER_PAGE
	var end := mini(start + ITEMS_PER_PAGE, filtered.size())
	for i in range(start, end):
		item_grid.add_child(create_item_card(filtered[i]))
	
	# fill remaning slots with empty placeholders
	for i in range(ITEMS_PER_PAGE - (end - start)):
		var empty_slot := Control.new()
		empty_slot.custom_minimum_size = Vector2(140, 115)
		empty_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item_grid.add_child(empty_slot)
 
	page_label.text = str(current_page + 1) + " / " + str(total_pages)
	prev_button.disabled = current_page == 0
	next_button.disabled = current_page >= total_pages - 1
 
# select a category
func select_category(category: String) -> void:
	current_category = category
	current_page = 0
	refresh_items()
 
# change page
func change_page(direction: int) -> void:
	current_page += direction
	refresh_items()
 
