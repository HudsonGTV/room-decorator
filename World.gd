extends Node3D
var jumpscare_scene = preload("res://jumpscare.tscn")
var level = 1
@export var free_decorate_demo: bool = true

func _ready():
	free_decorate_demo = bool(get_tree().get_meta("free_decorate_demo", free_decorate_demo))
	if get_tree().has_meta("free_decorate_demo"):
		get_tree().remove_meta("free_decorate_demo")
	PlayerProperties.free_build_mode = free_decorate_demo
	if free_decorate_demo:
		$Floor.initialize_grid()
		$ObjectiveManager.reset_objectives()
		$ObjectiveManager/Timer.stop()
		$ObjectiveManager.hide()
		$ObjectiveManager.set_process(false)
		return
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
	jump.name = "Jumpscare"
	add_child(jump)
	jump.scare()

func restart_level() -> void:
	Fader.hide_restart_button()
	var jump = get_node_or_null("Jumpscare")
	if jump != null:
		jump.queue_free()
	level = maxi(1, level - 1)
	PlayerProperties.reset_balance()
	$Camera3D.state_changed.emit()
	await Fader.fade_from_black(0.5)
	next_level()
	
func won() -> void:
	if(level - 1 >= Levels.LEVELCOUNT):
		Fader.update_message("You survived Temoc. For now.")
		await Fader.fade_to_black(4)
		Fader.show_home_button(true)
	else:
		next_level()
