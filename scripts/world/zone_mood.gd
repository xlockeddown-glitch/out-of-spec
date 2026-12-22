class_name ZoneMood
extends MeshInstance3D
## The mood of an underground floor: lamps out, smoke and an old inspection camera in the Colony Mine,
## frost and an aurora in the Ice Caves, steam and drips in the Flooded Aquifer, and so on. One see-through picture over the whole view, so it adds no lights and no
## instances, and it looks the same over the cute and the classic look. Local only: every player works
## the mood out from the farm's seed, the depth and the day, and nothing is saved or sent.
##
## To use it in a zone:
##   var mood := ZoneMood.pick(zone, world_seed, depth, day)   # &"" on a plain floor
##   ZoneMood.add_to(camera, mood, depth, rover, spots, lamps) # spots stay clear, lamps glow
##   hud.push_log(ZoneMood.line_for(zone, mood))               # on arrival
## and give the zone its rows in KINDS_OF, LIGHT_KINDS_OF and LINES. The tunnel scenes do the rest in
## basalt_tunnels.gd (_build_mood). Water, slick ice and labels are see-through or later in the draw
## order, so they are drawn over a mood and never dimmed by it. All numbers and text are [PLACEHOLDER].

const LIGHTS_OUT: StringName = &"lights_out"
const SMOKY: StringName = &"smoky"
const DUSTY: StringName = &"dusty"
const GLITTER: StringName = &"glitter"
const DAMP: StringName = &"damp"
const OLD_FILM: StringName = &"old_film"
const FLICKER: StringName = &"flicker"
const FROST: StringName = &"frost"
const BLUE_DUSK: StringName = &"blue_dusk"
const BREATH: StringName = &"breath"
const AURORA: StringName = &"aurora"
const STEAM: StringName = &"steam"
const VISOR_DRIPS: StringName = &"visor_drips"
const RIPPLES: StringName = &"ripples"
const DIVE_CAMERA: StringName = &"dive_camera"
## In the shader's order (its `kind` is the place here, from 1).
const KINDS: Array[StringName] = [LIGHTS_OUT, SMOKY, DUSTY, GLITTER, DAMP, OLD_FILM, FLICKER,
		FROST, BLUE_DUSK, BREATH, AURORA, STEAM, VISOR_DRIPS, RIPPLES, DIVE_CAMERA]
## Each zone's own moods. How many there are must be a prime and at least the number of depths below
## depth 1: that is what keeps two depths, and two days running, from sharing one (`_in_turn`).
## Changing a zone's list or its order changes which floor gets which mood.
const KINDS_OF: Dictionary[String, Array] = {
	MineDepth.ZONE: [LIGHTS_OUT, SMOKY, DUSTY, GLITTER, DAMP, OLD_FILM, FLICKER],
	IceDepth.ZONE: [FROST, BLUE_DUSK, BREATH, GLITTER, AURORA],
	AquiferDepth.ZONE: [STEAM, VISOR_DRIPS, RIPPLES, FLICKER, DIVE_CAMERA],
}
## The ones light enough for depth 1 (a prime number of them too).
const LIGHT_KINDS_OF: Dictionary[String, Array] = {
	MineDepth.ZONE: [DUSTY, GLITTER, DAMP],
	IceDepth.ZONE: [FROST, GLITTER, AURORA],
	AquiferDepth.ZONE: [STEAM, VISOR_DRIPS, RIPPLES],
}

## Of every 10 floors below depth 1 this many are plain, so a mood is something you notice.
const PLAIN_OF_TEN: int = 4
const PLAIN_OF_TEN_FIRST: int = 7
const FIRST_DEPTH_STRENGTH: float = 0.7
## Reduced effects keeps the mood but lays it on thinner, still and without grain.
const REDUCED_STRENGTH: float = 0.6
## Draw tags in each zone's own stream, above every tag the layouts use.
const START_TAG: int = 900
const DEPTH_STEP_TAG: int = 901
const DAY_STEP_TAG: int = 902
const PLAIN_TAG: int = 903
const LIGHT_TAG: int = 904

const CLOCK_S: float = 3600.0
const SPOT_WIDTH_M: float = 4.5
const LAMP_WIDTH_M: float = 7.0
const PERSON_WIDTH_M: float = 3.5
const MAX_SPOTS: int = 24
const MAX_LAMPS: int = 4
const MAX_PEOPLE: int = 8

