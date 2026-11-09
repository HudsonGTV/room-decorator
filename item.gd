class_name Item
extends Resource

enum { NORTH, EAST, SOUTH, WEST }

@export var name: String = "null"
@export var price: float = 0.0
@export var condition: String = "NEW"
@export var color : String = "null"  #probably use the built-in constructor Color(String) to get the actual value
@export var id: int = 0
@export var direction = Item.SOUTH

func _init(name: String, price: float, condition: String, color : String, id: int):
	self.name = name
	self.price = price
	self.condition = condition
	self.id = id
	self.color = color

static func empty():
	return Item.new("Empty", 0, "NEW", "null", 0)
