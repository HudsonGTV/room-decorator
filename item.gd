class_name Item
extends Resource
 
enum { NORTH, EAST, SOUTH, WEST }
 
# Wallpaper "items" are color swatches, not furniture: they have no model,
# are never placed on the grid, and store their color as a hex string in `color`.
const WALLPAPER_TYPE := "Wallpaper"
 
@export var name: String = "null"
@export var price: float = 0.0
@export var condition: String = "NEW"
@export var color : String = "null"  #probably use the built-in constructor Color(String) to get the actual value
@export var id: int = 0
@export var direction = Item.SOUTH
@export var model: PackedScene
@export var item_type : String = "NONE"
@export var thumbnail: Texture2D
@export var footprint_blocks: Vector2i = Vector2i.ONE
@export var visual_height_blocks: float = 0.0
@export var stretch_width_to_footprint: bool = false
@export var visual_axis_scale: Vector3 = Vector3.ONE
@export var render_scale_multiplier: float = 1.0
@export var floor_contact_offset: float = 0.0
@export var placement_type: String = "floor"
@export var wall_footprint: Vector2i = Vector2i.ONE
@export var wall_vertical_alignment: String = "center"
 
# Lighting items glow. light_radius is how far the light reaches, in meters
# (one floor cell is 2 m); 0 means the item gives off no light.
@export var light_radius: float = 0.0
@export var light_color: Color = Color.WHITE
 
# A wall item uses (along-wall cell, height cell) and one of the room's two walls.
var wall_side: int = -1
var wall_origin: Vector2i = Vector2i(-1, -1)
 
# Origin cell of a placed item. All cells under the footprint share this item.
var grid_origin: Vector2i = Vector2i(-1, -1)
var on_tabletop: bool = false
 
# Floor footprints are based on the imported GLB X/Z bounds in meters,
# rounded up to the nearest 1 m grid cell. X is width; Z is depth.
const ASSET_FOOTPRINTS := {
	"BotanicalBookends": Vector2i(1, 1),
	"CompactLavatory": Vector2i(1, 1),
	"ContemporaryCarpet": Vector2i(3, 2),
	"DonTrippLightFixture": Vector2i(1, 1),
	"JustALittlePeek": Vector2i(1, 1),
	"LampWithoutStorage": Vector2i(1, 1),
	"LovelyArmchair": Vector2i(1, 1),
	"LovelyDiningChair": Vector2i(1, 1),
	"LovelyLoveseat": Vector2i(3, 1),
	"MediaMarathoner": Vector2i(2, 1),
	"MediaMarathoner_AllontheWall": Vector2i(2, 1),
	"ModernPouffe": Vector2i(1, 1),
	"MurphyBed": Vector2i(2, 3),
	"MurphyLoveSeat": Vector2i(2, 2),
	"MyKindaZen": Vector2i(1, 1),
	"NotATableEnd": Vector2i(1, 1),
	"NotQuiteOrbitalSitting": Vector2i(1, 1),
	"OpenShelf": Vector2i(1, 2),
	"OrbitalHighDining": Vector2i(1, 1),
	"PowerTowerBookcase": Vector2i(1, 1),
	"PowerTowerDresser": Vector2i(1, 1),
	"SimpleandCleanArt": Vector2i(1, 1),
	"SirCumferenceCoffeeTable": Vector2i(1, 1),
	"Space-SavingSingleBed": Vector2i(1, 3),
	"StubbyCubbyDresser": Vector2i(1, 1),
	"TheModernDeskLamp": Vector2i(1, 1),
	"TheSinkzBathroomVanity": Vector2i(1, 1),
	"TieredShelf": Vector2i(1, 1),
	"TinyConsole": Vector2i(1, 1),
	"TinyDeskForTinyLiving": Vector2i(1, 1),
	"TinytLiving_MiracleMirror": Vector2i(1, 1),
	"VerticalMiniGarden": Vector2i(1, 1),
}
 
# Light settings per lighting asset: radius in meters and light color.
const ASSET_LIGHTS := {
	"DonTrippLightFixture": {"radius": 14.0, "color": Color("#FFE2B0")},
	"LampWithoutStorage": {"radius": 6.0, "color": Color("#FFD9A0")},
	"TheModernDeskLamp": {"radius": 4.5, "color": Color("#FFF1CC")},
}
 
static func light_radius_for_asset(asset_name: String) -> float:
	return float(ASSET_LIGHTS.get(asset_name, {}).get("radius", 0.0))
 
static func light_color_for_asset(asset_name: String) -> Color:
	return ASSET_LIGHTS.get(asset_name, {}).get("color", Color.WHITE)
 
const WALL_PLACEABLE_ASSETS := ["JustALittlePeek", "SimpleandCleanArt", "TinytLiving_MiracleMirror", "TieredShelf"]
 
static func placement_type_for_asset(asset_name: String) -> String:
	return "wall" if WALL_PLACEABLE_ASSETS.has(asset_name) else "floor"
 
static func wall_footprint_for_asset(asset_name: String) -> Vector2i:
	match asset_name:
		"JustALittlePeek": return Vector2i(4, 8) # 1 block wide, 2 blocks tall.
		"SimpleandCleanArt", "TinytLiving_MiracleMirror", "TieredShelf": return Vector2i(4, 4)
	return Vector2i.ONE
 
static func wall_vertical_alignment_for_asset(asset_name: String) -> String:
	return "bottom" if asset_name == "JustALittlePeek" else "center"
 
static func footprint_for_asset(asset_name: String) -> Vector2i:
	return ASSET_FOOTPRINTS.get(asset_name, Vector2i.ONE)
 
static func visual_height_for_asset(asset_name: String) -> float:
	match asset_name:
		"VerticalMiniGarden":
			return 2.0
		"TinytLiving_MiracleMirror":
			return 3.0
		"TheModernDeskLamp":
			return 1.0
	return 0.0
 
static func should_stretch_width(asset_name: String) -> bool:
	return asset_name == "LovelyLoveseat"
 
static func can_place_on_table(asset_name: String) -> bool:
	return asset_name in ["BotanicalBookends", "MyKindaZen", "TheModernDeskLamp"]
 
static func visual_scale_for_asset(asset_name: String) -> Vector3:
	return Vector3(1.0, 1.1, 1.1) if asset_name == "LovelyLoveseat" else Vector3.ONE
 
static func render_scale_for_asset(asset_name: String) -> float:
	match asset_name:
		"NotQuiteOrbitalSitting":
			return 0.8
		"LovelyArmchair", "LovelyDiningChair":
			return 0.9
	return 1.0
 
static func floor_offset_for_asset(asset_name: String) -> float:
	return -0.15 if asset_name == "OpenShelf" else 0.0
 
func is_light() -> bool:
	return light_radius > 0.0
 
func is_wallpaper() -> bool:
	return item_type == WALLPAPER_TYPE
 
func get_rotated_footprint() -> Vector2i:
	if direction % 2 == 1:
		return Vector2i(footprint_blocks.y, footprint_blocks.x)
	return footprint_blocks
 
func _init(name: String = "Empty", price: float = 0.0,
		condition: String = "NEW", color: String = "null",
		id: int = 0, model: PackedScene = null, item_type_string: String = "NONE"):
	self.name = name
	self.price = price
	self.condition = condition
	self.id = id
	self.color = color
	self.model = model
	self.item_type = item_type_string
	# Every Item built from an asset name (shop catalog, saved rooms, level
	# defaults) picks up that asset's light settings automatically.
	self.light_radius = Item.light_radius_for_asset(name)
	self.light_color = Item.light_color_for_asset(name)
 
static func empty():
	return Item.new()
 
