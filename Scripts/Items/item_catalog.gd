class_name ItemCatalog
extends RefCounted

## PURPOSE:
## Builds the list of everything the player can buy and place: one Item per
## furniture model on disk, plus the wallpaper colors, grouped by category.
##
## RESPONSIBILITIES:
## - Scan the furniture folder and create an Item per .glb (with its icon).
## - Sort items into categories by keywords in the file name, and price them.
## - Add the wallpaper colors as their own category.
## - Create standalone furniture Items for code that needs one outside the
##   shop (level default furniture).
##
## ADDING CONTENT:
## - New furniture: drop the .glb into FURNITURE_PATH and a same-named .png
##   into ICON_PATH. If its name doesn't match a CATEGORY_KEYWORDS entry it
##   lands in "What-is-it". Size/scale tweaks go in FurnitureSpecs.
## - New wallpaper: add an entry to WALLPAPERS.
##
## IDS:
## Ids are assigned in folder order starting at FIRST_FURNITURE_ID, so they can
## change when files are added. RoomSave therefore saves items by name.
##
## DEPENDENCIES:
## - Item, FurnitureSpecs
##
## USED BY:
## - GameUI (owns the catalog), BuildMenu, ShopUI, RoomController, RoomSave.

## One shop/build-menu tab: a category name and the items in it.
class Category:
	var name: String
	var items: Array[Item] = []

	func _init(category_name: String) -> void:
		name = category_name

	func add_variant(item: Item) -> void:
		items.append(item)


const FURNITURE_PATH := "res://Assets/dorm_furniture_models/"
const ICON_PATH := "res://Assets/icons/"

## Models kept on disk but not sold: ceiling fixtures need ceiling placement,
## which the room doesn't have yet.
const EXCLUDED_ASSETS := ["DonTrippLightFixture"]

const FIRST_FURNITURE_ID := 7
## Wallpaper ids start well clear of furniture ids.
const WALLPAPER_ID_START := 1000
const UNKNOWN_CATEGORY := "What-is-it"
const DEFAULT_PRICE := 50

## Category -> keywords. A file name (lowercased, without "-" and "_") that
## contains a keyword belongs to that category. First match wins, in this order.
const CATEGORY_KEYWORDS := {
	"Lighting": ["lamp", "lightfixture"],
	"Bed": ["bed"],
	"Chair": ["chair", "sitting"],
	"Sofa": ["sofa", "loveseat", "couch"],
	"Table": ["table", "orbitalhighdining"],
	"Desk": ["desk"],
	"Shelf": ["shelf", "bookcase"],
	"Dresser": ["dresser"],
	"Ottoman": ["pouffe"],
	"Bathroom": ["lavatory", "vanity", "sink"],
	"Carpet": ["carpet", "rug"],
	"Media": ["media"],
	"Decor": ["bookends", "justalittlepeek", "mykindazen", "simpleandcleanart", "mirror"],
	"Plant": ["garden"],
	"Console": ["console"],
}

## Every item in a category shares that category's price.
const CATEGORY_PRICES := {
	"Bed": 100,
	"Desk": 75,
	"Chair": 40,
	"Lighting": 30,
	"Table": 50,
	"Sofa": 100,
	"Shelf": 60,
	"Dresser": 60,
	"Ottoman": 40,
	"Bathroom": 75,
	"Carpet": 30,
	"Media": 100,
	"Decor": 25,
	"Plant": 40,
	"Console": 50,
}

