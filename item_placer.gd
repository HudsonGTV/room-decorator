extends Camera3D
class_name ItemPlacer

# The object that contains the grid_manager script
@export var grid_manager: GridManager

# variables
var selected_item: Item						# furtniture player wants to purchase
var selected_cell = Vector2i(-1, -1)		# furniture place already placed and wants to modify
var placed_selection: Item
var dragging: bool = false
var dragged_item: Item
var drag_target_cell := Vector2i(-1, -1)
var drag_offset := Vector2i.ZERO
var preview_valid: bool = false
var input_enabled: bool = true
var selection_marker: MeshInstance3D		# green mark beneath selected furniture item
var preview_valid_material: StandardMaterial3D
var preview_invalid_material: StandardMaterial3D
signal state_changed
signal message_changed(message: String)
signal selection_changed(item: Item)
var dragged_wall_item: Item
var selected_wall_item: Item
var drag_wall_side := -1
var drag_wall_origin := Vector2i(-1, -1)
var drag_wall_offset := Vector2i.ZERO

# grid dimensions
var grid_half_size = grid_manager.GRID_SIZE * grid_manager.CELL_SIZE / 2.0

func _ready():
	# position camera
	look_at(Vector3.ZERO, Vector3.UP)

	#create_grid()
	if grid_manager == null:
		push_error("Assign Floor to Camera3D's Grid Manager field.")
		return
	create_selection_marker()

# CHOOSE SELECTED_ITEM FROM INVENTORY
func choose_item(item: Item) -> void:
	# ensure user can edit
	if not input_enabled:
		return
	
	# choose item --> ready to place!
	selected_item = item.duplicate() as Item
	clear_selection()
	selection_changed.emit(selected_item)
	_log_room_edit("SELECT_FOR_PLACEMENT", "item=%s placement=%s size=%s direction=%s" % [selected_item.name, selected_item.placement_type, str(selected_item.wall_footprint if selected_item.placement_type == "wall" else selected_item.footprint_blocks), _direction_name(selected_item.direction)])
	show_message("Move " + item.name + " to a wall to place it." if item.placement_type == "wall" else "Click the floor to place " + item.name)
	
# validation and coordination function to ensure grid, input, and mouse clicks/keystrokes are valid and invoke the righ fxns
# INPUT HANDLING: MOUSE CLICKS, KEY STROKES
func _unhandled_input(event: InputEvent) -> void:
	# ensure input is enabled and grid manager is active
	if not input_enabled or grid_manager == null:
		return
		
	# Handle mouse clicks
	if event is InputEventMouseButton:
		# Left click: select
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				handle_left_click(event.position, event.shift_pressed)
			elif dragging:
				finish_drag()
		# Right click = remove
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if _wall_hit(event.position) != null: remove_wall_at(event.position)
			else: remove_cube(event.position)
	# Mouse movement updates either the live move preview or the selected item preview.
	elif event is InputEventMouseMotion:
		if dragging:
			drag_item(event.position)
		elif selected_item != null:
			if selected_item.placement_type == "wall": _update_wall_preview(event.position, selected_item)
			else: _update_preview_from_mouse(event.position, selected_item)
	# Handle keystrokes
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

# Handle dragging boolean when no mouse is clicked
func _process(_delta: float) -> void:
	if dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		finish_drag()

# HELPER FXN: get grid coords
func get_grid_location(mouse_position: Vector2):
	# get mouse, ray, plane, and hitbox coords
	var ray_origin = project_ray_origin(mouse_position)
	var ray_direction = project_ray_normal(mouse_position)
	var floor_plane = Plane(Vector3.UP, 0.0)
	var hit = floor_plane.intersects_ray(ray_origin, ray_direction)
	
	if hit == null:
		return null

	# get cell
	var cell = grid_manager.worldcoords_to_grid(hit)
	if not grid_manager.is_valid_cell(cell):
		return null
	
	return grid_manager.grid_to_worldcoords(cell)

