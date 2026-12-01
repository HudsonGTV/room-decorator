class_name ObjectiveManager
extends Control
@onready var objectives : VBoxContainer = $Objectives
var obj_display = preload("res://ObjectiveCode/objective_display.tscn")
var jumpscare_scene = preload("res://jumpscare.tscn")
signal request_update
signal defeated
signal won

func set_student(description: String) -> void:
	$Objectives/Student.text = description


func _ready():
	$Timer.timeout.connect(defeat)

func start(t:int):
	$Timer.start(t)
	request_update.emit()	
	
func create_objective(description : String, fn : Callable) -> void:
	var new_obj = obj_display.instantiate()
	new_obj.set_description(description)
	new_obj.set_func(fn)
	objectives.add_child(new_obj)

func update_objectives(grid:Array) -> void:
	var wall_grid: Array = []
	var objective_grid: Array = grid
	var floor = get_parent().get_node_or_null("Floor")
	if floor != null:
		wall_grid = floor.wall_grid
		# Top-of-table items share the table's floor cell. Overlay them in a
		# separate objective grid so counts and distance checks can see them.
		objective_grid = []
		for column in grid:
			objective_grid.append(column.duplicate())
		for x in range(floor.tabletop_items.size()):
			for y in range(floor.tabletop_items[x].size()):
				var tabletop_item = floor.tabletop_items[x][y]
				if is_instance_of(tabletop_item, Item):
					objective_grid[x][y] = tabletop_item
	var objective_count := 0
	var completed = true
	for child in objectives.get_children():
		if not is_instance_of(child, Objective):
			continue
		objective_count += 1
		if child.update(objective_grid, wall_grid) == false:
			completed = false
	if objective_count == 0:
		return
	if(completed):
		victory()
		
func reset_objectives() -> void:
	for i in objectives.get_child_count():
		var c = objectives.get_child(i)
		if(is_instance_of(c, Objective)):
			c.queue_free()
			
func victory() -> void:
	$Timer.stop()
	won.emit()

func defeat() -> void:
	defeated.emit()
	
func _process(delta: float) -> void:
	$"Objectives/Remaining Time/Label".text = str(int($Timer.time_left/60)) + ":" + str(int($Timer.time_left)%60)
