extends SceneTree

## PURPOSE:
## Headless smoke test that drives the real game scenes and prints a
## deterministic transcript of what happened. Run it before and after a change
## and diff the two transcripts to catch behavior regressions.
##
## HOW TO RUN (from the project folder):
##   godot --headless --path . -s res://Tests/smoke_test.gd
## Lines starting with "T|" are the transcript; "FAIL|" lines are hard failures.
##
## WARNING:
## Room Design saves to user://room_design_save.json. This test deletes and
## rewrites that file, so back up your own save first (see docs/ARCHITECTURE.md).
##
## WHAT IT COVERS:
## - Every script, scene, resource and shader loads.
## - Title screen and intro sequence run.
## - Room Design: shop purchase, floor/rug/tabletop/wall placement through the
##   real click handlers, drag-move, rotate, delete, wallpaper, night lighting,
##   save, reset and reload.
## - Move-in Prep: level objectives, win -> next level, defeat -> jumpscare ->
##   restart.
##
## The test finds nodes by what they can do (has_method) rather than by node
## path, so it keeps working when scenes are reorganized.

const SAVE_PATH := "user://room_design_save.json"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_all_resources_load()
	await _test_title_screen()
	await _test_intro()
	await _test_free_mode()
	await _test_reload_saved_room()
	await _test_level_mode()
	print("T|DONE failures=%d" % _failures)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	quit(1 if _failures > 0 else 0)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _t(line: String) -> void:
	print("T|" + line)


func _fail(line: String) -> void:
	_failures += 1
	print("FAIL|" + line)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _find_file(dir_path: String, file_name: String) -> String:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return ""
	for f in dir.get_files():
		if f == file_name:
			return dir_path.path_join(f)
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue
		var found := _find_file(dir_path.path_join(sub), file_name)
		if found != "":
			return found
	return ""


func _scene_path(candidates: Array) -> String:
	for name in candidates:
		var path := _find_file("res://", name)
		if path != "":
			return path
	return ""


func _find_by_method(root: Node, method: String) -> Node:
	if root.has_method(method):
		return root
	for child in root.get_children():
		var found := _find_by_method(child, method)
		if found != null:
			return found
	return null


func _r(v: float) -> String:
	return "%.3f" % v


func _v3(v: Vector3) -> String:
	return "(%s,%s,%s)" % [_r(v.x), _r(v.y), _r(v.z)]


func _catalog_item(game_ui: Node, item_name: String) -> Item:
	for item in game_ui.get_catalog_items():
		if item.name == item_name:
			return item
	_fail("catalog item missing: " + item_name)
	return null


## Feeds an event through Godot's real input pipeline and lets it propagate.
func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await _frames(2)


