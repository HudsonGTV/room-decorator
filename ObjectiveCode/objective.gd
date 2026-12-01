class_name Objective
extends PanelContainer

var x_image = preload("res://ObjectiveCode/fail.png")
var check_image = preload("res://ObjectiveCode/success.png")

var description : String = "None"
var req_function : Callable = Requirement.test

func _ready() -> void:
	$Hbox/VBoxContainer/Progress.texture = x_image
	$Hbox/Description.text = description
	
func set_description(s:String):
	description = s

func set_func(fn: Callable):
	req_function = fn
	
func update(grid : Array, wall_grid: Array = []) -> bool:
	if(checkProgress(grid, wall_grid)):
		if($Hbox/VBoxContainer/Progress.texture == x_image):
			$Hbox/VBoxContainer/Progress.texture = check_image
		return true
	else:
		if($Hbox/VBoxContainer/Progress.texture == check_image):
			$Hbox/VBoxContainer/Progress.texture = x_image
		return false
		
func checkProgress(grid, wall_grid: Array = []) -> bool:
	var v = req_function.call(grid, wall_grid)
	print("CHECKING" + " : " + str(v))
	return v
