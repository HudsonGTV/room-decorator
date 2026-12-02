class_name PlacementPreview
extends MeshInstance3D

## PURPOSE:
## The translucent green/red marker that shows where an item would go: a flat
## tile on the floor under a floor item's footprint, or a thin panel on the
## wall for wall items. Green means the spot is free; red means blocked.
##
## RESPONSIBILITIES:
## - Resize and position itself for a floor footprint or wall footprint.
## - Ask GridManager whether that spot is valid and color itself to match.
##
## DEPENDENCIES:
## - GridManager (validity checks, coordinates), Item
##
## USED BY:
## - ItemPlacer, which adds it as a child of the Floor (GridManager) node.

const VALID_COLOR := Color("#59B978")
const INVALID_COLOR := Color("#E45B64")
const PREVIEW_ALPHA := 0.32

## Result of the most recent show_floor / show_wall call.
var is_valid: bool = false

var _valid_material: StandardMaterial3D
var _invalid_material: StandardMaterial3D


func _init() -> void:
	name = "PlacementPreview"
	var box := BoxMesh.new()
	box.size = Vector3(GridManager.CELL_SIZE * 0.94, 0.025, GridManager.CELL_SIZE * 0.94)
	mesh = box
	_valid_material = _make_material(VALID_COLOR)
	_invalid_material = _make_material(INVALID_COLOR)
	material_override = _valid_material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	visible = false


## Shows the footprint `item` would cover with its origin at `origin`.
## `ignore_item` is treated as absent when checking validity (the item being
## moved doesn't block itself).
func show_floor(grid_manager: GridManager, origin: Vector2i, item: Item, ignore_item: Item = null) -> void:
	if item == null:
		return
	var footprint := item.get_rotated_footprint()
	var box := mesh as BoxMesh
	box.size = Vector3(
		maxf(0.08, footprint.x * GridManager.CELL_SIZE - 0.06),
		0.025,
		maxf(0.08, footprint.y * GridManager.CELL_SIZE - 0.06)
	)
	_set_valid(grid_manager.can_place_item_at(origin, item, ignore_item))
	position = grid_manager.get_footprint_center(origin, item)
	position.y = 0.015
	show()


## Shows the wall area `item` would cover on wall `side` at `origin`.
func show_wall(grid_manager: GridManager, side: int, origin: Vector2i, item: Item) -> void:
	# An item already on a wall may move onto cells it currently covers.
	_set_valid(grid_manager.can_place_wall_item(side, origin, item, item if item.wall_side >= 0 else null))
	var size := Vector2(item.wall_footprint) * GridManager.WALL_CELL_SIZE
	var along := (origin.x + item.wall_footprint.x * 0.5 - GridManager.WALL_GRID_WIDTH / 2.0) * GridManager.WALL_CELL_SIZE
	var height := (origin.y + item.wall_footprint.y * 0.5) * GridManager.WALL_CELL_SIZE
	var half_room := GridManager.GRID_SIZE * GridManager.CELL_SIZE / 2.0
	var box := mesh as BoxMesh
	if side == GridManager.WALL_BACK:
		box.size = Vector3(size.x - 0.08, size.y - 0.08, 0.03)
		position = Vector3(along, height, half_room - 0.01)
	else:
		box.size = Vector3(0.03, size.y - 0.08, size.x - 0.08)
		position = Vector3(-half_room + 0.01, height, -along)
	show()


func _set_valid(valid: bool) -> void:
	is_valid = valid
	material_override = _valid_material if valid else _invalid_material


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, PREVIEW_ALPHA)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Always drawn on top so furniture never hides it.
	material.no_depth_test = true
	return material
