extends MeshInstance3D
class_name GridManager

# grid config
const GRID_SIZE = 15
const CELL_SIZE = 1.0

var grid: Array = []

# setup
func _ready() -> void:
	initialize_grid()


# update the grids
func _process(delta: float) -> void:
	pass

# set grid to GRID_SIZE x GRID_SIZE filled with null
func initialize_grid() -> void:
	grid.clear()
	for x in range(GRID_SIZE):
		var row: Array = []
		for y in range(GRID_SIZE):
			row.append(null)
		grid.append(row)

# set individual cell with itemID
func set_cell(cell: Vector2, item: Item) -> bool:
	# ensure position isnt outside grid
	if cell.x < 0 or cell.x >= GRID_SIZE or cell.y < 0 or cell.y >= GRID_SIZE:
		return false
	
	# ensure spot doesn't already have an item
	if grid[cell.x][cell.y] != null:
		return false
	
	# Valid position: place item
	grid[cell.x][cell.y] = item
	print_grid()
	return true

func print_grid():
	for row in grid:
		var line = ""
		for item in row:
			if item != null:
				line += str(item.id) + " "
			else:
				line += "0 "
		print(line)
