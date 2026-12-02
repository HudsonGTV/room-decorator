class_name ItemPlacer
extends Node

## PURPOSE:
## Turns the player's mouse and keyboard input into furniture edits: placing
## items from the build menu, selecting and dragging placed items, rotating,
## deleting, and resetting the room.
##
## RESPONSIBILITIES:
## - Track what is selected: an item chosen for placement (`selected_item`),
##   a placed floor item (`selected_cell` / `placed_selection`) or a placed
##   wall item (`selected_wall_item`).
## - Ray-cast the mouse onto the floor and the two walls.
## - Ask GridManager to place/move/rotate/remove, and update inventory in
##   PlayerProperties (placing consumes one, removing returns one).
## - Drive the PlacementPreview marker under the cursor.
## - Report results through signals for the UI.
##
## CONTROLS:
## Left click: place / select (Shift-click selects a rug under furniture).
## Left drag: move. Right click: remove. R: rotate floor items.
## Delete: remove selection. Esc: cancel. (Camera controls live in RoomCamera.)
##
## DEPENDENCIES:
## - GridManager, RoomCamera (camera export), Item, PlacementPreview,
##   PlayerProperties, AudioManager (autoload), RoomEditLog
##
## USED BY:
## - Dorm room scene ("ItemPlacer" node); GameUI / BuildMenu call
##   choose_item, rotate_selected, delete_selected, reset_room, clear_selection.

## Something the player owns or spends changed (placed, removed, reset).
## GameUI refreshes the Comet Cash label and build menu quantities.
signal state_changed
## Feedback text for the player ("Placed: Bed", "That cell is occupied.").
signal message_changed(message: String)
## The current selection changed. `item` is null when nothing is selected.
signal selection_changed(item: Item)

## Camera used to turn mouse positions into rays.
@export var camera: Camera3D
## The Floor node that owns the room grid.
@export var grid_manager: GridManager

## False while editing is locked (e.g. during the jumpscare).
var input_enabled: bool = true

## Item chosen in the build menu, waiting to be placed (a duplicate of the
## catalog template, so it can be rotated before placing).
var selected_item: Item
## Origin cell of the selected placed floor item, or (-1, -1).
var selected_cell := Vector2i(-1, -1)
var placed_selection: Item
var selected_wall_item: Item

# Drag state. A drag starts when a placed item is clicked.
var dragging: bool = false
var dragged_item: Item
var drag_target_cell := Vector2i(-1, -1)
var drag_offset := Vector2i.ZERO			# clicked cell relative to item origin
var dragged_wall_item: Item
var drag_wall_side := -1
var drag_wall_origin := Vector2i(-1, -1)
var drag_wall_offset := Vector2i.ZERO

var preview: PlacementPreview


func _ready() -> void:
	if grid_manager == null:
		push_error("Assign Floor to ItemPlacer's Grid Manager field.")
		return
	if camera == null:
		push_error("Assign Camera3D to ItemPlacer's Camera field.")
		return
	preview = PlacementPreview.new()
	grid_manager.add_child(preview)
	if camera is RoomCamera:
		(camera as RoomCamera).view_changed.connect(_refresh_preview)


## Arms `item` for placement (called when a build menu tile is clicked).
func choose_item(item: Item) -> void:
	if not input_enabled:
		return
	if item == null or (not PlayerProperties.has_unlimited_inventory() and PlayerProperties.get_quantity(item.id) <= 0):
		show_message("Purchase this furniture first!")
		return
	selected_item = item.duplicate() as Item
	clear_selection()
	selection_changed.emit(selected_item)
	RoomEditLog.log_edit("SELECT_FOR_PLACEMENT", "item=%s placement=%s size=%s direction=%s" % [selected_item.name, selected_item.placement_type, str(selected_item.wall_footprint if selected_item.placement_type == "wall" else selected_item.footprint_blocks), RoomEditLog.direction_name(selected_item.direction)])
	show_message("Move " + item.name + " to a wall to place it." if item.placement_type == "wall" else "Click the floor to place " + item.name)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or grid_manager == null:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				handle_left_click(event.position, event.shift_pressed)
			elif dragging:
				finish_drag()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if _wall_hit(event.position) != null: remove_wall_at(event.position)
			else: remove_floor_at_mouse(event.position)
	elif event is InputEventMouseMotion:
		if dragging:
			drag_item(event.position)
		elif selected_item != null:
			_update_hover_preview(event.position, selected_item)
	elif event is InputEventKey:
		if not event.pressed or event.echo:
			return
		match event.keycode:
			KEY_R:
				if dragged_wall_item == null and (selected_item == null or selected_item.placement_type != "wall"): rotate_selected()
			KEY_DELETE:
				delete_selected()
			KEY_ESCAPE:
				selected_item = null
				clear_selection()
				selection_changed.emit(null)
				show_message("Choose furniture to begin.")


