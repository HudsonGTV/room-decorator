extends Node
class_name PlayerProperties

const STARTING_BALANCE: float = 500.0
static var balance: float = STARTING_BALANCE

static func reset_balance() -> void:
	balance = STARTING_BALANCE
