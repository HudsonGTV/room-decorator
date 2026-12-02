extends MeshInstance3D
class_name GridManager
 
# grid config
# The floor is 16 m square, so 2 m cells keep the 8 x 8 grid aligned with it
# against the real dimensions of the imported furniture models.
const GRID_SIZE = 8
const CELL_SIZE = 2.0
 
var grid: Array = []
var cubes: Array = []
var rug_underlay: Array = []
var rug_objects: Array = []
var tabletop_items: Array = []
var tabletop_objects: Array = []
var tabletop_heights: Array = []
const WALL_CELL_SIZE := 0.5
const WALL_GRID_WIDTH := int(GRID_SIZE * CELL_SIZE / WALL_CELL_SIZE)
const WALL_HEIGHT_CELLS := 15 # The visible wall is approximately 7.6 m tall.
const WALL_BACK := 0 # z = +room edge, horizontal axis is world X
const WALL_WEST := 1 # x = -room edge, horizontal axis is world Z
const WALL_BACK_YAW := 90.0 # Right/back wall: turn 90 degrees left from its base orientation.
const WALL_WEST_YAW := 360.0 # Add 180 degrees to the previous left-wall orientation.
var wall_grid: Array = []
var wall_objects: Array = []
 
# ---------------- WALLPAPER ----------------
# The room's wall meshes are siblings of the Floor node in the world scene.
# Both visible walls (and their thick bases) get the same override material.
const WALL_NODE_NAMES := ["Rightwall", "LeftWall", "RWBase", "LWBase"]
const FALLBACK_WALL_COLOR := Color("#EBC9C4")
var wall_color: Color = FALLBACK_WALL_COLOR
var wall_color_is_default: bool = true
var _wall_meshes: Array[MeshInstance3D] = []
var _wall_default_overrides: Dictionary = {}	# MeshInstance3D -> original material_override
var _wall_default_color: Color = FALLBACK_WALL_COLOR
var _wall_material: StandardMaterial3D
var _walls_collected: bool = false
 
 
# shared resources so every cube doesn't allocate its own mesh
var _cube_mesh: BoxMesh
 
#signal for Objective Manager to recheck which objectives have been satisfied
signal grid_changed(Array)
 
# setup
func _ready() -> void:
	_cube_mesh = BoxMesh.new()
	_cube_mesh.size = Vector3.ONE * 0.8
	initialize_grid()
	
# update the grids
func _process(delta: float) -> void:
	pass
 
# CLEARS ROOM
func reset_grid() -> void:
	initialize_grid()
	grid_changed.emit(grid)
 
# set grid to GRID_SIZE x GRID_SIZE filled with null
func initialize_grid() -> void:
	# A fresh room also means the original wall color (wallpaper is part of the
	# room, and Reset Room refunds purchases, so it must not outlive them).
	reset_wall_color()
	for side in wall_objects:
		for row in side:
			for object in row:
				if is_instance_valid(object): object.queue_free()
	wall_grid.clear()
	wall_objects.clear()
	for side in range(2):
		var side_grid: Array = []
		var side_objects: Array = []
		for x in range(WALL_GRID_WIDTH):
			var row: Array = []
			var object_row: Array = []
			for y in range(WALL_HEIGHT_CELLS):
				row.append(null)
				object_row.append(null)
			side_grid.append(row)
			side_objects.append(object_row)
		wall_grid.append(side_grid)
		wall_objects.append(side_objects)
	for row in cubes:
		for object in row:
			if is_instance_valid(object):
				object.queue_free()
	for row in tabletop_objects:
		for object in row:
			if is_instance_valid(object): object.queue_free()
	for row in rug_objects:
		for object in row:
			if is_instance_valid(object): object.queue_free()
	grid.clear()
	cubes.clear()
	rug_underlay.clear()
	rug_objects.clear()
	tabletop_items.clear()
	tabletop_objects.clear()
	tabletop_heights.clear()
	for x in range(GRID_SIZE):
		var row: Array = []
		var object_row: Array = []		# changes cubes to objects
		var rug_row: Array = []
		var rug_object_row: Array = []
		var tabletop_row: Array = []
		var height_row: Array = []
		for y in range(GRID_SIZE):
			row.append(null)
			object_row.append(null)
			rug_row.append(null)
			rug_object_row.append(null)
			tabletop_row.append(null)
			height_row.append(0.8)
		grid.append(row)
		cubes.append(object_row)
		rug_underlay.append(rug_row)
		rug_objects.append(rug_object_row)
		tabletop_items.append(tabletop_row)
		tabletop_objects.append(object_row.duplicate())
		tabletop_heights.append(height_row)
 
