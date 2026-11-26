extends MeshInstance3D
class_name GridManager

# grid config
const GRID_SIZE = 6
const CELL_SIZE = 2.5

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
	var cell = worldcoords_to_grid(world_pos)
	
	# ensure position isnt outside grid
	if not is_valid_cell(cell) or item == null:
		return false
	if grid[cell.x][cell.y] != null:
		return false
	
	# Valid position: place item
	grid[cell.x][cell.y] = item
	_update_cube(cell.x, cell.y)
	print_grid()
	grid_changed.emit(grid)
	return true


# REMOVE A FURNITURE ITEM
func unset_cell(world_pos: Vector3) -> Item:
	var cell = worldcoords_to_grid(world_pos)
	
	# ensure position isnt outside grid
	if not is_valid_cell(cell):
		return null
	
	# retrieve item before removing
	var removed: Item = grid[cell.x][cell.y]
	if removed == null:
		return null
		
	# remove cell data and visible 3d model
	grid[cell.x][cell.y] = null
	_update_cube(cell.x, cell.y)
	
	print_grid()
	grid_changed.emit(grid) #May want to move? Not sure where best to place
	return removed

# RETRIEVE AN ITEM IN A CELL
func get_cell(world_pos: Vector3) -> Item:
	var cell = worldcoords_to_grid(world_pos)
	
	# ensure position isnt outside grid
	if not is_valid_cell(cell):
		return null
		
	return grid[cell.x][cell.y]

func print_grid():
	for row in grid:
		var line = ""
		for item in row:
			if item != null:
				line += str(item.id) + " "
			else:
				line += "0 "
		print(line)

# create / update / remove the cube for one cell so it matches `grid`
# DISPLAYS OR REMOVES ACTUAL 3D MODEL
#const model_scale_mult : int = 2
func _update_cube(x: int, z: int) -> void:
	var item = grid[x][z]
	var old_obj: Node3D = cubes[x][z]
	
	# ensure validity of old obj
	if is_instance_valid(old_obj):
		old_obj.queue_free()
	cubes[x][z] = null
	
	# empty cell or blocker (-1): nothing drawn
	if item == null or item.id == -1:
		return
		
	# create updated obj
	var object = Node3D.new()
	if item.model != null:
		var model = item.model.instantiate()
		#model.scale *= model_scale_mult
		object.add_child(model)
	else:
		var mesh = MeshInstance3D.new()
		mesh.mesh = _cube_mesh
		mesh.position.y = 0.4
		var material = StandardMaterial3D.new()
		material.albedo_color = _color_for_item(item)
		mesh.material_override = material
		object.add_child(mesh)

	# place updated obj
	add_child(object)
	object.position = grid_to_worldcoords(Vector2i(x, z))
	object.rotation_degrees.y = -(item.direction - Item.SOUTH) * 90.0
	cubes[x][z] = object

func _color_for_item(item) -> Color:
	var hue := fmod(abs(item.id) * 0.61803398875, 1.0)
	return Color.from_hsv(hue, 0.65, 0.95)


# MOVE FURNITURE TO AN EMPTY CELL
func move_item(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	# ensure cell source and cell destination are within bounds
	if not is_valid_cell(from_cell) or not is_valid_cell(to_cell):
		return false
		
	# ensure there's an item on cell source
	if from_cell == to_cell or grid[from_cell.x][from_cell.y] == null:
		return false
		
	# ensure there's not an item on cell destination
	if grid[to_cell.x][to_cell.y] != null:
		return false
		
	# move item
	grid[to_cell.x][to_cell.y] = grid[from_cell.x][from_cell.y]
	grid[from_cell.x][from_cell.y] = null
	var object: Node3D = cubes[from_cell.x][from_cell.y]
	cubes[to_cell.x][to_cell.y] = object
	cubes[from_cell.x][from_cell.y] = null
	if is_instance_valid(object):
		object.position = grid_to_worldcoords(to_cell)
	grid_changed.emit(grid)
	return true


# ROTATE FURNITURE BY 90 DEGREES
func rotate_item(cell: Vector2i) -> bool:
	# ensure cell is valid
	if not is_valid_cell(cell):
		return false
		
	# get item
	var item: Item = grid[cell.x][cell.y]
	if item == null:
		return false
	item.direction = (item.direction + 1) % 4
	var object: Node3D = cubes[cell.x][cell.y]
	
	# rotate!
	if is_instance_valid(object):
		object.rotation_degrees.y = -(item.direction - Item.SOUTH) * 90.0
	grid_changed.emit(grid)
	return true


func _on_objective_manager_request_update() -> void:
	grid_changed.emit(grid)
