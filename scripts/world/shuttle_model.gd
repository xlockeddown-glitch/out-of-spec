class_name ShuttleModel
extends Node3D
## The shuttle, the same one at Phobos, Deimos, the Belt, Frostline and the farm's Landing
## Field (slice 413). The origin is the pad's centre on the ground and the door side is +Z.
## The collision boxes stay on the pad and never move; everything seen of the ship is under
## `Flyer`, which breathes, lands and takes off. It shows CUTE_SHIP (nose +X), or plain boxes
## in its place (nose -X) while that file is missing.
##
## Only a show: nothing here books, times or ends a trip. With reduced effects on, a flight
## is over as soon as it is asked for, nothing blinks or breathes, and the door snaps.
## Every size, colour and time is a [PLACEHOLDER].

## A flight (a landing, a take-off, a hover) is over, played out or skipped.
signal flight_done

const CUTE_SHIP: String = "res://assets/voxels_cute/env_shuttle.glb"
## The step under the door and the cargo by the wings: they fill the two wing boxes, so they
## stay on the pad. Hubs only (a ship with collision boxes).
const CUTE_DOCK: String = "res://assets/voxels_cute/env_shuttle_dock.glb"
## The landing pad under it at the hubs (MoonLook.add_lander_pad).
const CUTE_PAD: String = "res://assets/voxels_cute/env_shuttle_pad.glb"
## What has blown over that pad's rim; pale, and tinted for the place it lies in.
const CUTE_DRIFT: String = "res://assets/voxels_cute/env_shuttle_drift.glb"
## What it wears at each stop: one part `hat_<stop>` for each, and what glows on it.
const CUTE_HATS: String = "res://assets/voxels_cute/env_shuttle_hats.glb"

## The folder those models are looked for in. Tests point this somewhere else.
static var folder: String = "res://assets/voxels_cute/"

# --- What the model's parts do. Metres in the ship's own frame; tune these to the art. ---
## The door: hinged along its foot, modelled shut, and folded out and down until its far
## edge rests `door_rest_m` above the pad.
const DOOR_HINGE := Vector3(0.6, 0.95, 2.05)
const DOOR_LENGTH_M: float = 2.1
const DOOR_REST_HUB_M: float = 0.66
const DOOR_REST_FARM_M: float = 0.1
## The door opens for the followed walker this near its foot, and shuts past the second.
const DOOR_OPEN_M: float = 6.5
const DOOR_CLOSE_M: float = 8.0
const DOOR_S: float = 0.45
## The legs slide up this far, all the way by LEG_TUCK_BY_M off the pad.
const LEG_TUCK_M: float = 0.55
const LEG_TUCK_BY_M: float = 3.0
## The bubble in the spirit level: a slow drift when parked, a slosh in flight.
const BUBBLE_DRIFT_M: float = 0.07
const BUBBLE_SLOSH_M: float = 0.25
## The two engine pods, by the end of their parts' names: which side (z) each is on. In flight
## a pod swivels about its middle until its fan (POD_FACE when parked) points nearly down, and
## its flame, modelled at full length, grows out of the fan.
const PODS: Dictionary[String, float] = {"_a": 1.0, "_b": -1.0}
const POD_AT := Vector3(-4.355, 3.39, 1.88)
const POD_FACE := Vector3(-0.45, 0.0, 0.9)
const POD_SWIVEL_DEG: float = 72.0
const BURN_S: float = 0.35
const FLAME_FLICKER: float = 0.12
const THRUST_BRIGHT: float = 2.0
const THRUST_IDLE: float = 0.7
## The parked ship swells by this much of its height and back (about 1 cm at the roof).
const BREATH: float = 0.003
const BREATH_S: float = 3.2
## Glow per part, where ModelSlot.EMIT_ENERGY is not right (amber goes yellow when too bright).
const GLOW: Dictionary[String, float] = {"emit_vial": 0.55}
## The hold's lamplight is in its paint, so its paint is shown as it is. (A real light there would
## be one more than a hub is allowed.) This is what is left of it with the lamps off.
const HOLD_DARK := Color(0.36, 0.38, 0.46)
## What is left of a lamp that is off: the wings' and the beacon's between blinks, and all of
## them while the ship is not `lit`.
const LAMP_OFF: float = 0.15
const BLINK_S: float = 1.8
## The eyelids turn about their lamp: shut now and then for a blink, wide open in flight, and
## drooping on a pad with no power.
const LID_AT: Dictionary[String, Vector3] = {"_a": Vector3(4.3715, 2.0165, 1.6361), "_b": Vector3(5.3265, 1.9871, -0.4130)}
const LID_AXIS: Dictionary[String, Vector3] = {
	"_a": Vector3(0.839347, 0.0, -0.543596), "_b": Vector3(-0.076365, 0.0, -0.997080),
}
const LID_SHUT_DEG: float = 70.0
const LID_WIDE_DEG: float = 16.0
const LID_DROOP_DEG: float = 22.0
const LID_EVERY_S: float = 4.3
const LID_BLINK_S: float = 0.22
## The soft shadow on the pad: half its length and width, a little past the hull's, how dark it
## is, and just over the pad's stripes.
const SHADOW_HALF := Vector2(6.0, 3.3)
const SHADOW_ALPHA: float = 0.7
const SHADOW_LIFT_M: float = 0.125