# Finds the wall meshes once and remembers their original materials so the
# default look can be restored later.
func _collect_walls() -> void:
	if _walls_collected:
		return
	var room := get_parent()
	if room == null:
		return
	_walls_collected = true
	for wall_name in WALL_NODE_NAMES:
		var wall := room.get_node_or_null(wall_name) as MeshInstance3D
		if wall == null:
			continue
		_wall_meshes.append(wall)
		_wall_default_overrides[wall] = wall.material_override
		if wall_name == "Rightwall" and wall.material_override is StandardMaterial3D:
			_wall_default_color = (wall.material_override as StandardMaterial3D).albedo_color
	wall_color = _wall_default_color
 
# Paint every wall with a solid color.
func set_wall_color(color: Color) -> void:
	_collect_walls()
	if _wall_material == null:
		_wall_material = StandardMaterial3D.new()
		_wall_material.roughness = 0.92	# matte paint, like the default walls
	_wall_material.albedo_color = color
	for wall in _wall_meshes:
		wall.material_override = _wall_material
	wall_color = color
	wall_color_is_default = false
 
# Put the walls back to their original look.
func reset_wall_color() -> void:
	_collect_walls()
	for wall in _wall_meshes:
		wall.material_override = _wall_default_overrides.get(wall)
	wall_color = _wall_default_color
	wall_color_is_default = true
 
func get_default_wall_color() -> Color:
	_collect_walls()
	return _wall_default_color
 
# Hex string of the current wallpaper, or "" while the original walls are showing.
# Used by the save file and by the build menu to highlight the applied swatch.
func get_wall_color_html() -> String:
	return "" if wall_color_is_default else wall_color.to_html(false)
 
# Helper fxn: ensure position isn't outside grid
func is_valid_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_SIZE and cell.y >= 0 and cell.y < GRID_SIZE
	
# Helper fxn: world --> grid
func worldcoords_to_grid(world_coords: Vector3) -> Vector2i:
	var offset = GRID_SIZE / 2.0
	return Vector2i(
		floori(world_coords.x / CELL_SIZE + offset),
		floori(-world_coords.z / CELL_SIZE + offset)
	)
 
# Helper fxn: grid --> world
# Changed y = 0 since the location of the assets are on their bottom face, 
# not their center like the cubes
func grid_to_worldcoords(cell: Vector2i) -> Vector3:
	var offset = GRID_SIZE / 2.0
	return Vector3(
		(cell.x + 0.5 - offset) * CELL_SIZE, 0.0,
		-(cell.y + 0.5 - offset) * CELL_SIZE
	)
 
# set individual cell with itemID
# Place a furniture item
func set_cell(world_pos: Vector3, item: Item) -> bool:
	var origin := worldcoords_to_grid(world_pos)
	if item == null or not can_place_item_at(origin, item):
		return false
	if item.placement_type == "wall": return false
	item.on_tabletop = Item.can_place_on_table(item.name) and _is_table(grid[origin.x][origin.y])
	item.grid_origin = origin
	_write_footprint(origin, item)
	_render_item(item)
	grid_changed.emit(grid)
	return true
 
func can_place_item_at(origin: Vector2i, item: Item, ignore_item: Item = null) -> bool:
	if item == null:
		return false
	var footprint := item.get_rotated_footprint()
	for x in range(footprint.x):
		for z in range(footprint.y):
			var cell := origin + Vector2i(x, z)
			if not is_valid_cell(cell):
				return false
			var occupant: Item = grid[cell.x][cell.y]
			if _is_rug(item):
				if rug_underlay[cell.x][cell.y] != null and rug_underlay[cell.x][cell.y] != ignore_item:
					return false
				continue
			if Item.can_place_on_table(item.name) and occupant != null and _is_table(occupant):
				if tabletop_items[cell.x][cell.y] != null and tabletop_items[cell.x][cell.y] != ignore_item:
					return false
				continue
			if occupant != null and occupant != ignore_item:
				return false
	return true
 
