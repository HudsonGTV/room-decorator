extends Control

const GAME_SCENE := "res://temp_scene.tscn"
const INTRO_SCENE := "res://intro_sequence.tscn"
const FURNITURE_PATH := "res://Assets/dorm_furniture_models/"
const TEMOC_TEXTURE := preload("res://temoc.png")
const FONT := preload("res://Assets/fonts/Fredoka/static/Fredoka-SemiBold.ttf")

const INK := Color("#634039")
const PEACH := Color("#FFC978")
const PINK := Color("#F9DEDE")
const CREAM := Color("#FFF7ED")
const SAGE := Color("#A6CE91")
const TEAL := Color("#76C8C4")
const ROSE := Color("#E6A0AA")

# Preview room: floor spans -ROOM_HALF..ROOM_HALF on X and Z. Walls sit on the
# west (x = -ROOM_HALF) and back (z = +ROOM_HALF) edges, matching the game room.
const ROOM_HALF := 6.0
const WALL_HEIGHT := 6.0
const CELL := 2.0
const CAMERA_TARGET := Vector3(0.0, 1.6, 0.0)
const CAMERA_DISTANCE := 30.0
const CAMERA_SWAY_DEGREES := 4.0

var _camera: Camera3D
var _sway_time := 0.0
var _temoc: TextureRect
var _title_card: PanelContainer
var _temoc_on_right := true

const TEMOC_SIZE := 90.0
const TEMOC_HIDDEN_Y := 24.0 # Top edge below the card's top: fully tucked behind it.
const TEMOC_PEEK_Y := -73.0 # Eyes and grin poke up over the card.

func _ready() -> void:
	AudioManager.set_gameplay_mode(false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_screen()

func _process(delta: float) -> void:
	_sway_time += delta
	if _camera != null:
		var yaw := deg_to_rad(-45.0 + sin(_sway_time * 0.35) * CAMERA_SWAY_DEGREES)
		var offset := Vector3(cos(yaw), 0.0, sin(yaw)) * CAMERA_DISTANCE
		offset.y = CAMERA_DISTANCE * 0.82
		_camera.look_at_from_position(CAMERA_TARGET + offset, CAMERA_TARGET, Vector3.UP)

# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

func _build_screen() -> void:
	var background := ColorRect.new()
	background.color = CREAM
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)

	# Outer card: rounded frame that clips both halves to its corners.
	var card := PanelContainer.new()
	card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = PINK
	card_style.set_corner_radius_all(28)
	card.add_theme_stylebox_override("panel", card_style)
	margin.add_child(card)

	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 0)
	card.add_child(halves)

	halves.add_child(_build_room_preview())
	halves.add_child(_build_menu_panel())

	# Border drawn on top so the 3D render doesn't cover it.
	var border := Panel.new()
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border_style := StyleBoxFlat.new()
	border_style.draw_center = false
	border_style.set_corner_radius_all(28)
	border_style.set_border_width_all(3)
	border_style.border_color = PINK.darkened(0.12)
	border.add_theme_stylebox_override("panel", border_style)
	margin.add_child(border)

func _build_room_preview() -> Control:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.size_flags_stretch_ratio = 3.0
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	viewport.gui_disable_input = true
	container.add_child(viewport)

	var room := Node3D.new()
	viewport.add_child(room)
	_build_room(room)
	return container

func _build_menu_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 2.0
	var style := StyleBoxFlat.new()
	style.bg_color = PINK
	style.content_margin_left = 40
	style.content_margin_right = 40
	style.content_margin_top = 36
	style.content_margin_bottom = 36
	panel.add_theme_stylebox_override("panel", style)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 18)
	panel.add_child(content)

	content.add_child(_build_title_card())

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 6
	content.add_child(spacer)

	content.add_child(_mode_button("Move-in Prep", "Beat the levels before Temoc arrives", PEACH, _start_levels))
	content.add_child(_mode_button("Room Design", "Decorate freely, no timer", SAGE, _start_free_decorating))
	return panel