# --- Flights ---
const LAND_FROM_M: float = 14.0
const LAND_S: float = 1.6
const CLIMB_TO_M: float = 20.0
const TAKE_OFF_S: float = 1.2
const HOVER_S: float = 0.7
## @GlobalScope.ease curves: touch down softly, leave slowly, and both for a hover.
const EASE_LAND: float = 0.5
const EASE_TAKE_OFF: float = 2.0
const EASE_HOVER: float = -2.0
## How far through a landing the dust goes up.
const LAND_DUST_AT: float = 0.6
## The most one slow frame moves a flight on, so a scene's loading hitch does not skip it.
const STEP_MAX_S: float = 0.05
const DUST_MOON := Color(0.78, 0.75, 0.70)
const DUST_FARM := Color(0.95, 0.76, 0.60)
## How much darker the dust puffs are at their foot: they are drawn unlit, so they
## stay pale in the ship's own shadow, with their roundness painted on.
const DUST_SHADE: float = 0.45

## The hull's collision, and what stands in for a missing model: name -> [centre, size].
const BOXES: Dictionary[String, Array] = {
	"ShuttleBody": [Vector3(0.0, 1.6, 0.0), Vector3(9.0, 3.2, 3.6)],
	"ShuttleCockpit": [Vector3(-5.2, 1.9, 0.0), Vector3(2.0, 2.0, 2.6)],
	"ShuttleWingA": [Vector3(1.0, 0.5, -3.6), Vector3(4.0, 0.3, 3.0)],
	"ShuttleWingB": [Vector3(1.0, 0.5, 3.6), Vector3(4.0, 0.3, 3.0)],
}

## The walker the door opens for; the scene sets it.
var follow: Node3D = null
## False on a pad with no power: the lamps are dark and the door stays shut.
var lit: bool = true
var door_rest_m: float = DOOR_REST_HUB_M
var dust_col: Color = DUST_MOON

## Everything that leaves the pad.
var flyer: Node3D
## The model's parts by name, and where each one is at rest.
var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Transform3D] = {}
## Each glowing part's own materials, and its energy at rest.
var _glows: Dictionary[String, Array] = {}
## The energy each one was last given.
var _energies: Dictionary[String, float] = {}
var _shadow: Node3D = null
var _hold: Array[BaseMaterial3D] = []
var _dust: CPUParticles3D = null
var _clock_s: float = 0.0
## 0 shut to 1 open, and 0 idle to 1 at full burn.
var _door: float = 0.0
var _burn: float = 0.0
var _flying: bool = false
var _height_m: float = 0.0
var _from_m: float = 0.0
var _to_m: float = 0.0
var _flight_s: float = 1.0
var _flown_s: float = 0.0
var _curve: float = 1.0
var _dust_due: bool = false
## What the parts were last posed for (see `_pose`).
var _posed: Array = []