func _is_rug(item: Item) -> bool:
	if item == null:
		return false
	return item.item_type.to_lower() == "carpet" or item.name.to_lower().contains("carpet") or item.name.to_lower().contains("rug")
 
func _is_table(item: Item) -> bool:
	return item != null and item.item_type.to_lower() == "table"
 
func get_footprint_center(origin: Vector2i, item: Item) -> Vector3:
	var footprint := item.get_rotated_footprint()
	var center_cell := Vector2(origin) + (Vector2(footprint) - Vector2.ONE) * 0.5
	var offset := GRID_SIZE / 2.0
	return Vector3(
		(center_cell.x + 0.5 - offset) * CELL_SIZE,
		0.0,
		-(center_cell.y + 0.5 - offset) * CELL_SIZE
	)
 
func _write_footprint(origin: Vector2i, item: Item) -> void:
	if _is_rug(item):
		var rug_footprint := item.get_rotated_footprint()
		for x in range(rug_footprint.x):
			for z in range(rug_footprint.y): rug_underlay[origin.x + x][origin.y + z] = item
		return
	if item.on_tabletop:
		tabletop_items[origin.x][origin.y] = item
		return
	var footprint := item.get_rotated_footprint()
	for x in range(footprint.x):
		for z in range(footprint.y):
			var cell := Vector2i(origin.x + x, origin.y + z)
			var occupant: Item = grid[cell.x][cell.y]
			if not _is_rug(item) and _is_rug(occupant):
				rug_underlay[cell.x][cell.y] = occupant
			grid[cell.x][cell.y] = item
	cubes[origin.x][origin.y] = null
 
func _clear_item_cells(item: Item) -> void:
	if _is_rug(item):
		for x in range(GRID_SIZE):
			for z in range(GRID_SIZE):
				if rug_underlay[x][z] == item: rug_underlay[x][z] = null
		return
	if item.on_tabletop:
		if is_valid_cell(item.grid_origin) and tabletop_items[item.grid_origin.x][item.grid_origin.y] == item:
			tabletop_items[item.grid_origin.x][item.grid_origin.y] = null
		return
	for x in range(GRID_SIZE):
		for z in range(GRID_SIZE):
			if grid[x][z] == item:
				var tabletop_item: Item = tabletop_items[x][z]
				if tabletop_item != null:
					tabletop_items[x][z] = null
					tabletop_item.on_tabletop = false
					tabletop_item.grid_origin = Vector2i(x, z)
					grid[x][z] = tabletop_item
					var tabletop_object: Node3D = tabletop_objects[x][z]
					tabletop_objects[x][z] = null
					if is_instance_valid(tabletop_object):
						tabletop_object.position.y = tabletop_item.floor_contact_offset
						cubes[x][z] = tabletop_object
				else:
					grid[x][z] = null
				if tabletop_item == null:
					cubes[x][z] = null
 
