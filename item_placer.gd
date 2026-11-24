extends Camera3D
class_name ItemPlacer

# The object that contains the grid_manager script
@export var grid_manager: GridManager

# variables
var selected_item: Item						# furtniture player wants to purchase
var selected_cell = Vector2i(-1, -1)		# furniture place already placed and wants to modify
var dragging: bool = false
var input_enabled: bool = true
var selection_marker: MeshInstance3D		# green mark beneath selected furniture item
signal state_changed
signal message_changed(message: String)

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
	selected_item = item
	clear_selection()
	show_message("Click the floor to place " + item.name)
	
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
				handle_left_click(event.position)
			else:
				dragging = false
		# Right click = remove
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			remove_cube(event.position)
	# Mouse click + Dragging
	elif event is InputEventMouseMotion and dragging:
		drag_item(event.position)
	# Handle keystrokes
	elif event is InputEventKey:
		if not event.pressed or event.echo:
			return
		match event.keycode:
			KEY_R:
				rotate_selected()
			KEY_DELETE:
				delete_selected()
			KEY_ESCAPE:
				selected_item = null
				clear_selection()
				show_message("Choose furniture to begin.")

# Handle dragging boolean when no mouse is clicked
func _process(_delta: float) -> void:
	if dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		dragging = false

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

# INPUT HANDLING: LEFT CLICK
# Flow: is cell occupied?
# yes: select existing furniture and drag, rotate, or delete
# no: place inventory item if selected, display model, deduct money
func handle_left_click(mouse_position: Vector2) -> void:
	# get location of mouse click
	var location = get_grid_location(mouse_position)

	# handle out of bounds clicks
	if location == null:
		clear_selection()
		return

	# select obj on cell if clicked
	var existing_item = grid_manager.get_cell(location)
	if existing_item != null:
		selected_item = null
		selected_cell = grid_manager.worldcoords_to_grid(location)
		dragging = true
		update_selection_marker()
		show_message("Selected: " + existing_item.name)
	elif selected_item != null:
		place_cube(mouse_position, selected_item)
	else:
		clear_selection()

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
	if not grid_manager.set_cell(grid_location, placed_item):
		show_message("That cell is occupied.")
		return
	
	print("Grid placement at ({x} {y})".format({"x": grid_location.x, "y": grid_location.z}))
	
	# Executes this if debug mode is off
	if not PlayerProperties.DEBUG_SWITCH:
		# decrease number of specific item in player's inventory after placement
		PlayerProperties.inventory[item.id] -= 1
	
	# deselect item after placement
	selected_cell = grid_manager.worldcoords_to_grid(grid_location)
	selected_item = null
	
	# update selection state
	update_selection_marker()
	state_changed.emit()
	
	show_message("Placed: " + placed_item.name)

# DRAG STATE
func drag_item(mouse_position: Vector2) -> void:
	var location = get_grid_location(mouse_position)
	if location == null:
		return
	var target = grid_manager.worldcoords_to_grid(location)
	if grid_manager.move_item(selected_cell, target):
		selected_cell = target
		update_selection_marker()

# ROTATE STATE
func rotate_selected() -> void:
	if not input_enabled or grid_manager == null:
		return
	if grid_manager.rotate_item(selected_cell):
		show_message("Furniture rotated.")
	else:
		show_message("Select furniture first.")

func remove_cube(mouse_position: Vector2) -> void:
	if not input_enabled or grid_manager == null:
		return
	var grid_location = get_grid_location(mouse_position)
	if grid_location != null:
		remove_at(grid_location)


func remove_at(location: Vector3) -> void:
	var removed = grid_manager.unset_cell(location)
	if removed == null:
		return
	# increase item quantity (add item back to player's inventory) 
	# after removal
	if not PlayerProperties.DEBUG_SWITCH:
		var quantity = PlayerProperties.inventory.get(removed.id, 0)
		PlayerProperties.inventory[removed.id] = quantity + 1
		
	if grid_manager.worldcoords_to_grid(location) == selected_cell:
		clear_selection()
		
	state_changed.emit()
	show_message("Removed: " + removed.name)


func delete_selected() -> void:
	if not input_enabled or grid_manager == null:
		return
	if not grid_manager.is_valid_cell(selected_cell):
		show_message("Select furniture first.")
		return
	remove_at(grid_manager.grid_to_worldcoords(selected_cell))

# create green square under selected cell
func create_selection_marker() -> void:
	# instantiate
	selection_marker = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = Vector3(GridManager.CELL_SIZE * 0.65, 0.025, GridManager.CELL_SIZE * 0.65)
	selection_marker.mesh = mesh
	var material = StandardMaterial3D.new()
	material.albedo_color = Color("#A8D5BA")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	selection_marker.material_override = material
	selection_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	
	# Add green square as child to cell
	grid_manager.add_child(selection_marker)
	selection_marker.hide()
	

func update_selection_marker() -> void:
	if not is_instance_valid(selection_marker):
		return
	if not grid_manager.is_valid_cell(selected_cell):
		selection_marker.hide()
		return
	selection_marker.position = grid_manager.grid_to_worldcoords(selected_cell)
	selection_marker.position.y = 0.015
	selection_marker.show()


func clear_selection() -> void:
	selected_cell = Vector2i(-1, -1)
	dragging = false
	if is_instance_valid(selection_marker):
		selection_marker.hide()

func reset_room() -> void:
	if grid_manager == null:
		return
	selected_item = null
	clear_selection()
	PlayerProperties.reset_balance()
	grid_manager.reset_grid()
	state_changed.emit()
	show_message("Room reset!")

func show_message(message: String) -> void:
	print(message)
	message_changed.emit(message)
