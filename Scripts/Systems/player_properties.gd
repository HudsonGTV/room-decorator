class_name PlayerProperties
extends RefCounted

## PURPOSE:
## The player's money and owned-but-unplaced furniture, shared by every scene.
## Everything is static, so use it as PlayerProperties.balance etc.; it is
## never instanced and is not an autoload.
##
## RESPONSIBILITIES:
## - Comet Cash balance, including rewards earned by winning levels.
## - Inventory: catalog item id -> how many the player owns but hasn't placed.
## - Which mode the room is in (free_build_mode).
##
## INVENTORY RULES:
## Move-in Prep (free_build_mode == false) has unlimited furniture, so the
## inventory is ignored there. In Room Design you buy with cash (ShopUI),
## placing uses one up, and removing gives it back.
##
## DEPENDENCIES:
## - Item
##
## USED BY:
## - RoomController, ItemPlacer, GameUI, BuildMenu, ShopUI, RoomSave, Fader,
##   Objective

## Set to true to get unlimited furniture in Room Design while debugging.
const DEBUG_SWITCH: bool = false

const STARTING_BALANCE: float = 1000.0
## Comet Cash added when the player beats the last level.
const LEVEL_WIN_REWARD: float = 50.0
## Quantity reported for every item when the inventory is unlimited.
const UNLIMITED_QUANTITY := 99

static var balance: float = STARTING_BALANCE
## Total level rewards; kept when the balance is reset.
static var earned_rewards: float = 0.0
## True in Room Design, false in Move-in Prep. Set by RoomController.
static var free_build_mode: bool = false
## Catalog item id -> quantity owned and not placed.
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
		return UNLIMITED_QUANTITY
	return inventory.get(item_id, 0)

## Uses one of `item_id` (when it is placed). False if none are owned.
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

## Gives back `amount` of `item_id` (when it is removed from the room).
static func return_item(item_id: int, amount: int = 1) -> void:
	if has_unlimited_inventory() or amount <= 0:
		return
	inventory[item_id] = inventory.get(item_id, 0) + amount

## Spends the item's price and adds one to the inventory. False if the
## player can't afford it.
static func purchase_item(item: Item) -> bool:
	if item == null or item.price > balance:
		return false
	balance -= item.price
	if not has_unlimited_inventory():
		inventory[item.id] = inventory.get(item.id, 0) + 1
	return true
