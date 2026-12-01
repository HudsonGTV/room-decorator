extends Node
class_name PlayerProperties

# FOR DEBUGGING PURPOSES
const DEBUG_SWITCH: bool = false

const STARTING_BALANCE: float = 1000.0
const LEVEL_WIN_REWARD: float = 50.0
static var balance: float = STARTING_BALANCE
static var earned_rewards: float = 0.0
static var free_build_mode: bool = false

# added dictionary to store furniture ids and qty
static var inventory: Dictionary = {}

static func has_unlimited_inventory() -> bool:
	return DEBUG_SWITCH or not free_build_mode

static func reset_balance() -> void:
	balance = STARTING_BALANCE + earned_rewards

static func award_level_win() -> void:
	earned_rewards += LEVEL_WIN_REWARD
	balance += LEVEL_WIN_REWARD

static func reset_inventory() -> void:
	inventory.clear()

# Not named reset_state(): PlayerProperties.reset_state() resolves to the
# built-in Resource.reset_state() on the script object and silently does nothing.
static func reset_player_state() -> void:
	reset_balance()
	reset_inventory()
	
static func get_quantity(item_id: int) -> int:
	if has_unlimited_inventory():
		return 99
	return inventory.get(item_id, 0)

static func consume_item(item_id: int) -> bool:
	if has_unlimited_inventory():
		return true
	var qty: int = inventory.get(item_id, 0)
	if qty <= 0:
		return false
	if qty == 1:
		inventory.erase(item_id)
	else:
		inventory[item_id] = qty - 1
	return true

static func return_item(item_id: int, amount: int = 1) -> void:
	if has_unlimited_inventory() or amount <= 0:
		return
	inventory[item_id] = inventory.get(item_id, 0) + amount

static func purchase_item(item: Item) -> bool:
	if item == null or item.price > balance:
		return false
	balance -= item.price
	if not has_unlimited_inventory():
		inventory[item.id] = inventory.get(item.id, 0) + 1
	return true
