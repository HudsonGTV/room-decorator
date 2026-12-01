extends Node
class_name PlayerProperties

# FOR DEBUGGING PURPOSES
const DEBUG_SWITCH: bool = true

const STARTING_BALANCE: float = 1000.0
static var balance: float = STARTING_BALANCE
static var free_build_mode: bool = false

# added dictionary to store furniture ids and qty
static var inventory: Dictionary = {}

static func reset_balance() -> void:
	balance = STARTING_BALANCE
	
static func get_quantity(item_id: int) -> int:
	# -------DEBUG----------------
	if DEBUG_SWITCH or free_build_mode: return 99
	#-----------------------------
	
	return inventory.get(item_id, 0)
	# restart the game clears the inventory to avoid
	# player getting all their money back while keeping furnitures
	# when they reset the game
	inventory.clear()

static func purchase_item(item: Item) -> bool:
	if free_build_mode:
		return true
	if item == null or item.price > balance:
		return false
	balance -= item.price
	inventory[item.id] = get_quantity(item.id) + 1
	return true