func _wall_hit(mouse_position: Vector2):
	var ray_origin := project_ray_origin(mouse_position)
	var ray_direction := project_ray_normal(mouse_position)
	var candidates: Array = []
	var half_room := float(GridManager.GRID_SIZE * GridManager.CELL_SIZE) / 2.0
	var back_hit = Plane(Vector3.BACK, half_room).intersects_ray(ray_origin, ray_direction)
	if back_hit != null and back_hit.y >= 0.0 and back_hit.y <= GridManager.WALL_HEIGHT_CELLS * GridManager.WALL_CELL_SIZE and absf(back_hit.x) <= half_room:
		candidates.append({"distance": ray_origin.distance_to(back_hit), "side": GridManager.WALL_BACK, "horizontal": back_hit.x, "vertical": back_hit.y})
	var west_hit = Plane(Vector3.RIGHT, -half_room).intersects_ray(ray_origin, ray_direction)
	if west_hit != null and west_hit.y >= 0.0 and west_hit.y <= GridManager.WALL_HEIGHT_CELLS * GridManager.WALL_CELL_SIZE and absf(west_hit.z) <= half_room:
		candidates.append({"distance": ray_origin.distance_to(west_hit), "side": GridManager.WALL_WEST, "horizontal": -west_hit.z, "vertical": west_hit.y})
	if candidates.is_empty(): return null
	candidates.sort_custom(func(a, b): return a.distance < b.distance)
	var hit: Dictionary = candidates[0]
	return {"side": hit.side, "origin": Vector2i(floori(hit.horizontal / GridManager.WALL_CELL_SIZE + GridManager.WALL_GRID_WIDTH / 2.0), floori(hit.vertical / GridManager.WALL_CELL_SIZE))}

func _wall_snap_origin(raw_origin: Vector2i, item: Item) -> Vector2i:
	return Vector2i(
		clampi(raw_origin.x, 0, GridManager.WALL_GRID_WIDTH - item.wall_footprint.x),
		clampi(raw_origin.y, 0, GridManager.WALL_HEIGHT_CELLS - item.wall_footprint.y)
	)

func _update_wall_preview(mouse_position: Vector2, item: Item, origin_override: Vector2i = Vector2i(-1, -1)) -> void:
	var hit = _wall_hit(mouse_position)
	if hit == null:
		selection_marker.hide()
		return
	var origin := _wall_snap_origin(hit.origin, item) if origin_override.x < 0 else origin_override
	preview_valid = grid_manager.can_place_wall_item(hit.side, origin, item, item if item.wall_side >= 0 else null)
	selection_marker.material_override = preview_valid_material if preview_valid else preview_invalid_material
	var size := Vector2(item.wall_footprint) * GridManager.WALL_CELL_SIZE
	var along := (origin.x + item.wall_footprint.x * 0.5 - GridManager.WALL_GRID_WIDTH / 2.0) * GridManager.WALL_CELL_SIZE
	var height := (origin.y + item.wall_footprint.y * 0.5) * GridManager.WALL_CELL_SIZE
	var box := selection_marker.mesh as BoxMesh
	if hit.side == GridManager.WALL_BACK:
		box.size = Vector3(size.x - 0.08, size.y - 0.08, 0.03)
		selection_marker.position = Vector3(along, height, GridManager.GRID_SIZE * GridManager.CELL_SIZE / 2.0 - 0.01)
	else:
		box.size = Vector3(0.03, size.y - 0.08, size.x - 0.08)
		selection_marker.position = Vector3(-GridManager.GRID_SIZE * GridManager.CELL_SIZE / 2.0 + 0.01, height, -along)
	selection_marker.show()

