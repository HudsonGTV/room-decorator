class_name GridManager
extends MeshInstance3D

## PURPOSE:
## The room's placement model. Owns which Item is in which floor cell and wall
## cell, places/moves/rotates/removes items, and keeps their 3D nodes in sync.
## Attached to the Floor mesh of the dorm room.
##
## RESPONSIBILITIES:
## - Floor grid (GRID_SIZE x GRID_SIZE cells of CELL_SIZE meters) with three
##   layers: furniture (`grid`), rugs underneath (`rug_underlay`), and small
##   decor sitting on tables (`tabletop_items`).
## - Wall grids for the two visible walls (WALL_BACK, WALL_WEST), in finer
##   WALL_CELL_SIZE cells.
## - Placement rules (in bounds, not overlapping, rugs under furniture,
##   tabletop decor only on tables).
## - Positioning the nodes built by FurnitureRenderer.
## - Wallpaper, through WallPainter.
## - Emitting `grid_changed` after every edit so objectives re-check.
##
## COORDINATES:
## Cell (0, 0) is the corner at world (-8, *, +8). Cell x grows with world +X;
## cell y grows with world -Z. Every cell under a multi-cell item points at the
## same Item; Item.grid_origin is its lowest-x, lowest-y cell.
##
## DEPENDENCIES:
## - Item, FurnitureSpecs, FurnitureRenderer, WallPainter, RoomLighting (via
##   the renderer)
##
## USED BY:
## - ItemPlacer (player edits), RoomController (level defaults), RoomSave,
##   ObjectiveManager, BuildMenu (wallpaper), PlacementPreview

## Emitted after any change to what is placed in the room. Carries `grid`.
## ObjectiveManager listens to re-check level objectives.
signal grid_changed(grid: Array)

# --- Floor grid ---
## The floor is 16 m square, so 2 m cells give an 8 x 8 grid that lines up
## with the real dimensions of the imported furniture models.
const GRID_SIZE := 8
const CELL_SIZE := 2.0
## Height of a table's top before its real model height is known.
const DEFAULT_TABLETOP_HEIGHT := 0.8

# --- Wall grids ---
const WALL_CELL_SIZE := 0.5
const WALL_GRID_WIDTH := int(GRID_SIZE * CELL_SIZE / WALL_CELL_SIZE)
const WALL_HEIGHT_CELLS := 15	# The visible wall is approximately 7.6 m tall.
const WALL_BACK := 0	# z = +room edge; horizontal axis is world X
const WALL_WEST := 1	# x = -room edge; horizontal axis is world Z
const WALL_BACK_YAW := 90.0	# Back wall: turn 90 degrees left from the model's base orientation.
const WALL_WEST_YAW := 360.0

## Wall meshes that wallpaper paints (both visible walls and their bases).
@export var wall_meshes: Array[MeshInstance3D] = []
## Mesh whose material color is shown as the "Original walls" swatch.
@export var wall_color_reference: MeshInstance3D

# Floor layers, each GRID_SIZE x GRID_SIZE, indexed [x][y].
var grid: Array = []				# furniture Item per cell
var rug_underlay: Array = []		# rug Item per cell (under furniture)
var tabletop_items: Array = []		# decor Item sitting on a table, at its own cell
var tabletop_heights: Array = []	# height of the table surface per cell
# Rendered nodes, stored at the item's origin cell only.
var cubes: Array = []				# furniture nodes
var rug_objects: Array = []
var tabletop_objects: Array = []

# Wall layers, indexed [side][along][height].
var wall_grid: Array = []
var wall_objects: Array = []

var _wall_painter: WallPainter
var _cube_mesh: BoxMesh				# shared by every fallback cube


func _ready() -> void:
	_cube_mesh = BoxMesh.new()
	_cube_mesh.size = Vector3.ONE * 0.8
	_wall_painter = WallPainter.new(wall_meshes, wall_color_reference)
	initialize_grid()


## Clears the room and tells listeners.
func reset_grid() -> void:
	initialize_grid()
	grid_changed.emit(grid)