func _render_item(item: Item) -> Node3D:
	if item.id == -1:
		return null
	var object := Node3D.new()
	var model: Node3D
	var model_points: Array[Vector3] = []
	var mounted_depth := 0.05
	var mounted_height := 0.0
	var rendered_surface_height := 0.8
	var model_top := 0.8	# height of the rendered model; where a lamp's light sits
	if item.model != null:
		model = item.model.instantiate()
		_collect_model_bounds(model, Transform3D.IDENTITY, model_points)
	if item.model != null:
		if model_points.size() > 0:
			var bounds := AABB(model_points[0], Vector3.ZERO)
			for point in model_points:
				bounds = bounds.expand(point)
			# The model is scaled in its authored orientation, then the parent
			# rotates it; use the unrotated allocation for X/Z fitting here.
			var footprint := item.footprint_blocks
			if item.placement_type == "wall":
				# One wall block is one existing 2 m room cell. Fit the model
				# uniformly inside its footprint so the imported proportions stay intact.
				var wall_size := Vector2(item.wall_footprint) * WALL_CELL_SIZE
				var wall_scale := minf(wall_size.x / maxf(bounds.size.x, 0.001), wall_size.y / maxf(bounds.size.y, 0.001))
				mounted_depth = bounds.size.x * wall_scale
				mounted_height = bounds.size.y * wall_scale
				var holder := Node3D.new()
				holder.scale = Vector3.ONE * wall_scale
				holder.position = Vector3(
					-(bounds.position.x + bounds.size.x * 0.5) * holder.scale.x,
					-(bounds.position.y + bounds.size.y * 0.5) * holder.scale.y,
					-(bounds.position.z + bounds.size.z * 0.5) * holder.scale.z
				)
				object.add_child(holder)
				holder.add_child(model)
			else:
				var fit_scale := minf(footprint.x * CELL_SIZE / maxf(bounds.size.x, 0.001), footprint.y * CELL_SIZE / maxf(bounds.size.z, 0.001))
				if item.visual_height_blocks > 0.0:
					fit_scale = minf(fit_scale, item.visual_height_blocks * CELL_SIZE / maxf(bounds.size.y, 0.001))
				var holder_scale := Vector3.ONE * fit_scale * item.render_scale_multiplier
				if item.stretch_width_to_footprint:
					holder_scale = Vector3(footprint.x * CELL_SIZE / maxf(bounds.size.x, 0.001), CELL_SIZE, CELL_SIZE) * item.visual_axis_scale * item.render_scale_multiplier
				if _is_table(item):
					# The model holder shifts its lowest point to y=0, so the
					# tabletop height is the full scaled model height.
					rendered_surface_height = maxf(0.05, bounds.size.y * holder_scale.y + item.floor_contact_offset)
				model_top = bounds.size.y * holder_scale.y
				var model_holder := Node3D.new()
				model_holder.scale = holder_scale
				model_holder.position = Vector3(-(bounds.position.x + bounds.size.x * 0.5) * holder_scale.x, -bounds.position.y * holder_scale.y, -(bounds.position.z + bounds.size.z * 0.5) * holder_scale.z)
				object.add_child(model_holder)
				model_holder.add_child(model)
		else:
			object.add_child(model)
	else:
		var mesh := MeshInstance3D.new()
		mesh.mesh = _cube_mesh
		mesh.position.y = 0.4
		var material := StandardMaterial3D.new()
		material.albedo_color = _color_for_item(item)
		mesh.material_override = material
		object.add_child(mesh)
	add_child(object)
	_add_lamp_glow(object, model, item, model_top)
	if item.placement_type == "wall":
		var horizontal := (item.wall_origin.x + (item.wall_footprint.x - 1) * 0.5 + 0.5 - WALL_GRID_WIDTH / 2.0) * WALL_CELL_SIZE
		var vertical := (item.wall_origin.y + (item.wall_footprint.y - 1) * 0.5 + 0.5) * WALL_CELL_SIZE
		if item.wall_vertical_alignment == "bottom" and mounted_height > 0.0:
			vertical = item.wall_origin.y * WALL_CELL_SIZE + mounted_height * 0.5
		if item.wall_side == WALL_BACK:
			object.position = Vector3(horizontal, vertical, GRID_SIZE * CELL_SIZE / 2.0 - mounted_depth * 0.5)
			object.rotation_degrees.y = WALL_BACK_YAW
		else:
			object.position = Vector3(-GRID_SIZE * CELL_SIZE / 2.0 + mounted_depth * 0.5, vertical, -horizontal)
			object.rotation_degrees.y = WALL_WEST_YAW
		wall_objects[item.wall_side][item.wall_origin.x][item.wall_origin.y] = object
	else:
		object.position = get_footprint_center(item.grid_origin, item)
		object.position.y += item.floor_contact_offset
		if _is_rug(item):
			rug_objects[item.grid_origin.x][item.grid_origin.y] = object
			return object
		if item.on_tabletop:
			object.position.y += tabletop_heights[item.grid_origin.x][item.grid_origin.y]
			tabletop_objects[item.grid_origin.x][item.grid_origin.y] = object
			return object
		object.rotation_degrees.y = -(item.direction - Item.SOUTH) * 90.0
		cubes[item.grid_origin.x][item.grid_origin.y] = object
		if _is_table(item):
			var footprint := item.get_rotated_footprint()
			for x in range(footprint.x):
				for z in range(footprint.y):
					tabletop_heights[item.grid_origin.x + x][item.grid_origin.y + z] = rendered_surface_height
	return object