func place_wall_item(side: int, origin: Vector2i, item: Item) -> void:
	if PlayerProperties.get_quantity(item.id) <= 0:
		show_message("Purchase this furniture first!")
		return
	var placed := item.duplicate() as Item
	if not grid_manager.set_wall_item(side, origin, placed):
		_log_room_edit("PLACE_WALL_FAILED", "item=%s | requested %s" % [placed.name, _wall_location_description(placed, side, origin)])
		show_message("That wall position is occupied or outside the wall.")
		return
	if not PlayerProperties.DEBUG_SWITCH: PlayerProperties.inventory[item.id] -= 1
	selected_item = null
	selected_wall_item = placed
	selection_changed.emit(placed)
	state_changed.emit()
	AudioManager.play_ui_button_sfx()
	_log_room_edit("PLACE_WALL", "item=%s | %s" % [placed.name, _wall_location_description(placed, side, origin)])
	show_message("Placed: " + placed.name)

func remove_wall_at(mouse_position: Vector2) -> void:
	var hit = _wall_hit(mouse_position)
	if hit == null: return
	var removed := grid_manager.get_wall_item(hit.side, hit.origin)
	if removed == null: return
	var removed_location := _wall_location_description(removed, hit.side, removed.wall_origin)
	grid_manager.unset_wall_item(removed)
	selected_wall_item = null
	if not PlayerProperties.DEBUG_SWITCH: PlayerProperties.inventory[removed.id] = PlayerProperties.inventory.get(removed.id, 0) + 1
	selection_changed.emit(null)
	state_changed.emit()
	_log_room_edit("DELETE_WALL", "item=%s | %s" % [removed.name, removed_location])
	show_message("Removed: " + removed.name)

# INPUT HANDLING: LEFT CLICK
# Flow: is cell occupied?
# yes: select existing furniture and drag, rotate, or delete
# no: place inventory item if selected, display model, deduct money
func handle_left_click(mouse_position: Vector2, select_rug: bool = false) -> void:
	var wall_hit = _wall_hit(mouse_position)
	if wall_hit != null:
		var wall_item := grid_manager.get_wall_item(wall_hit.side, wall_hit.origin)
		if wall_item != null:
			selected_item = null
			selected_wall_item = wall_item
			dragged_wall_item = wall_item
			dragged_item = wall_item
			drag_wall_side = wall_item.wall_side
			drag_wall_origin = wall_item.wall_origin
			drag_wall_offset = wall_hit.origin - wall_item.wall_origin
			dragging = true
			selection_changed.emit(wall_item)
			_log_room_edit("SELECT_WALL", "item=%s | %s" % [wall_item.name, _wall_location_description(wall_item, wall_item.wall_side, wall_item.wall_origin)])
			show_message("Selected: " + wall_item.name)
			return
		if selected_item != null and selected_item.placement_type == "wall":
			place_wall_item(wall_hit.side, _wall_snap_origin(wall_hit.origin, selected_item), selected_item)
			return
	if selected_item != null and selected_item.placement_type == "wall":
		return
	# get location of mouse click
	var location = get_grid_location(mouse_position)

	# handle out of bounds clicks
	if location == null:
		clear_selection()
		selection_changed.emit(null)
		return

	# select obj on cell if clicked
	var existing_item = grid_manager.get_cell(location, select_rug and selected_item == null)
	if selected_item != null and Item.can_place_on_table(selected_item.name):
		place_cube(mouse_position, selected_item)
		return
	if existing_item != null:
		selected_item = null
		selected_wall_item = null
		placed_selection = existing_item
		selection_changed.emit(existing_item)
		var clicked_cell := grid_manager.worldcoords_to_grid(location)
		selected_cell = existing_item.grid_origin
		dragged_item = existing_item
		drag_offset = clicked_cell - selected_cell
		drag_target_cell = selected_cell
		dragging = true
		_show_footprint_preview(drag_target_cell, dragged_item, dragged_item)
		_log_room_edit("SELECT_FLOOR", "item=%s | %s" % [existing_item.name, _floor_location_description(existing_item, existing_item.grid_origin)])
		show_message("Selected: " + existing_item.name)
	elif selected_item != null:
		place_cube(mouse_position, selected_item)
	else:
		clear_selection()
		selection_changed.emit(null)