## Ends a drag if the mouse button was released outside the window.
func _process(_delta: float) -> void:
	if dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		finish_drag()


# ---------------------------------------------------------------------------
# Mouse -> room
# ---------------------------------------------------------------------------

## World center of the floor cell under the mouse, or null if off the floor.
func get_grid_location(mouse_position: Vector2):
	var ray_origin := camera.project_ray_origin(mouse_position)
	var ray_direction := camera.project_ray_normal(mouse_position)
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(ray_origin, ray_direction)
	if hit == null:
		return null
	var cell := grid_manager.worldcoords_to_grid(hit)
	if not grid_manager.is_valid_cell(cell):
		return null
	return grid_manager.grid_to_worldcoords(cell)


## The nearest wall under the mouse as {"side", "origin"} (origin is the wall
## cell hit), or null if the ray misses both walls.
func _wall_hit(mouse_position: Vector2):
	var ray_origin := camera.project_ray_origin(mouse_position)
	var ray_direction := camera.project_ray_normal(mouse_position)
	var candidates: Array = []
	var half_room := float(GridManager.GRID_SIZE * GridManager.CELL_SIZE) / 2.0
	var wall_top := GridManager.WALL_HEIGHT_CELLS * GridManager.WALL_CELL_SIZE
	var back_hit = Plane(Vector3.BACK, half_room).intersects_ray(ray_origin, ray_direction)
	if back_hit != null and back_hit.y >= 0.0 and back_hit.y <= wall_top and absf(back_hit.x) <= half_room:
		candidates.append({"distance": ray_origin.distance_to(back_hit), "side": GridManager.WALL_BACK, "horizontal": back_hit.x, "vertical": back_hit.y})
	var west_hit = Plane(Vector3.RIGHT, -half_room).intersects_ray(ray_origin, ray_direction)
	if west_hit != null and west_hit.y >= 0.0 and west_hit.y <= wall_top and absf(west_hit.z) <= half_room:
		candidates.append({"distance": ray_origin.distance_to(west_hit), "side": GridManager.WALL_WEST, "horizontal": -west_hit.z, "vertical": west_hit.y})
	if candidates.is_empty(): return null
	candidates.sort_custom(func(a, b): return a.distance < b.distance)
	var hit: Dictionary = candidates[0]
	return {"side": hit.side, "origin": Vector2i(floori(hit.horizontal / GridManager.WALL_CELL_SIZE + GridManager.WALL_GRID_WIDTH / 2.0), floori(hit.vertical / GridManager.WALL_CELL_SIZE))}


## Keeps a wall item's footprint fully on the wall.
func _wall_snap_origin(raw_origin: Vector2i, item: Item) -> Vector2i:
	return Vector2i(
		clampi(raw_origin.x, 0, GridManager.WALL_GRID_WIDTH - item.wall_footprint.x),
		clampi(raw_origin.y, 0, GridManager.WALL_HEIGHT_CELLS - item.wall_footprint.y)
	)


# ---------------------------------------------------------------------------
# Clicks
# ---------------------------------------------------------------------------

## Left click. Wall items under the cursor are selected (and start dragging);
## otherwise a placed floor item is selected, or the armed item is placed.
## `select_rug` (Shift) selects a rug even if furniture stands on it.
func handle_left_click(mouse_position: Vector2, select_rug: bool = false) -> void:
	var wall_hit = _wall_hit(mouse_position)
	if wall_hit != null:
		var wall_item := grid_manager.get_wall_item(wall_hit.side, wall_hit.origin)
		if wall_item != null:
			_start_wall_drag(wall_item, wall_hit.origin)
			return
		if selected_item != null and selected_item.placement_type == "wall":
			place_wall_item(wall_hit.side, _wall_snap_origin(wall_hit.origin, selected_item), selected_item)
			return
	if selected_item != null and selected_item.placement_type == "wall":
		return
	var location = get_grid_location(mouse_position)
	if location == null:
		clear_selection()
		selection_changed.emit(null)
		return
	var existing_item = grid_manager.get_cell(location, select_rug and selected_item == null)
	# Tabletop decor may be dropped onto an occupied (table) cell.
	if selected_item != null and FurnitureSpecs.can_place_on_table(selected_item.name):
		place_floor_item(mouse_position, selected_item)
		return
	if existing_item != null:
		_start_floor_drag(existing_item, grid_manager.worldcoords_to_grid(location))
	elif selected_item != null:
		place_floor_item(mouse_position, selected_item)
	else:
		clear_selection()
		selection_changed.emit(null)


