class_name RoomEditLog
extends RefCounted

## PURPOSE:
## Debug logging for furniture edits. Prints one "[ROOM_EDIT]" line per
## select/place/move/rotate/delete with exact cells and world coordinates, so
## placement and alignment bugs can be diagnosed from the Output panel.
##
## RESPONSIBILITIES:
## - Format floor and wall locations as readable text.
## - Print the log line.
##
## DEPENDENCIES:
## - GridManager (coordinate conversion and wall constants), Item
##
## USED BY:
## - ItemPlacer

const DIRECTION_NAMES := ["NORTH", "EAST", "SOUTH", "WEST"]


static func log_edit(action: String, details: String) -> void:
	print("[ROOM_EDIT] %s | %s" % [action, details])


static func direction_name(direction: int) -> String:
	return DIRECTION_NAMES[posmod(direction, 4)]


## Cells, world centers, footprint and facing of a floor item at `origin`.
static func floor_location(grid_manager: GridManager, item: Item, origin: Vector2i) -> String:
	if item == null:
		return "unknown floor location"
	var footprint := item.get_rotated_footprint()
	var end_cell := origin + footprint - Vector2i.ONE
	var start_world := grid_manager.grid_to_worldcoords(origin)
	var end_world := grid_manager.grid_to_worldcoords(end_cell)
	var yaw := posmod((Item.SOUTH - item.direction) * 90, 360)
	return "cells=%s..%s | world_xz_centers=(%s,%s)..(%s,%s)m | footprint=%dx%d cells | direction=%s yaw=%ddeg" % [str(origin), str(end_cell), str(start_world.x), str(start_world.z), str(end_world.x), str(end_world.z), footprint.x, footprint.y, direction_name(item.direction), yaw]


## Wall, cells and world edges of a wall item at `origin` on wall `side`.
static func wall_location(item: Item, side: int, origin: Vector2i) -> String:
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
