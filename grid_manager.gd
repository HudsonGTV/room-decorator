extends MeshInstance3D
class_name GridManager

# grid config
# The floor is 16 m square, so 2 m cells keep the 8 x 8 grid aligned with it
# against the real dimensions of the imported furniture models.
const GRID_SIZE = 8
const CELL_SIZE = 2.0

var grid: Array = []
var cubes: Array = []

# shared resources so every cube doesn't allocate its own mesh
var _cube_mesh: BoxMesh

#signal for Objective Manager to recheck which objectives have been satisfied
signal grid_changed(Array)

# setup
func _ready() -> void:
	_cube_mesh = BoxMesh.new()
	_cube_mesh.size = Vector3.ONE * 0.8
	initialize_grid()
	
# update the grids
func _process(delta: float) -> void:
	pass

# CLEARS ROOM
func reset_grid() -> void:
	initialize_grid()
	grid_changed.emit(grid)

# set grid to GRID_SIZE x GRID_SIZE filled with null
func initialize_grid() -> void:
	for row in cubes:
		for object in row:
			if is_instance_valid(object):
				object.queue_free()
	grid.clear()
	cubes.clear()
	for x in range(GRID_SIZE):
		var row: Array = []
		var object_row: Array = []		# changes cubes to objects
		for y in range(GRID_SIZE):
			row.append(null)
			object_row.append(null)
		grid.append(row)
		cubes.append(object_row)

# Helper fxn: ensure position isn't outside grid
func is_valid_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_SIZE and cell.y >= 0 and cell.y < GRID_SIZE
	
# Helper fxn: world --> grid
func worldcoords_to_grid(world_coords: Vector3) -> Vector2i:
	var offset = GRID_SIZE / 2.0
	return Vector2i(
		floori(world_coords.x / CELL_SIZE + offset),
		floori(-world_coords.z / CELL_SIZE + offset)
	)

# Helper fxn: grid --> world
# Changed y = 0 since the location of the assets are on their bottom face, 
# not their center like the cubes
func grid_to_worldcoords(cell: Vector2i) -> Vector3:
	var offset = GRID_SIZE / 2.0
	return Vector3(
		(cell.x + 0.5 - offset) * CELL_SIZE, 0.0,
		-(cell.y + 0.5 - offset) * CELL_SIZE
	)

# set individual cell with itemID
# Place a furniture item
func set_cell(world_pos: Vector3, item: Item) -> bool:
	var origin := worldcoords_to_grid(world_pos)
	if item == null or not can_place_item_at(origin, item):
		return false
	item.grid_origin = origin
	_write_footprint(origin, item)
	_render_item(item)
	grid_changed.emit(grid)
	return true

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
			if occupant != null and occupant != ignore_item:
				return false
	return true

func get_footprint_center(origin: Vector2i, item: Item) -> Vector3:
	var footprint := item.get_rotated_footprint()
	var center_cell := Vector2(origin) + (Vector2(footprint) - Vector2.ONE) * 0.5
	var offset := GRID_SIZE / 2.0
	return Vector3(
		(center_cell.x + 0.5 - offset) * CELL_SIZE,
		0.0,
		-(center_cell.y + 0.5 - offset) * CELL_SIZE
	)

func _write_footprint(origin: Vector2i, item: Item) -> void:
	var footprint := item.get_rotated_footprint()
	for x in range(footprint.x):
		for z in range(footprint.y):
			grid[origin.x + x][origin.y + z] = item
	cubes[origin.x][origin.y] = null

func _clear_item_cells(item: Item) -> void:
	for x in range(GRID_SIZE):
		for z in range(GRID_SIZE):
			if grid[x][z] == item:
				grid[x][z] = null
				cubes[x][z] = null

func _render_item(item: Item) -> Node3D:
	if item.id == -1:
		return null
	var object := Node3D.new()
	var model: Node3D
	var model_points: Array[Vector3] = []
	if item.model != null:
		model = item.model.instantiate()
		_collect_model_bounds(model, Transform3D.IDENTITY, model_points)
	if item.model != null:
		if model_points.size() > 0:
			var bounds := AABB(model_points[0], Vector3.ZERO)
			for point in model_points:
				bounds = bounds.expand(point)
			# The model is scaled in its authored orientation, then the parent
			# rotates it; use the unrotated allocation for X/Z fitting here.
			var footprint := item.footprint_blocks
			var fit_scale := minf(
				footprint.x * CELL_SIZE / maxf(bounds.size.x, 0.001),
				footprint.y * CELL_SIZE / maxf(bounds.size.z, 0.001)
			)
			if item.visual_height_blocks > 0.0:
				fit_scale = minf(fit_scale, item.visual_height_blocks * CELL_SIZE / maxf(bounds.size.y, 0.001))
			var holder_scale := Vector3.ONE * fit_scale * item.render_scale_multiplier
			if item.stretch_width_to_footprint:
				holder_scale = Vector3(footprint.x * CELL_SIZE / maxf(bounds.size.x, 0.001), CELL_SIZE, CELL_SIZE) * item.visual_axis_scale * item.render_scale_multiplier
			var model_holder := Node3D.new()
			model_holder.scale = holder_scale
			model_holder.position = Vector3(
				-(bounds.position.x + bounds.size.x * 0.5) * holder_scale.x,
				-bounds.position.y * holder_scale.y,
				-(bounds.position.z + bounds.size.z * 0.5) * holder_scale.z
			)
			object.add_child(model_holder)
			model_holder.add_child(model)
		else:
			object.add_child(model)
	else:
		var mesh := MeshInstance3D.new()
		mesh.mesh = _cube_mesh
		mesh.position.y = 0.4
		var material := StandardMaterial3D.new()
		material.albedo_color = _color_for_item(item)
		mesh.material_override = material
		object.add_child(mesh)
	add_child(object)
	object.position = get_footprint_center(item.grid_origin, item)
	object.position.y += item.floor_contact_offset
	object.rotation_degrees.y = -(item.direction - Item.SOUTH) * 90.0
	cubes[item.grid_origin.x][item.grid_origin.y] = object
	return object