func _build_title_card() -> Control:
	var title_card := PanelContainer.new()
	_title_card = title_card
	var style := StyleBoxFlat.new()
	style.bg_color = CREAM
	style.set_corner_radius_all(24)
	style.set_border_width_all(3)
	style.border_color = PINK.darkened(0.12)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 26
	style.content_margin_bottom = 26
	title_card.add_theme_stylebox_override("panel", style)

	var title := _label("Decorating My Dorm Before Temoc Eats Me", 34, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_constant_override("line_spacing", -4)
	title_card.add_child(title)

	# Temoc lives on a layer drawn behind the card's panel, so the card hides
	# him until he pops up over its top edge.
	var temoc_layer := Control.new()
	temoc_layer.show_behind_parent = true
	temoc_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_card.add_child(temoc_layer)

	_temoc = TextureRect.new()
	_temoc.texture = TEMOC_TEXTURE
	_temoc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_temoc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_temoc.size = Vector2(TEMOC_SIZE, TEMOC_SIZE)
	_temoc.pivot_offset = Vector2(TEMOC_SIZE * 0.5, TEMOC_SIZE)
	_temoc.position.y = 1000.0 # Off until the first peek positions him.
	_temoc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	temoc_layer.add_child(_temoc)
	_peek_cycle.call_deferred()
	return title_card

# One peek: pop up over the title card, wiggle, duck back down, wait, then
# repeat from the other side.
func _peek_cycle() -> void:
	if not is_instance_valid(_temoc):
		return
	# Wait for the containers to finish laying out before measuring the card.
	var layer := _temoc.get_parent() as Control
	while layer.size.x <= 0.0:
		await get_tree().process_frame
	await get_tree().process_frame
	# The layer sits inside the card's content margins; convert card-space
	# coordinates (origin at the card's top-left corner) into layer space.
	var layer_offset: Vector2 = layer.position
	var hidden_y := TEMOC_HIDDEN_Y - layer_offset.y
	var peek_y := TEMOC_PEEK_Y - layer_offset.y
	var margin := 34.0
	var card_x := _title_card.size.x - TEMOC_SIZE - margin if _temoc_on_right else margin
	_temoc.position = Vector2(card_x - layer_offset.x, hidden_y)
	_temoc.flip_h = not _temoc_on_right
	_temoc.rotation_degrees = 0.0
	var lean := 10.0 if _temoc_on_right else -10.0

	var tween := create_tween()
	tween.tween_interval(0.6)
	tween.tween_property(_temoc, "position:y", peek_y, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_temoc, "rotation_degrees", lean, 0.25).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_temoc, "rotation_degrees", -lean * 0.6, 0.35).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_temoc, "rotation_degrees", lean * 0.4, 0.3).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_temoc, "rotation_degrees", 0.0, 0.25).set_trans(Tween.TRANS_SINE)
	tween.tween_interval(0.6)
	tween.tween_property(_temoc, "position:y", hidden_y, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(2.2)
	tween.finished.connect(func() -> void:
		_temoc_on_right = not _temoc_on_right
		_peek_cycle()
	)

func _label(value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(18)
	style.set_border_width_all(3)
	style.border_color = color.darkened(0.18)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style

func _mode_button(caption: String, hint: String, color: Color, action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 92)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", _button_style(color))
	button.add_theme_stylebox_override("hover", _button_style(color.lightened(0.12)))
	button.add_theme_stylebox_override("pressed", _button_style(color.darkened(0.08)))
	button.pressed.connect(action)

	# Caption + hint stacked inside the button; labels ignore the mouse so the
	# button still receives hover and press.
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 0)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(stack)

	var caption_label := _label(caption, 28, INK)
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(caption_label)

	var hint_label := _label(hint, 15, INK.lightened(0.22))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(hint_label)
	return button

# ---------------------------------------------------------------------------
# 3D room preview built from the game's furniture models
# ---------------------------------------------------------------------------

func _build_room(room: Node3D) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = PINK.lightened(0.45)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.98, 0.976, 0.965)
	environment.ambient_light_energy = 0.8
	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	room.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.45
	sun.shadow_blur = 2.0
	room.add_child(sun)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 17.0
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	# Positive v_offset shifts the view up, which sits the room lower in the frame.
	_camera.v_offset = 1.0
	room.add_child(_camera)
	_process(0.0)

	_add_box(room, Vector3(ROOM_HALF * 2.0, 0.2, ROOM_HALF * 2.0), Vector3(0, -0.1, 0), Color("#E9B66F"))
	# Floorboards: alternating plank strips running along Z.
	var plank_count := 12
	var plank_width := ROOM_HALF * 2.0 / plank_count
	for i in plank_count:
		var plank_color := PEACH if i % 2 == 0 else PEACH.darkened(0.05)
		_add_box(room, Vector3(plank_width - 0.06, 0.02, ROOM_HALF * 2.0), Vector3(-ROOM_HALF + plank_width * (i + 0.5), 0.01, 0), plank_color)
	_add_box(room, Vector3(0.2, WALL_HEIGHT, ROOM_HALF * 2.0), Vector3(-ROOM_HALF - 0.1, WALL_HEIGHT * 0.5, 0), ROSE.lightened(0.15))
	_add_box(room, Vector3(ROOM_HALF * 2.0 + 0.2, WALL_HEIGHT, 0.2), Vector3(-0.1, WALL_HEIGHT * 0.5, ROOM_HALF + 0.1), PINK)
	# Baseboards
	_add_box(room, Vector3(0.12, 0.35, ROOM_HALF * 2.0), Vector3(-ROOM_HALF + 0.06, 0.175, 0), CREAM)
	_add_box(room, Vector3(ROOM_HALF * 2.0, 0.35, 0.12), Vector3(0, 0.175, ROOM_HALF - 0.06), CREAM)

	# Floor furniture: asset, cell-centre position, yaw (degrees).
	_place_floor(room, "ContemporaryCarpet", Vector3(1.0, 0.03, -0.5), 0.0)
	_place_floor(room, "Space-SavingSingleBed", Vector3(-5.0, 0.0, 1.5), 180.0)
	_place_floor(room, "LampWithoutStorage", Vector3(-5.0, 0.0, 5.0), 0.0)
	_place_floor(room, "TinyDeskForTinyLiving", Vector3(1.0, 0.0, 5.0), 90.0)
	_place_floor(room, "LovelyDiningChair", Vector3(1.0, 0.0, 3.2), 0.0)
	_place_floor(room, "PowerTowerBookcase", Vector3(4.6, 0.0, 5.0), 180.0)
	_place_floor(room, "VerticalMiniGarden", Vector3(-2.4, 0.0, 5.0), 180.0)
	_place_floor(room, "SirCumferenceCoffeeTable", Vector3(1.0, 0.03, -0.5), 0.0)
	_place_floor(room, "LovelyArmchair", Vector3(4.2, 0.0, -1.0), -90.0)

	# Wall pieces.
	_place_wall(room, "SimpleandCleanArt", false, 1.0, 4.0, 2.0)
	_place_wall(room, "TieredShelf", true, 1.5, 4.0, 2.0)
	_place_wall(room, "JustALittlePeek", true, -3.6, 0.0, 4.0)


