class_name Objective
extends PanelContainer

var x_image = preload("res://ObjectiveCode/fail.png")
var check_image = preload("res://ObjectiveCode/success.png")

var description : String = "None"
var req_function : Callable = Requirement.test
var count_function: Callable = Callable()
var target_count := 1

func _ready() -> void:
	$Hbox/VBoxContainer/Progress.texture = x_image
	$Hbox/Description.text = description
	
func set_description(s:String):
	description = s

func set_func(fn: Callable):
	req_function = fn

func set_counter(fn: Callable, target: int) -> void:
	count_function = fn
	target_count = maxi(1, target)
	
func update(grid : Array, wall_grid: Array = []) -> bool:
	var fraction: Label = $Hbox/VBoxContainer/Fraction
	if count_function.is_valid():
		fraction.text = "%d/%d" % [count_function.call(grid, wall_grid), target_count]
	else:
		fraction.text = "1/1" if req_function.call(grid, wall_grid) else "0/1"
	if(checkProgress(grid, wall_grid)):
		if($Hbox/VBoxContainer/Progress.texture == x_image):
			$Hbox/VBoxContainer/Progress.texture = check_image
			if not PlayerProperties.free_build_mode:
				AudioManager.play_check_sfx()
		return true
	else:
		if($Hbox/VBoxContainer/Progress.texture == check_image):
			$Hbox/VBoxContainer/Progress.texture = x_image
		return false
		
func checkProgress(grid, wall_grid: Array = []) -> bool:
	var v = req_function.call(grid, wall_grid)
	print("CHECKING" + " : " + str(v))
	return v
