class_name Item
extends Resource

enum { NORTH, EAST, SOUTH, WEST }

@export var name: String = "null"
@export var price: float = 0.0
@export var condition: String = "NEW"
@export var color : String = "null"  #probably use the built-in constructor Color(String) to get the actual value
@export var id: int = 0
@export var direction = Item.SOUTH
@export var model: PackedScene
@export var item_type : String = "NONE"
@export var thumbnail: Texture2D

func _init(name: String = "Empty", price: float = 0.0,
		condition: String = "NEW", color: String = "null",
		id: int = 0, model: PackedScene = null, item_type_string: String = "NONE"):
	self.name = name
	self.price = price
	self.condition = condition
	self.id = id
	self.color = color
	self.model = model
	self.item_type = item_type_string

static func empty():
	return Item.new()
