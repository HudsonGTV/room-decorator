extends Node3D

# grid config
const GRID_SIZE = 15
const CELL_SIZE = 1.0

# refserences
@export var camera: Camera3D

# grid dimensions
var grid_half_size = GRID_SIZE * CELL_SIZE / 2.0


func _ready():
	# position camera
	camera.look_at(Vector3.ZERO, Vector3.UP)

	#create_grid()


func _input(event):
	# detect left mouse clicks
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			place_cube(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			remove_cube(event.position)

# convert mouse click position into grid position
func get_grid_location(mouse_position: Vector2):
	# create ray from the camera through the mouse position
	var ray_origin = camera.project_ray_origin(mouse_position)
	var ray_direction = camera.project_ray_normal(mouse_position)

	# create a horizontal plane at floor height
	var floor_plane = Plane(Vector3.UP, 0)

	# find where ray intersects the floor
	var hit = floor_plane.intersects_ray(ray_origin, ray_direction)
	
	if hit == null:
		return null
	
	# convert world coordinates into grid coordinates
	var grid_x = floor((hit.x + grid_half_size) / CELL_SIZE)
	var grid_z = floor((hit.z + grid_half_size) / CELL_SIZE)

	# ensure position isnt outside grid
	if grid_x < 0 or grid_x >= GRID_SIZE or grid_z < 0 or grid_z >= GRID_SIZE:
		return null

	# calc center of selected grid cell
	var world_x = -grid_half_size + (grid_x + 0.5) * CELL_SIZE
	var world_z = -grid_half_size + (grid_z + 0.5) * CELL_SIZE
	
	return Vector2(world_x, world_z)
	

func place_cube(mouse_position: Vector2):

	var grid_location = get_grid_location(mouse_position)
	
	if grid_location == null:
		return

	# placeholder cube
	var cube = MeshInstance3D.new()
	var cube_mesh = BoxMesh.new()

	cube_mesh.size = Vector3(1, 1, 1)
	cube.mesh = cube_mesh

	# put cube in center of grid cell
	cube.position = Vector3(grid_location.x, 0.5, grid_location.y)

	# add cube to scene
	add_child(cube)

func remove_cube(mouse_position: Vector2):
	return