# PLACE FURNITURE AND CALCULATE BUDGET
func place_cube(mouse_position: Vector2, item: Item) -> void:
	if not input_enabled or grid_manager == null:
		return
		
	var grid_location = get_grid_location(mouse_position)
	if grid_location == null:
		return
	
	if PlayerProperties.get_quantity(item.id) <= 0:
		show_message("Purchase this furniture first!")
		return
		
	# ensure cell is available
	var placed_item = item.duplicate() as Item
	var requested_origin := grid_manager.worldcoords_to_grid(grid_location)
	if not grid_manager.set_cell(grid_location, placed_item):
		_log_room_edit("PLACE_FLOOR_FAILED", "item=%s | requested %s" % [placed_item.name, _floor_location_description(placed_item, requested_origin)])
		show_message("That cell is occupied.")
		return
	
	_log_room_edit("PLACE_FLOOR", "item=%s | %s" % [placed_item.name, _floor_location_description(placed_item, placed_item.grid_origin)])
	
	# Executes this if debug mode is off
	if not PlayerProperties.DEBUG_SWITCH:
		# decrease number of specific item in player's inventory after placement
		PlayerProperties.inventory[item.id] -= 1
	
	# deselect item after placement
	selected_cell = placed_item.grid_origin
	selected_item = null
	
	# update selection state
	update_selection_marker()
	state_changed.emit()
	AudioManager.play_ui_button_sfx()
	
	show_message("Placed: " + placed_item.name + (". Shift-click the carpet to select it under furniture." if grid_manager._is_rug(placed_item) else ""))

# DRAG STATE
func drag_item(mouse_position: Vector2) -> void:
	if dragged_wall_item != null:
		var wall_hit = _wall_hit(mouse_position)
		if wall_hit == null:
			selection_marker.hide()
			return
		drag_wall_side = wall_hit.side
		drag_wall_origin = _wall_snap_origin(wall_hit.origin - drag_wall_offset, dragged_wall_item)
		_update_wall_preview(mouse_position, dragged_wall_item, drag_wall_origin)
		return
	var location = get_grid_location(mouse_position)
	if location == null:
		selection_marker.hide()
		drag_target_cell = Vector2i(-1, -1)
		return
	drag_target_cell = grid_manager.worldcoords_to_grid(location) - drag_offset
	_show_footprint_preview(drag_target_cell, dragged_item, dragged_item)

func finish_drag() -> void:
	if not dragging:
		return
	dragging = false
	if dragged_wall_item != null:
		var moving_wall := dragged_wall_item
		var old_wall_location := _wall_location_description(moving_wall, moving_wall.wall_side, moving_wall.wall_origin)
		if grid_manager.move_wall_item(dragged_wall_item, drag_wall_side, drag_wall_origin):
			_log_room_edit("MOVE_WALL", "item=%s | from {%s} | to {%s}" % [moving_wall.name, old_wall_location, _wall_location_description(moving_wall, moving_wall.wall_side, moving_wall.wall_origin)])
			show_message("Moved: " + dragged_wall_item.name)
		else:
			_log_room_edit("MOVE_WALL_FAILED", "item=%s | from {%s} | requested side=%d cell=%s" % [moving_wall.name, old_wall_location, drag_wall_side, str(drag_wall_origin)])
			show_message("That wall position is occupied or outside the wall.")
		dragged_wall_item = null
		dragged_item = null
		update_selection_marker()
		return
	if dragged_item != null and grid_manager.is_valid_cell(drag_target_cell):
		var moving_item := dragged_item
		var old_floor_location := _floor_location_description(moving_item, moving_item.grid_origin)
		if grid_manager.move_item(selected_cell, drag_target_cell, dragged_item):
			selected_cell = drag_target_cell
			_log_room_edit("MOVE_FLOOR", "item=%s | from {%s} | to {%s}" % [moving_item.name, old_floor_location, _floor_location_description(moving_item, moving_item.grid_origin)])
			show_message("Moved: " + moving_item.name)
		else:
			_log_room_edit("MOVE_FLOOR_FAILED", "item=%s | from {%s} | requested origin=%s" % [moving_item.name, old_floor_location, str(drag_target_cell)])
			show_message("That footprint is occupied or outside the room.")
	dragged_item = null
	update_selection_marker()

