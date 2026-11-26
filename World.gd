extends Node3D
var jumpscare_scene = preload("res://jumpscare.tscn")

func defeated() -> void:
	print("DEFEATED?")
	var jump = jumpscare_scene.instantiate()
	add_child(jump)
	jump.scare()
	
func won() -> void:
	Fader.update_message("You survived Temoc. For now.")
	await Fader.fade_to_black(4)
