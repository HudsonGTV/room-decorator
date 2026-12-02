class_name FurnitureSpecs
extends RefCounted

## PURPOSE:
## The single source of per-model tuning for every furniture asset: how big its
## footprint is, whether it hangs on a wall, how it is scaled, whether it gives
## off light, and where a lamp's bulb sits.
##
## RESPONSIBILITIES:
## - Hold the per-asset lookup tables, keyed by the GLB file name
##   (e.g. "MurphyBed" for Assets/dorm_furniture_models/MurphyBed.glb).
## - Copy the right values onto a new Item (apply_to).
##
## ADDING A NEW FURNITURE MODEL:
## Drop the .glb (and a matching icon in Assets/icons/) into the furniture
## folder; ItemCatalog picks it up automatically. Then add an entry here only
## if it needs something other than the defaults (1x1 floor footprint, no light,
## fitted to its footprint).
##
## DEPENDENCIES:
## - Item (the resource these values are copied onto)
##
## USED BY:
## - ItemCatalog (building shop items), Item._init (light settings),
##   GridManager / FurnitureRenderer (tabletop rules, lamp fixtures),
##   TitleScreen (sizing the preview room's furniture).

# Floor footprints in grid cells (one cell is GridManager.CELL_SIZE = 2 m),
# based on each GLB's X/Z bounds. X is width; Y here is depth (world Z).
# Anything not listed is 1x1.
const FOOTPRINTS := {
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

# Light-emitting assets: reach in meters (Item.light_radius) and light color.
const LIGHTS := {
	"DonTrippLightFixture": {"radius": 14.0, "color": Color("#FFE2B0")},
	"LampWithoutStorage": {"radius": 6.0, "color": Color("#FFD9A0")},
	"TheModernDeskLamp": {"radius": 4.5, "color": Color("#FFF1CC")},
}

# Where each lamp model emits light, in the model's own (unscaled) space,
# measured from the GLB geometry. Reach and color come from LIGHTS; these only
# say where the light and glow are.
#   light:       OmniLight position (just outside the bulb / inside the shade)
#   strength:    brightness relative to a floor lamp
#   bulb:        optional small glowing bulb visible through the shade opening
#   bulb_radius: size of that bulb
#   shade_y:     optional height band of the model that glows like a lit shade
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

# Assets that hang on a wall instead of standing on the floor.
const WALL_ASSETS := ["JustALittlePeek", "SimpleandCleanArt", "TinytLiving_MiracleMirror", "TieredShelf"]

# Wall footprints in wall cells (GridManager.WALL_CELL_SIZE = 0.5 m), as
# (along the wall, height). Wall assets not listed use 1x1.
const WALL_FOOTPRINTS := {
	"JustALittlePeek": Vector2i(4, 8),	# 1 block wide, 2 blocks tall.
	"SimpleandCleanArt": Vector2i(4, 4),
	"TinytLiving_MiracleMirror": Vector2i(4, 4),
	"TieredShelf": Vector2i(4, 4),
}

# Wall items are vertically centered in their footprint unless listed here.
const WALL_BOTTOM_ALIGNED := ["JustALittlePeek"]

# Small decor that may sit on top of a "Table" item instead of the floor.
const TABLETOP_ASSETS := ["BotanicalBookends", "MyKindaZen", "TheModernDeskLamp"]

# Cap on rendered height, in floor cells, for models that would otherwise be
# scaled up too tall when fitted to their footprint. 0 = no cap.
const VISUAL_HEIGHTS := {
	"VerticalMiniGarden": 2.0,
	"TinytLiving_MiracleMirror": 3.0,
	"TheModernDeskLamp": 1.0,
}

# Models stretched to fill their footprint width instead of scaled uniformly.
const STRETCH_TO_WIDTH := ["LovelyLoveseat"]

# Extra per-axis scale applied on top of the fitted scale.
const AXIS_SCALES := {
	"LovelyLoveseat": Vector3(1.0, 1.1, 1.1),
}

# Uniform shrink for models that look oversized after fitting.
const RENDER_SCALES := {
	"NotQuiteOrbitalSitting": 0.8,
	"LovelyArmchair": 0.9,
	"LovelyDiningChair": 0.9,
}

# Vertical nudge (meters) for models whose origin isn't at their base.
const FLOOR_OFFSETS := {
	"OpenShelf": -0.15,
}


## Copies every per-asset setting for `item.name` onto the item.
## Light radius/color are set by Item._init already, so they are not repeated.
static func apply_to(item: Item) -> void:
	var asset_name := item.name
	item.footprint_blocks = footprint_for_asset(asset_name)
	item.visual_height_blocks = visual_height_for_asset(asset_name)
	item.stretch_width_to_footprint = should_stretch_width(asset_name)
	item.visual_axis_scale = visual_scale_for_asset(asset_name)
	item.render_scale_multiplier = render_scale_for_asset(asset_name)
	item.floor_contact_offset = floor_offset_for_asset(asset_name)
	item.placement_type = placement_type_for_asset(asset_name)
	item.wall_footprint = wall_footprint_for_asset(asset_name)
	item.wall_vertical_alignment = wall_vertical_alignment_for_asset(asset_name)


static func footprint_for_asset(asset_name: String) -> Vector2i:
	return FOOTPRINTS.get(asset_name, Vector2i.ONE)


static func light_radius_for_asset(asset_name: String) -> float:
	return float(LIGHTS.get(asset_name, {}).get("radius", 0.0))


static func light_color_for_asset(asset_name: String) -> Color:
	return LIGHTS.get(asset_name, {}).get("color", Color.WHITE)


static func lamp_fixture_for_asset(asset_name: String) -> Dictionary:
	return LAMP_FIXTURES.get(asset_name, {})


## "wall" or "floor" (matches Item.placement_type).
static func placement_type_for_asset(asset_name: String) -> String:
	return "wall" if WALL_ASSETS.has(asset_name) else "floor"


static func wall_footprint_for_asset(asset_name: String) -> Vector2i:
	return WALL_FOOTPRINTS.get(asset_name, Vector2i.ONE)


## "bottom" or "center" (matches Item.wall_vertical_alignment).
static func wall_vertical_alignment_for_asset(asset_name: String) -> String:
	return "bottom" if WALL_BOTTOM_ALIGNED.has(asset_name) else "center"


static func visual_height_for_asset(asset_name: String) -> float:
	return float(VISUAL_HEIGHTS.get(asset_name, 0.0))


static func should_stretch_width(asset_name: String) -> bool:
	return STRETCH_TO_WIDTH.has(asset_name)


static func can_place_on_table(asset_name: String) -> bool:
	return TABLETOP_ASSETS.has(asset_name)


static func visual_scale_for_asset(asset_name: String) -> Vector3:
	return AXIS_SCALES.get(asset_name, Vector3.ONE)


static func render_scale_for_asset(asset_name: String) -> float:
	return float(RENDER_SCALES.get(asset_name, 1.0))


static func floor_offset_for_asset(asset_name: String) -> float:
	return float(FLOOR_OFFSETS.get(asset_name, 0.0))