## What whoever runs the place has to say on arrival, by zone and kind [PLACEHOLDER].
const LINES: Dictionary[String, Dictionary] = {
	MineDepth.ZONE: {
		LIGHTS_OUT: "MINE OFFICE: The lamps on this level passed inspection. The inspector could not see why not.",
		SMOKY: "MINE OFFICE: The smoke is within tolerance. We measured it through the smoke. (Bad air is the green one.)",
		DUSTY: "MINE OFFICE: The dust on this level was weighed twice. So was the dust on the scale.",
		GLITTER: "MINE OFFICE: The sparkle is worth nothing. We had it valued by someone who was not looking at it.",
		DAMP: "MINE OFFICE: Humidity is 100 percent, give or take 100 percent.",
		OLD_FILM: "MINE OFFICE: The mine is fine. The inspection camera was last cleaned in year one.",
		FLICKER: "MINE OFFICE: The lamps are on a steady supply. Steady means sometimes.",
	},
	IceDepth.ZONE: {
		FROST: "DISPATCH: The frost is on your window, not on the floor. I have filed it under winter, with the rest.",
		BLUE_DUSK: "DISPATCH: The ice is blue today. Blue is not a temperature, but the form had room for it.",
		BREATH: "DISPATCH: The fog is 1 m deep, give or take 1 m. It is not a white-out. A white-out would have written ahead.",
		GLITTER: "DISPATCH: I counted the sparkles twice and got two numbers. I have filed the average.",
		AURORA: "DISPATCH: There is an aurora down there, under a roof. The instrument that says so is due for calibration. Enjoy it. Warmly, Dispatch.",
	},
	AquiferDepth.ZONE: {
		STEAM: "VANCE: Steam is not a violation. I looked into it at length, and now my form is damp.",
		VISOR_DRIPS: "VANCE: The drops are on your visor. A reading taken through a drop is a reading of the drop.",
		RIPPLES: "VANCE: The light on the walls moves. The walls were measured this morning and do not.",
		FLICKER: "VANCE: The lamp cable was certified for dry use. I have certified it again, as wet.",
		DIVE_CAMERA: "VANCE: Your camera is certified to 30 m. The bubbles come from the camera. Do not cite the bubbles.",
	},
}

var mood: StringName = &""
## Players on foot are the Node3D children of this, if the zone has any. They stay easy to see.
var people: Node
var _follow: Node3D
var _material: ShaderMaterial
var _strength: float = 1.0
var _clock: float = 0.0
var _reduced: bool = false


## The mood of `depth` on `day`, or &"" for a plain floor. Below depth 1, as in MinePlans.plan_index:
## no two depths share a mood on one day and no floor has the same one two days running. Every so many
## days as the zone has moods, the cycle slips by one more step, so a floor plan does not always bring
## the same mood. Depth 1 has the light ones only: in the mine a draw of its own, elsewhere in turn
## too, and plain on a day depth 2 has the same.
static func pick(zone: String, world_seed: int, depth: int, day: int) -> StringName:
	if depth <= 0 or not KINDS_OF.has(zone):
		return &""
	var here: int = ZoneDepth.stream(world_seed, zone, depth, day)
	if ZoneDepth.draw(here, PLAIN_TAG, 10) < (PLAIN_OF_TEN if depth > 1 else PLAIN_OF_TEN_FIRST):
		return &""
	if depth > 1:
		return _in_turn(KINDS_OF[zone], zone, world_seed, depth, day)
	var light: Array = LIGHT_KINDS_OF[zone]
	if zone == MineDepth.ZONE:
		return light[ZoneDepth.draw(here, LIGHT_TAG, light.size())]
	var mood_here: StringName = _in_turn(light, zone, world_seed, depth, day)
	return mood_here if mood_here != pick(zone, world_seed, 2, day) else &""


static func _in_turn(kinds: Array, zone: String, world_seed: int, depth: int, day: int) -> StringName:
	var count: int = kinds.size()
	var base: int = ZoneDepth.stream(world_seed, zone, 0, 0)
	var depth_step: int = 1 + ZoneDepth.draw(base, DEPTH_STEP_TAG, count - 1)
	var day_step: int = 1 + ZoneDepth.draw(base, DAY_STEP_TAG, count - 1)
	var turn: int = posmod(day, count) + posmod(floori(float(day) / count), count)
	return kinds[posmod(ZoneDepth.draw(base, START_TAG, count) + depth * depth_step + turn * day_step, count)]


