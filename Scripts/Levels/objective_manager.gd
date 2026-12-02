class_name ObjectiveManager
extends Control

## PURPOSE:
## The level's objectives panel and countdown: shows the student's needs, one
## row per objective, and the remaining time; decides when the level is won or
## lost.
##
## RESPONSIBILITIES:
## - Create objective rows (Scenes/UI/objective_display.tscn) for a level.
## - Re-check every objective whenever the room changes.
## - Count down; pulse the timer red in the last 5 seconds.
## - Emit `won` when every objective passes, `defeated` when time runs out.
##
## DEPENDENCIES:
## - Objective (row script), GridManager (export; room layout to check)
##
## USED BY:
## - RoomController (creates objectives, listens to won / defeated).
## - Scenes/UI/objective_manager.tscn, instanced in the dorm room.

## Asks the grid to re-emit grid_changed so objectives get a first check.
signal request_update
## The timer ran out before every objective was met.
signal defeated
## Every objective is met (the timer is stopped).
signal won

const OBJECTIVE_ROW_SCENE := preload("res://Scenes/UI/objective_display.tscn")
const LOW_TIME_SECONDS := 5
const TIMER_COLOR := Color("#634039")
const TIMER_WARNING_DIM := Color(0.35, 0.0, 0.0)
const TIMER_WARNING_BRIGHT := Color(1.0, 0.05, 0.05)

## The room whose layout the objectives check. Optional: without it only the
## grid passed to update_objectives is checked (no wall or tabletop items).
@export var grid_manager: GridManager

@onready var _objectives: VBoxContainer = $ObjectivesPanel/Objectives
@onready var _student_label: Label = $ObjectivesPanel/Objectives/Student
@onready var _timer_label: Label = $"ObjectivesPanel/Objectives/Remaining Time/Label"
@onready var _timer: Timer = $Timer


func _ready() -> void:
	_timer.timeout.connect(_on_timer_timeout)


func _process(_delta: float) -> void:
	var time_left: float = _timer.time_left
	_timer_label.text = "%02d:%02d" % [int(time_left / 60), int(time_left) % 60]
	var displayed_seconds := int(time_left)
	if displayed_seconds > 0 and displayed_seconds <= LOW_TIME_SECONDS:
		# Pulse once per second between dark and bright red.
		var pulse: float = (sin(Time.get_ticks_msec() / 1000.0 * TAU) + 1.0) / 2.0
		_timer_label.add_theme_color_override("font_color", TIMER_WARNING_DIM.lerp(TIMER_WARNING_BRIGHT, pulse))
	else:
		_timer_label.add_theme_color_override("font_color", TIMER_COLOR)


## Text describing the student whose room this level is.
func set_student(description: String) -> void:
	_student_label.text = description


## Starts the countdown (seconds) and triggers a first objective check.
func start(seconds: int) -> void:
	_timer.start(seconds)
	request_update.emit()


func stop_timer() -> void:
	_timer.stop()


## Room Design has no objectives: clear, stop and hide the panel.
func disable() -> void:
	reset_objectives()
	_timer.stop()
	hide()
	set_process(false)


## Adds one objective row. `check` returns true when the objective is met;
## `counter` (optional) returns progress toward `target` for the "n/target"
## label. Both are called as fn(grid, wall_grid).
func create_objective(description: String, check: Callable, counter: Callable = Callable(), target: int = 1) -> void:
	var row: Objective = OBJECTIVE_ROW_SCENE.instantiate()
	row.setup(description, check, counter, target)
	_objectives.add_child(row)


## Removes every objective row.
func reset_objectives() -> void:
	for child in _objectives.get_children():
		if child is Objective:
			child.queue_free()


## Re-checks every objective. Connected to GridManager.grid_changed.
func update_objectives(grid: Array) -> void:
	var wall_grid: Array = []
	var objective_grid: Array = grid
	if grid_manager != null:
		wall_grid = grid_manager.wall_grid
		# Tabletop decor shares its table's cell; overlay it so counts and
		# distance checks can see it.
		objective_grid = grid_manager.get_objective_grid()
	var objective_count := 0
	var completed := true
	for child in _objectives.get_children():
		if not child is Objective:
			continue
		objective_count += 1
		if not child.update(objective_grid, wall_grid):
			completed = false
	if objective_count == 0:
		return
	if completed:
		_timer.stop()
		won.emit()


func _on_timer_timeout() -> void:
	defeated.emit()
