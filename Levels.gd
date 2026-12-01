class_name Levels

const LEVELCOUNT = 3

static func get_level(l: int) -> Dictionary:
	var r = Requirement
	match l:
		1:
			return {
				"time": 60,
				"student": "A hobbyist and trinket collector who needs room to display treasured finds and work on projects.",
				"funcs": [
					func(grid, wall_grid): return _shelf_count(grid, wall_grid) >= 3,
					func(grid, _wall_grid = []): return r.Greater_than(r.Count.bind(grid, r.Is_Type.bind("Desk"), r.any.bind()), 0)
				],
				"count_funcs": [
					func(grid, wall_grid): return _shelf_count(grid, wall_grid),
					func(grid, _wall_grid = []): return r.Count(grid, r.Is_Type.bind("Desk"), r.any.bind())
				],
				"targets": [3, 1],
				"descriptions": ["Place at least 3 shelves", "Place a desk"]
			}
		2:
			return {
				"time": 60,
				"student": "A fashion student who needs plenty of wardrobe space and a mirror for outfit checks.",
				"funcs": [
					func(grid, _wall_grid = []): return r.Greater_than(r.Count.bind(grid, r.Is_Type.bind("Dresser"), r.any.bind()), 2),
				func(grid, wall_grid): return _mirror_next_to_dresser(grid, wall_grid)
				],
				"count_funcs": [
					func(grid, _wall_grid = []): return r.Count(grid, r.Is_Type.bind("Dresser"), r.any.bind()),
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
					func(grid, _wall_grid = []): return _nearby_types(grid, "Bed", "BotanicalBookends", 1),
					func(grid, _wall_grid = []): return _bed_near_lighting(grid),
					func(grid, wall_grid): return _shelf_count(grid, wall_grid) >= 2
				],
				"count_funcs": [
					func(grid, _wall_grid = []): return int(_nearby_types(grid, "Bed", "BotanicalBookends", 1)),
					func(grid, _wall_grid = []): return int(_bed_near_lighting(grid)),
					func(grid, wall_grid): return _shelf_count(grid, wall_grid)
				],
				"targets": [1, 1, 2],
				"descriptions": ["Place Botanical Bookends within 1 block of a bed", "Place lighting within 1 block of a bed", "Place at least 2 shelves"]
			}
		_:
			return {"time": 0, "student": "", "funcs": [], "descriptions": []}

static func _nearby_types(grid: Array, first_type: String, second_name: String, max_distance: int) -> bool:
	return Requirement.Any(grid, Requirement.Is_Type.bind(first_type), func(first):
		return Requirement.Any(grid, func(candidate): return candidate.get("item").name == second_name,
			Requirement.Within_distance.bind(first, max_distance)))

static func _bed_near_lighting(grid: Array) -> bool:
	return Requirement.Any(grid, Requirement.Is_Type.bind("Bed"), func(bed):
		return Requirement.Any(grid, Requirement.Is_Type.bind("Lighting"),
			Requirement.Within_distance.bind(bed, 1)))

static func _shelf_count(grid: Array, wall_grid: Array) -> int:
	var count := Requirement.Count(grid, Requirement.Is_Type.bind("Shelf"), Requirement.any.bind())
	for side in wall_grid:
		for x in range(side.size()):
			for y in range(side[x].size()):
				var item = side[x][y]
				if item is Item and item.item_type == "Shelf" and item.wall_origin == Vector2i(x, y):
					count += 1
	return count

static func _mirror_next_to_dresser(grid: Array, wall_grid: Array) -> bool:
	# The mirror is wall mounted. Map its along-wall half-meter cells to floor blocks
	# and accept a dresser touching the corresponding edge of the room.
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