# ROTATE STATE
func rotate_selected() -> void:
	if not input_enabled or grid_manager == null:
		return
	if dragged_wall_item != null: return
	if selected_wall_item != null: return
	if selected_item != null and selected_item.placement_type == "wall": return
	if grid_manager.is_valid_cell(selected_cell) and grid_manager.grid[selected_cell.x][selected_cell.y] != null and grid_manager.grid[selected_cell.x][selected_cell.y].placement_type == "wall": return
	if selected_item != null:
		var old_direction: int = selected_item.direction
		selected_item.direction = (selected_item.direction + 1) % 4
		_update_preview_from_mouse(get_viewport().get_mouse_position(), selected_item)
		var preview_location = get_grid_location(get_viewport().get_mouse_position())
		var location_text := "cursor outside floor"
		if preview_location != null:
			location_text = _floor_location_description(selected_item, grid_manager.worldcoords_to_grid(preview_location))
		_log_room_edit("ROTATE_PREVIEW", "item=%s | direction=%s→%s | %s" % [selected_item.name, _direction_name(old_direction), _direction_name(selected_item.direction), location_text])
		AudioManager.play_rotate_sfx()
		show_message("Furniture rotated.")
		return
	var rotating_item: Item
	if placed_selection != null:
		rotating_item = placed_selection
	elif grid_manager.is_valid_cell(selected_cell):
		rotating_item = grid_manager.grid[selected_cell.x][selected_cell.y]
	var old_floor_location := _floor_location_description(rotating_item, rotating_item.grid_origin) if rotating_item != null else "unknown position"
	var old_direction: int = rotating_item.direction if rotating_item != null else Item.SOUTH
	if grid_manager.rotate_item(selected_cell, rotating_item):
		if rotating_item != null:
			selected_cell = rotating_item.grid_origin
		if dragging and dragged_item != null:
			selected_cell = dragged_item.grid_origin
			drag_target_cell = selected_cell
			drag_offset = Vector2i.ZERO
			_show_footprint_preview(drag_target_cell, dragged_item, dragged_item)
		else:
			update_selection_marker()
		_log_room_edit("ROTATE_FLOOR", "item=%s | from {%s; direction=%s} | to {%s; direction=%s}" % [rotating_item.name, old_floor_location, _direction_name(old_direction), _floor_location_description(rotating_item, rotating_item.grid_origin), _direction_name(rotating_item.direction)])
		AudioManager.play_rotate_sfx()
		show_message("Furniture rotated.")
	else:
		if rotating_item != null:
			_log_room_edit("ROTATE_FLOOR_FAILED", "item=%s | current {%s}" % [rotating_item.name, old_floor_location])
		show_message("Select furniture first.")

func remove_cube(mouse_position: Vector2) -> void:
	if not input_enabled or grid_manager == null:
		return
	var grid_location = get_grid_location(mouse_position)
	if grid_location != null:
		remove_at(grid_location)


