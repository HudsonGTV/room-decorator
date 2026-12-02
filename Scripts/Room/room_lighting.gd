class_name RoomLighting
extends Node

## PURPOSE:
## Day/night lighting for the dorm room. The day look is whatever the scene's
## lights and WorldEnvironment are set to; the night look is defined by the
## NIGHT_* constants. Switching blends between the two so the room fades from
## daylight to lamplight.
##
## RESPONSIBILITIES:
## - Blend sun, fill light, background, ambient light and glow.
## - Turn lamps on as dusk falls: every OmniLight in LAMP_GROUP and every
##   bulb/shade mesh in GLOW_GROUP (both created by FurnitureRenderer).
## - Publish the current lamp brightness in static vars so lamps placed later
##   start at the right brightness.
##
## DEPENDENCIES:
## - The sun, fill light and WorldEnvironment (exports)
##
## USED BY:
## - RoomController (initial state, saved night mode), GameUI (Day/Night
##   button), FurnitureRenderer (lamp brightness), RoomSave (via GameUI)

## Emitted when the mode is switched (at the start of the blend).
signal mode_changed(night: bool)

const LAMP_GROUP := "lamp_glow"
const GLOW_GROUP := "lamp_glow_surface"
# Lamps are switched off in the day and come on as night falls.
const DAY_GLOW_STRENGTH := 0.0
const NIGHT_GLOW_STRENGTH := 0.9
const DAY_LAMP_ENERGY := 0.0
const NIGHT_LAMP_ENERGY := 5.5

const NIGHT_BACKGROUND := Color(0.09, 0.11, 0.21)
const NIGHT_AMBIENT := Color(0.42, 0.47, 0.72)
const NIGHT_AMBIENT_ENERGY := 0.32
const NIGHT_MOON_COLOR := Color(0.6, 0.7, 1.0)
const NIGHT_MOON_ENERGY := 0.38
const NIGHT_FILL_COLOR := Color(0.5, 0.56, 0.9)
const NIGHT_FILL_ENERGY := 0.12
const NIGHT_GLOW_INTENSITY := 0.9

# Each lamp's reach is its Item.light_radius.
# GridManager reads these when it creates a lamp, so lamps placed at night
# start at night brightness.
static var lamp_energy := DAY_LAMP_ENERGY
static var glow_strength := DAY_GLOW_STRENGTH

@export var sun: DirectionalLight3D
@export var fill: DirectionalLight3D
@export var world_environment: WorldEnvironment
## Seconds the day/night blend takes.
@export var transition_time := 0.8

var is_night := false
var _blend := 0.0
var _day := {}
var _tween: Tween

func _ready() -> void:
	lamp_energy = DAY_LAMP_ENERGY
	glow_strength = DAY_GLOW_STRENGTH
	capture_day()

## Records the scene's current lights as the day look. Call again if something
## else changes the daytime lighting (RoomController does, from its exports).
func capture_day() -> void:
	var env := world_environment.environment
	_day = {
		"sun_color": sun.light_color,
		"sun_energy": sun.light_energy,
		"fill_color": fill.light_color,
		"fill_energy": fill.light_energy,
		"background": env.background_color,
		"ambient": env.ambient_light_color,
		"ambient_energy": env.ambient_light_energy,
		"glow": env.glow_intensity,
	}

## Switches between day and night with the blend animation.
func toggle() -> void:
	set_night(not is_night)

## Sets day (false) or night (true); `animate` false jumps straight there.
func set_night(night: bool, animate: bool = true) -> void:
	is_night = night
	var target := 1.0 if night else 0.0
	if _tween != null:
		_tween.kill()
	if animate and transition_time > 0.0:
		_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tween.tween_method(_apply, _blend, target, transition_time)
	else:
		_apply(target)
	mode_changed.emit(night)

## Applies the blend: t = 0 is full day, 1 is full night.
func _apply(t: float) -> void:
	_blend = t
	var env := world_environment.environment
	sun.light_color = (_day.sun_color as Color).lerp(NIGHT_MOON_COLOR, t)
	sun.light_energy = lerpf(_day.sun_energy, NIGHT_MOON_ENERGY, t)
	fill.light_color = (_day.fill_color as Color).lerp(NIGHT_FILL_COLOR, t)
	fill.light_energy = lerpf(_day.fill_energy, NIGHT_FILL_ENERGY, t)
	env.background_color = (_day.background as Color).lerp(NIGHT_BACKGROUND, t)
	env.ambient_light_color = (_day.ambient as Color).lerp(NIGHT_AMBIENT, t)
	env.ambient_light_energy = lerpf(_day.ambient_energy, NIGHT_AMBIENT_ENERGY, t)
	env.glow_intensity = lerpf(_day.glow, NIGHT_GLOW_INTENSITY, t)
	# Lamps switch on once dusk is underway (and off early when day returns)
	# instead of fading in linearly with the sky.
	var lamps_on := smoothstep(0.35, 0.75, t)
	lamp_energy = lerpf(DAY_LAMP_ENERGY, NIGHT_LAMP_ENERGY, lamps_on)
	glow_strength = lerpf(DAY_GLOW_STRENGTH, NIGHT_GLOW_STRENGTH, lamps_on)
	var lit := lamps_on > 0.001
	for lamp in get_tree().get_nodes_in_group(LAMP_GROUP):
		var light := lamp as OmniLight3D
		var strength: float = light.get_meta("strength", 1.0)
		light.light_energy = lamp_energy * strength
		light.visible = lit
	# Bulbs (emissive material) and shades (glow overlay) brighten at night.
	for node in get_tree().get_nodes_in_group(GLOW_GROUP):
		var mesh := node as MeshInstance3D
		var base: float = mesh.get_meta("glow_base", 1.0)
		if mesh.material_overlay is ShaderMaterial:
			(mesh.material_overlay as ShaderMaterial).set_shader_parameter("strength", glow_strength * base)
		elif mesh.material_override is StandardMaterial3D:
			# A switched-off bulb is hidden by the lamp head rather than shown unlit.
			(mesh.material_override as StandardMaterial3D).emission_energy_multiplier = glow_strength * base
			mesh.visible = lit
