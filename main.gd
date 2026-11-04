extends Node3D

# grid config
const GRID_SIZE = 15
const CELL_SIZE = 1.0

# refserences
@onready var camera = $Camera3D

# grid dimensions
var grid_half_size = GRID_SIZE * CELL_SIZE / 2.0


func _ready():
	# position camera
	camera.look_at(Vector3.ZERO, Vector3.UP)

	create_grid()


func _input(event):
	# detect left mouse clicks
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			place_cube(event.position)


func place_cube(mouse_position: Vector2):
	# create ray from the camera through the mouse position
	var ray_origin = camera.project_ray_origin(mouse_position)
	var ray_direction = camera.project_ray_normal(mouse_position)

	# create a horizontal plane at floor height
	var floor_plane = Plane(Vector3.UP, 0)

	# find where ray intersects the floor
	var hit = floor_plane.intersects_ray(ray_origin, ray_direction)

	if hit == null:
		return

	# convert world coordinates into grid coordinates
	var grid_x = floor((hit.x + grid_half_size) / CELL_SIZE)
	var grid_z = floor((hit.z + grid_half_size) / CELL_SIZE)

	# ensure position isnt outside grid
	if grid_x < 0 or grid_x >= GRID_SIZE:
		return
	if grid_z < 0 or grid_z >= GRID_SIZE:
		return

	# calc center of selected grid cell
	var world_x = -grid_half_size + (grid_x + 0.5) * CELL_SIZE
	var world_z = -grid_half_size + (grid_z + 0.5) * CELL_SIZE

	# placeholder cube
	var cube = MeshInstance3D.new()
	var cube_mesh = BoxMesh.new()

	cube_mesh.size = Vector3(1, 1, 1)
	cube.mesh = cube_mesh

	# put cube in center of grid cell
	cube.position = Vector3(world_x, 0.5, world_z)

	# add cube to scene
	add_child(cube)


func create_grid():
	# create material for grid lines
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color.BLACK

	# create an ImmediateMesh to draw grid
	var grid_mesh = ImmediateMesh.new()

	grid_mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)

	for i in range(GRID_SIZE + 1):
		var offset = -grid_half_size + i * CELL_SIZE

		# lines parallel to Z axis
		grid_mesh.surface_add_vertex(
			Vector3(offset, 0.01, -grid_half_size)
		)
		grid_mesh.surface_add_vertex(
			Vector3(offset, 0.01, grid_half_size)
		)

		# lines parallel to X axis
		grid_mesh.surface_add_vertex(
			Vector3(-grid_half_size, 0.01, offset)
		)
		grid_mesh.surface_add_vertex(
			Vector3(grid_half_size, 0.01, offset)
		)

	grid_mesh.surface_end()

	# add grid to scene
	var grid_instance = MeshInstance3D.new()
	grid_instance.mesh = grid_mesh

	add_child(grid_instance)