func _start_wall_drag(wall_item: Item, clicked_cell: Vector2i) -> void:
	selected_item = null
	selected_wall_item = wall_item
	dragged_wall_item = wall_item
	dragged_item = wall_item
	drag_wall_side = wall_item.wall_side
	drag_wall_origin = wall_item.wall_origin
	drag_wall_offset = clicked_cell - wall_item.wall_origin
	dragging = true
	selection_changed.emit(wall_item)
	RoomEditLog.log_edit("SELECT_WALL", "item=%s | %s" % [wall_item.name, RoomEditLog.wall_location(wall_item, wall_item.wall_side, wall_item.wall_origin)])
	show_message("Selected: " + wall_item.name)


func _start_floor_drag(existing_item: Item, clicked_cell: Vector2i) -> void:
	selected_item = null
	selected_wall_item = null
	placed_selection = existing_item
	selection_changed.emit(existing_item)
	selected_cell = existing_item.grid_origin
	dragged_item = existing_item
	drag_offset = clicked_cell - selected_cell
	drag_target_cell = selected_cell
	dragging = true
	preview.show_floor(grid_manager, drag_target_cell, dragged_item, dragged_item)
	RoomEditLog.log_edit("SELECT_FLOOR", "item=%s | %s" % [existing_item.name, RoomEditLog.floor_location(grid_manager, existing_item, existing_item.grid_origin)])
	show_message("Selected: " + existing_item.name)


# ---------------------------------------------------------------------------
# Placing
# ---------------------------------------------------------------------------

## Places a copy of `item` on the floor cell under the mouse and uses one
## from the inventory.
func place_floor_item(mouse_position: Vector2, item: Item) -> void:
	if not input_enabled or grid_manager == null:
		return
	var grid_location = get_grid_location(mouse_position)
	if grid_location == null:
		return
	if not _owns(item):
		show_message("Purchase this furniture first!")
		return
	var placed_item = item.duplicate() as Item
	var requested_origin := grid_manager.worldcoords_to_grid(grid_location)
	if not grid_manager.set_cell(grid_location, placed_item):
		RoomEditLog.log_edit("PLACE_FLOOR_FAILED", "item=%s | requested %s" % [placed_item.name, RoomEditLog.floor_location(grid_manager, placed_item, requested_origin)])
		show_message("That cell is occupied.")
		return
	RoomEditLog.log_edit("PLACE_FLOOR", "item=%s | %s" % [placed_item.name, RoomEditLog.floor_location(grid_manager, placed_item, placed_item.grid_origin)])
	PlayerProperties.consume_item(item.id)
	selected_cell = placed_item.grid_origin
	selected_item = null
	update_selection_marker()
	state_changed.emit()
	AudioManager.play_ui_button_sfx()
	show_message("Placed: " + placed_item.name + (". Shift-click the carpet to select it under furniture." if GridManager.is_rug(placed_item) else ""))


## Hangs a copy of `item` on wall `side` at `origin` and uses one from the
## inventory.
func place_wall_item(side: int, origin: Vector2i, item: Item) -> void:
	if not _owns(item):
		show_message("Purchase this furniture first!")
		return
	var placed := item.duplicate() as Item
	if not grid_manager.set_wall_item(side, origin, placed):
		RoomEditLog.log_edit("PLACE_WALL_FAILED", "item=%s | requested %s" % [placed.name, RoomEditLog.wall_location(placed, side, origin)])
		show_message("That wall position is occupied or outside the wall.")
		return
	PlayerProperties.consume_item(item.id)
	selected_item = null
	selected_wall_item = placed
	selection_changed.emit(placed)
	state_changed.emit()
	AudioManager.play_ui_button_sfx()
	RoomEditLog.log_edit("PLACE_WALL", "item=%s | %s" % [placed.name, RoomEditLog.wall_location(placed, side, origin)])
	show_message("Placed: " + placed.name)