func _find_button(root: Node, text: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return node
	_fail("button missing: " + text)
	return null


func _mouse_button(index: MouseButton, pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = index
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	ev.factor = 1.0
	return ev


func _screen_pos(camera: Camera3D, world: Vector3) -> Vector2:
	return camera.unproject_position(world)


# ---------------------------------------------------------------------------
# Resource loading
# ---------------------------------------------------------------------------

func _check_all_resources_load() -> void:
	var paths: Array[String] = []
	_collect_resources("res://", paths)
	paths.sort()
	for path in paths:
		var res := ResourceLoader.load(path)
		if res == null:
			_fail("could not load " + path)
		elif res is GDScript and not (res as GDScript).can_instantiate() and not path.ends_with("smoke_test.gd"):
			_fail("script does not compile " + path)
	_t("resources checked=%d" % paths.size())


func _collect_resources(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f in dir.get_files():
		if f.get_extension() in ["gd", "tscn", "tres", "gdshader"]:
			out.append(dir_path.path_join(f))
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue
		_collect_resources(dir_path.path_join(sub), out)


# ---------------------------------------------------------------------------
# Menus
# ---------------------------------------------------------------------------

func _test_title_screen() -> void:
	var path := _scene_path(["title_screen.tscn"])
	if change_scene_to_file(path) != OK:
		_fail("title screen did not open")
		return
	await _frames(20)
	_t("title scene=%s children=%d" % [current_scene.name, current_scene.get_child_count()])
	_dump_controls(current_scene, "title")


func _test_intro() -> void:
	var path := _scene_path(["intro_sequence.tscn"])
	if change_scene_to_file(path) != OK:
		_fail("intro did not open")
		return
	await _frames(10)
	_dump_controls(current_scene, "intro")


# ---------------------------------------------------------------------------
# Room Design (free mode)
# ---------------------------------------------------------------------------

func _open_room(free_mode: bool) -> Node:
	paused = false
	set_meta("free_decorate_demo", free_mode)
	var path := _scene_path(["dorm_room.tscn", "temp_scene.tscn"])
	if change_scene_to_file(path) != OK:
		_fail("room scene did not open")
		return null
	await _frames(12)
	return current_scene


func _test_free_mode() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	var room := await _open_room(true)
	if room == null:
		return
	var game_ui := _find_by_method(room, "get_catalog_items")
	var placer := _find_by_method(room, "choose_item")
	var grid := _find_by_method(room, "set_cell")
	var camera := room.get_viewport().get_camera_3d()
	_t("free balance=%d unlimited=%s" % [PlayerProperties.balance, PlayerProperties.has_unlimited_inventory()])
	_dump_catalog(game_ui)
	_dump_controls(game_ui, "free_ui")

	# Shop: open, buy, close.
	var shop := _find_by_method(room, "open_shop")
	shop.open_shop()
	await _frames(2)
	_dump_controls(shop, "shop")
	for item_name in ["SirCumferenceCoffeeTable", "BotanicalBookends", "ContemporaryCarpet",
			"LovelyLoveseat", "TieredShelf", "LampWithoutStorage", "Mint", "TinyDeskForTinyLiving"]:
		var item := _catalog_item(game_ui, item_name)
		shop.on_item_clicked({"item": item, "name": item.name, "price": item.price})
		shop.confirm_purchase()
		shop.purchase_dialog.hide()
		_t("bought %s ok=%s balance=%d qty=%d" % [item_name, str(shop.status_label.text), PlayerProperties.balance, PlayerProperties.get_quantity(item.id)])
	shop.close_shop()

	# Floor placement through the real click handler.
	var place := func(item_name: String, cell: Vector2i, rotations: int = 0, shift: bool = false) -> void:
		var item := _catalog_item(game_ui, item_name)
		placer.choose_item(item)
		for i in rotations:
			placer.rotate_selected()
		var pos := _screen_pos(camera, grid.grid_to_worldcoords(cell))
		placer.handle_left_click(pos, shift)
		_t("place %s at %s -> qty=%d" % [item_name, str(cell), PlayerProperties.get_quantity(item.id)])
	place.call("ContemporaryCarpet", Vector2i(3, 3))
	place.call("SirCumferenceCoffeeTable", Vector2i(3, 3))
	place.call("BotanicalBookends", Vector2i(3, 3))
	place.call("LovelyLoveseat", Vector2i(2, 6), 1)
	place.call("LampWithoutStorage", Vector2i(6, 6))
	place.call("TinyDeskForTinyLiving", Vector2i(5, 1))
	# Tabletop decor directly through the grid API (table first, then decor on it).
	var table := (_catalog_item(game_ui, "NotATableEnd").duplicate() as Item)
	grid.set_cell(grid.grid_to_worldcoords(Vector2i(0, 0)), table)
	var decor := (_catalog_item(game_ui, "TheModernDeskLamp").duplicate() as Item)
	grid.set_cell(grid.grid_to_worldcoords(Vector2i(0, 0)), decor)
	var couch := (_catalog_item(game_ui, "MurphyLoveSeat").duplicate() as Item)
	grid.set_cell(grid.grid_to_worldcoords(Vector2i(0, 3)), couch)
	grid.rotate_item(Vector2i(0, 3), couch)
	grid.move_item(Vector2i(0, 0), Vector2i(1, 0), table)
	_dump_room(grid, "after_place")

	# Wall placement on the back wall.
	var shelf := _catalog_item(game_ui, "TieredShelf")
	placer.choose_item(shelf)
	placer.handle_left_click(_screen_pos(camera, Vector3(2.0, 4.0, 7.99)))
	_dump_room(grid, "after_wall")

	# Select + drag the lamp one cell, then rotate and delete the desk.
	var lamp_pos := _screen_pos(camera, grid.grid_to_worldcoords(Vector2i(6, 6)))
	placer.handle_left_click(lamp_pos)
	placer.drag_item(_screen_pos(camera, grid.grid_to_worldcoords(Vector2i(6, 4))))
	placer.finish_drag()
	placer.handle_left_click(_screen_pos(camera, grid.grid_to_worldcoords(Vector2i(5, 1))))
	placer.finish_drag()
	placer.rotate_selected()
	_dump_room(grid, "after_move_rotate")
	placer.delete_selected()
	_t("after delete desk qty=%d" % PlayerProperties.get_quantity(_catalog_item(game_ui, "TinyDeskForTinyLiving").id))
	# Drag the wall shelf to the west wall.
	placer.handle_left_click(_screen_pos(camera, Vector3(2.0, 4.0, 7.99)))
	placer.drag_item(_screen_pos(camera, Vector3(-7.99, 3.0, 2.0)))
	placer.finish_drag()
	_dump_room(grid, "after_delete_wallmove")

	# Build menu: open it, show a furniture tab and the wallpaper tab.
	var build_button := _find_button(game_ui, "Build")
	build_button.pressed.emit()
	await _frames(2)
	_find_button(game_ui, "Shelf").pressed.emit()
	await _frames(2)
	_dump_controls(game_ui, "build_shelf")
	_find_button(game_ui, "Wallpaper").pressed.emit()
	await _frames(2)
	_dump_controls(game_ui, "build_wallpaper")
	build_button.pressed.emit()

	# Real input events through the viewport: camera zoom/pan/home, then an
	# R key and a left click that the placer must receive.
	var center := Vector2(640, 360)
	await _send(_mouse_button(MOUSE_BUTTON_WHEEL_UP, true, center))
	await _send(_mouse_button(MOUSE_BUTTON_WHEEL_UP, false, center))
	_t("camera after zoom size=%s pos=%s" % [_r(camera.size), _v3(camera.global_position)])
	await _send(_mouse_button(MOUSE_BUTTON_MIDDLE, true, center))
	var motion := InputEventMouseMotion.new()
	motion.position = center + Vector2(40, 10)
	motion.relative = Vector2(40, 10)
	motion.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	await _send(motion)
	await _send(_mouse_button(MOUSE_BUTTON_MIDDLE, false, center))
	_t("camera after pan pos=%s" % _v3(camera.global_position))
	var home_key := InputEventKey.new()
	home_key.keycode = KEY_HOME
	home_key.pressed = true
	await _send(home_key)
	_t("camera after home size=%s pos=%s" % [_r(camera.size), _v3(camera.global_position)])
	var pouffe := _catalog_item(game_ui, "LovelyLoveseat")
	placer.choose_item(pouffe)
	var r_key := InputEventKey.new()
	r_key.keycode = KEY_R
	r_key.pressed = true
	await _send(r_key)
	var click_pos: Vector2 = room.get_viewport().get_screen_transform() * _screen_pos(camera, grid.grid_to_worldcoords(Vector2i(2, 5)))
	await _send(_mouse_button(MOUSE_BUTTON_LEFT, true, click_pos))
	await _send(_mouse_button(MOUSE_BUTTON_LEFT, false, click_pos))
	_t("input place qty=%d" % PlayerProperties.get_quantity(pouffe.id))
	_dump_room(grid, "after_input")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	await _send(esc)

	# Wallpaper and night mode.
	var mint := _catalog_item(game_ui, "Mint")
	var wallpaper_ui := _find_by_method(room, "apply_wallpaper")
	wallpaper_ui.apply_wallpaper(mint)
	var lighting := _find_by_method(room, "toggle")
	lighting.set_night(true, false)
	await _frames(2)
	var wall_mats: Array = []
	for wall_name in ["Rightwall", "LeftWall", "RWBase", "LWBase"]:
		var wall := room.get_node(wall_name) as MeshInstance3D
		var mat := wall.material_override as StandardMaterial3D
		wall_mats.append("%s=%s" % [wall_name, mat.albedo_color.to_html(false) if mat != null else "none"])
	_t("wall materials: " + " ".join(wall_mats))
	_t("wall_color=%s night=%s lamp_energy=%s" % [grid.get_wall_color_html(), lighting.is_night, _r(RoomLighting.lamp_energy)])
	_dump_lights(grid)
	_dump_controls(game_ui, "free_ui_night")

	# Save; the next test reloads it.
	game_ui.save_room()
	var saved := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed = JSON.parse_string(saved)
	_t("saved=" + JSON.stringify(parsed, "", true))

	# Reset clears the room and refunds.
	placer.reset_room()
	_dump_room(grid, "after_reset")
	_t("after reset balance=%d" % PlayerProperties.balance)


func _test_reload_saved_room() -> void:
	var room := await _open_room(true)
	if room == null:
		return
	var grid := _find_by_method(room, "set_cell")
	var lighting := _find_by_method(room, "toggle")
	_t("reloaded balance=%d night=%s wall=%s" % [PlayerProperties.balance, lighting.is_night, grid.get_wall_color_html()])
	_dump_room(grid, "reloaded")


# ---------------------------------------------------------------------------
# Move-in Prep (level mode)
# ---------------------------------------------------------------------------

func _test_level_mode() -> void:
	var room := await _open_room(false)
	if room == null:
		return
	var game_ui := _find_by_method(room, "get_catalog_items")
	var grid := _find_by_method(room, "set_cell")
	var objectives := _find_by_method(room, "create_objective")
	_t("level balance=%d unlimited=%s" % [PlayerProperties.balance, PlayerProperties.has_unlimited_inventory()])
	_dump_controls(game_ui, "level_ui")
	_dump_room(grid, "level1_defaults")
	_dump_objectives(objectives, "level1_start")

	# Satisfy level 1: 3 shelves + a desk.
	for cell in [Vector2i(7, 7), Vector2i(6, 7), Vector2i(5, 7)]:
		var shelf := (_catalog_item(game_ui, "PowerTowerBookcase").duplicate() as Item)
		grid.set_cell(grid.grid_to_worldcoords(cell), shelf)
	await _frames(1)
	_dump_objectives(objectives, "level1_shelves")
	var desk := (_catalog_item(game_ui, "TinyDeskForTinyLiving").duplicate() as Item)
	grid.set_cell(grid.grid_to_worldcoords(Vector2i(7, 3)), desk)
	await _frames(2)
	_dump_objectives(objectives, "level1_done")
	_t("finish button=%s" % (root.get_node("Fader").get_node_or_null("FinishButton") != null))

	room.finish_level()
	await _frames(3)
	_dump_objectives(objectives, "level2_start")
	_dump_room(grid, "level2_defaults")

	# Lose level 2.
	room.call("_on_objective_manager_defeated" if room.has_method("_on_objective_manager_defeated") else "defeated")
	await create_timer(1.6, true).timeout
	await _frames(2)
	_t("after defeat paused=%s restart=%s home=%s" % [paused, root.get_node("Fader").get_node_or_null("RestartButton") != null, root.get_node("Fader").get_node_or_null("HomeButton") != null])
	room.restart_level()
	await create_timer(0.8, true).timeout
	await _frames(2)
	_t("after restart paused=%s jumpscare=%s balance=%d" % [paused, room.get_node_or_null("Jumpscare") != null, PlayerProperties.balance])
	_dump_objectives(objectives, "level2_restart")


# ---------------------------------------------------------------------------
# Dumps
# ---------------------------------------------------------------------------

func _dump_catalog(game_ui: Node) -> void:
	var by_type := {}
	for item in game_ui.get_catalog_items():
		var key: String = item.item_type
		if not by_type.has(key):
			by_type[key] = []
		by_type[key].append("%s#%d$%d/%s/%s/%s" % [item.name, item.id, int(item.price), item.placement_type, str(item.footprint_blocks), _r(item.light_radius)])
	for key in by_type:
		_t("catalog %s: %s" % [key, ", ".join(by_type[key])])


func _dump_room(grid: Node, label: String) -> void:
	var floor_items: Array = []
	var seen := {}
	for layer in [grid.rug_underlay, grid.grid, grid.tabletop_items]:
		for column in layer:
			for item in column:
				if item != null and not seen.has(item):
					seen[item] = true
					floor_items.append("%s@%s d%d top=%s" % [item.name, str(item.grid_origin), item.direction, item.on_tabletop])
	for side in grid.wall_grid:
		for column in side:
			for item in column:
				if item != null and not seen.has(item):
					seen[item] = true
					floor_items.append("%s@wall%d%s" % [item.name, item.wall_side, str(item.wall_origin)])
	_t("room %s: %s" % [label, " | ".join(floor_items)])
	var objects: Array = []
	for child in grid.get_children():
		if child is Node3D and child.visible and child.get_child_count() > 0 and not (child is MeshInstance3D):
			objects.append("%s r%s" % [_v3(child.position), _r(child.rotation_degrees.y)])
	objects.sort()
	_t("objects %s: %s" % [label, " | ".join(objects)])


func _dump_lights(grid: Node) -> void:
	var lights: Array = []
	for light in grid.find_children("*", "OmniLight3D", true, false):
		lights.append("%s e=%s r=%s vis=%s" % [_v3((light as Node3D).global_position), _r(light.light_energy), _r(light.omni_range), light.visible])
	_t("lights: " + " | ".join(lights))


func _dump_objectives(manager: Node, label: String) -> void:
	var rows: Array = []
	for obj in manager.find_children("*", "PanelContainer", true, false):
		var desc := obj.get_node_or_null("Hbox/Description") as Label
		var frac := obj.get_node_or_null("Hbox/VBoxContainer/Fraction") as Label
		if desc != null and not obj.is_queued_for_deletion():
			rows.append("%s=%s" % [desc.text, frac.text])
	var student := manager.find_child("Student", true, false) as Label
	_t("objectives %s: student=%s | %s" % [label, student.text if student != null else "?", " | ".join(rows)])


func _dump_controls(root: Node, label: String) -> void:
	var rows: Array = []
	_collect_controls(root, rows)
	_t("ui %s count=%d" % [label, rows.size()])
	for row in rows:
		_t("ui %s %s" % [label, row])


func _collect_controls(node: Node, rows: Array) -> void:
	if node is Control and (node as Control).is_visible_in_tree():
		var c := node as Control
		var text := ""
		if c is Button or c is Label:
			text = c.text
		var r := c.get_global_rect()
		rows.append("%s '%s' [%d,%d %dx%d]" % [c.get_class(), text.replace("\n", "/"), r.position.x, r.position.y, r.size.x, r.size.y])
	for child in node.get_children():
		_collect_controls(child, rows)
