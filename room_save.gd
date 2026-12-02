class_name RoomSave
extends RefCounted
 
# Saves and restores the Room Design room: placed furniture, Comet Cash and
# the unplaced inventory. Stored as JSON in the user data folder so it
# survives quitting the game.
 
const SAVE_PATH := "user://room_design_save.json"
const SAVE_VERSION := 1
 
static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)
 
# `catalog` is every purchasable Item from GameUI (see GameUI.get_catalog_items).
static func save_room(grid_manager: GridManager, catalog: Array[Item], night: bool = false) -> bool:
	var placed: Array = []
	for item in _unique_floor_items(grid_manager):
		placed.append({
			"name": item.name,
			"direction": item.direction,
			"origin": [item.grid_origin.x, item.grid_origin.y],
			"on_tabletop": item.on_tabletop,
		})
	for item in _unique_wall_items(grid_manager):
		placed.append({
			"name": item.name,
			"wall_side": item.wall_side,
			"wall_origin": [item.wall_origin.x, item.wall_origin.y],
		})
 
	# Inventory keys are catalog ids, which depend on folder order; save by name.
	var inventory := {}
	var names_by_id := {}
	for item in catalog:
		names_by_id[item.id] = item.name
	for item_id in PlayerProperties.inventory:
		var item_name: String = names_by_id.get(item_id, "")
		if item_name != "":
			inventory[item_name] = PlayerProperties.inventory[item_id]
 
	var data := {
		"version": SAVE_VERSION,
		"balance": PlayerProperties.balance,
		"inventory": inventory,
		"placed": placed,
		"wall_color": grid_manager.get_wall_color_html(),	# "" = original walls
		"night": night,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("RoomSave: could not write %s (error %d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	return true
 
# Rebuilds the saved room into an empty grid. `catalog` is every purchasable
# Item from GameUI; placed copies are duplicated from it so ids and prices match.
static func load_room(grid_manager: GridManager, catalog: Array[Item]) -> bool:
	if not has_save():
		return false
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var data = JSON.parse_string(text)
	if not data is Dictionary:
		push_warning("RoomSave: save file is unreadable, ignoring it.")
		return false
 
	var by_name := {}
	for item in catalog:
		by_name[item.name] = item
 
	# Place rugs first, then other floor furniture, then tabletop decor (needs
	# its table), then wall pieces, so every placement check sees what it needs.
	var entries: Array = data.get("placed", [])
	var rugs: Array = []
	var floor_items: Array = []
	var tabletop: Array = []
	var walls: Array = []
	for entry in entries:
		if not entry is Dictionary or not by_name.has(entry.get("name", "")):
			continue
		if entry.has("wall_side"):
			walls.append(entry)
		elif bool(entry.get("on_tabletop", false)):
			tabletop.append(entry)
		elif grid_manager._is_rug(by_name[entry.name]):
			rugs.append(entry)
		else:
			floor_items.append(entry)
 
	for entry in rugs + floor_items + tabletop:
		var item := (by_name[entry.name] as Item).duplicate() as Item
		item.direction = int(entry.get("direction", Item.SOUTH))
		var origin := _to_vec2i(entry.get("origin", [0, 0]))
		if not grid_manager.set_cell(grid_manager.grid_to_worldcoords(origin), item):
			push_warning("RoomSave: could not restore %s at %s" % [item.name, origin])
	for entry in walls:
		var item := (by_name[entry.name] as Item).duplicate() as Item
		var origin := _to_vec2i(entry.get("wall_origin", [0, 0]))
		if not grid_manager.set_wall_item(int(entry.get("wall_side", 0)), origin, item):
			push_warning("RoomSave: could not restore %s on the wall at %s" % [item.name, origin])
 
	# Saves made before wallpaper existed have no "wall_color" and keep the original walls.
	var saved_wall_color := str(data.get("wall_color", ""))
	if saved_wall_color != "":
		grid_manager.set_wall_color(Color.html(saved_wall_color))
 
	PlayerProperties.balance = float(data.get("balance", PlayerProperties.balance))
	PlayerProperties.inventory.clear()
	var saved_inventory: Dictionary = data.get("inventory", {})
	for item_name in saved_inventory:
		if by_name.has(item_name):
			PlayerProperties.inventory[(by_name[item_name] as Item).id] = int(saved_inventory[item_name])
	return true
 
# Whether the saved room was last saved with night lighting on.
static func saved_night() -> bool:
	if not has_save():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	return data is Dictionary and bool(data.get("night", false))
 
static func _unique_floor_items(grid_manager: GridManager) -> Array[Item]:
	var seen := {}
	var result: Array[Item] = []
	for layer in [grid_manager.rug_underlay, grid_manager.grid, grid_manager.tabletop_items]:
		for column in layer:
			for item in column:
				if item != null and not seen.has(item):
					seen[item] = true
					result.append(item)
	return result
 
static func _unique_wall_items(grid_manager: GridManager) -> Array[Item]:
	var seen := {}
	var result: Array[Item] = []
	for side in grid_manager.wall_grid:
		for column in side:
			for item in column:
				if item != null and not seen.has(item):
					seen[item] = true
					result.append(item)
	return result
 
static func _to_vec2i(value) -> Vector2i:
	if value is Array and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	return Vector2i.ZERO
 