func _owns(item: Item) -> bool:
	return PlayerProperties.has_unlimited_inventory() or PlayerProperties.get_quantity(item.id) > 0


# ---------------------------------------------------------------------------
# Dragging
# ---------------------------------------------------------------------------

## Updates the drag target from the mouse and previews it.
func drag_item(mouse_position: Vector2) -> void:
	if dragged_wall_item != null:
		var wall_hit = _wall_hit(mouse_position)
		if wall_hit == null:
			preview.hide()
			return
		drag_wall_side = wall_hit.side
		drag_wall_origin = _wall_snap_origin(wall_hit.origin - drag_wall_offset, dragged_wall_item)
		_update_wall_preview(mouse_position, dragged_wall_item, drag_wall_origin)
		return
	var location = get_grid_location(mouse_position)
	if location == null:
		preview.hide()
		drag_target_cell = Vector2i(-1, -1)
		return
	drag_target_cell = grid_manager.worldcoords_to_grid(location) - drag_offset
	preview.show_floor(grid_manager, drag_target_cell, dragged_item, dragged_item)


## Drops the dragged item at its target (or leaves it if the target is taken).
func finish_drag() -> void:
	if not dragging:
		return
	dragging = false
	if dragged_wall_item != null:
		var moving_wall := dragged_wall_item
		var old_wall_location := RoomEditLog.wall_location(moving_wall, moving_wall.wall_side, moving_wall.wall_origin)
		if grid_manager.move_wall_item(dragged_wall_item, drag_wall_side, drag_wall_origin):
			RoomEditLog.log_edit("MOVE_WALL", "item=%s | from {%s} | to {%s}" % [moving_wall.name, old_wall_location, RoomEditLog.wall_location(moving_wall, moving_wall.wall_side, moving_wall.wall_origin)])
			show_message("Moved: " + dragged_wall_item.name)
		else:
			RoomEditLog.log_edit("MOVE_WALL_FAILED", "item=%s | from {%s} | requested side=%d cell=%s" % [moving_wall.name, old_wall_location, drag_wall_side, str(drag_wall_origin)])
			show_message("That wall position is occupied or outside the wall.")
		dragged_wall_item = null
		dragged_item = null
		update_selection_marker()
		return
	if dragged_item != null and grid_manager.is_valid_cell(drag_target_cell):
		var moving_item := dragged_item
		var old_floor_location := RoomEditLog.floor_location(grid_manager, moving_item, moving_item.grid_origin)
		if grid_manager.move_item(selected_cell, drag_target_cell, dragged_item):
			selected_cell = drag_target_cell
			RoomEditLog.log_edit("MOVE_FLOOR", "item=%s | from {%s} | to {%s}" % [moving_item.name, old_floor_location, RoomEditLog.floor_location(grid_manager, moving_item, moving_item.grid_origin)])
			show_message("Moved: " + moving_item.name)
		else:
			RoomEditLog.log_edit("MOVE_FLOOR_FAILED", "item=%s | from {%s} | requested origin=%s" % [moving_item.name, old_floor_location, str(drag_target_cell)])
			show_message("That footprint is occupied or outside the room.")
	dragged_item = null
	update_selection_marker()


# ---------------------------------------------------------------------------
# Rotating
# ---------------------------------------------------------------------------