## Empties every layer and frees every placed node. Also restores the original
## walls: wallpaper is part of the room, and Reset Room refunds purchases, so
## the color must not outlive them.
func initialize_grid() -> void:
	reset_wall_color()
	for side in wall_objects:
		for row in side:
			for object in row:
				if is_instance_valid(object): object.queue_free()
	wall_grid.clear()
	wall_objects.clear()
	for side in range(2):
		wall_grid.append(_make_layer(WALL_GRID_WIDTH, WALL_HEIGHT_CELLS, null))
		wall_objects.append(_make_layer(WALL_GRID_WIDTH, WALL_HEIGHT_CELLS, null))
	for layer in [cubes, tabletop_objects, rug_objects]:
		for row in layer:
			for object in row:
				if is_instance_valid(object): object.queue_free()
	grid = _make_layer(GRID_SIZE, GRID_SIZE, null)
	cubes = _make_layer(GRID_SIZE, GRID_SIZE, null)
	rug_underlay = _make_layer(GRID_SIZE, GRID_SIZE, null)
	rug_objects = _make_layer(GRID_SIZE, GRID_SIZE, null)
	tabletop_items = _make_layer(GRID_SIZE, GRID_SIZE, null)
	tabletop_objects = _make_layer(GRID_SIZE, GRID_SIZE, null)
	tabletop_heights = _make_layer(GRID_SIZE, GRID_SIZE, DEFAULT_TABLETOP_HEIGHT)


func _make_layer(width: int, height: int, value: Variant) -> Array:
	var layer: Array = []
	for x in range(width):
		var row: Array = []
		row.resize(height)
		row.fill(value)
		layer.append(row)
	return layer


# ---------------------------------------------------------------------------
# Wallpaper (delegates to WallPainter)
# ---------------------------------------------------------------------------

## Paint every wall with a solid color.
func set_wall_color(color: Color) -> void:
	_wall_painter.paint(color)


## Put the walls back to their original look.
func reset_wall_color() -> void:
	_wall_painter.reset()


func get_default_wall_color() -> Color:
	return _wall_painter.default_color


## Hex string of the current wallpaper, or "" while the original walls show.
## Used by the save file and by the build menu to highlight the applied swatch.
func get_wall_color_html() -> String:
	return _wall_painter.get_color_html()


# ---------------------------------------------------------------------------
# Coordinates
# ---------------------------------------------------------------------------

func is_valid_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_SIZE and cell.y >= 0 and cell.y < GRID_SIZE


func worldcoords_to_grid(world_coords: Vector3) -> Vector2i:
	var offset := GRID_SIZE / 2.0
	return Vector2i(
		floori(world_coords.x / CELL_SIZE + offset),
		floori(-world_coords.z / CELL_SIZE + offset)
	)


## Center of `cell` at floor level (y = 0, since models sit on their base).
func grid_to_worldcoords(cell: Vector2i) -> Vector3:
	var offset := GRID_SIZE / 2.0
	return Vector3(
		(cell.x + 0.5 - offset) * CELL_SIZE, 0.0,
		-(cell.y + 0.5 - offset) * CELL_SIZE
	)


## World-space center of `item`'s rotated footprint if its origin were `origin`.
func get_footprint_center(origin: Vector2i, item: Item) -> Vector3:
	var footprint := item.get_rotated_footprint()
	var center_cell := Vector2(origin) + (Vector2(footprint) - Vector2.ONE) * 0.5
	var offset := GRID_SIZE / 2.0
	return Vector3(
		(center_cell.x + 0.5 - offset) * CELL_SIZE,
		0.0,
		-(center_cell.y + 0.5 - offset) * CELL_SIZE
	)


# ---------------------------------------------------------------------------
# Item classification
# ---------------------------------------------------------------------------

## Rugs go in the underlay layer, so furniture can stand on them.
static func is_rug(item: Item) -> bool:
	if item == null:
		return false
	return item.item_type.to_lower() == "carpet" or item.name.to_lower().contains("carpet") or item.name.to_lower().contains("rug")


