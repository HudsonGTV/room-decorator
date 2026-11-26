extends Node3D
var jumpscare_scene = preload("res://jumpscare.tscn")
var level = 1

func _ready():
	next_level()

func next_level() -> void:
	var level_dict = Levels.get_level(level)
	var funcs = level_dict.get("funcs")
	var descr = level_dict.get("descriptions")
	$Floor.initialize_grid()
	$ObjectiveManager.reset_objectives()
	for i in range(len(funcs)):
		$ObjectiveManager.create_objective(descr[i], funcs[i])
	level = level + 1
	$ObjectiveManager.start(level_dict.get("time"))
	
	
func defeated() -> void:
	print("DEFEATED?")
	var jump = jumpscare_scene.instantiate()
	add_child(jump)
	jump.scare()
	
func won() -> void:
	if(level==Levels.LEVELCOUNT):
		Fader.update_message("You survived Temoc. For now.")
		await Fader.fade_to_black(4)
	else:
		next_level()