## R key / Rotate button. Rotates the item armed for placement (preview only)
## or the selected placed floor item. Wall items don't rotate.
func rotate_selected() -> void:
	if not input_enabled or grid_manager == null:
		return
	if dragged_wall_item != null: return
	if selected_wall_item != null: return
	if selected_item != null and selected_item.placement_type == "wall": return
	if grid_manager.is_valid_cell(selected_cell) and grid_manager.grid[selected_cell.x][selected_cell.y] != null and grid_manager.grid[selected_cell.x][selected_cell.y].placement_type == "wall": return
	if selected_item != null:
		_rotate_armed_item()
		return
	var rotating_item: Item
	if placed_selection != null:
		rotating_item = placed_selection
	elif grid_manager.is_valid_cell(selected_cell):
		rotating_item = grid_manager.grid[selected_cell.x][selected_cell.y]
	var old_floor_location := RoomEditLog.floor_location(grid_manager, rotating_item, rotating_item.grid_origin) if rotating_item != null else "unknown position"
	var old_direction: int = rotating_item.direction if rotating_item != null else Item.SOUTH
	if grid_manager.rotate_item(selected_cell, rotating_item):
		if rotating_item != null:
			selected_cell = rotating_item.grid_origin
		if dragging and dragged_item != null:
			selected_cell = dragged_item.grid_origin
			drag_target_cell = selected_cell
			drag_offset = Vector2i.ZERO
			preview.show_floor(grid_manager, drag_target_cell, dragged_item, dragged_item)
		else:
			update_selection_marker()
		RoomEditLog.log_edit("ROTATE_FLOOR", "item=%s | from {%s; direction=%s} | to {%s; direction=%s}" % [rotating_item.name, old_floor_location, RoomEditLog.direction_name(old_direction), RoomEditLog.floor_location(grid_manager, rotating_item, rotating_item.grid_origin), RoomEditLog.direction_name(rotating_item.direction)])
		AudioManager.play_rotate_sfx()
		show_message("Furniture rotated.")
	else:
		if rotating_item != null:
			RoomEditLog.log_edit("ROTATE_FLOOR_FAILED", "item=%s | current {%s}" % [rotating_item.name, old_floor_location])
		show_message("Select furniture first.")


## Turns the not-yet-placed item and refreshes its preview under the mouse.
func _rotate_armed_item() -> void:
	var old_direction: int = selected_item.direction
	selected_item.direction = (selected_item.direction + 1) % 4
	var mouse_position := camera.get_viewport().get_mouse_position()
	_update_floor_preview(mouse_position, selected_item)
	var preview_location = get_grid_location(mouse_position)
	var location_text := "cursor outside floor"
	if preview_location != null:
		location_text = RoomEditLog.floor_location(grid_manager, selected_item, grid_manager.worldcoords_to_grid(preview_location))
	RoomEditLog.log_edit("ROTATE_PREVIEW", "item=%s | direction=%s→%s | %s" % [selected_item.name, RoomEditLog.direction_name(old_direction), RoomEditLog.direction_name(selected_item.direction), location_text])
	AudioManager.play_rotate_sfx()
	show_message("Furniture rotated.")


# ---------------------------------------------------------------------------
# Removing
# ---------------------------------------------------------------------------

## Right click on the floor: removes whatever is on that cell.
func remove_floor_at_mouse(mouse_position: Vector2) -> void:
	if not input_enabled or grid_manager == null:
		return
	var grid_location = get_grid_location(mouse_position)
	if grid_location != null:
		remove_at(grid_location)


## Removes `selected_placed_item` (or the top item at `location`) and returns
## it to the inventory. Returns false if there was nothing to remove.
func remove_at(location: Vector3, selected_placed_item: Item = null) -> bool:
	var cell := grid_manager.worldcoords_to_grid(location)
	var removed_anchor := grid_manager.get_anchor_cell(cell)
	var item_before_delete: Item = selected_placed_item
	if item_before_delete == null:
		item_before_delete = grid_manager.grid[removed_anchor.x][removed_anchor.y] if grid_manager.is_valid_cell(removed_anchor) else null
	var removed_location := RoomEditLog.floor_location(grid_manager, item_before_delete, item_before_delete.grid_origin) if item_before_delete != null else "unknown position"
	var removed = grid_manager.unset_cell(location, selected_placed_item)
	if removed == null:
		return false
	PlayerProperties.return_item(removed.id)
	if removed_anchor == selected_cell or removed == placed_selection:
		clear_selection()
	state_changed.emit()
	RoomEditLog.log_edit("DELETE_FLOOR", "item=%s | %s" % [removed.name, removed_location])
	show_message("Removed: " + removed.name)
	return true


## Right click on a wall: removes the wall item there.
func remove_wall_at(mouse_position: Vector2) -> void:
	var hit = _wall_hit(mouse_position)
	if hit == null: return
	var removed := grid_manager.get_wall_item(hit.side, hit.origin)
	if removed == null: return
	var removed_location := RoomEditLog.wall_location(removed, hit.side, removed.wall_origin)
	grid_manager.unset_wall_item(removed)
	selected_wall_item = null
	PlayerProperties.return_item(removed.id)
	selection_changed.emit(null)
	state_changed.emit()
	RoomEditLog.log_edit("DELETE_WALL", "item=%s | %s" % [removed.name, removed_location])
	show_message("Removed: " + removed.name)