## Tables accept tabletop decor (see FurnitureSpecs.TABLETOP_ASSETS).
static func is_table(item: Item) -> bool:
	return item != null and item.item_type.to_lower() == "table"


# ---------------------------------------------------------------------------
# Floor placement
# ---------------------------------------------------------------------------

## Places `item` with its origin at the cell under `world_pos`. Tabletop decor
## dropped on a table goes on top of it. Returns false if it doesn't fit.
func set_cell(world_pos: Vector3, item: Item) -> bool:
	var origin := worldcoords_to_grid(world_pos)
	if item == null or not can_place_item_at(origin, item):
		return false
	if item.placement_type == "wall": return false
	item.on_tabletop = FurnitureSpecs.can_place_on_table(item.name) and is_table(grid[origin.x][origin.y])
	item.grid_origin = origin
	_write_footprint(origin, item)
	_render_item(item)
	grid_changed.emit(grid)
	return true


## Whether `item` fits with its origin at `origin`. `ignore_item` is treated as
## absent (used when moving or rotating an item onto cells it already covers).
func can_place_item_at(origin: Vector2i, item: Item, ignore_item: Item = null) -> bool:
	if item == null:
		return false
	var footprint := item.get_rotated_footprint()
	for x in range(footprint.x):
		for z in range(footprint.y):
			var cell := origin + Vector2i(x, z)
			if not is_valid_cell(cell):
				return false
			var occupant: Item = grid[cell.x][cell.y]
			if is_rug(item):
				if rug_underlay[cell.x][cell.y] != null and rug_underlay[cell.x][cell.y] != ignore_item:
					return false
				continue
			if FurnitureSpecs.can_place_on_table(item.name) and occupant != null and is_table(occupant):
				if tabletop_items[cell.x][cell.y] != null and tabletop_items[cell.x][cell.y] != ignore_item:
					return false
				continue
			if occupant != null and occupant != ignore_item:
				return false
	return true


## The item at the cell under `world_pos`: tabletop decor first, then
## furniture, then the rug. `select_rug` picks the rug even under furniture.
func get_cell(world_pos: Vector3, select_rug: bool = false) -> Item:
	var cell := worldcoords_to_grid(world_pos)
	if not is_valid_cell(cell):
		return null
	if select_rug and rug_underlay[cell.x][cell.y] != null: return rug_underlay[cell.x][cell.y]
	return _top_item_at(cell)


## Origin cell of whatever is on `cell`, or (-1, -1).
func get_anchor_cell(cell: Vector2i) -> Vector2i:
	if not is_valid_cell(cell):
		return Vector2i(-1, -1)
	var item := _top_item_at(cell)
	return item.grid_origin if item != null else Vector2i(-1, -1)


## Removes `selected_item` (or the top item at `world_pos`) and returns it.
func unset_cell(world_pos: Vector3, selected_item: Item = null) -> Item:
	var cell := worldcoords_to_grid(world_pos)
	if not is_valid_cell(cell):
		return null
	var removed: Item = selected_item if selected_item != null else _top_item_at(cell)
	if removed == null:
		return null
	_remove_rendered_item(removed)
	_clear_item_cells(removed)
	removed.grid_origin = Vector2i(-1, -1)
	grid_changed.emit(grid)
	return removed


## Moves an item so its origin is `to_origin`. Rugs, tabletop decor and
## regular furniture each move within their own layer; decor can hop between
## a table top and the floor. Returns false if the target doesn't fit.
func move_item(from_cell: Vector2i, to_origin: Vector2i, selected_item: Item = null) -> bool:
	if not is_valid_cell(from_cell) or not is_valid_cell(to_origin):
		return false
	var item: Item = selected_item if selected_item != null else _top_item_at(from_cell)
	if item == null:
		return false
	if is_rug(item):
		return _move_rug(item, to_origin)
	var move_to_tabletop := FurnitureSpecs.can_place_on_table(item.name) and is_table(grid[to_origin.x][to_origin.y])
	if item.on_tabletop or move_to_tabletop:
		return _move_tabletop_capable(item, to_origin, move_to_tabletop)

	var old_origin := item.grid_origin
	if old_origin == to_origin:
		return true
	if not can_place_item_at(to_origin, item, item):
		return false
	var object: Node3D = cubes[old_origin.x][old_origin.y]
	_clear_item_cells(item)
	item.grid_origin = to_origin
	_write_footprint(to_origin, item)
	if is_instance_valid(object):
		object.position = get_footprint_center(to_origin, item)
		cubes[to_origin.x][to_origin.y] = object
	grid_changed.emit(grid)
	return true