## Parks a shuttle on the pad at `at`. `solid` gives it the hull's collision boxes and
## the dock beside it. The colours are for the boxes that stand in for a missing model.
static func add(parent: Node3D, at: Vector3, hull_col: Color, wing_col: Color, solid: bool = true) -> ShuttleModel:
	var ship := ShuttleModel.new()
	ship.name = "Shuttle"
	ship.position = at
	ship._build(hull_col, wing_col, solid)
	parent.add_child(ship)
	return ship


func _build(hull_col: Color, wing_col: Color, solid: bool) -> void:
	if solid:
		for part: String in BOXES:
			add_child(_collider(part))
	flyer = Node3D.new()
	flyer.name = "Flyer"
	add_child(flyer)
	_shadow = CuteLook.add_blob_shadow(self, SHADOW_HALF, SHADOW_ALPHA, SHADOW_LIFT_M)
	var ship: Node3D = cute(CUTE_SHIP)
	if ship == null:
		_build_stand_in(hull_col, wing_col)
		return
	use_model(ship)
	var dock: Node3D = cute(CUTE_DOCK) if solid else null
	if dock != null:
		dock.name = "ShuttleDock"
		ModelSlot.apply_emission(dock, GLOW)
		add_child(dock)


## Whether one of the models above is there.
static func has_model(path: String) -> bool:
	return ResourceLoader.exists(folder + path.get_file())


## An instance of one of the models above, or null while its file is not there.
static func cute(path: String) -> Node3D:
	if not has_model(path):
		return null
	var scene := load(folder + path.get_file()) as PackedScene
	var model: Node3D = scene.instantiate() as Node3D if scene != null else null
	if model != null:
		_show_paint(model)
	return model


## A model painted at its corners (the ship) has its colours there, as the eye sees them.
static func _show_paint(model: Node3D) -> void:
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh as ArrayMesh
		if mesh == null:
			continue
		for surface: int in mesh.get_surface_count():
			var paint := mesh.surface_get_material(surface) as BaseMaterial3D
			if paint != null and mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
				paint.vertex_color_use_as_albedo = true
				paint.vertex_color_is_srgb = true