# Where each lamp model emits light, in the model's own (unscaled) space,
# measured from the GLB geometry. Reach and color come from the Item
# (light_radius / light_color); these only say where the light and glow are.
#   light:    the OmniLight position (just outside the bulb / inside the shade)
#   strength: brightness relative to a floor lamp
#   bulb:     optional small glowing bulb visible through the shade opening
#   shade_y:  optional height band of the model that glows like a lit shade
const LAMP_FIXTURES := {
	"TheModernDeskLamp": {
		"light": Vector3(0.10, 0.415, 0.0),
		"strength": 0.55,
		"bulb": Vector3(0.072, 0.44, 0.0),
		"bulb_radius": 0.032,
	},
	"LampWithoutStorage": {
		"light": Vector3(0.0, 1.68, 0.0),
		"strength": 1.0,
		"shade_y": Vector2(1.52, 1.845),
	},
}
const LAMP_SHADE_SHADER := preload("res://lamp_shade_glow.gdshader")

# Lighting items carry their own light (and glowing bulb or shade), so it moves,
# rotates and is freed with the item. Brightness follows RoomLighting: off by
# day, on at night. Shadows are off on purpose: the light sits inside the
# lamp's own shade and would otherwise be blocked by it.
func _add_lamp_glow(object: Node3D, model: Node3D, item: Item, model_top: float) -> void:
	if not item.is_light():
		return
	var fixture: Dictionary = LAMP_FIXTURES.get(item.name, {})
	var strength: float = fixture.get("strength", 1.0)
	# Model space -> object space, including the fit scale applied by the holder.
	var light_position := Vector3(0.0, model_top * 0.85, 0.0)
	if model != null and fixture.has("light"):
		var to_object := object.global_transform.affine_inverse() * model.global_transform
		light_position = to_object * (fixture.light as Vector3)

	var light := OmniLight3D.new()
	light.name = "ItemLight"
	light.position = light_position
	light.light_color = item.light_color
	light.set_meta("strength", strength)
	light.light_energy = RoomLighting.lamp_energy * strength
	light.omni_range = item.light_radius
	light.omni_attenuation = 1.4
	light.light_specular = 0.2
	light.visible = RoomLighting.lamp_energy > 0.0
	light.add_to_group(RoomLighting.LAMP_GROUP)
	object.add_child(light)

	if model != null and fixture.has("bulb"):
		var bulb := MeshInstance3D.new()
		bulb.name = "LampBulb"
		var sphere := SphereMesh.new()
		sphere.radius = fixture.bulb_radius
		sphere.height = fixture.bulb_radius * 2.0
		bulb.mesh = sphere
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = item.light_color.lightened(0.4)
		material.emission_enabled = true
		material.emission = item.light_color
		material.emission_energy_multiplier = RoomLighting.glow_strength * 3.0
		bulb.material_override = material
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.position = fixture.bulb
		bulb.set_meta("glow_base", 3.0)
		bulb.add_to_group(RoomLighting.GLOW_GROUP)
		bulb.visible = RoomLighting.glow_strength > 0.0
		model.add_child(bulb)

	if model != null and fixture.has("shade_y"):
		var band: Vector2 = fixture.shade_y
		for mesh_instance in model.find_children("*", "MeshInstance3D", true, false):
			var glow := ShaderMaterial.new()
			glow.shader = LAMP_SHADE_SHADER
			glow.set_shader_parameter("glow_color", item.light_color)
			glow.set_shader_parameter("band", band)
			glow.set_shader_parameter("to_model", model.global_transform.affine_inverse() * (mesh_instance as Node3D).global_transform)
			glow.set_shader_parameter("strength", RoomLighting.glow_strength * 1.6)
			(mesh_instance as MeshInstance3D).material_overlay = glow
			mesh_instance.set_meta("glow_base", 1.6)
			mesh_instance.add_to_group(RoomLighting.GLOW_GROUP)
 