## Rotates an item 90 degrees clockwise (seen from above) around its center.
## A footprint that changes shape is re-centered, trying the other rounding
## if the first choice is blocked. Returns false if neither fits.
func rotate_item(cell: Vector2i, selected_item: Item = null) -> bool:
	if not is_valid_cell(cell):
		return false
	var item: Item = selected_item if selected_item != null else _top_item_at(cell)
	if item == null:
		return false
	var old_origin := item.grid_origin
	var old_footprint := item.get_rotated_footprint()
	var old_center := Vector2(old_origin) + (Vector2(old_footprint) - Vector2.ONE) * 0.5
	var old_direction: int = item.direction
	item.direction = (item.direction + 1) % 4
	var new_footprint := item.get_rotated_footprint()
	var raw_origin := old_center - (Vector2(new_footprint) - Vector2.ONE) * 0.5
	# Alternate the rounding direction with each turn so four rotations bring
	# an odd-sized footprint back to where it started.
	var use_floor: bool = (item.direction % 2 == 1)
	var new_origin := Vector2i(
		floori(raw_origin.x) if use_floor else ceili(raw_origin.x),
		floori(raw_origin.y) if use_floor else ceili(raw_origin.y)
	)
	if not can_place_item_at(new_origin, item, item):
		var alt_origin := Vector2i(
			ceili(raw_origin.x) if use_floor else floori(raw_origin.x),
			ceili(raw_origin.y) if use_floor else floori(raw_origin.y)
		)
		if alt_origin != new_origin and can_place_item_at(alt_origin, item, item):
			new_origin = alt_origin
		else:
			item.direction = old_direction
			return false
	var object: Node3D
	if is_rug(item):
		object = rug_objects[old_origin.x][old_origin.y]
		rug_objects[old_origin.x][old_origin.y] = null
	elif item.on_tabletop:
		object = tabletop_objects[old_origin.x][old_origin.y]
		tabletop_objects[old_origin.x][old_origin.y] = null
	else:
		object = cubes[old_origin.x][old_origin.y]
	_clear_item_cells(item)
	item.grid_origin = new_origin
	_write_footprint(new_origin, item)
	if is_instance_valid(object):
		object.rotation_degrees.y = _yaw_for(item)
		object.position = get_footprint_center(new_origin, item)
		object.position.y += item.floor_contact_offset
		if is_rug(item):
			rug_objects[new_origin.x][new_origin.y] = object
		elif item.on_tabletop:
			object.position.y += tabletop_heights[new_origin.x][new_origin.y]
			tabletop_objects[new_origin.x][new_origin.y] = object
		else:
			cubes[new_origin.x][new_origin.y] = object
	grid_changed.emit(grid)
	return true


# ---------------------------------------------------------------------------
# Wall placement
# ---------------------------------------------------------------------------

func is_valid_wall_origin(origin: Vector2i, item: Item) -> bool:
	if item == null: return false
	var size := item.wall_footprint
	return origin.x >= 0 and origin.y >= 0 and origin.x + size.x <= WALL_GRID_WIDTH and origin.y + size.y <= WALL_HEIGHT_CELLS


func can_place_wall_item(side: int, origin: Vector2i, item: Item, ignore_item: Item = null) -> bool:
	if side < 0 or side >= wall_grid.size() or item == null or item.placement_type != "wall" or not is_valid_wall_origin(origin, item): return false
	for x in range(item.wall_footprint.x):
		for y in range(item.wall_footprint.y):
			var occupant: Item = wall_grid[side][origin.x + x][origin.y + y]
			if occupant != null and occupant != ignore_item: return false
	return true


