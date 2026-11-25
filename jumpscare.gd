extends Sprite2D
var growingTimer : float = 0
func _ready() -> void:
	visible = false
	
func scare() -> void:
	visible=true
	growingTimer = 0.5
	
func _process(delta: float) -> void:
	if(Input.is_action_just_pressed("addObjective")):
		scare()
	if(growingTimer>0):
		scale*=1.14
		growingTimer-=delta
		if(growingTimer<=0):
			endScare()
func endScare() -> void:
	pass
		
	
