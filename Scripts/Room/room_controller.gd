class_name RoomController
extends Node3D

## PURPOSE:
## Root script of the dorm room scene. Sets the room up for the chosen mode
## and runs the Move-in Prep level flow.
##
## RESPONSIBILITIES:
## - Pick the mode (Room Design or Move-in Prep) requested by SceneRouter.
## - Room Design: load the saved room, hide objectives, no timer.
## - Move-in Prep: load each level's objectives and timer, place the level's
##   default furniture, and handle win (Finish button -> next level / victory
##   screen) and loss (jumpscare -> Restart / Home).
## - Apply the daytime light energies from the Inspector.
##
## SIGNAL FLOW:
## GridManager.grid_changed -> ObjectiveManager.update_objectives
## ObjectiveManager.won / defeated -> this script
## Fader's Restart / Finish buttons -> restart_level() / finish_level()
## ItemPlacer.reset_room() -> reset_room_to_default() (Move-in Prep only)
##
## DEPENDENCIES:
## - GridManager, ItemPlacer, GameUI, ObjectiveManager, RoomLighting (children),
##   Levels, ItemCatalog, RoomSave, PlayerProperties, SceneRouter,
##   AudioManager and Fader (autoloads), Scenes/UI/jumpscare.tscn
##
## USED BY:
## - Scenes/Rooms/dorm_room.tscn (root node)

const JUMPSCARE_SCENE := preload("res://Scenes/UI/jumpscare.tscn")
const VICTORY_MESSAGE := "You survived Temoc. For now."

## Furniture every level starts with: asset name, origin cell, facing.
const DEFAULT_FURNITURE := [
	{"name": "MurphyBed", "origin": Vector2i(0, 5), "direction": Item.EAST},
	{"name": "LovelyLoveseat", "origin": Vector2i(1, 2), "direction": Item.SOUTH},
	{"name": "MediaMarathoner_AllontheWall", "origin": Vector2i(1, 0), "direction": Item.NORTH},
]
## Wall art every level starts with: asset name, wall, wall cell.
const DEFAULT_WALL_ART := {"name": "JustALittlePeek", "side": GridManager.WALL_BACK, "origin": Vector2i(26, 0)}

## Mode used when the scene is run directly from the editor. When started from
## the title screen, SceneRouter's choice overrides this.
@export var free_decorate_demo: bool = true

## Daytime brightness. Lamps are off by day and the night look is defined in
## RoomLighting, so lower these only if daytime itself should be dimmer.
@export_range(0.0, 1.5) var ambient_energy: float = 0.5	# general fill light
@export_range(0.0, 2.0) var sun_energy: float = 1.0		# the directional light

## The next level number to load (1-based). next_level() advances it.
var level := 1

@onready var grid_manager: GridManager = $Floor
@onready var placer: ItemPlacer = $ItemPlacer
@onready var game_ui: GameUI = $GameUI
@onready var objective_manager: ObjectiveManager = $ObjectiveManager
@onready var lighting: RoomLighting = $RoomLighting
@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $DirectionalLight3D


func _enter_tree() -> void:
	# Runs before any child's _ready, so the HUD and shop see the right mode.
	free_decorate_demo = SceneRouter.take_free_mode(get_tree(), free_decorate_demo)
	PlayerProperties.free_build_mode = free_decorate_demo
	PlayerProperties.reset_player_state()


func _ready() -> void:
	_apply_daytime_lighting()
	AudioManager.set_gameplay_mode(not free_decorate_demo)
	if free_decorate_demo:
		_start_room_design()
	else:
		next_level()


func _start_room_design() -> void:
	grid_manager.initialize_grid()
	if RoomSave.load_room(grid_manager, game_ui.get_catalog_items()):
		placer.state_changed.emit()
		game_ui.update_message("Welcome back! Your saved room is loaded.")
		if RoomSave.saved_night():
			lighting.set_night(true, false)
	objective_manager.disable()