static func line_for(zone: String, kind: StringName) -> String:
	return (LINES.get(zone, {}) as Dictionary).get(kind, "")


## How bright flickering lamps are at `seconds`, 0.35 to 1: two slow waves, so it never turns more than
## twice a second (three is the limit), and never jumps.
static func flicker_at(seconds: float) -> float:
	var wave: float = 0.6 * sin(seconds * TAU * 0.23) + 0.4 * sin(seconds * TAU * 0.71 + 1.3)
	return 0.675 + 0.325 * wave


## Lays `kind` over `camera`'s picture. `follow` carries the headlamp; `spots` are places that must stay
## easy to see; `lamps` hang at these places. Returns null for a plain floor.
static func add_to(camera: Camera3D, kind: StringName, depth: int, follow: Node3D, spots: Array[Vector3] = [], lamps: Array[Vector3] = []) -> ZoneMood:
	if camera == null or not kind in KINDS:
		return null
	var out := ZoneMood.new()
	out.name = &"ZoneMood"
	out.mood = kind
	out._follow = follow
	out._strength = FIRST_DEPTH_STRENGTH if depth <= 1 else 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	out.mesh = quad
	out.extra_cull_margin = 16384.0
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out._material = ShaderMaterial.new()
	out._material.shader = load("res://assets/shaders/zone_mood.gdshader") as Shader
	out._material.render_priority = -126  # after the cute look's picture (-127), before every label
	out.material_override = out._material
	out._material.set_shader_parameter(&"kind", KINDS.find(kind) + 1)
	out.set_spots(spots)
	out._put(&"lamps", &"lamp_count", lamps, MAX_LAMPS, LAMP_WIDTH_M)
	camera.add_child(out)
	return out


## The places that must stay easy to see, for when one of them is gone (a find that was taken).
func set_spots(spots: Array[Vector3]) -> void:
	_put(&"spots", &"spot_count", spots, MAX_SPOTS, SPOT_WIDTH_M)


func _put(list: StringName, count: StringName, places: Array[Vector3], most: int, width_m: float) -> void:
	var packed := PackedVector4Array()
	for place: Vector3 in places.slice(0, most):
		packed.append(Vector4(place.x, place.y, place.z, width_m))
	_material.set_shader_parameter(count, packed.size())
	packed.resize(most)
	_material.set_shader_parameter(list, packed)


func _enter_tree() -> void:
	var bus: Object = GameSettings.bus()
	if not bus.is_connected(&"reduced_effects_changed", set_reduced_effects):
		bus.connect(&"reduced_effects_changed", set_reduced_effects)
	set_reduced_effects(GameSettings.reduced_effects())


func _exit_tree() -> void:
	var bus: Object = GameSettings.bus()
	if bus.is_connected(&"reduced_effects_changed", set_reduced_effects):
		bus.disconnect(&"reduced_effects_changed", set_reduced_effects)


func set_reduced_effects(enabled: bool) -> void:
	_reduced = enabled
	_material.set_shader_parameter(&"strength", _strength * (REDUCED_STRENGTH if enabled else 1.0))
	_material.set_shader_parameter(&"grain", 0.0 if enabled else 1.0)
	_show()


func _process(delta: float) -> void:
	if not _reduced:
		_clock += delta
	_show()


func _show() -> void:
	# Runs forward for an hour, then back: the smoke never jumps and the shader's numbers stay small.
	var seconds: float = pingpong(_clock, CLOCK_S)
	_material.set_shader_parameter(&"clock", seconds)
	_material.set_shader_parameter(&"lamp", 1.0 if _reduced else flicker_at(seconds))
	if is_instance_valid(_follow) and _follow.is_inside_tree():
		_material.set_shader_parameter(&"rover", _follow.global_position)
		_material.set_shader_parameter(&"ahead", -_follow.global_basis.z)
	var on_foot: Array[Vector3] = []
	if is_instance_valid(people) and people.is_inside_tree():
		for person: Node in people.get_children():
			if person is Node3D and (person as Node3D).is_visible_in_tree():
				on_foot.append((person as Node3D).global_position)
	_put(&"people", &"people_count", on_foot, MAX_PEOPLE, PERSON_WIDTH_M)
