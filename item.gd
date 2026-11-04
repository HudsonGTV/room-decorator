class_name Item
extends Resource

@export var name: String = "null"
@export var price: float = 0.0
@export var condition: String = "NEW"
@export var id: int = 0

func _init(name: String, price: float, condition: String, id: int):
	self.name = name
	self.price = price
	self.condition = condition
	self.id = id
	
