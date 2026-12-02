class_name WallPainter
extends RefCounted

## PURPOSE:
## Paints the room's walls with a wallpaper color and restores the original
## wall look.
##
## RESPONSIBILITIES:
## - Remember each wall mesh's original material_override.
## - Apply one shared matte material to every wall for a wallpaper color.
## - Report the current color (or "" for the original walls) for saving and
##   for highlighting the applied swatch in the build menu.
##
## NOTE ON THE DEFAULT COLOR:
## The "original" swatch color is read from `color_reference`'s material
## (the hidden Rightwall mesh), not from the visible wall bases.
##
## DEPENDENCIES:
## - The wall MeshInstance3D nodes, passed in by GridManager.
##
## USED BY:
## - GridManager, which exposes set_wall_color / reset_wall_color /
##   get_wall_color_html / get_default_wall_color to the rest of the game.

const FALLBACK_COLOR := Color("#EBC9C4")
## Matte, like the default walls.
const PAINT_ROUGHNESS := 0.92

var color: Color = FALLBACK_COLOR
var is_default: bool = true
var default_color: Color = FALLBACK_COLOR

var _walls: Array[MeshInstance3D] = []
var _original_overrides: Dictionary = {}	# MeshInstance3D -> original material_override
var _paint: StandardMaterial3D


func _init(walls: Array[MeshInstance3D], color_reference: MeshInstance3D) -> void:
	for wall in walls:
		if wall == null:
			continue
		_walls.append(wall)
		_original_overrides[wall] = wall.material_override
	if color_reference != null and color_reference.material_override is StandardMaterial3D:
		default_color = (color_reference.material_override as StandardMaterial3D).albedo_color
	color = default_color


## Paint every wall with a solid color.
func paint(new_color: Color) -> void:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.roughness = PAINT_ROUGHNESS
	_paint.albedo_color = new_color
	for wall in _walls:
		wall.material_override = _paint
	color = new_color
	is_default = false


## Put the walls back to their original look.
func reset() -> void:
	for wall in _walls:
		wall.material_override = _original_overrides.get(wall)
	color = default_color
	is_default = true


## Hex string of the current wallpaper, or "" while the original walls show.
func get_color_html() -> String:
	return "" if is_default else color.to_html(false)