func set_wall_item(side: int, origin: Vector2i, item: Item) -> bool:
	if not can_place_wall_item(side, origin, item): return false
	item.wall_side = side
	item.wall_origin = origin
	_fill_wall_cells(item, item)
	_render_item(item)
	grid_changed.emit(grid)
	return true


func get_wall_item(side: int, cell: Vector2i) -> Item:
	if side < 0 or side >= wall_grid.size() or cell.x < 0 or cell.x >= WALL_GRID_WIDTH or cell.y < 0 or cell.y >= WALL_HEIGHT_CELLS: return null
	return wall_grid[side][cell.x][cell.y]


## Moves a wall item to another spot, possibly on the other wall. The node is
## rebuilt because the two walls face different directions.
func move_wall_item(item: Item, side: int, origin: Vector2i) -> bool:
	if item == null or item.placement_type != "wall" or not can_place_wall_item(side, origin, item, item): return false
	var old_object: Node3D = wall_objects[item.wall_side][item.wall_origin.x][item.wall_origin.y]
	_fill_wall_cells(item, null)
	item.wall_side = side
	item.wall_origin = origin
	_fill_wall_cells(item, item)
	if is_instance_valid(old_object): old_object.queue_free()
	_render_item(item)
	grid_changed.emit(grid)
	return true


func unset_wall_item(item: Item) -> Item:
	if item == null or item.placement_type != "wall": return null
	_remove_rendered_item(item)
	_fill_wall_cells(item, null)
	item.wall_side = -1
	item.wall_origin = Vector2i(-1, -1)
	grid_changed.emit(grid)
	return item


# ---------------------------------------------------------------------------
# Queries used by saving and objectives
# ---------------------------------------------------------------------------

## Every placed floor item once: rugs, then furniture, then tabletop decor.
func get_floor_items() -> Array[Item]:
	return _unique_items([rug_underlay, grid, tabletop_items])


## Every placed wall item once, back wall first.
func get_wall_items() -> Array[Item]:
	return _unique_items(wall_grid)


## A copy of `grid` with tabletop decor written over the table cells it sits
## on, so objective counts and distance checks can see decor on tables.
func get_objective_grid() -> Array:
	var objective_grid: Array = []
	for column in grid:
		objective_grid.append(column.duplicate())
	for x in range(tabletop_items.size()):
		for y in range(tabletop_items[x].size()):
			var tabletop_item = tabletop_items[x][y]
			if is_instance_of(tabletop_item, Item):
				objective_grid[x][y] = tabletop_item
	return objective_grid


## Connected from ObjectiveManager.request_update in the room scene.
func _on_objective_manager_request_update() -> void:
	grid_changed.emit(grid)


# ---------------------------------------------------------------------------
# Internals
# ---------------------------------------------------------------------------

func _unique_items(layers: Array) -> Array[Item]:
	var seen := {}
	var result: Array[Item] = []
	for layer in layers:
		for column in layer:
			for item in column:
				if item != null and not seen.has(item):
					seen[item] = true
					result.append(item)
	return result


## Topmost item at a cell: tabletop decor, then furniture, then the rug.
func _top_item_at(cell: Vector2i) -> Item:
	if tabletop_items[cell.x][cell.y] != null: return tabletop_items[cell.x][cell.y]
	if grid[cell.x][cell.y] != null: return grid[cell.x][cell.y]
	return rug_underlay[cell.x][cell.y]


func _fill_wall_cells(item: Item, value: Item) -> void:
	for x in range(item.wall_footprint.x):
		for y in range(item.wall_footprint.y):
			wall_grid[item.wall_side][item.wall_origin.x + x][item.wall_origin.y + y] = value


## Yaw in degrees for a floor item's direction (SOUTH = 0).
func _yaw_for(item: Item) -> float:
	return -(item.direction - Item.SOUTH) * 90.0


