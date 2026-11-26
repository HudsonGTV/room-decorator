extends CanvasLayer

@onready var color_rect: ColorRect = $ColorRect

func _ready() -> void:
	color_rect.modulate.a = 0.0
	
func update_message(mesg:String) -> void:
	$Label.text = mesg
	
func fade_to_black(duration: float = 0.5) -> void:
	print("FADING!")
	var tween := create_tween()
	tween.tween_property(color_rect, "modulate:a", 1.0, duration)
	await tween.finished
	$Label.visible=true

func fade_from_black(duration: float = 0.5) -> void:
	$Label.visible=false
	var tween := create_tween()
	tween.tween_property(color_rect, "modulate:a", 0.0, duration)
	await tween.finished