func _collect_model_bounds(node: Node3D, parent_transform: Transform3D, points: Array[Vector3]) -> void:
	var node_transform := parent_transform * node.transform
	if node is MeshInstance3D:
		var bounds := (node as MeshInstance3D).get_aabb()
		for x in [bounds.position.x, bounds.end.x]:
			for y in [bounds.position.y, bounds.end.y]:
				for z in [bounds.position.z, bounds.end.z]:
					points.append(node_transform * Vector3(x, y, z))
	for child in node.get_children():
		if child is Node3D:
			_collect_model_bounds(child, node_transform, points)
 
func _remove_rendered_item(item: Item) -> void:
	if item.placement_type == "wall":
		if item.wall_side >= 0 and item.wall_side < wall_objects.size() and item.wall_origin.x >= 0 and item.wall_origin.x < WALL_GRID_WIDTH and item.wall_origin.y >= 0 and item.wall_origin.y < WALL_HEIGHT_CELLS:
			var wall_object: Node3D = wall_objects[item.wall_side][item.wall_origin.x][item.wall_origin.y]
			if is_instance_valid(wall_object): wall_object.queue_free()
			wall_objects[item.wall_side][item.wall_origin.x][item.wall_origin.y] = null
		return
	var origin := item.grid_origin
	if is_valid_cell(origin):
		if _is_rug(item):
			var rug_object: Node3D = rug_objects[origin.x][origin.y]
			if is_instance_valid(rug_object): rug_object.queue_free()
			rug_objects[origin.x][origin.y] = null
			return
		if item.on_tabletop:
			var tabletop_object: Node3D = tabletop_objects[origin.x][origin.y]
			if is_instance_valid(tabletop_object): tabletop_object.queue_free()
			tabletop_objects[origin.x][origin.y] = null
			return
		var object: Node3D = cubes[origin.x][origin.y]
		if is_instance_valid(object):
			object.queue_free()
 
func unset_cell(world_pos: Vector3, selected_item: Item = null) -> Item:
	var cell := worldcoords_to_grid(world_pos)
	if not is_valid_cell(cell):
		return null
	var removed: Item = selected_item
	if removed == null: removed = tabletop_items[cell.x][cell.y] if tabletop_items[cell.x][cell.y] != null else grid[cell.x][cell.y]
	if removed == null: removed = rug_underlay[cell.x][cell.y]
	if removed == null:
		return null
	_remove_rendered_item(removed)
	_clear_item_cells(removed)
	removed.grid_origin = Vector2i(-1, -1)
	grid_changed.emit(grid)
	return removed
 
func is_valid_wall_origin(origin: Vector2i, item: Item) -> bool:
	if item == null: return false
	var size := item.wall_footprint
	return origin.x >= 0 and origin.y >= 0 and origin.x + size.x <= WALL_GRID_WIDTH and origin.y + size.y <= WALL_HEIGHT_CELLS
 
func can_place_wall_item(side: int, origin: Vector2i, item: Item, ignore_item: Item = null) -> bool:
	if side < 0 or side >= wall_grid.size() or item == null or item.placement_type != "wall" or not is_valid_wall_origin(origin, item): return false
	for x in range(item.wall_footprint.x):
		for y in range(item.wall_footprint.y):
			var occupant: Item = wall_grid[side][origin.x + x][origin.y + y]
			if occupant != null and occupant != ignore_item: return false
	return true
 
func set_wall_item(side: int, origin: Vector2i, item: Item) -> bool:
	if not can_place_wall_item(side, origin, item): return false
	item.wall_side = side
	item.wall_origin = origin
	for x in range(item.wall_footprint.x):
		for y in range(item.wall_footprint.y): wall_grid[side][origin.x + x][origin.y + y] = item
	_render_item(item)
	grid_changed.emit(grid)
	return true
 
func get_wall_item(side: int, cell: Vector2i) -> Item:
	if side < 0 or side >= wall_grid.size() or cell.x < 0 or cell.x >= WALL_GRID_WIDTH or cell.y < 0 or cell.y >= WALL_HEIGHT_CELLS: return null
	return wall_grid[side][cell.x][cell.y]
 
