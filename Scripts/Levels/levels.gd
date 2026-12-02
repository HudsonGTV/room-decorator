class_name Levels
extends RefCounted

## PURPOSE:
## Defines the Move-in Prep levels: who the student is, how long the player
## has, and what the room must contain.
##
## LEVEL FORMAT (returned by get_level):
##   time:         seconds on the clock
##   student:      text shown at the top of the objectives panel
##   descriptions: one line of text per objective
##   funcs:        per objective, fn(grid, wall_grid) -> bool (objective met)
##   count_funcs:  per objective, fn(grid, wall_grid) -> int (progress shown)
##   targets:      per objective, the number shown after the slash
## `grid` is GridManager's floor layout (tabletop decor overlaid) and
## `wall_grid` its wall layout; see Requirement for helpers.
##
## ADDING A LEVEL:
## Add a `match` branch in get_level and bump LEVEL_COUNT.
##
## DEPENDENCIES:
## - Requirement, Item
##
## USED BY:
## - RoomController

const LEVEL_COUNT := 3


static func get_level(number: int) -> Dictionary:
	var r := Requirement
	match number:
		1:
			return {
				"time": 60,
				"student": "A hobbyist and trinket collector who needs room to display treasured finds and work on projects.",
				"funcs": [
					func(grid, wall_grid): return _shelf_count(grid, wall_grid) >= 3,
					func(grid, _wall_grid = []): return r.greater_than(r.count.bind(grid, r.is_type.bind("Desk"), r.always), 0)
				],
				"count_funcs": [
					func(grid, wall_grid): return _shelf_count(grid, wall_grid),
					func(grid, _wall_grid = []): return r.count(grid, r.is_type.bind("Desk"), r.always)
				],
				"targets": [3, 1],
				"descriptions": ["Place at least 3 shelves", "Place a desk"]
			}
		2:
			return {
				"time": 60,
				"student": "A fashion student who needs plenty of wardrobe space and a mirror for outfit checks.",
				"funcs": [
					func(grid, _wall_grid = []): return r.greater_than(r.count.bind(grid, r.is_type.bind("Dresser"), r.always), 2),
					func(grid, wall_grid): return _mirror_next_to_dresser(grid, wall_grid)
				],
				"count_funcs": [
					func(grid, _wall_grid = []): return r.count(grid, r.is_type.bind("Dresser"), r.always),
					func(grid, wall_grid): return int(_mirror_next_to_dresser(grid, wall_grid))
				],
				"targets": [3, 1],
				"descriptions": ["Place at least 3 dressers", "Place a mirror next to a dresser"]
			}
		3:
			return {
				"time": 60,
				"student": "A student who loves reading late into the night and wants books and gentle lighting close to bed.",
				"funcs": [
					func(grid, _wall_grid = []): return _named_near_type(grid, "Bed", "BotanicalBookends", 1),
					func(grid, _wall_grid = []): return _bed_near_lighting(grid),
					func(grid, wall_grid): return _shelf_count(grid, wall_grid) >= 2
				],
				"count_funcs": [
					func(grid, _wall_grid = []): return int(_named_near_type(grid, "Bed", "BotanicalBookends", 1)),
					func(grid, _wall_grid = []): return int(_bed_near_lighting(grid)),
					func(grid, wall_grid): return _shelf_count(grid, wall_grid)
				],
				"targets": [1, 1, 2],
				"descriptions": ["Place Botanical Bookends within 1 block of a bed", "Place lighting within 1 block of a bed", "Place at least 2 shelves"]
			}
		_:
			return {"time": 0, "student": "", "funcs": [], "descriptions": []}


## True if some item named `asset_name` is within `max_distance` cells of an
## item of category `item_type`.
static func _named_near_type(grid: Array, item_type: String, asset_name: String, max_distance: int) -> bool:
	return Requirement.any(grid, Requirement.is_type.bind(item_type), func(anchor):
		return Requirement.any(grid, Requirement.is_named.bind(asset_name),
			Requirement.within_distance.bind(anchor, max_distance)))


static func _bed_near_lighting(grid: Array) -> bool:
	return Requirement.any(grid, Requirement.is_type.bind("Bed"), func(bed):
		return Requirement.any(grid, Requirement.is_type.bind("Lighting"),
			Requirement.within_distance.bind(bed, 1)))


## Floor shelves plus wall-mounted shelves (each counted once).
static func _shelf_count(grid: Array, wall_grid: Array) -> int:
	var total := Requirement.count(grid, Requirement.is_type.bind("Shelf"), Requirement.always)
	for side in wall_grid:
		for x in range(side.size()):
			for y in range(side[x].size()):
				var item = side[x][y]
				if item is Item and item.item_type == "Shelf" and item.wall_origin == Vector2i(x, y):
					total += 1
	return total


## The mirror is wall mounted. Map its along-wall cells (4 per floor cell) to
## floor cells and accept a dresser against that wall within 1 cell of it.
## Wall 0 (back) runs along floor x at y == 0; wall 1 (west) runs along floor
## y at x == 0.
static func _mirror_next_to_dresser(grid: Array, wall_grid: Array) -> bool:
	var floor_width := grid.size()
	for side in range(2):
		if side >= wall_grid.size():
			continue
		for x in range(wall_grid[side].size()):
			for y in range(wall_grid[side][x].size()):
				var mirror = wall_grid[side][x][y]
				if mirror == null or mirror.name != "TinytLiving_MiracleMirror":
					continue
				var along := int(float(mirror.wall_origin.x) / 4.0)
				for dresser_x in range(floor_width):
					for dresser_y in range(grid[dresser_x].size()):
						var item = grid[dresser_x][dresser_y]
						if not is_instance_of(item, Item) or item.grid_origin != Vector2i(dresser_x, dresser_y) or item.item_type != "Dresser":
							continue
						var at_wall = dresser_y == 0 if side == 0 else dresser_x == 0
						var along_dresser = dresser_x if side == 0 else dresser_y
						if at_wall and absi(along_dresser - along) <= 1:
							return true
	return false