func _apply_daytime_lighting() -> void:
	if world_environment.environment != null:
		world_environment.environment.ambient_light_energy = ambient_energy
	sun.light_energy = sun_energy
	# The day/night blend starts from these values, so re-read them.
	lighting.capture_day()


# ---------------------------------------------------------------------------
# Level flow (Move-in Prep)
# ---------------------------------------------------------------------------

## Loads level `level`: fresh room with default furniture, new objectives,
## timer started. Then advances `level`.
func next_level() -> void:
	# The jumpscare turns placement off; every level starts with it back on
	# and nothing selected from the previous attempt.
	placer.input_enabled = true
	placer.selected_item = null
	placer.clear_selection()
	var level_data := Levels.get_level(level)
	var checks: Array = level_data.get("funcs")
	var counters: Array = level_data.get("count_funcs", [])
	var targets: Array = level_data.get("targets", [])
	var descriptions: Array = level_data.get("descriptions")
	objective_manager.set_student(level_data.get("student", ""))
	grid_manager.initialize_grid()
	objective_manager.reset_objectives()
	for i in range(len(checks)):
		var counter: Callable = counters[i] if i < counters.size() else Callable()
		var target: int = targets[i] if i < targets.size() else 1
		objective_manager.create_objective(descriptions[i], checks[i], counter, target)
	_place_default_furniture()
	level += 1
	objective_manager.start(level_data.get("time"))


## Reset Room in Move-in Prep: back to the level's starting furniture.
## Called by ItemPlacer.reset_room.
func reset_room_to_default() -> void:
	grid_manager.reset_grid()
	_place_default_furniture()


## Fader's Restart button after a loss: replay the level that was lost.
func restart_level() -> void:
	get_tree().paused = false
	Fader.hide_end_buttons()
	var jump := get_node_or_null("Jumpscare")
	if jump != null:
		jump.queue_free()
	# The jumpscare fades the level music out; bring it back for the retry.
	AudioManager.restore_gameplay_after_scare()
	level = maxi(1, level - 1)
	PlayerProperties.reset_balance()
	placer.state_changed.emit()
	await Fader.fade_from_black(0.5)
	next_level()


## Fader's Finish button after a win: next level, or the victory screen.
func finish_level() -> void:
	Fader.hide_end_buttons()
	if level - 1 >= Levels.LEVEL_COUNT:
		await Fader.show_winning_screen(VICTORY_MESSAGE)
		return
	next_level()


## All objectives met: offer the Finish button.
func _on_objective_manager_won() -> void:
	Fader.show_finish_button()


## Time ran out: lock editing and play the jumpscare (which then shows the
## Restart / Home buttons).
func _on_objective_manager_defeated() -> void:
	if get_node_or_null("Jumpscare") != null:
		return
	objective_manager.stop_timer()
	placer.input_enabled = false
	var jump := JUMPSCARE_SCENE.instantiate()
	jump.name = "Jumpscare"
	add_child(jump)
	jump.scare()
	get_tree().paused = true


func _place_default_furniture() -> void:
	for data in DEFAULT_FURNITURE:
		var item := _make_default_item(data.name)
		if item == null:
			continue
		item.direction = data.direction
		if not grid_manager.set_cell(grid_manager.grid_to_worldcoords(data.origin), item):
			push_warning("Could not place default furniture: " + item.name)
	var wall_art := _make_default_item(DEFAULT_WALL_ART.name)
	if wall_art != null and not grid_manager.set_wall_item(DEFAULT_WALL_ART.side, DEFAULT_WALL_ART.origin, wall_art):
		push_warning("Could not place default wall art")


## Default furniture is free (price 0, id 0) and isn't part of the inventory.
func _make_default_item(asset_name: String) -> Item:
	var model := load(ItemCatalog.FURNITURE_PATH + asset_name + ".glb") as PackedScene
	if model == null:
		push_warning("Missing default furniture model: " + asset_name)
		return null
	return ItemCatalog.make_furniture(asset_name, 0.0, 0, model)
