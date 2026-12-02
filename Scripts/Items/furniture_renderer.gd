class_name FurnitureRenderer
extends RefCounted

## PURPOSE:
## Turns an Item into the 3D node that represents it in the room: instances the
## GLB model and scales it to fit the item's footprint, and adds the light,
## bulb and glowing shade for lamps.
##
## RESPONSIBILITIES:
## - Measure a model's bounds and fit it into its floor or wall footprint.
## - Fall back to a colored cube for items without a model.
## - Attach lamp lighting that follows RoomLighting's day/night state.
##
## It does NOT decide where the node goes in the room; GridManager positions
## the returned node and keeps track of it.
##
## DEPENDENCIES:
## - Item, FurnitureSpecs (lamp fixtures), RoomLighting (lamp brightness),
##   Shaders/lamp_shade_glow.gdshader
##
## USED BY:
## - GridManager (every placed item), TitleScreen (model_bounds only)

const LAMP_SHADE_SHADER := preload("res://Shaders/lamp_shade_glow.gdshader")

## Top surface height used for tables whose model has no measurable bounds.
const DEFAULT_SURFACE_HEIGHT := 0.8


## Builds the node for `item` (not yet added to the scene). Returns:
##   object:         the Node3D to place in the room
##   model:          the instanced GLB (null for the cube fallback)
##   mounted_depth:  wall items: how far the model sticks out of the wall (m)
##   mounted_height: wall items: rendered height (m), 0 if unknown
##   surface_height: tables: height of the top surface where decor sits (m)
##   model_top:      floor items: rendered model height (m); lamps use it
## `cube_mesh` is the shared mesh for the no-model fallback.
static func build(item: Item, cube_mesh: Mesh) -> Dictionary:
	var result := {
		"object": Node3D.new(),
		"model": null,
		"mounted_depth": 0.05,
		"mounted_height": 0.0,
		"surface_height": DEFAULT_SURFACE_HEIGHT,
		"model_top": DEFAULT_SURFACE_HEIGHT,
	}
	var object: Node3D = result.object
	if item.model == null:
		object.add_child(_make_fallback_cube(item, cube_mesh))
		return result

	var model: Node3D = item.model.instantiate()
	result.model = model
	var points := model_points(model)
	if points.is_empty():
		object.add_child(model)
		return result

	var bounds := bounds_from_points(points)
	if item.placement_type == "wall":
		_fit_to_wall(item, model, bounds, result)
	else:
		_fit_to_floor(item, model, bounds, result)
	return result


## Axis-aligned bounds of every mesh in `model`, in the model's own space.
## Returns an empty AABB if the model has no meshes.
static func model_bounds(model: Node3D) -> AABB:
	var points := model_points(model)
	return bounds_from_points(points) if not points.is_empty() else AABB()


## Corners of every mesh AABB under `model`, transformed into model space.
static func model_points(model: Node3D) -> Array[Vector3]:
	var points: Array[Vector3] = []
	_collect_points(model, Transform3D.IDENTITY, points)
	return points


static func bounds_from_points(points: Array[Vector3]) -> AABB:
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	return bounds


## Gives a lighting item its own OmniLight (plus a glowing bulb or shade), so
## the light moves, rotates and is freed with the item. Brightness follows
## RoomLighting: off by day, on at night. Shadows are off on purpose: the light
## sits inside the lamp's own shade and would otherwise be blocked by it.
##
## `object` must already be in the scene tree: the light position is converted
## from model space using global transforms.
static func add_lamp_glow(object: Node3D, model: Node3D, item: Item, model_top: float) -> void:
	if not item.is_light():
		return
	var fixture := FurnitureSpecs.lamp_fixture_for_asset(item.name)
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
		model.add_child(_make_bulb(item, fixture))
	if model != null and fixture.has("shade_y"):
		_add_shade_glow(model, item, fixture.shade_y)


# --- Fitting -------------------------------------------------------------

