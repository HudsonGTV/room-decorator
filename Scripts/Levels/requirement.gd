class_name Requirement
extends RefCounted

## PURPOSE:
## Small building blocks for writing level objectives as functions of the
## room's floor grid (see Levels).
##
## HOW IT WORKS:
## The grid is GridManager's floor layout: grid[x][y] is the Item covering
## that cell (or null). The iterators visit each *item* once, at its origin
## cell, as a dictionary {"x", "y", "item"}; empty cells are visited as
## Item.empty(). `filter` picks which entries to look at and `check` tests
## each one.
##
## EXAMPLE: "every bed has a lamp within 1 cell"
##   Requirement.each(grid, Requirement.is_type.bind("Bed"), func(bed):
##       return Requirement.any(grid, Requirement.is_type.bind("Lighting"),
##           Requirement.within_distance.bind(bed, 1)))
##
## Note: binding works right-to-left, so `within_distance.bind(bed, 1)` called
## with `lamp` evaluates within_distance(lamp, bed, 1).
##
## DEPENDENCIES:
## - Item
##
## USED BY:
## - Levels


# --- Iterators -----------------------------------------------------------

## True if `check` passes for every entry that matches `filter`.
static func each(grid: Array, filter: Callable, check: Callable) -> bool:
	for entry in _entries(grid):
		if filter.call(entry) and not check.call(entry):
			return false
	return true


## True if `check` passes for at least one entry that matches `filter`.
static func any(grid: Array, filter: Callable, check: Callable) -> bool:
	for entry in _entries(grid):
		if filter.call(entry) and check.call(entry):
			return true
	return false


## How many entries match `filter` and pass `check`.
static func count(grid: Array, filter: Callable, check: Callable) -> int:
	var total := 0
	for entry in _entries(grid):
		if filter.call(entry) and check.call(entry):
			total += 1
	return total


## Sum of `value(entry)` over entries matching `filter` (non-int results are
## ignored).
static func sum(grid: Array, filter: Callable, value: Callable) -> int:
	var total: int = 0
	for entry in _entries(grid):
		if filter.call(entry):
			var result = value.call(entry)
			if typeof(result) == TYPE_INT:
				total += result
	return total


# --- Combinators (take zero-argument callables) -------------------------

static func negate(fn: Callable) -> bool:
	return not fn.call()


static func either(fn: Callable, fn2: Callable) -> bool:
	return fn.call() or fn2.call()


static func both(fn: Callable, fn2: Callable) -> bool:
	return fn.call() and fn2.call()


static func exactly_one(fn: Callable, fn2: Callable) -> bool:
	return fn.call() != fn2.call()


static func equals(fn: Callable, value: int) -> bool:
	return fn.call() == value


static func string_equals(fn: Callable, value: String) -> bool:
	return fn.call() == value


static func greater_than(fn: Callable, value: int) -> bool:
	return fn.call() > value


static func less_than(fn: Callable, value: int) -> bool:
	return fn.call() < value


# --- Entry tests ({"x", "y", "item"} dictionaries) -----------------------

## Gap in cells between two items' footprints along x plus along y
## (0 = touching or overlapping).
static func distance(a: Dictionary, b: Dictionary) -> int:
	var a_item: Item = a.get("item")
	var b_item: Item = b.get("item")
	var a_size := a_item.get_rotated_footprint() if a_item != null else Vector2i.ONE
	var b_size := b_item.get_rotated_footprint() if b_item != null else Vector2i.ONE
	var a_left: int = a.get("x")
	var a_top: int = a.get("y")
	var b_left: int = b.get("x")
	var b_top: int = b.get("y")
	var dx := maxi(0, maxi(a_left - (b_left + b_size.x - 1), b_left - (a_left + a_size.x - 1)))
	var dy := maxi(0, maxi(a_top - (b_top + b_size.y - 1), b_top - (a_top + a_size.y - 1)))
	return dx + dy


static func is_distance(a: Dictionary, b: Dictionary, d: int) -> bool:
	return distance(a, b) == d


static func within_distance(a: Dictionary, b: Dictionary, d: int) -> bool:
	return distance(a, b) <= d


static func price(entry: Dictionary) -> int:
	return entry.get("item").price


static func is_color(entry: Dictionary, color: String) -> bool:
	return entry.get("item").color == color


static func is_id(entry: Dictionary, id: int) -> bool:
	return entry.get("item").id == id


## True when the entry's item is in category `item_type` (e.g. "Bed").
static func is_type(entry: Dictionary, item_type: String) -> bool:
	return item_type == entry.get("item").item_type


static func is_named(entry: Dictionary, asset_name: String) -> bool:
	return entry.get("item").name == asset_name


## Matches everything; use as a filter or check that always passes.
static func always(_entry) -> bool:
	return true


# --- Internals -----------------------------------------------------------

## One {"x", "y", "item"} per item (at its origin cell) and per empty cell.
static func _entries(grid: Array) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for x in range(len(grid)):
		for y in range(len(grid[x])):
			if not _is_item_anchor(grid, x, y):
				continue
			var item = grid[x][y]
			entries.append({"x": x, "y": y, "item": item if is_instance_of(item, Item) else Item.empty()})
	return entries


## Cells other than an item's origin are skipped so multi-cell items count once.
static func _is_item_anchor(grid: Array, x: int, y: int) -> bool:
	var value = grid[x][y]
	return not is_instance_of(value, Item) or value.grid_origin == Vector2i(x, y)
