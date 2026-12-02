class_name RoomCamera
extends Camera3D

## PURPOSE:
## The orthographic camera looking into the dorm room, with player controls to
## look around: middle-mouse drag pans, the wheel zooms toward the cursor, and
## Home resets the view.
##
## RESPONSIBILITIES:
## - Aim at the room center on start and remember that as the "home" view.
## - Pan/zoom within limits so the room can't be lost off screen.
## - Ignore the wheel/middle button while the mouse is over UI.
## - Emit `view_changed` so hover/drag previews can follow the new view.
##
## Camera input is always allowed, even while editing is locked (e.g. during
## the jumpscare). Events it uses are marked handled so ItemPlacer, which is
## earlier in the scene tree and therefore receives unhandled input later,
## never sees them.
##
## DEPENDENCIES:
## - None.
##
## USED BY:
## - Dorm room scene (Camera3D node); ItemPlacer listens to view_changed.

## Emitted after the camera pans, zooms or resets.
signal view_changed

const ZOOM_STEP := 0.9			# size multiplier per wheel notch (<1 zooms in)
const MIN_VIEW_SIZE := 6.0		# most zoomed in (visible height in meters)
const MAX_VIEW_SIZE := 25.0		# most zoomed out
const MAX_PAN_DISTANCE := 10.0	# keeps the room from being dragged out of view

var _home_position: Vector3
var _home_size: float
var _panning: bool = false


func _ready() -> void:
	look_at(Vector3.ZERO, Vector3.UP)
	_home_position = global_position
	_home_size = size


func _unhandled_input(event: InputEvent) -> void:
	if _handle_camera_input(event):
		get_viewport().set_input_as_handled()


## Back to the starting position and zoom.
func reset_view() -> void:
	global_position = _home_position
	size = _home_size
	view_changed.emit()


## Returns true when `event` was a camera control.
func _handle_camera_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_MIDDLE:
				# Only start a pan from the 3D view; releasing always stops it.
				_panning = event.pressed and not _pointer_over_ui()
				Input.set_default_cursor_shape(Input.CURSOR_DRAG if _panning else Input.CURSOR_ARROW)
				return true
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				# Wheel events arrive as a press and a release; act on the press,
				# and leave the wheel alone while the mouse is over any UI.
				if event.pressed and not _pointer_over_ui():
					var notches: float = event.factor if event.factor > 0.0 else 1.0
					var step: float = pow(ZOOM_STEP, notches)
					_zoom_at(event.position, step if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / step)
				return true
	elif event is InputEventMouseMotion and _panning:
		if (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE) == 0:
			_stop_panning()		# button was released outside the window
			return false
		_pan_by(event.relative)
		return true
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_HOME:
		reset_view()
		return true
	return false


## True while the mouse is over a visible UI control (panels, buttons, the
## shop, or the full-screen shop overlay while it is open).
func _pointer_over_ui() -> bool:
	return get_viewport().gui_get_hovered_control() != null


func _stop_panning() -> void:
	_panning = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


## Drags the world with the mouse: moves the camera opposite to the motion
## along its own view plane.
func _pan_by(mouse_delta: Vector2) -> void:
	var meters_per_pixel := size / maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var basis_now := global_transform.basis
	_move_camera(global_position + (-basis_now.x * mouse_delta.x + basis_now.y * mouse_delta.y) * meters_per_pixel)
	view_changed.emit()


## Zooms by `factor` (<1 zooms in) while keeping the point under the cursor
## fixed on screen.
func _zoom_at(screen_position: Vector2, factor: float) -> void:
	var before := project_ray_origin(screen_position)
	size = clampf(size * factor, MIN_VIEW_SIZE, MAX_VIEW_SIZE)
	var after := project_ray_origin(screen_position)
	_move_camera(global_position + before - after)
	view_changed.emit()


## Moves the camera, but never farther than MAX_PAN_DISTANCE from home.
func _move_camera(target: Vector3) -> void:
	global_position = _home_position + (target - _home_position).limit_length(MAX_PAN_DISTANCE)
