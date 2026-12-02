class_name BuildMenu
extends PanelContainer

## PURPOSE:
## The bottom "Furniture Catalog" panel opened by the Build button: edit tools,
## one tab per category, and a scrolling row of tiles for that category.
##
## RESPONSIBILITIES:
## - Toolbar: Rotate, Delete and Reset Room (forwarded to ItemPlacer).
## - Category tabs from the ItemCatalog.
## - Furniture tiles showing how many the player owns; clicking one arms it
##   for placement.
## - Wallpaper tiles: apply an owned color or restore the original walls.
##
## Created in code by GameUI (call setup() right after adding it to the tree).
##
## DEPENDENCIES:
## - ItemPlacer, GridManager (through the placer, for wallpaper), ItemCatalog,
##   PlayerProperties, AudioManager (autoload), UIStyle
##
## USED BY:
## - GameUI

## Feedback text for the player; GameUI shows it as the status message.
signal message_requested(message: String)

const TILE_SIZE := Vector2(110, 100)

var _placer: ItemPlacer
var _catalog: ItemCatalog
var _selected_category_index: int = -1
var _tile_row: HBoxContainer


## Builds the panel's contents. Must be called once, after the catalog is built.
func setup(placer: ItemPlacer, catalog: ItemCatalog) -> void:
	_placer = placer
	_catalog = catalog
	add_theme_stylebox_override("panel", UIStyle.make_style(UIStyle.PEACH, 18))

	var column := VBoxContainer.new()
	add_child(column)
	column.add_theme_constant_override("separation", 6)

	var toolbar := HBoxContainer.new()
	column.add_child(toolbar)
	var title := UIStyle.make_label("Furniture Catalog", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(title)
	var rotate_button := UIStyle.add_button(toolbar, "Rotate", _placer.rotate_selected)
	UIStyle.style_button(rotate_button, UIStyle.TEAL)
	# Wall items can't rotate, so hide Rotate while one is selected.
	_placer.selection_changed.connect(func(item: Item):
		rotate_button.visible = item == null or item.placement_type != "wall"
	)
	UIStyle.style_button(UIStyle.add_button(toolbar, "Delete", _placer.delete_selected), UIStyle.ROSE)
	UIStyle.style_button(UIStyle.add_button(toolbar, "Reset Room", _placer.reset_room), UIStyle.SAGE)

	var tabs := HBoxContainer.new()
	column.add_child(tabs)
	tabs.add_theme_constant_override("separation", 6)
	for i in range(_catalog.categories.size()):
		var tab := UIStyle.add_button(tabs, _catalog.categories[i].name, select_category.bind(i))
		tab.custom_minimum_size.y = 38
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIStyle.style_button(tab, UIStyle.CREAM)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 110
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_tile_row = HBoxContainer.new()
	scroll.add_child(_tile_row)


## Shows the tiles for category `index` (a tab was clicked).
func select_category(index: int) -> void:
	_selected_category_index = index
	var category := _catalog.categories[index]
	for child in _tile_row.get_children():
		_tile_row.remove_child(child)
		child.queue_free()
	if category.name == Item.WALLPAPER_TYPE:
		_show_wallpapers(category)
	else:
		_show_furniture(category)


## Rebuilds the open tab so owned quantities and the applied wallpaper update.
func refresh() -> void:
	if _selected_category_index >= 0:
		select_category(_selected_category_index)


## Arms `item` for placement.
func preview_item(item: Item) -> void:
	if not PlayerProperties.has_unlimited_inventory() and PlayerProperties.get_quantity(item.id) <= 0:
		message_requested.emit("Purchase this furniture in the Shop first!")
		return
	AudioManager.play_ui_button_sfx()
	_placer.choose_item(item)
	message_requested.emit("Selected: " + item.name)
	print("Selected: ", item.name)


## Paints the room's walls with a purchased wallpaper.
func apply_wallpaper(item: Item) -> void:
	if not PlayerProperties.has_unlimited_inventory() and PlayerProperties.get_quantity(item.id) <= 0:
		message_requested.emit("Purchase this wallpaper in the Shop first!")
		return
	_drop_furniture_selection()
	AudioManager.play_ui_button_sfx()
	_placer.grid_manager.set_wall_color(Color.html(item.color))
	message_requested.emit("Wallpaper: " + item.name)
	refresh()


## Back to the original walls (free).
func remove_wallpaper() -> void:
	_drop_furniture_selection()
	AudioManager.play_ui_button_sfx()
	_placer.grid_manager.reset_wall_color()
	message_requested.emit("Original walls restored.")
	refresh()


func _show_furniture(category: ItemCatalog.Category) -> void:
	for item in category.items:
		var label: String
		var enabled := true
		var quantity := PlayerProperties.get_quantity(item.id)
		if PlayerProperties.has_unlimited_inventory():
			label = "Available"
		elif quantity > 0:
			label = "x%d" % quantity
		else:
			label = "Not available"
			enabled = false
		_add_tile(item.thumbnail, label, item.name, enabled, false, preview_item.bind(item))


## The free original walls first, then every color (clickable once owned).
func _show_wallpapers(category: ItemCatalog.Category) -> void:
	var walls := _placer.grid_manager
	var applied := walls.get_wall_color_html()
	_add_tile(ItemCatalog.make_swatch(walls.get_default_wall_color()), "Applied" if applied == "" else "Original",
			"Original walls (free)", true, applied == "", func(): remove_wallpaper())
	for item in category.items:
		var owned := PlayerProperties.get_quantity(item.id) > 0
		var is_applied := applied == item.color
		var label := "Applied" if is_applied else ("Apply" if owned else "Not available")
		_add_tile(item.thumbnail, label, "%s ($%d)" % [item.name, int(item.price)],
				owned, is_applied, apply_wallpaper.bind(item))


## One square tile: icon on top, caption below. Highlighted tiles are sage.
func _add_tile(icon: Texture2D, label: String, tooltip: String, enabled: bool, highlighted: bool, on_press: Callable) -> void:
	var button := Button.new()
	button.custom_minimum_size = TILE_SIZE
	button.icon = icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.text = label
	button.tooltip_text = tooltip
	button.disabled = not enabled
	UIStyle.style_button(button, UIStyle.SAGE if highlighted else UIStyle.CREAM)
	button.add_theme_stylebox_override("disabled", UIStyle.make_style(UIStyle.DISABLED_BG))
	button.add_theme_color_override("font_disabled_color", UIStyle.DISABLED_TEXT)
	_tile_row.add_child(button)
	button.pressed.connect(on_press)


## Picking a wallpaper shouldn't leave furniture armed for placement.
func _drop_furniture_selection() -> void:
	_placer.selected_item = null
	_placer.clear_selection()
	_placer.selection_changed.emit(null)