func _write_footprint(origin: Vector2i, item: Item) -> void:
	if is_rug(item):
		var rug_footprint := item.get_rotated_footprint()
		for x in range(rug_footprint.x):
			for z in range(rug_footprint.y): rug_underlay[origin.x + x][origin.y + z] = item
		return
	if item.on_tabletop:
		tabletop_items[origin.x][origin.y] = item
		return
	var footprint := item.get_rotated_footprint()
	for x in range(footprint.x):
		for z in range(footprint.y):
			var cell := Vector2i(origin.x + x, origin.y + z)
			var occupant: Item = grid[cell.x][cell.y]
			# Furniture placed over a rug keeps the rug underneath.
			if not is_rug(item) and is_rug(occupant):
				rug_underlay[cell.x][cell.y] = occupant
			grid[cell.x][cell.y] = item
	cubes[origin.x][origin.y] = null


## Removes `item` from the layer it lives in. Removing a table drops any decor
## on it to the floor in the same cell.
func _clear_item_cells(item: Item) -> void:
	if is_rug(item):
		for x in range(GRID_SIZE):
			for z in range(GRID_SIZE):
				if rug_underlay[x][z] == item: rug_underlay[x][z] = null
		return
	if item.on_tabletop:
		if is_valid_cell(item.grid_origin) and tabletop_items[item.grid_origin.x][item.grid_origin.y] == item:
			tabletop_items[item.grid_origin.x][item.grid_origin.y] = null
		return
	for x in range(GRID_SIZE):
		for z in range(GRID_SIZE):
			if grid[x][z] != item:
				continue
			var tabletop_item: Item = tabletop_items[x][z]
			if tabletop_item == null:
				grid[x][z] = null
				cubes[x][z] = null
				continue
			tabletop_items[x][z] = null
			tabletop_item.on_tabletop = false
			tabletop_item.grid_origin = Vector2i(x, z)
			grid[x][z] = tabletop_item
			var tabletop_object: Node3D = tabletop_objects[x][z]
			tabletop_objects[x][z] = null
			if is_instance_valid(tabletop_object):
				tabletop_object.position.y = tabletop_item.floor_contact_offset
				cubes[x][z] = tabletop_object


func _move_rug(item: Item, to_origin: Vector2i) -> bool:
	if not can_place_item_at(to_origin, item, item): return false
	var old_rug_origin := item.grid_origin
	var rug_object: Node3D = rug_objects[old_rug_origin.x][old_rug_origin.y]
	_clear_item_cells(item)
	rug_objects[old_rug_origin.x][old_rug_origin.y] = null
	item.grid_origin = to_origin
	_write_footprint(to_origin, item)
	if is_instance_valid(rug_object):
		rug_object.position = get_footprint_center(to_origin, item)
		rug_object.position.y += item.floor_contact_offset
		rug_objects[to_origin.x][to_origin.y] = rug_object
	grid_changed.emit(grid)
	return true


## Moves decor that is on a table, or is being dropped onto one.
func _move_tabletop_capable(item: Item, to_origin: Vector2i, move_to_tabletop: bool) -> bool:
	if not can_place_item_at(to_origin, item, item): return false
	var old_origin := item.grid_origin
	if old_origin == to_origin and item.on_tabletop == move_to_tabletop: return true
	var placed_object: Node3D = tabletop_objects[old_origin.x][old_origin.y] if item.on_tabletop else cubes[old_origin.x][old_origin.y]
	if item.on_tabletop:
		tabletop_items[old_origin.x][old_origin.y] = null
		tabletop_objects[old_origin.x][old_origin.y] = null
	else:
		grid[old_origin.x][old_origin.y] = null
		cubes[old_origin.x][old_origin.y] = null
	item.on_tabletop = move_to_tabletop
	item.grid_origin = to_origin
	if move_to_tabletop:
		tabletop_items[to_origin.x][to_origin.y] = item
		tabletop_objects[to_origin.x][to_origin.y] = placed_object
	else:
		grid[to_origin.x][to_origin.y] = item
		cubes[to_origin.x][to_origin.y] = placed_object
	if is_instance_valid(placed_object):
		placed_object.position = get_footprint_center(to_origin, item)
		placed_object.position.y += item.floor_contact_offset + (tabletop_heights[to_origin.x][to_origin.y] if move_to_tabletop else 0.0)
	grid_changed.emit(grid)
	return true