func _collider(part: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = part
	body.position = BOXES[part][0]
	body.collision_layer = 1
	var box := BoxShape3D.new()
	box.size = BOXES[part][1]
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	return body


## The boxes a player sees while the ship's model is missing.
func _build_stand_in(hull_col: Color, wing_col: Color) -> void:
	for part: String in BOXES:
		var col: Color = hull_col if part == "ShuttleBody" else MoonLook.COCKPIT_GLASS if part == "ShuttleCockpit" else wing_col
		var box: MeshInstance3D = TunnelLook.part(TunnelLook.box(BOXES[part][1]), BOXES[part][0], TunnelLook.flat_mat(col))
		box.name = part
		flyer.add_child(box)
	MoonLook.add_shuttle_detail(flyer, hull_col, wing_col)


## Fits it out for a stop, `look` being the place's own (one of MoonLook's *_PAD): the dust it
## blows up, and its hat. The hat flies with it.
func suit(look: Dictionary) -> void:
	dust_col = look.get("grit", DUST_FARM)
	var hats: Node3D = cute(CUTE_HATS)
	if hats == null:
		return
	hats.name = "Hat"
	for node: Node in hats.find_children("*", "MeshInstance3D", true, false):
		if not String(node.name).ends_with("hat_" + String(look["hat"])):
			node.get_parent().remove_child(node)
			node.free()
	ModelSlot.apply_emission(hats, GLOW)
	_note_glows(hats)
	flyer.add_child(hats)


## Shows `ship` in the Flyer, in place of whatever was there, and finds the parts that move.
## Every part is optional: one the model does not have just does nothing. (A test hands in a
## stand-in.)
func use_model(ship: Node3D) -> void:
	for old: Node in flyer.get_children():
		flyer.remove_child(old)
		old.free()
	_parts.clear()
	_rest.clear()
	_glows.clear()
	_hold.clear()
	ship.name = "Ship"
	ModelSlot.apply_emission(ship, GLOW)
	flyer.add_child(ship)
	var moving: Array[String] = ["door", "legs", "bubble"]
	for side: String in PODS:
		moving.append_array(["pod" + side, "emit_thruster" + side, "emit_flame" + side, "lid" + side])
	for part: String in moving:
		var node := ship.find_child(part, true, false) as Node3D
		if node != null:
			_parts[part] = node
			_rest[part] = node.transform
	_note_glows(ship)
	var cabin := ship.find_child("cabin", true, false) as MeshInstance3D
	for i: int in cabin.mesh.get_surface_count() if cabin != null and cabin.mesh != null else 0:
		var paint := cabin.mesh.surface_get_material(i) as BaseMaterial3D
		if paint != null:
			paint = paint.duplicate() as BaseMaterial3D
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cabin.set_surface_override_material(i, paint)
			_hold.append(paint)


## Keeps the glowing materials of `model` at hand, for `_light`.
func _note_glows(model: Node3D) -> void:
	for node: Node in model.find_children(ModelSlot.EMIT_PREFIX + "*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var glows: Array[BaseMaterial3D] = []
		for i: int in mesh.get_surface_override_material_count():
			var glow := mesh.get_surface_override_material(i) as BaseMaterial3D
			if glow != null:
				glows.append(glow)
		_glows[String(mesh.name)] = glows
	_energies.clear()
	_posed = []


# --- Flights ----------------------------------------------------------------------

## Comes down onto the pad from LAND_FROM_M up.
func land() -> void:
	flyer.visible = true
	_height_m = LAND_FROM_M
	_burn = 1.0
	_fly(0.0, LAND_S, EASE_LAND)


## Leaves the pad, from wherever it is now; out of sight when that is over (`is_away`).
## A ship already on its way, or gone, is left as it is.
func take_off() -> void:
	if is_away():
		return
	_fly(CLIMB_TO_M, TAKE_OFF_S, EASE_TAKE_OFF)
	_puff()


## Goes to `height_m` over the pad and stays there; 0 settles it again. Asking twice is fine.
func hover(height_m: float) -> void:
	if not is_equal_approx(_to_m, height_m):
		_fly(height_m, HOVER_S, EASE_HOVER)


## Ends the flight now, where it was going. Does nothing when there is none.
func finish() -> void:
	if not _flying:
		return
	_flying = false
	_height_m = _to_m
	flyer.visible = not is_away()
	if GameSettings.reduced_effects():
		_burn = float(_height_m > 0.0)
	_pose()
	flight_done.emit()


func is_flying() -> bool:
	return _flying


## True from the start of a take-off until the next landing.
func is_away() -> bool:
	return _to_m >= CLIMB_TO_M


## Which way the nose points: the model's and the boxes' are at opposite ends.
func nose() -> Vector3:
	return Vector3.RIGHT if flyer.has_node(^"Ship") else Vector3.LEFT


func is_door_open() -> bool:
	return _door > 0.0


func _fly(to_m: float, seconds: float, curve: float) -> void:
	_from_m = _height_m
	_to_m = to_m
	_flight_s = seconds
	_flown_s = 0.0
	_curve = curve
	_dust_due = curve == EASE_LAND
	_flying = true
	_pose()  # a landing starts high up, with no frame drawn on the pad first
	if GameSettings.reduced_effects():
		finish()


func _step_flight(delta: float) -> void:
	_flown_s += minf(delta, STEP_MAX_S)
	var through: float = clampf(_flown_s / _flight_s, 0.0, 1.0)
	_height_m = lerpf(_from_m, _to_m, ease(through, _curve))
	if _dust_due and through >= LAND_DUST_AT:
		_dust_due = false
		_puff()
	if through >= 1.0 or GameSettings.reduced_effects():
		finish()


# --- Every frame ------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock_s += delta
	if _flying:
		_step_flight(delta)
	var snap: bool = GameSettings.reduced_effects()
	_door = move_toward(_door, float(_door_wanted()), 1.0 if snap else delta / DOOR_S)
	_burn = move_toward(_burn, float(_flying or _height_m > 0.0), 1.0 if snap else delta / BURN_S)
	_pose()


func _door_wanted() -> bool:
	if not lit or _flying or _height_m > 0.0 or not is_instance_valid(follow) or not follow.is_inside_tree():
		return false
	var away: Vector3 = follow.global_position - global_transform * Vector3(DOOR_HINGE.x, 0.0, DOOR_HINGE.z)
	return Vector2(away.x, away.z).length() <= (DOOR_CLOSE_M if _door > 0.0 else DOOR_OPEN_M)


## Puts every part where the flight, the door and the clock have it. The clock alone moves
## nothing with reduced effects on, in the stand-in boxes or on a ship that is out of sight, so
## those are left alone until something else changes.
func _pose() -> void:
	var still: bool = GameSettings.reduced_effects()
	var now: Array = [_height_m, _door, _burn, lit, flyer.visible, door_rest_m, still]
	if now == _posed and (still or not flyer.visible or (_parts.is_empty() and _glows.is_empty())):
		return
	_posed = now
	flyer.position.y = _height_m
	if _shadow != null:
		_shadow.visible = flyer.visible
		_shadow.scale = Vector3.ONE * (1.0 - 0.7 * clampf(_height_m / CLIMB_TO_M, 0.0, 1.0))
	if _parts.is_empty() and _glows.is_empty():
		return  # the stand-in boxes only fly
	var breath: float = 0.0 if still or _burn > 0.0 else 0.5 - 0.5 * cos(TAU * _clock_s / BREATH_S)
	flyer.scale.y = 1.0 + BREATH * breath
	var open_deg: float = 90.0 + rad_to_deg(asin(clampf((DOOR_HINGE.y - door_rest_m) / DOOR_LENGTH_M, -1.0, 1.0)))
	_turn("door", DOOR_HINGE, Basis(Vector3.RIGHT, deg_to_rad(open_deg) * smoothstep(0.0, 1.0, _door)))
	_shift("legs", Vector3.UP * LEG_TUCK_M * smoothstep(0.0, LEG_TUCK_BY_M, _height_m))
	var slosh: float = lerpf(BUBBLE_DRIFT_M * sin(_clock_s * 0.8), BUBBLE_SLOSH_M * sin(_clock_s * 7.0), _burn)
	_shift("bubble", Vector3.RIGHT * (0.0 if still else slosh))
	for side: String in PODS:
		_pose_pod(side, still)
		_pose_lid(side, still)
	_light(still)


func _pose_pod(side: String, still: bool) -> void:
	var mirror := Vector3(1.0, 1.0, PODS[side])
	var hinge: Vector3 = (POD_FACE * mirror).cross(Vector3.DOWN).normalized()
	var swivel := Basis(hinge, deg_to_rad(POD_SWIVEL_DEG) * smoothstep(0.0, 1.0, _burn))
	_turn("pod" + side, POD_AT * mirror, swivel)
	_turn("emit_thruster" + side, POD_AT * mirror, swivel)
	var flame: String = "emit_flame" + side
	if _parts.has(flame):
		_parts[flame].visible = _burn > 0.0
		var length: float = maxf(_burn, 0.01) * (1.0 if still else 1.0 + FLAME_FLICKER * sin(_clock_s * 31.0))
		_turn(flame, POD_AT * mirror, swivel * Basis.from_scale(Vector3.ONE * length))


func _pose_lid(side: String, still: bool) -> void:
	var since_s: float = fposmod(_clock_s, LID_EVERY_S) - (LID_EVERY_S - LID_BLINK_S)
	var turn_deg: float = 0.0
	if not lit:
		turn_deg = LID_DROOP_DEG
	elif _burn > 0.0:
		turn_deg = -LID_WIDE_DEG * _burn
	elif not still and since_s > 0.0:
		turn_deg = LID_SHUT_DEG * sin(PI * since_s / LID_BLINK_S)
	_turn("lid" + side, LID_AT[side], Basis(LID_AXIS[side].normalized(), deg_to_rad(turn_deg)))


func _light(still: bool) -> void:
	for paint: BaseMaterial3D in _hold:
		paint.albedo_color = Color.WHITE if lit else HOLD_DARK
	var beat: float = fposmod(_clock_s / BLINK_S, 1.0)
	for part: String in _glows:
		var share: float = 1.0
		if not lit:
			share = LAMP_OFF
		elif part.begins_with("emit_thruster"):
			share = lerpf(THRUST_IDLE, THRUST_BRIGHT, _burn)
		elif not still and part == "emit_lamp_a":
			share = 1.0 if beat < 0.5 else LAMP_OFF
		elif not still and part == "emit_lamp_b":
			share = 1.0 if beat > 0.5 and beat < 0.65 else LAMP_OFF
		var energy: float = float(GLOW.get(part, ModelSlot.EMIT_ENERGY)) * share
		if _energies.get(part, -1.0) == energy:
			continue
		_energies[part] = energy
		for glow: BaseMaterial3D in _glows[part]:
			glow.emission_energy_multiplier = energy


## `part` as modelled, then changed by `change` about `pivot`.
func _turn(part: String, pivot: Vector3, change: Basis) -> void:
	_put(part, Transform3D(change, pivot - change * pivot))


func _shift(part: String, by: Vector3) -> void:
	_put(part, Transform3D(Basis.IDENTITY, by))


## Only a part that is not there yet: on a parked ship, most are.
func _put(part: String, change: Transform3D) -> void:
	if _parts.has(part):
		var at: Transform3D = change * _rest[part]
		if _parts[part].transform != at:
			_parts[part].transform = at


## One ring of dust rolling out over the pad.
func _puff() -> void:
	if GameSettings.reduced_effects():
		return
	if _dust == null:
		_dust = _make_dust()
		add_child(_dust)
	_dust.restart()
	_dust.emitting = true


func _make_dust() -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	dust.position.y = 0.25
	dust.emitting = false
	dust.one_shot = true
	dust.explosiveness = 0.85
	dust.amount = 36
	dust.lifetime = 1.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_height = 0.1
	dust.emission_ring_radius = 3.4
	dust.emission_ring_inner_radius = 2.4
	dust.direction = Vector3.UP
	dust.spread = 25.0
	dust.initial_velocity_min = 0.4
	dust.initial_velocity_max = 1.1
	dust.radial_accel_min = 6.0
	dust.radial_accel_max = 10.0
	dust.gravity = Vector3.ZERO
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.3
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.5))
	shrink.add_point(Vector2(0.3, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	dust.scale_amount_curve = shrink
	var ball: SphereMesh = TunnelLook.sphere(0.45)
	ball.height = 0.6
	ball.material = _puff_mat()
	dust.mesh = ball
	return dust


## The dust's colour, unlit, and painted darker towards the foot of each puff to look round.
func _puff_mat() -> StandardMaterial3D:
	var shade := Gradient.new()
	shade.set_color(0, Color.WHITE)
	shade.set_color(1, Color.WHITE.darkened(DUST_SHADE))
	var paint := GradientTexture2D.new()
	paint.gradient = shade
	paint.width = 4
	paint.fill_to = Vector2(0.0, 1.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = dust_col
	material.albedo_texture = paint
	return material