func move_wall_item(item: Item, side: int, origin: Vector2i) -> bool:
	if item == null or item.placement_type != "wall" or not can_place_wall_item(side, origin, item, item): return false
	var old_side := item.wall_side
	var old_origin := item.wall_origin
	var old_object: Node3D = wall_objects[old_side][old_origin.x][old_origin.y]
	for x in range(item.wall_footprint.x):
		for y in range(item.wall_footprint.y):
			wall_grid[old_side][old_origin.x + x][old_origin.y + y] = null
	item.wall_side = side
	item.wall_origin = origin
	for x in range(item.wall_footprint.x):
		for y in range(item.wall_footprint.y): wall_grid[side][origin.x + x][origin.y + y] = item
	if is_instance_valid(old_object): old_object.queue_free()
	_render_item(item)
	grid_changed.emit(grid)
	return true
 
func unset_wall_item(item: Item) -> Item:
	if item == null or item.placement_type != "wall": return null
	_remove_rendered_item(item)
	for x in range(item.wall_footprint.x):
		for y in range(item.wall_footprint.y): wall_grid[item.wall_side][item.wall_origin.x + x][item.wall_origin.y + y] = null
	item.wall_side = -1
	item.wall_origin = Vector2i(-1, -1)
	grid_changed.emit(grid)
	return item
 
func get_cell(world_pos: Vector3, select_rug: bool = false) -> Item:
	var cell := worldcoords_to_grid(world_pos)
	if not is_valid_cell(cell):
		return null
	if select_rug and rug_underlay[cell.x][cell.y] != null: return rug_underlay[cell.x][cell.y]
	if tabletop_items[cell.x][cell.y] != null: return tabletop_items[cell.x][cell.y]
	if grid[cell.x][cell.y] != null: return grid[cell.x][cell.y]
	return rug_underlay[cell.x][cell.y]
 
func get_anchor_cell(cell: Vector2i) -> Vector2i:
	if not is_valid_cell(cell):
		return Vector2i(-1, -1)
	var item: Item = tabletop_items[cell.x][cell.y] if tabletop_items[cell.x][cell.y] != null else grid[cell.x][cell.y]
	if item == null: item = rug_underlay[cell.x][cell.y]
	return item.grid_origin if item != null else Vector2i(-1, -1)
 
func print_grid() -> void:
	for row in grid:
		var line := ""
		for item in row:
			line += str(item.id) + " " if item != null else "0 "
		print(line)
 
func _color_for_item(item) -> Color:
	var hue := fmod(abs(item.id) * 0.61803398875, 1.0)
	return Color.from_hsv(hue, 0.65, 0.95)
 
 
# MOVE FURNITURE TO AN EMPTY CELL
func move_item(from_cell: Vector2i, to_origin: Vector2i, selected_item: Item = null) -> bool:
	if not is_valid_cell(from_cell) or not is_valid_cell(to_origin):
		return false
	var item: Item = selected_item
	if item == null: item = tabletop_items[from_cell.x][from_cell.y] if tabletop_items[from_cell.x][from_cell.y] != null else grid[from_cell.x][from_cell.y]
	if item == null: item = rug_underlay[from_cell.x][from_cell.y]
	if item == null:
		return false
	if _is_rug(item):
		if not can_place_item_at(to_origin, item, item): return false
		var old_rug_origin := item.grid_origin
		var rug_object: Node3D = rug_objects[old_rug_origin.x][old_rug_origin.y]
		_clear_item_cells(item)
		rug_objects[old_rug_origin.x][old_rug_origin.y] = null
		item.grid_origin = to_origin
		_write_footprint(to_origin, item)
		if is_instance_valid(rug_object):
			rug_object.position = get_footprint_center(to_origin, item)
			rug_object.position.y += item.floor_contact_offset
			rug_objects[to_origin.x][to_origin.y] = rug_object
		grid_changed.emit(grid)
		return true
	var move_to_tabletop := Item.can_place_on_table(item.name) and _is_table(grid[to_origin.x][to_origin.y])
	if item.on_tabletop or move_to_tabletop:
		if not can_place_item_at(to_origin, item, item): return false
		var old_origin := item.grid_origin
		if old_origin == to_origin and item.on_tabletop == move_to_tabletop: return true
		var placed_object: Node3D = tabletop_objects[old_origin.x][old_origin.y] if item.on_tabletop else cubes[old_origin.x][old_origin.y]
		if item.on_tabletop:
			tabletop_items[old_origin.x][old_origin.y] = null
			tabletop_objects[old_origin.x][old_origin.y] = null
		else:
			grid[old_origin.x][old_origin.y] = null
			cubes[old_origin.x][old_origin.y] = null
		item.on_tabletop = move_to_tabletop
		item.grid_origin = to_origin
		if move_to_tabletop:
			tabletop_items[to_origin.x][to_origin.y] = item
			tabletop_objects[to_origin.x][to_origin.y] = placed_object
		else:
			grid[to_origin.x][to_origin.y] = item
			cubes[to_origin.x][to_origin.y] = placed_object
		if is_instance_valid(placed_object):
			placed_object.position = get_footprint_center(to_origin, item)
			placed_object.position.y += item.floor_contact_offset + (tabletop_heights[to_origin.x][to_origin.y] if move_to_tabletop else 0.0)
		grid_changed.emit(grid)
		return true
	var old_origin := item.grid_origin
	if old_origin == to_origin:
		return true
	if not can_place_item_at(to_origin, item, item):
		return false
	var object: Node3D = cubes[old_origin.x][old_origin.y]
	_clear_item_cells(item)
	item.grid_origin = to_origin
	_write_footprint(to_origin, item)
	if is_instance_valid(object):
		object.position = get_footprint_center(to_origin, item)
		cubes[to_origin.x][to_origin.y] = object
	grid_changed.emit(grid)
	return true
 
 
