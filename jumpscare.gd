extends TextureRect
var growingTimer : float = 0
func _ready() -> void:
	visible = false
	
func scare() -> void:
	visible=true
	growingTimer = 0.18
	
func _process(delta: float) -> void:
	if(growingTimer>0):
		scale*=1.15
		growingTimer-=delta
		if(growingTimer<=0):
			endScare()
			
func endScare() -> void:
	Fader.update_message("You were eaten by Temoc")
	await Fader.fade_to_black(0.7)
	Fader.show_restart_button()
	Fader.show_home_button()
	
