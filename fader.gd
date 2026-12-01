extends CanvasLayer

@onready var color_rect: ColorRect = $ColorRect

func _ready() -> void:
	color_rect.modulate.a = 0.0
	
func update_message(mesg:String) -> void:
	$Label.text = mesg

func show_restart_button() -> void:
	var button := Button.new()
	button.name = "RestartButton"
	button.text = "Restart"
	button.custom_minimum_size = Vector2(220, 64)
	button.add_theme_font_size_override("font_size", 32)
	button.anchor_left = 0.5
	button.anchor_right = 0.5
	button.anchor_top = 0.62
	button.anchor_bottom = 0.62
	button.offset_left = -110
	button.offset_right = 110
	button.offset_top = -32
	button.offset_bottom = 32
	button.pressed.connect(_restart_current_level)
	add_child(button)

func hide_restart_button() -> void:
	var button := get_node_or_null("RestartButton")
	if button != null:
		button.queue_free()

func _restart_current_level() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("restart_level"):
		scene.restart_level()
	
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
