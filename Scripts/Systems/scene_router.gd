class_name SceneRouter
extends RefCounted

## PURPOSE:
## One place for every scene path and every scene change in the game, plus the
## flag that tells the dorm room which mode to start in.
##
## FLOW:
##   Title screen --"Room Design"--> Dorm room (free mode)
##   Title screen --"Move-in Prep"--> Intro --> Dorm room (level mode)
##   Dorm room / end screens --"Home"--> Title screen
##
## The mode travels as metadata on the SceneTree because change_scene_to_file
## can't pass arguments. RoomController reads (and clears) it on entry.
##
## DEPENDENCIES:
## - None.
##
## USED BY:
## - TitleScreen, IntroSequence, GameUI, Fader, RoomController

const TITLE_SCENE := "res://Scenes/Main/title_screen.tscn"
const INTRO_SCENE := "res://Scenes/Main/intro_sequence.tscn"
const DORM_ROOM_SCENE := "res://Scenes/Rooms/dorm_room.tscn"

## SceneTree metadata key: true = Room Design, false = Move-in Prep.
const FREE_MODE_META := "free_decorate_demo"


## Opens the dorm room for free decorating (Room Design).
static func start_room_design(tree: SceneTree) -> void:
	tree.set_meta(FREE_MODE_META, true)
	tree.change_scene_to_file(DORM_ROOM_SCENE)


## Starts the level mode (Move-in Prep) with the intro briefing.
static func start_move_in_prep(tree: SceneTree) -> void:
	tree.set_meta(FREE_MODE_META, false)
	tree.change_scene_to_file(INTRO_SCENE)


## Leaves the intro for the first level.
static func start_levels(tree: SceneTree) -> void:
	tree.change_scene_to_file(DORM_ROOM_SCENE)


static func go_to_title(tree: SceneTree) -> void:
	tree.change_scene_to_file(TITLE_SCENE)


## Reads the requested mode and clears it so it can't leak into a later visit.
## Returns `fallback` when no mode was requested (e.g. running the room scene
## directly from the editor).
static func take_free_mode(tree: SceneTree, fallback: bool) -> bool:
	var free_mode := bool(tree.get_meta(FREE_MODE_META, fallback))
	if tree.has_meta(FREE_MODE_META):
		tree.remove_meta(FREE_MODE_META)
	return free_mode
