extends MeshInstance3D
class_name GridManager

# grid config
const GRID_SIZE = 15
const CELL_SIZE = 1.0

var grid: Array = []
var cubes: Array = []

# shared resources so every cube doesn't allocate its own mesh
var _cube_mesh: BoxMesh

#signal for Objective Manager to recheck which objectives have been satisfied
signal grid_changed(Array)

# setup
func _ready() -> void:
	_cube_mesh = BoxMesh.new()
	_cube_mesh.size = Vector3.ONE * CELL_SIZE * 0.95
	initialize_grid()


# update the grids
func _process(delta: float) -> void:
	pass

# set grid to GRID_SIZE x GRID_SIZE filled with null
func initialize_grid() -> void:
	for row in cubes:
		for cube in row:
			if cube != null:
				cube.queue_free()
	cubes.clear()
	grid.clear()
	for x in range(GRID_SIZE):
		var row: Array = []
		var cube_row: Array = []
		for y in range(GRID_SIZE):
			row.append(null)
			cube_row.append(null)
		grid.append(row)
		cubes.append(cube_row)

# set individual cell with itemID
func set_cell(world_pos: Vector3, item: Item) -> bool:
	var cell = worldcoords_to_grid(world_pos)
	# ensure position isnt outside grid
	if cell.x < 0 or cell.x >= GRID_SIZE or cell.y < 0 or cell.y >= GRID_SIZE:
		return false
	
	# ensure spot doesn't already have an item
	# NOTE: -1 is defined to represent a blocker, such as those created by items that are multiple units long (might need to revamp this)
	if grid[cell.x][cell.y] != null and grid[cell.x][cell.y].id != -1:
		return false
	
	# Valid position: place item
	grid[cell.x][cell.y] = item
	_update_cube(cell.x, cell.y)
	print_grid()
	grid_changed.emit(grid)   #May want to move? Not sure where best to place
	return true

func unset_cell(world_pos: Vector3) -> Item:
	var cell = worldcoords_to_grid(world_pos)
	# ensure position isnt outside grid
	if cell.x < 0 or cell.x >= GRID_SIZE or cell.y < 0 or cell.y >= GRID_SIZE:
		return null
	
	var ret = grid[cell.x][cell.y]
	grid[cell.x][cell.y] = null
	_update_cube(cell.x, cell.y)
	print_grid()
	grid_changed.emit(grid) #May want to move? Not sure where best to place
	return ret

func get_cell(world_pos: Vector3) -> Item:
	var cell = worldcoords_to_grid(world_pos)
	# ensure position isnt outside grid
	if cell.x < 0 or cell.x >= GRID_SIZE or cell.y < 0 or cell.y >= GRID_SIZE:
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
func _update_cube(x: int, y: int) -> void:
	var item = grid[x][y]
	var cube: MeshInstance3D = cubes[x][y]
	
	# empty cell or blocker (-1): nothing drawn
	if item == null or item.id == -1:
		if cube != null:
			cube.queue_free()
			cubes[x][y] = null
		return
	
	if cube == null:
		cube = MeshInstance3D.new()
		cube.mesh = _cube_mesh
		cube.position = grid_to_worldcoords(Vector2i(x, y))
		add_child(cube)
		cubes[x][y] = cube
		#TODO: render cube in correct direction
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _color_for_item(item)
	cube.material_override = mat
# swap in item.color here if your Item class has one

func _color_for_item(item) -> Color:
	var hue := fmod(abs(item.id) * 0.61803398875, 1.0)
	return Color.from_hsv(hue, 0.65, 0.95)

func worldcoords_to_grid(world_coords: Vector3) -> Vector2i:
	var offset := GRID_SIZE / 2
	return Vector2i(
		floori(world_coords.x / CELL_SIZE + offset),
		floori(-world_coords.z / CELL_SIZE + offset)
	)

func grid_to_worldcoords(cell: Vector2i) -> Vector3:
	var offset := GRID_SIZE / 2
	return Vector3(
		(cell.x - offset) * CELL_SIZE,
		CELL_SIZE * 0.5,
		-(cell.y - offset) * CELL_SIZE
	)
