extends Camera3D

# The object that contains the grid_manager script
@export var grid_manager: GridManager

# grid dimensions
var grid_half_size = grid_manager.GRID_SIZE * grid_manager.CELL_SIZE / 2.0

func _ready():
	# position camera
	look_at(Vector3.ZERO, Vector3.UP)

	#create_grid()


func _input(event):
	# detect left mouse clicks
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			#TODO: ensure you make selected item to place accessible so we can place it here
			place_cube(event.position, Item.new("Cube", 50, "NEW","Red", 1))
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			remove_cube(event.position)
	
func place_cube(mouse_position: Vector2, item: Item) -> void:

	var grid_location = get_grid_location(mouse_position)
	if grid_location == null:
		return
	
	# ensure user has money for said cube
	if item.price > PlayerProperties.balance:
		print("You cannot afford that item! Your balance is ${bal}, but the item costs ${cost}".format(
			{
				"bal": PlayerProperties.balance,
				"cost": item.price
			}
		))
		return
	
	var is_set = grid_manager.set_cell(grid_location, item)
	if !is_set:
		print("item not set in grid")
		return
	
	print("Grid placement at ({x} {y})".format({"x": grid_location.x, "y": grid_location.y}))
	
	# subtract balance from user's account
	PlayerProperties.balance -= item.price
	print("Your balance is now ${bal}".format({"bal": PlayerProperties.balance}))

func remove_cube(mouse_position: Vector2) -> void:
	var grid_location = get_grid_location(mouse_position)
	if grid_location == null:
		return
	
	
	# remove cube
	var item_removed = grid_manager.unset_cell(grid_location)
	if item_removed == null:
		print("item not removed in grid")
		return
	
	print("Grid removal at ({x} {y})".format({"x": grid_location.x, "y": grid_location.y}))
	
	# update user's balance
	#TODO: UPDATE USER BALANCE WITH ITEM VALUE
	PlayerProperties.balance += item_removed.price
	print("Your balance is now ${bal}".format({"bal": PlayerProperties.balance}))

# convert mouse click position into grid position
func get_grid_location(mouse_position: Vector2):
	# create ray from the camera through the mouse position
	var ray_origin = project_ray_origin(mouse_position)
	var ray_direction = project_ray_normal(mouse_position)

	# create a horizontal plane at floor height
	var floor_plane = Plane(Vector3.UP, 0)

	# find where ray intersects the floor
	var hit = floor_plane.intersects_ray(ray_origin, ray_direction)
	
	if hit == null:
		return null
	
	# convert world coordinates into grid coordinates
	var grid_x = floor((hit.x + grid_half_size) / grid_manager.CELL_SIZE)
	var grid_z = floor((hit.z + grid_half_size) / grid_manager.CELL_SIZE)

	# ensure position isnt outside grid
	if grid_x < 0 or grid_x >= grid_manager.GRID_SIZE or grid_z < 0 or grid_z >= grid_manager.GRID_SIZE:
		return null

	# calc center of selected grid cell
	var world_x = -grid_half_size + (grid_x + 0.5) * grid_manager.CELL_SIZE
	var world_z = -grid_half_size + (grid_z + 0.5) * grid_manager.CELL_SIZE
	
	return Vector3(world_x, 0.0, world_z)
