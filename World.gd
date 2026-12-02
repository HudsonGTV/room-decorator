extends Node3D
var jumpscare_scene = preload("res://jumpscare.tscn")
var level = 1
@export var free_decorate_demo: bool = true

# Daytime brightness. Lamps are off by day and the night look is set in
# RoomLighting, so lower these only if daytime should be dimmer.
@export_range(0.0, 1.5) var ambient_energy: float = 0.5	# general fill light
@export_range(0.0, 2.0) var sun_energy: float = 1.0		# the directional light

func _enter_tree() -> void:
	free_decorate_demo = bool(get_tree().get_meta("free_decorate_demo", free_decorate_demo))
	if get_tree().has_meta("free_decorate_demo"):
		get_tree().remove_meta("free_decorate_demo")
	PlayerProperties.free_build_mode = free_decorate_demo
	PlayerProperties.reset_player_state()

func _apply_room_lighting() -> void:
	var world_environment := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_environment != null and world_environment.environment != null:
		world_environment.environment.ambient_light_energy = ambient_energy
	var sun := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		sun.light_energy = sun_energy
	# The day/night blend starts from these values, so re-read them.
	var lighting := get_node_or_null("RoomLighting") as RoomLighting
	if lighting != null:
		lighting.capture_day()

func _ready():
	_apply_room_lighting()
	AudioManager.set_gameplay_mode(not free_decorate_demo)
	if free_decorate_demo:
		$Floor.initialize_grid()
		if RoomSave.load_room($Floor, $GameUI.get_catalog_items()):
			$Camera3D.state_changed.emit()
			$GameUI.update_message("Welcome back! Your saved room is loaded.")
			if RoomSave.saved_night():
				$RoomLighting.set_night(true, false)
		$ObjectiveManager.reset_objectives()
		$ObjectiveManager/Timer.stop()
		$ObjectiveManager.hide()
		$ObjectiveManager.set_process(false)
		return
	next_level()

func next_level() -> void:
	# defeated() turns placement off for the jumpscare; every level starts with
	# it back on and nothing selected from the previous attempt.
	var placer: ItemPlacer = $Camera3D
	placer.input_enabled = true
	placer.selected_item = null
	placer.clear_selection()
	var level_dict = Levels.get_level(level)
	var funcs = level_dict.get("funcs")
	var count_funcs = level_dict.get("count_funcs", [])
	var targets = level_dict.get("targets", [])
	var descr = level_dict.get("descriptions")
	$ObjectiveManager.set_student(level_dict.get("student", ""))
	$Floor.initialize_grid()
	$ObjectiveManager.reset_objectives()
	for i in range(len(funcs)):
		var count_fn: Callable = count_funcs[i] if i < count_funcs.size() else Callable()
		var target: int = targets[i] if i < targets.size() else 1
		$ObjectiveManager.create_objective(descr[i], funcs[i], count_fn, target)
	_place_default_items()
	level = level + 1
	$ObjectiveManager.start(level_dict.get("time"))

func reset_room_to_default() -> void:
	$Floor.reset_grid()
	_place_default_items()

func _place_default_items() -> void:
	var floor: GridManager = $Floor
	var defaults: Array[Dictionary] = [
		{"name": "MurphyBed", "origin": Vector2i(0, 5), "direction": Item.EAST},
		{"name": "LovelyLoveseat", "origin": Vector2i(1, 2), "direction": Item.SOUTH},
		{"name": "MediaMarathoner_AllontheWall", "origin": Vector2i(1, 0), "direction": Item.NORTH}
	]
	for data in defaults:
		var item := _make_default_item(data.name)
		if item == null:
			continue
		item.direction = data.direction
		if not floor.set_cell(floor.grid_to_worldcoords(data.origin), item):
			push_warning("Could not place default furniture: " + item.name)

	var wall_art := _make_default_item("JustALittlePeek")
	if wall_art != null and not floor.set_wall_item(GridManager.WALL_BACK, Vector2i(26, 0), wall_art):
		push_warning("Could not place default wall art")

func _make_default_item(asset_name: String) -> Item:
	var model := load("res://Assets/dorm_furniture_models/" + asset_name + ".glb") as PackedScene
	if model == null:
		push_warning("Missing default furniture model: " + asset_name)
		return null
	var item := Item.new(asset_name, 0.0, "NEW", "", 0, model, GameUI.get_category(asset_name))
	item.footprint_blocks = Item.footprint_for_asset(asset_name)
	item.visual_height_blocks = Item.visual_height_for_asset(asset_name)
	item.stretch_width_to_footprint = Item.should_stretch_width(asset_name)
	item.visual_axis_scale = Item.visual_scale_for_asset(asset_name)
	item.render_scale_multiplier = Item.render_scale_for_asset(asset_name)
	item.floor_contact_offset = Item.floor_offset_for_asset(asset_name)
	item.placement_type = Item.placement_type_for_asset(asset_name)
	item.wall_footprint = Item.wall_footprint_for_asset(asset_name)
	item.wall_vertical_alignment = Item.wall_vertical_alignment_for_asset(asset_name)
	return item
	
	
func defeated() -> void:
	if get_node_or_null("Jumpscare") != null:
		return
	var timer = get_node_or_null("ObjectiveManager/Timer")
	if timer != null:
		timer.stop()
	if has_node("Camera3D"):
		$Camera3D.input_enabled = false
	var jump = jumpscare_scene.instantiate()
	jump.name = "Jumpscare"
	add_child(jump)
	jump.scare()
	get_tree().paused = true

func restart_level() -> void:
	get_tree().paused = false
	Fader.hide_restart_button()
	var jump = get_node_or_null("Jumpscare")
	if jump != null:
		jump.queue_free()
	# The jumpscare fades the level music out; bring it back for the retry.
	AudioManager.restore_gameplay_after_scare()
	level = maxi(1, level - 1)
	PlayerProperties.reset_balance()
	$Camera3D.state_changed.emit()
	await Fader.fade_from_black(0.5)
	next_level()
	
func won() -> void:
	Fader.show_finish_button()

func finish_level() -> void:
	Fader.hide_restart_button()
	if level - 1 >= Levels.LEVELCOUNT:
		await Fader.show_winning_screen("You survived Temoc. For now.")
		return
	next_level()