# ROTATE FURNITURE BY 90 DEGREES
func rotate_item(cell: Vector2i, selected_item: Item = null) -> bool:
	if not is_valid_cell(cell):
		return false
	var item: Item = selected_item
	if item == null: item = tabletop_items[cell.x][cell.y] if tabletop_items[cell.x][cell.y] != null else grid[cell.x][cell.y]
	if item == null: item = rug_underlay[cell.x][cell.y]
	if item == null:
		return false
	var old_origin := item.grid_origin
	var old_footprint := item.get_rotated_footprint()
	var old_center := Vector2(old_origin) + (Vector2(old_footprint) - Vector2.ONE) * 0.5
	var old_direction: int = item.direction
	item.direction = (item.direction + 1) % 4
	var new_footprint := item.get_rotated_footprint()
	var raw_origin := old_center - (Vector2(new_footprint) - Vector2.ONE) * 0.5
	var use_floor: bool = (item.direction % 2 == 1)
	var new_origin := Vector2i(
		floori(raw_origin.x) if use_floor else ceili(raw_origin.x),
		floori(raw_origin.y) if use_floor else ceili(raw_origin.y)
	)
	if not can_place_item_at(new_origin, item, item):
		var alt_origin := Vector2i(
			ceili(raw_origin.x) if use_floor else floori(raw_origin.x),
			ceili(raw_origin.y) if use_floor else floori(raw_origin.y)
		)
		if alt_origin != new_origin and can_place_item_at(alt_origin, item, item):
			new_origin = alt_origin
		else:
			item.direction = old_direction
			return false
	var object: Node3D
	if _is_rug(item):
		object = rug_objects[old_origin.x][old_origin.y]
		rug_objects[old_origin.x][old_origin.y] = null
	elif item.on_tabletop:
		object = tabletop_objects[old_origin.x][old_origin.y]
		tabletop_objects[old_origin.x][old_origin.y] = null
	else:
		object = cubes[old_origin.x][old_origin.y]
	_clear_item_cells(item)
	item.grid_origin = new_origin
	_write_footprint(new_origin, item)
	if is_instance_valid(object):
		object.rotation_degrees.y = -(item.direction - Item.SOUTH) * 90.0
		object.position = get_footprint_center(new_origin, item)
		object.position.y += item.floor_contact_offset
		if _is_rug(item):
			rug_objects[new_origin.x][new_origin.y] = object
		elif item.on_tabletop:
			object.position.y += tabletop_heights[new_origin.x][new_origin.y]
			tabletop_objects[new_origin.x][new_origin.y] = object
		else:
			cubes[new_origin.x][new_origin.y] = object
	grid_changed.emit(grid)
	return true
 
 
func _on_objective_manager_request_update() -> void:
	grid_changed.emit(grid)
 