func _add_box(parent: Node3D, box_size: Vector3, pos: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	parent.add_child(instance)

func _load_model(asset: String) -> Node3D:
	var scene := load(FURNITURE_PATH + asset + ".glb") as PackedScene
	if scene == null:
		push_warning("Title screen: missing furniture model %s" % asset)
		return null
	return scene.instantiate() as Node3D

func _model_bounds(model: Node3D) -> AABB:
	var points: Array[Vector3] = []
	_collect_bounds(model, Transform3D.IDENTITY, points)
	if points.is_empty():
		return AABB()
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	return bounds

func _collect_bounds(node: Node3D, parent_transform: Transform3D, points: Array[Vector3]) -> void:
	var node_transform := parent_transform * node.transform
	if node is MeshInstance3D:
		var box := (node as MeshInstance3D).get_aabb()
		for x in [box.position.x, box.end.x]:
			for y in [box.position.y, box.end.y]:
				for z in [box.position.z, box.end.z]:
					points.append(node_transform * Vector3(x, y, z))
	for child in node.get_children():
		if child is Node3D:
			_collect_bounds(child, node_transform, points)

# Fits a model into its in-game footprint (2 m cells) the same way the game's
# grid renderer does, then sits it on the floor at `pos`.
func _place_floor(parent: Node3D, asset: String, pos: Vector3, yaw: float) -> void:
	var model := _load_model(asset)
	if model == null:
		return
	var bounds := _model_bounds(model)
	var footprint := Item.footprint_for_asset(asset)
	var fit := minf(footprint.x * CELL / maxf(bounds.size.x, 0.001), footprint.y * CELL / maxf(bounds.size.z, 0.001))
	var visual_height := Item.visual_height_for_asset(asset)
	if visual_height > 0.0:
		fit = minf(fit, visual_height * CELL / maxf(bounds.size.y, 0.001))
	fit *= Item.render_scale_for_asset(asset)

	var holder := Node3D.new()
	holder.scale = Vector3.ONE * fit
	holder.position = Vector3(-(bounds.position.x + bounds.size.x * 0.5) * fit, -bounds.position.y * fit, -(bounds.position.z + bounds.size.z * 0.5) * fit)
	holder.add_child(model)

	var anchor := Node3D.new()
	anchor.position = pos
	anchor.rotation_degrees.y = yaw
	anchor.add_child(holder)
	parent.add_child(anchor)

# `on_west_wall` picks the wall; `along` is the horizontal position on that wall
# (world Z for the west wall, world X for the back wall); `height` is the
# bottom edge, `fit_size` the square the model is fitted into.
func _place_wall(parent: Node3D, asset: String, on_west_wall: bool, along: float, height: float, fit_size: float) -> void:
	var model := _load_model(asset)
	if model == null:
		return
	var bounds := _model_bounds(model)
	var fit := minf(fit_size / maxf(bounds.size.x, 0.001), fit_size / maxf(bounds.size.y, 0.001))
	if asset == "JustALittlePeek":
		fit = fit_size / maxf(bounds.size.y, 0.001)
	var depth := bounds.size.x * fit

	var holder := Node3D.new()
	holder.scale = Vector3.ONE * fit
	holder.position = Vector3(-(bounds.position.x + bounds.size.x * 0.5) * fit, -bounds.position.y * fit, -(bounds.position.z + bounds.size.z * 0.5) * fit)
	holder.add_child(model)

	var anchor := Node3D.new()
	if on_west_wall:
		anchor.position = Vector3(-ROOM_HALF + depth * 0.5, height, along)
		anchor.rotation_degrees.y = 0.0
	else:
		anchor.position = Vector3(along, height, ROOM_HALF - depth * 0.5)
		anchor.rotation_degrees.y = 90.0
	anchor.add_child(holder)
	parent.add_child(anchor)


# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------

func _start_levels() -> void:
	AudioManager.play_menu_sfx()
	get_tree().set_meta("free_decorate_demo", false)
	get_tree().change_scene_to_file(INTRO_SCENE)

func _start_free_decorating() -> void:
	AudioManager.play_menu_sfx()
	get_tree().set_meta("free_decorate_demo", true)
	get_tree().change_scene_to_file(GAME_SCENE)
