class_name ObjectiveManager
extends Control
@onready var objectives : VBoxContainer = $Objectives

var obj_display = preload("res://ObjectiveCode/objective_display.tscn")
var jumpscare_scene = preload("res://jumpscare.tscn")
signal request_update
signal defeated
signal won
func _ready():
	$Timer.start()
	$Timer.timeout.connect(defeat)
	var r = Requirement
	create_objective("Lighting must cost more than 120 Comet Cash", 
		func fn(grid):
			return r.Greater_than(r.Sum.bind(grid, r.Is_Type.bind("Lighting"), r.Price.bind()), 120)
	)
	create_objective("All lights are adjacent to a desk", 
		func fn(grid):
			return r.Each(grid,
				r.Is_Type.bind("Lighting"),
				func fn2(light):
					return r.Any(grid,
						r.Is_Type.bind("Desk"),
						r.Is_distance.bind(light, 1)	
					)
			)
	)
	create_objective("All desks have two empty adjacent squares",
		func fn(grid):
			return r.Each(grid,
				r.Is_Type.bind("Desk"),
				func fn2(desk):
					return r.Greater_than(
						r.Count.bind(grid,
							r.Is_ID.bind(0),
							r.Is_distance.bind(desk, 1)
						),
						1
					)
			)
	)
	
	request_update.emit()
	
	
func create_objective(description : String, fn : Callable) -> void:
	var new_obj = obj_display.instantiate()
	new_obj.set_description(description)
	new_obj.set_func(fn)
	objectives.add_child(new_obj)
	
func update_objectives(grid:Array) -> void:
#pass the room grid into here, each objective will check against it to see if it is complete
	var objective_count = objectives.get_child_count()
	var completed = true
	for i in range(objective_count): #loop through the children of the VBOX named Objectives
		if(not is_instance_of(objectives.get_child(i), Objective)):
			continue
		if(objectives.get_child(i).update(grid) == false):
			completed = false
	if(completed):
		victory()
			
func victory() -> void:
	$Timer.stop()
	won.emit()

func defeat() -> void:
	defeated.emit()
	
func _process(delta: float) -> void:
	$"Objectives/Remaining Time/Label".text = str(int($Timer.time_left/60)) + ":" + str(int($Timer.time_left)%60)