func remove_at(location: Vector3, selected_placed_item: Item = null) -> bool:
	var cell := grid_manager.worldcoords_to_grid(location)
	var removed_anchor := grid_manager.get_anchor_cell(cell)
	var item_before_delete: Item = selected_placed_item
	if item_before_delete == null:
		item_before_delete = grid_manager.grid[removed_anchor.x][removed_anchor.y] if grid_manager.is_valid_cell(removed_anchor) else null
	var removed_location := _floor_location_description(item_before_delete, item_before_delete.grid_origin) if item_before_delete != null else "unknown position"
	var removed = grid_manager.unset_cell(location, selected_placed_item)
	if removed == null:
		return false
	# increase item quantity (add item back to player's inventory) 
	# after removal
	if not PlayerProperties.DEBUG_SWITCH:
		var quantity = PlayerProperties.inventory.get(removed.id, 0)
		PlayerProperties.inventory[removed.id] = quantity + 1
		
	if removed_anchor == selected_cell or removed == placed_selection:
		clear_selection()
		
	state_changed.emit()
	_log_room_edit("DELETE_FLOOR", "item=%s | %s" % [removed.name, removed_location])
	show_message("Removed: " + removed.name)
	return true


func delete_selected() -> void:
	if not input_enabled or grid_manager == null:
		return
	if dragged_wall_item != null or selected_wall_item != null:
		var wall_item := dragged_wall_item if dragged_wall_item != null else selected_wall_item
		var wall_location := _wall_location_description(wall_item, wall_item.wall_side, wall_item.wall_origin)
		grid_manager.unset_wall_item(wall_item)
		if not PlayerProperties.DEBUG_SWITCH: PlayerProperties.inventory[wall_item.id] = PlayerProperties.inventory.get(wall_item.id, 0) + 1
		dragged_wall_item = null
		selected_wall_item = null
		clear_selection()
		state_changed.emit()
		selection_changed.emit(null)
		AudioManager.play_trash_sfx()
		_log_room_edit("DELETE_WALL", "item=%s | %s" % [wall_item.name, wall_location])
		return
	if not grid_manager.is_valid_cell(selected_cell):
		show_message("Select furniture first.")
		return
	if remove_at(grid_manager.grid_to_worldcoords(selected_cell), placed_selection):
		AudioManager.play_trash_sfx()

# create green square under selected cell
func create_selection_marker() -> void:
	# instantiate
	selection_marker = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = Vector3(GridManager.CELL_SIZE * 0.94, 0.025, GridManager.CELL_SIZE * 0.94)
	selection_marker.mesh = mesh
	preview_valid_material = _make_preview_material(Color("#59B978"))
	preview_invalid_material = _make_preview_material(Color("#E45B64"))
	selection_marker.material_override = preview_valid_material
	selection_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	selection_marker.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	
	# Add green square as child to cell
	grid_manager.add_child(selection_marker)
	selection_marker.hide()
	

func update_selection_marker() -> void:
	if not is_instance_valid(selection_marker):
		return
	if not grid_manager.is_valid_cell(selected_cell):
		selection_marker.hide()
		return
	var item: Item = placed_selection
	if item == null: item = grid_manager.grid[selected_cell.x][selected_cell.y]
	if item == null:
		selection_marker.hide()
		return
	_show_footprint_preview(selected_cell, item, item)

func _update_preview_from_mouse(mouse_position: Vector2, item: Item) -> void:
	var location = get_grid_location(mouse_position)
	if location == null:
		selection_marker.hide()
		return
	_show_footprint_preview(grid_manager.worldcoords_to_grid(location), item)

func _show_footprint_preview(origin: Vector2i, item: Item, ignore_item: Item = null) -> void:
	if item == null or not is_instance_valid(selection_marker):
		return
	var footprint := item.get_rotated_footprint()
	var box := selection_marker.mesh as BoxMesh
	box.size = Vector3(
		maxf(0.08, footprint.x * GridManager.CELL_SIZE - 0.06),
		0.025,
		maxf(0.08, footprint.y * GridManager.CELL_SIZE - 0.06)
	)
	preview_valid = grid_manager.can_place_item_at(origin, item, ignore_item)
	selection_marker.material_override = preview_valid_material if preview_valid else preview_invalid_material
	selection_marker.position = grid_manager.get_footprint_center(origin, item)
	selection_marker.position.y = 0.015
	selection_marker.show()