## Delete key / Delete button: removes the selected wall or floor item.
func delete_selected() -> void:
	if not input_enabled or grid_manager == null:
		return
	if dragged_wall_item != null or selected_wall_item != null:
		var wall_item := dragged_wall_item if dragged_wall_item != null else selected_wall_item
		var wall_location := RoomEditLog.wall_location(wall_item, wall_item.wall_side, wall_item.wall_origin)
		grid_manager.unset_wall_item(wall_item)
		PlayerProperties.return_item(wall_item.id)
		dragged_wall_item = null
		selected_wall_item = null
		clear_selection()
		state_changed.emit()
		selection_changed.emit(null)
		AudioManager.play_trash_sfx()
		RoomEditLog.log_edit("DELETE_WALL", "item=%s | %s" % [wall_item.name, wall_location])
		return
	if not grid_manager.is_valid_cell(selected_cell):
		show_message("Select furniture first.")
		return
	if remove_at(grid_manager.grid_to_worldcoords(selected_cell), placed_selection):
		AudioManager.play_trash_sfx()


# ---------------------------------------------------------------------------
# Selection and preview
# ---------------------------------------------------------------------------

## Forgets every selection and drag and hides the preview.
func clear_selection() -> void:
	selected_cell = Vector2i(-1, -1)
	dragging = false
	dragged_item = null
	dragged_wall_item = null
	selected_wall_item = null
	placed_selection = null
	if is_instance_valid(preview):
		preview.hide()


## Shows the preview under the selected placed floor item (or hides it).
func update_selection_marker() -> void:
	if not is_instance_valid(preview):
		return
	if not grid_manager.is_valid_cell(selected_cell):
		preview.hide()
		return
	var item: Item = placed_selection
	if item == null: item = grid_manager.grid[selected_cell.x][selected_cell.y]
	if item == null:
		preview.hide()
		return
	preview.show_floor(grid_manager, selected_cell, item, item)


## Reset Room button. In Move-in Prep the level's default furniture comes back
## (via the current scene's reset_room_to_default); in Room Design the room is
## emptied. Both refund everything and reset Comet Cash.
func reset_room() -> void:
	if grid_manager == null:
		return
	selected_item = null
	clear_selection()
	PlayerProperties.reset_player_state()
	var restored_level_defaults := false
	var scene := get_tree().current_scene
	if not PlayerProperties.free_build_mode and scene != null and scene.has_method("reset_room_to_default"):
		scene.reset_room_to_default()
		restored_level_defaults = true
	else:
		grid_manager.reset_grid()
	state_changed.emit()
	RoomEditLog.log_edit("RESET_ROOM", "restored level default furniture" if restored_level_defaults else "cleared floor grid and wall placements")
	show_message("Room restored to defaults!" if restored_level_defaults else "Room reset!")


func show_message(message: String) -> void:
	print(message)
	message_changed.emit(message)


## Hover preview for the armed item, on the floor or a wall.
func _update_hover_preview(mouse_position: Vector2, item: Item) -> void:
	if item.placement_type == "wall": _update_wall_preview(mouse_position, item)
	else: _update_floor_preview(mouse_position, item)


func _update_floor_preview(mouse_position: Vector2, item: Item) -> void:
	var location = get_grid_location(mouse_position)
	if location == null:
		preview.hide()
		return
	preview.show_floor(grid_manager, grid_manager.worldcoords_to_grid(location), item)


func _update_wall_preview(mouse_position: Vector2, item: Item, origin_override: Vector2i = Vector2i(-1, -1)) -> void:
	var hit = _wall_hit(mouse_position)
	if hit == null:
		preview.hide()
		return
	var origin := _wall_snap_origin(hit.origin, item) if origin_override.x < 0 else origin_override
	preview.show_wall(grid_manager, hit.side, origin, item)


## The camera moved under a stationary mouse, so redo any hover/drag preview
## that depends on what the cursor points at.
func _refresh_preview() -> void:
	if not input_enabled or grid_manager == null or not is_instance_valid(preview):
		return
	var mouse_position := camera.get_viewport().get_mouse_position()
	if dragging:
		drag_item(mouse_position)
	elif selected_item != null:
		_update_hover_preview(mouse_position, selected_item)