## Builds the item's node, adds it under the floor, positions it and records
## it in the matching object layer. Tables also record their surface height.
func _render_item(item: Item) -> Node3D:
	if item.id == -1:
		return null
	var rendered := FurnitureRenderer.build(item, _cube_mesh)
	var object: Node3D = rendered.object
	add_child(object)
	FurnitureRenderer.add_lamp_glow(object, rendered.model, item, rendered.model_top)
	if item.placement_type == "wall":
		_position_wall_object(object, item, rendered.mounted_depth, rendered.mounted_height)
		wall_objects[item.wall_side][item.wall_origin.x][item.wall_origin.y] = object
		return object

	object.position = get_footprint_center(item.grid_origin, item)
	object.position.y += item.floor_contact_offset
	if is_rug(item):
		rug_objects[item.grid_origin.x][item.grid_origin.y] = object
		return object
	if item.on_tabletop:
		object.position.y += tabletop_heights[item.grid_origin.x][item.grid_origin.y]
		tabletop_objects[item.grid_origin.x][item.grid_origin.y] = object
		return object
	object.rotation_degrees.y = _yaw_for(item)
	cubes[item.grid_origin.x][item.grid_origin.y] = object
	if is_table(item):
		var footprint := item.get_rotated_footprint()
		for x in range(footprint.x):
			for z in range(footprint.y):
				tabletop_heights[item.grid_origin.x + x][item.grid_origin.y + z] = rendered.surface_height
	return object


## Centers a wall item on its wall footprint, flush against the wall surface.
func _position_wall_object(object: Node3D, item: Item, mounted_depth: float, mounted_height: float) -> void:
	var horizontal := (item.wall_origin.x + (item.wall_footprint.x - 1) * 0.5 + 0.5 - WALL_GRID_WIDTH / 2.0) * WALL_CELL_SIZE
	var vertical := (item.wall_origin.y + (item.wall_footprint.y - 1) * 0.5 + 0.5) * WALL_CELL_SIZE
	if item.wall_vertical_alignment == "bottom" and mounted_height > 0.0:
		vertical = item.wall_origin.y * WALL_CELL_SIZE + mounted_height * 0.5
	var half_room := GRID_SIZE * CELL_SIZE / 2.0
	if item.wall_side == WALL_BACK:
		object.position = Vector3(horizontal, vertical, half_room - mounted_depth * 0.5)
		object.rotation_degrees.y = WALL_BACK_YAW
	else:
		object.position = Vector3(-half_room + mounted_depth * 0.5, vertical, -horizontal)
		object.rotation_degrees.y = WALL_WEST_YAW


func _remove_rendered_item(item: Item) -> void:
	if item.placement_type == "wall":
		if item.wall_side >= 0 and item.wall_side < wall_objects.size() and item.wall_origin.x >= 0 and item.wall_origin.x < WALL_GRID_WIDTH and item.wall_origin.y >= 0 and item.wall_origin.y < WALL_HEIGHT_CELLS:
			var wall_object: Node3D = wall_objects[item.wall_side][item.wall_origin.x][item.wall_origin.y]
			if is_instance_valid(wall_object): wall_object.queue_free()
			wall_objects[item.wall_side][item.wall_origin.x][item.wall_origin.y] = null
		return
	var origin := item.grid_origin
	if not is_valid_cell(origin):
		return
	if is_rug(item):
		var rug_object: Node3D = rug_objects[origin.x][origin.y]
		if is_instance_valid(rug_object): rug_object.queue_free()
		rug_objects[origin.x][origin.y] = null
		return
	if item.on_tabletop:
		var tabletop_object: Node3D = tabletop_objects[origin.x][origin.y]
		if is_instance_valid(tabletop_object): tabletop_object.queue_free()
		tabletop_objects[origin.x][origin.y] = null
		return
	var object: Node3D = cubes[origin.x][origin.y]
	if is_instance_valid(object):
		object.queue_free()