func _make_preview_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, 0.32)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	return material


func clear_selection() -> void:
	selected_cell = Vector2i(-1, -1)
	dragging = false
	dragged_item = null
	dragged_wall_item = null
	selected_wall_item = null
	placed_selection = null
	if is_instance_valid(selection_marker):
		selection_marker.hide()

func reset_room() -> void:
	if grid_manager == null:
		return
	selected_item = null
	clear_selection()
	PlayerProperties.reset_balance()
	var restored_level_defaults := false
	var scene := get_tree().current_scene
	if not PlayerProperties.free_build_mode and scene != null and scene.has_method("reset_room_to_default"):
		scene.reset_room_to_default()
		restored_level_defaults = true
	else:
		grid_manager.reset_grid()
	state_changed.emit()
	_log_room_edit("RESET_ROOM", "restored level default furniture" if restored_level_defaults else "cleared floor grid and wall placements")
	show_message("Room restored to defaults!" if restored_level_defaults else "Room reset!")

func _direction_name(direction: int) -> String:
	return ["NORTH", "EAST", "SOUTH", "WEST"][posmod(direction, 4)]

func _floor_location_description(item: Item, origin: Vector2i) -> String:
	if item == null:
		return "unknown floor location"
	var footprint := item.get_rotated_footprint()
	var end_cell := origin + footprint - Vector2i.ONE
	var start_world := grid_manager.grid_to_worldcoords(origin)
	var end_world := grid_manager.grid_to_worldcoords(end_cell)
	var yaw := posmod((Item.SOUTH - item.direction) * 90, 360)
	return "cells=%s..%s | world_xz_centers=(%s,%s)..(%s,%s)m | footprint=%dx%d cells | direction=%s yaw=%ddeg" % [str(origin), str(end_cell), str(start_world.x), str(start_world.z), str(end_world.x), str(end_world.z), footprint.x, footprint.y, _direction_name(item.direction), yaw]

func _wall_location_description(item: Item, side: int, origin: Vector2i) -> String:
	if item == null:
		return "unknown wall location"
	var end_cell := origin + item.wall_footprint - Vector2i.ONE
	var side_name := "back(z=+8)" if side == GridManager.WALL_BACK else "west(x=-8)"
	var cell_size := GridManager.WALL_CELL_SIZE
	var horizontal_start := (float(origin.x) - GridManager.WALL_GRID_WIDTH * 0.5) * cell_size
	var horizontal_end := (float(origin.x + item.wall_footprint.x) - GridManager.WALL_GRID_WIDTH * 0.5) * cell_size
	var height_start := float(origin.y) * cell_size
	var height_end := float(origin.y + item.wall_footprint.y) * cell_size
	if side == GridManager.WALL_BACK:
		return "wall=%s | cells=%s..%s (horizontal,height) | world_x_edges=%s..%sm | height_edges=%s..%sm | footprint=%dx%d cells" % [side_name, str(origin), str(end_cell), str(horizontal_start), str(horizontal_end), str(height_start), str(height_end), item.wall_footprint.x, item.wall_footprint.y]
	var world_z_start := -horizontal_start
	var world_z_end := -horizontal_end
	return "wall=%s | cells=%s..%s (horizontal,height) | world_z_edges=%s..%sm | height_edges=%s..%sm | footprint=%dx%d cells" % [side_name, str(origin), str(end_cell), str(world_z_start), str(world_z_end), str(height_start), str(height_end), item.wall_footprint.x, item.wall_footprint.y]

func _log_room_edit(action: String, details: String) -> void:
	print("[ROOM_EDIT] %s | %s" % [action, details])

func show_message(message: String) -> void:
	print(message)
	message_changed.emit(message)
