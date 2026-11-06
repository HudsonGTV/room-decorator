class_name ObjectiveManager
extends Control
@onready var objectives : VBoxContainer = $Objectives

var obj_display = preload("res://ObjectiveCode/objective_display.tscn")

func create_objective(description : String, fn : Callable) -> void:
	var new_obj = obj_display.instantiate()
	new_obj.set_description(description)
	new_obj.set_func(fn)
	objectives.add_child(new_obj)
	pass
	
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
	pass #replace with wherever the actual victory function ends up being
	
func _process(delta: float) -> void:
	var r = Requirement
	if(Input.is_action_just_pressed("addObjective")):
		create_objective("No cube should touch any other cube", 
			func(grid):
				return r.Each(
					grid,
					r.Is_ID.bind(1),
					func(cube):
						return r.Not(
							r.Any.bind(
								grid,
								r.Is_ID.bind(1),
								r.Is_distance.bind(cube,1)
							)
						)
				)
		)
		create_objective("Total price is at over $1000", 
			func(grid):
				return r.Greater_than(
					r.Sum.bind(
						grid,
						r.any.bind(),
						r.Price.bind()
					),
					1000
				)
		
		)