## Wall items: one wall block is 0.5 m. Fit the model uniformly inside its
## wall footprint so the imported proportions stay intact, and center it.
static func _fit_to_wall(item: Item, model: Node3D, bounds: AABB, result: Dictionary) -> void:
	var wall_size := Vector2(item.wall_footprint) * GridManager.WALL_CELL_SIZE
	var wall_scale := minf(wall_size.x / maxf(bounds.size.x, 0.001), wall_size.y / maxf(bounds.size.y, 0.001))
	# Wall models face along +X, so their X extent is how far they stick out.
	result.mounted_depth = bounds.size.x * wall_scale
	result.mounted_height = bounds.size.y * wall_scale
	var holder := Node3D.new()
	holder.scale = Vector3.ONE * wall_scale
	holder.position = Vector3(
		-(bounds.position.x + bounds.size.x * 0.5) * holder.scale.x,
		-(bounds.position.y + bounds.size.y * 0.5) * holder.scale.y,
		-(bounds.position.z + bounds.size.z * 0.5) * holder.scale.z
	)
	(result.object as Node3D).add_child(holder)
	holder.add_child(model)


## Floor items: scale uniformly to the largest size that fits the (unrotated)
## footprint, optionally capped by visual_height_blocks, then shift so the
## model is centered on X/Z and its lowest point sits at y = 0. The parent
## object is rotated later, so the unrotated footprint is used here.
static func _fit_to_floor(item: Item, model: Node3D, bounds: AABB, result: Dictionary) -> void:
	var footprint := item.footprint_blocks
	var fit_scale := minf(footprint.x * GridManager.CELL_SIZE / maxf(bounds.size.x, 0.001), footprint.y * GridManager.CELL_SIZE / maxf(bounds.size.z, 0.001))
	if item.visual_height_blocks > 0.0:
		fit_scale = minf(fit_scale, item.visual_height_blocks * GridManager.CELL_SIZE / maxf(bounds.size.y, 0.001))
	var holder_scale := Vector3.ONE * fit_scale * item.render_scale_multiplier
	if item.stretch_width_to_footprint:
		holder_scale = Vector3(footprint.x * GridManager.CELL_SIZE / maxf(bounds.size.x, 0.001), GridManager.CELL_SIZE, GridManager.CELL_SIZE) * item.visual_axis_scale * item.render_scale_multiplier
	if GridManager.is_table(item):
		# The holder shifts the lowest point to y=0, so the tabletop height is
		# the full scaled model height.
		result.surface_height = maxf(0.05, bounds.size.y * holder_scale.y + item.floor_contact_offset)
	result.model_top = bounds.size.y * holder_scale.y
	var holder := Node3D.new()
	holder.scale = holder_scale
	holder.position = Vector3(
		-(bounds.position.x + bounds.size.x * 0.5) * holder_scale.x,
		-bounds.position.y * holder_scale.y,
		-(bounds.position.z + bounds.size.z * 0.5) * holder_scale.z
	)
	(result.object as Node3D).add_child(holder)
	holder.add_child(model)


static func _collect_points(node: Node3D, parent_transform: Transform3D, points: Array[Vector3]) -> void:
	var node_transform := parent_transform * node.transform
	if node is MeshInstance3D:
		var box := (node as MeshInstance3D).get_aabb()
		for x in [box.position.x, box.end.x]:
			for y in [box.position.y, box.end.y]:
				for z in [box.position.z, box.end.z]:
					points.append(node_transform * Vector3(x, y, z))
	for child in node.get_children():
		if child is Node3D:
			_collect_points(child, node_transform, points)


# --- Fallback and lamp pieces --------------------------------------------

static func _make_fallback_cube(item: Item, cube_mesh: Mesh) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = cube_mesh
	mesh.position.y = 0.4
	var material := StandardMaterial3D.new()
	# Golden-ratio hue spacing gives each id a distinct, stable color.
	var hue := fmod(abs(item.id) * 0.61803398875, 1.0)
	material.albedo_color = Color.from_hsv(hue, 0.65, 0.95)
	mesh.material_override = material
	return mesh


static func _make_bulb(item: Item, fixture: Dictionary) -> MeshInstance3D:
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
	# RoomLighting multiplies its glow strength by this when switching modes.
	bulb.set_meta("glow_base", 3.0)
	bulb.add_to_group(RoomLighting.GLOW_GROUP)
	bulb.visible = RoomLighting.glow_strength > 0.0
	return bulb


## Overlays every mesh of the lamp with the shade shader, which only shows
## inside the `band` of model-space heights (the lampshade).
static func _add_shade_glow(model: Node3D, item: Item, band: Vector2) -> void:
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
