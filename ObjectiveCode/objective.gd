class_name Objective
extends HBoxContainer

var x_image = preload("res://ObjectiveCode/fail.png")
var check_image = preload("res://ObjectiveCode/success.png")

var description : String = "None"
var req_function : Callable = Requirement.test

func _ready() -> void:
	$VBoxContainer/Progress.texture = x_image
	$Description.text = description
	
func set_description(s:String):
	description = s

func set_func(fn: Callable):
	req_function = fn
	
func update(grid : Array) -> bool:
	if(checkProgress(grid)):
		if($VBoxContainer/Progress.texture == x_image):
			$VBoxContainer/Progress.texture = check_image
		return true
	else:
		if($VBoxContainer/Progress.texture == check_image):
			$VBoxContainer/Progress.texture = x_image
		return false
		
func checkProgress(grid) -> bool:
	var v = req_function.call(grid)
	print("CHECKING" + " : " + str(v))
	return v
