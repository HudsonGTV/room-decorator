class_name Objective
extends PanelContainer

## PURPOSE:
## One row in the objectives panel: a check/cross icon, an "n/target" progress
## count and the objective's description.
##
## RESPONSIBILITIES:
## - Hold the objective's check and counter functions.
## - Re-evaluate them against the room and update the icon and count.
## - Play the "check" sound when an objective becomes complete during a level.
##
## DEPENDENCIES:
## - PlayerProperties (mode), AudioManager (autoload)
##
## USED BY:
## - ObjectiveManager (Scenes/UI/objective_display.tscn uses this script)

const INCOMPLETE_ICON := preload("res://Assets/ui/objective_fail.png")
const COMPLETE_ICON := preload("res://Assets/ui/objective_success.png")

var description: String = "None"
## fn(grid, wall_grid) -> bool. True when the objective is met.
var check_function: Callable = Callable()
## fn(grid, wall_grid) -> int. Progress shown as "n/target_count". Optional.
var count_function: Callable = Callable()
var target_count := 1

@onready var _icon: TextureRect = $Hbox/VBoxContainer/Progress
@onready var _fraction: Label = $Hbox/VBoxContainer/Fraction
@onready var _description_label: Label = $Hbox/Description


## Configures the row. Call before adding it to the tree.
func setup(text: String, check: Callable, counter: Callable = Callable(), target: int = 1) -> void:
	description = text
	check_function = check
	count_function = counter
	target_count = maxi(1, target)


func _ready() -> void:
	_icon.texture = INCOMPLETE_ICON
	_description_label.text = description


## Re-checks the objective against the room. Returns true when it is met.
func update(grid: Array, wall_grid: Array = []) -> bool:
	if count_function.is_valid():
		_fraction.text = "%d/%d" % [count_function.call(grid, wall_grid), target_count]
	else:
		_fraction.text = "1/1" if _is_met(grid, wall_grid) else "0/1"
	if _is_met(grid, wall_grid):
		if _icon.texture == INCOMPLETE_ICON:
			_icon.texture = COMPLETE_ICON
			if not PlayerProperties.free_build_mode:
				AudioManager.play_check_sfx()
		return true
	if _icon.texture == COMPLETE_ICON:
		_icon.texture = INCOMPLETE_ICON
	return false


func _is_met(grid: Array, wall_grid: Array) -> bool:
	return check_function.is_valid() and check_function.call(grid, wall_grid)
