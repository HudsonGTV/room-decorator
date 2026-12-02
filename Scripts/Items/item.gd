class_name Item
extends Resource

## PURPOSE:
## Data for one piece of furniture or one wallpaper color: what it is, what it
## costs, how big it is, and (once placed) where it sits in the room.
##
## RESPONSIBILITIES:
## - Describe a catalog entry (name, price, category, model, thumbnail).
## - Describe how it is placed (floor vs. wall, footprint, scaling hints).
## - Track its placement state (grid_origin / wall_side / wall_origin).
##
## LIFECYCLE:
## ItemCatalog builds one "template" Item per asset. Placing furniture always
## places a duplicate() of the template, so every placed piece has its own
## position and direction while sharing id/price with the catalog entry.
##
## DEPENDENCIES:
## - FurnitureSpecs (per-asset light settings, read in _init)
##
## USED BY:
## - Nearly everything: ItemCatalog, GridManager, ItemPlacer, RoomSave,
##   Requirement / Levels, the build menu and the shop.

## Facing direction. Rotating a floor item steps through these in order.
## SOUTH is the model's authored orientation.
enum { NORTH, EAST, SOUTH, WEST }

## Wallpaper "items" are color swatches, not furniture: they have no model, are
## never placed on the grid, and store their color as a hex string in `color`.
const WALLPAPER_TYPE := "Wallpaper"

@export var name: String = "null"
@export var price: float = 0.0
@export var condition: String = "NEW"
## Hex color for wallpaper items ("" or "null" for furniture).
@export var color: String = "null"
## Catalog id. Shared by every placed copy; used as the inventory key.
@export var id: int = 0
@export var direction = Item.SOUTH
@export var model: PackedScene
## Category name from ItemCatalog (e.g. "Bed", "Shelf", "Wallpaper").
@export var item_type: String = "NONE"
@export var thumbnail: Texture2D

@export_group("Floor placement")
## Cells covered on the floor grid, before rotation (x = width, y = depth).
@export var footprint_blocks: Vector2i = Vector2i.ONE
## Caps the rendered height in floor cells (0 = fit to footprint only).
@export var visual_height_blocks: float = 0.0
@export var stretch_width_to_footprint: bool = false
@export var visual_axis_scale: Vector3 = Vector3.ONE
@export var render_scale_multiplier: float = 1.0
@export var floor_contact_offset: float = 0.0
## "floor" or "wall".
@export var placement_type: String = "floor"

@export_group("Wall placement")
## Cells covered on a wall grid as (along the wall, height), in 0.5 m wall cells.
@export var wall_footprint: Vector2i = Vector2i.ONE
## "center" or "bottom": how the model sits inside its wall footprint.
@export var wall_vertical_alignment: String = "center"

@export_group("Lighting")
## How far the item's light reaches, in meters (one floor cell is 2 m).
## 0 means the item gives off no light.
@export var light_radius: float = 0.0
@export var light_color: Color = Color.WHITE

# --- Placement state (not exported; set by GridManager) ---

## Which wall a wall item hangs on (GridManager.WALL_BACK / WALL_WEST), -1 if none.
var wall_side: int = -1
## Bottom-left wall cell of a placed wall item.
var wall_origin: Vector2i = Vector2i(-1, -1)
## Origin cell of a placed floor item. Every cell under the footprint points at
## this same Item in GridManager's grid.
var grid_origin: Vector2i = Vector2i(-1, -1)
## True when this decor sits on top of a table instead of the floor.
var on_tabletop: bool = false


func _init(item_name: String = "Empty", item_price: float = 0.0,
		item_condition: String = "NEW", item_color: String = "null",
		item_id: int = 0, item_model: PackedScene = null, item_type_string: String = "NONE") -> void:
	name = item_name
	price = item_price
	condition = item_condition
	id = item_id
	color = item_color
	model = item_model
	item_type = item_type_string
	# Every Item built from an asset name (shop catalog, saved rooms, level
	# defaults) picks up that asset's light settings automatically.
	light_radius = FurnitureSpecs.light_radius_for_asset(item_name)
	light_color = FurnitureSpecs.light_color_for_asset(item_name)


## A blank item; Requirement uses it to stand in for empty grid cells.
static func empty() -> Item:
	return Item.new()


func is_light() -> bool:
	return light_radius > 0.0


func is_wallpaper() -> bool:
	return item_type == WALLPAPER_TYPE


## Footprint after rotation: EAST and WEST swap width and depth.
func get_rotated_footprint() -> Vector2i:
	if direction % 2 == 1:
		return Vector2i(footprint_blocks.y, footprint_blocks.x)
	return footprint_blocks