## Purchasable wall colors. Unlike furniture, a wallpaper is bought once and
## can then be applied as often as the player likes.
const WALLPAPERS := [
	{"name": "Cloud White", "color": "#F6F3EE", "price": 15},
	{"name": "Blush Pink", "color": "#F4C6CF", "price": 20},
	{"name": "Peach Cream", "color": "#FFDDB8", "price": 20},
	{"name": "Butter Yellow", "color": "#FFF1A8", "price": 20},
	{"name": "Sage Green", "color": "#BFDDB0", "price": 25},
	{"name": "Mint", "color": "#BEEAD8", "price": 25},
	{"name": "Sky Blue", "color": "#B9DAF2", "price": 25},
	{"name": "Lavender", "color": "#D9C8F0", "price": 25},
	{"name": "Terracotta", "color": "#D98B6A", "price": 35},
	{"name": "Navy", "color": "#3F5A85", "price": 40},
	{"name": "Charcoal", "color": "#555A63", "price": 40},
	{"name": "Comet Orange", "color": "#E87500", "price": 50},
	{"name": "Temoc Green", "color": "#154734", "price": 50},
]

## Categories in the order they were first seen (this is the tab order).
var categories: Array[Category] = []


## Rebuilds the catalog from disk: furniture first, then the wallpaper category.
func build() -> void:
	categories.clear()
	var directory := DirAccess.open(FURNITURE_PATH)
	if directory == null:
		push_error("Furniture folder not found.")
		return
	var next_id := FIRST_FURNITURE_ID
	for file_name in directory.get_files():
		if file_name.get_extension().to_lower() != "glb":
			continue
		var asset_name := file_name.get_basename()
		if asset_name in EXCLUDED_ASSETS:
			continue
		var category := get_or_create_category(get_category(asset_name))
		var model := load(FURNITURE_PATH + file_name) as PackedScene
		if model == null:
			continue
		var price: float = CATEGORY_PRICES.get(category.name, DEFAULT_PRICE)
		var furniture := make_furniture(asset_name, price, next_id, model, category.name)
		var icon_path := ICON_PATH + asset_name + ".png"
		if ResourceLoader.exists(icon_path):
			furniture.thumbnail = load(icon_path) as Texture2D
		category.add_variant(furniture)
		next_id += 1
	_add_wallpapers()


## Every item across all categories, in tab order.
func get_all_items() -> Array[Item]:
	var result: Array[Item] = []
	for category in categories:
		for item in category.items:
			result.append(item)
	return result


func get_or_create_category(category_name: String) -> Category:
	for category in categories:
		if category.name == category_name:
			return category
	var new_category := Category.new(category_name)
	categories.append(new_category)
	return new_category


## Category for a furniture file name, from CATEGORY_KEYWORDS.
static func get_category(file_name: String) -> String:
	var normalized := file_name.to_lower().replace("-", "").replace("_", "")
	for category in CATEGORY_KEYWORDS:
		for keyword in CATEGORY_KEYWORDS[category]:
			if normalized.contains(keyword):
				return category
	return UNKNOWN_CATEGORY


## Creates a furniture Item for `asset_name` with all of its FurnitureSpecs
## applied. `category` defaults to the keyword match for the name.
static func make_furniture(asset_name: String, price: float, id: int, model: PackedScene, category: String = "") -> Item:
	if category == "":
		category = get_category(asset_name)
	var furniture := Item.new(asset_name, price, "NEW", "", id, model, category)
	FurnitureSpecs.apply_to(furniture)
	return furniture


## Small solid-color picture used as a wallpaper's shop/build-menu thumbnail.
static func make_swatch(swatch_color: Color) -> ImageTexture:
	var image := Image.create(128, 96, false, Image.FORMAT_RGBA8)
	image.fill(swatch_color)
	return ImageTexture.create_from_image(image)


func _add_wallpapers() -> void:
	var category := get_or_create_category(Item.WALLPAPER_TYPE)
	var next_id := WALLPAPER_ID_START
	for entry in WALLPAPERS:
		var wall_color := Color.html(entry["color"])
		# No model: the swatch thumbnail is all a wallpaper needs.
		var wallpaper := Item.new(entry["name"], float(entry["price"]), "NEW", wall_color.to_html(false), next_id, null, Item.WALLPAPER_TYPE)
		wallpaper.thumbnail = make_swatch(wall_color)
		category.add_variant(wallpaper)
		next_id += 1