func _collect_model_bounds(node: Node3D, parent_transform: Transform3D, points: Array[Vector3]) -> void:
	var node_transform := parent_transform * node.transform
	if node is MeshInstance3D:
		var bounds := (node as MeshInstance3D).get_aabb()
		for x in [bounds.position.x, bounds.end.x]:
			for y in [bounds.position.y, bounds.end.y]:
				for z in [bounds.position.z, bounds.end.z]:
					points.append(node_transform * Vector3(x, y, z))
	for child in node.get_children():
		if child is Node3D:
			_collect_model_bounds(child, node_transform, points)

func _remove_rendered_item(item: Item) -> void:
	var origin := item.grid_origin
	if is_valid_cell(origin):
		var object: Node3D = cubes[origin.x][origin.y]
		if is_instance_valid(object):
			object.queue_free()

func unset_cell(world_pos: Vector3) -> Item:
	var cell := worldcoords_to_grid(world_pos)
	if not is_valid_cell(cell):
		return null
	var removed: Item = grid[cell.x][cell.y]
	if removed == null:
		return null
	_remove_rendered_item(removed)
	_clear_item_cells(removed)
	removed.grid_origin = Vector2i(-1, -1)
	grid_changed.emit(grid)
	return removed

func get_cell(world_pos: Vector3) -> Item:
	var cell := worldcoords_to_grid(world_pos)
	if not is_valid_cell(cell):
		return null
	return grid[cell.x][cell.y]

func get_anchor_cell(cell: Vector2i) -> Vector2i:
	if not is_valid_cell(cell) or grid[cell.x][cell.y] == null:
		return Vector2i(-1, -1)
	return grid[cell.x][cell.y].grid_origin

func print_grid() -> void:
	for row in grid:
		var line := ""
		for item in row:
			line += str(item.id) + " " if item != null else "0 "
		print(line)

func _color_for_item(item) -> Color:
	var hue := fmod(abs(item.id) * 0.61803398875, 1.0)
	return Color.from_hsv(hue, 0.65, 0.95)


# MOVE FURNITURE TO AN EMPTY CELL
func move_item(from_cell: Vector2i, to_origin: Vector2i) -> bool:
	if not is_valid_cell(from_cell):
		return false
	var item: Item = grid[from_cell.x][from_cell.y]
	if item == null:
		return false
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


# ROTATE FURNITURE BY 90 DEGREES
func rotate_item(cell: Vector2i) -> bool:
	if not is_valid_cell(cell):
		return false
	var item: Item = grid[cell.x][cell.y]
	if item == null:
		return false
	var old_origin := item.grid_origin
	var old_footprint := item.get_rotated_footprint()
	var old_center := Vector2(old_origin) + (Vector2(old_footprint) - Vector2.ONE) * 0.5
	var old_direction: int = item.direction
	item.direction = (item.direction + 1) % 4
	var new_footprint := item.get_rotated_footprint()
	var new_origin := Vector2i(
		roundi(old_center.x - (new_footprint.x - 1) * 0.5),
		roundi(old_center.y - (new_footprint.y - 1) * 0.5)
	)
	if not can_place_item_at(new_origin, item, item):
		item.direction = old_direction
		return false
	var object: Node3D = cubes[old_origin.x][old_origin.y]
	_clear_item_cells(item)
	item.grid_origin = new_origin
	_write_footprint(new_origin, item)
	if is_instance_valid(object):
		object.rotation_degrees.y = -(item.direction - Item.SOUTH) * 90.0
		object.position = get_footprint_center(new_origin, item)
		cubes[new_origin.x][new_origin.y] = object
	grid_changed.emit(grid)
	return true


func _on_objective_manager_request_update() -> void:
	grid_changed.emit(grid)
