class_name ExportLaunch
extends Node3D
## The first silk export leaves the Landing Field (docs/story/story.md section 3,
## "First export"): a rocket comes down on the slab, SPACEFLUX-SI counts, holds at 1 s to
## state the uncertainty of the count, and it goes. Visual only. GameState.larder_export
## pays and sets the stage; this watches larder_changed for the live step from 6 to 7,
## so every screen on the farm plays it from the same change, host and guest alike.
## Nothing is saved or sent, nothing has collision, and a farm that loads or joins at
## stage 7 plays nothing. Every number is a stand-in [PLACEHOLDER].

const CuteProps = preload("res://scripts/world/cute_props.gd")

## A line for this screen's phone (never the saved phone log, which the host owns).
signal said(line: String)

const STAGE_READY: int = 6
const STAGE_EXPORTED: int = 7
const LINES: String = "export_launch/"

## The rocket comes down as the audit's drop pod does, from as high.
const LAND_S: float = DropPod.LAND_SECONDS
const LAND_FROM_M: float = DropPod.DROP_HEIGHT
const COUNT_FROM: int = 5
## How long the count stays at 1 s while the uncertainty is read out.
const HOLD_S: float = 2.2
const HOLD_AT_S: float = LAND_S + float(COUNT_FROM - 1)
const IGNITION_AT_S: float = HOLD_AT_S + HOLD_S
const LIFTOFF_AT_S: float = IGNITION_AT_S + 0.8
const CLIMB_S: float = 3.6
const GONE_AT_S: float = LIFTOFF_AT_S + CLIMB_S
## The last puffs and the last call.
const DONE_AT_S: float = GONE_AT_S + 4.0
const LIN_AT_S: float = LIFTOFF_AT_S + 1.0
## Lin's word on the orange seal, only when the crate was sealed.
const SEAL_AT_S: float = LIFTOFF_AT_S + 2.4
const KESTREL_AT_S: float = GONE_AT_S + 1.0
## The count as SPACEFLUX-SI states it: value and expanded uncertainty.
const HOLD_READING: String = "(1.00 ± 0.02) s"

const CLIMB_M: float = 48.0
## Sideways drift on the way up, along the farm camera's right.
const DRIFT_M: float = 5.0
const DRIFT_DIRECTION := Vector3(0.7071, 0.0, -0.7071)

## With the slab on the screen (view_half) the camera looks up; out of view the climb is drawn
## past instead.
const LOOK_UP_M: float = 7.0
const LOOK_FROM_S: float = IGNITION_AT_S
const LOOK_EASE_S: float = 1.4
## How fast the view comes back once a key is pressed.
const LOOK_RETURN_S: float = 0.25
const SHAKE_M: float = 0.07
const SHAKE_HZ: float = 13.0

## The climb seen from afar: this much smaller, nearer the camera than anything on the ground.
const FAR_SCALE: float = 0.45
const FAR_LIFT_M: float = 20.0
## It comes in this far inside the picture's sides, and goes out this far over its top.
const FAR_IN_M: float = 0.5
const FAR_OVER_M: float = 4.0

const TRAIL_COUNT: int = 110
const TRAIL_COUNT_REDUCED: int = 40
const DUST_COUNT: int = 70
const DUST_COUNT_REDUCED: int = 20
const PUFF_LIFE_S: float = 3.2

const HULL_M: float = 3.4
const HULL_RADIUS_M: float = 0.8
const FOOT_M: float = 0.75
const FLAME_M: float = 2.6
const COUNT_SCALE: float = 3.4
## The reading is longer than a count, so it is drawn smaller to stay on a screen at the terminal.
const READING_SCALE: float = 2.2
const VOXEL_M: float = 0.2
const STEEL := Color(0.62, 0.64, 0.66)
const STEEL_DARK := Color(0.3, 0.32, 0.35)
const RUST := Color(0.66, 0.36, 0.24)
const DUST := Color(0.8, 0.6, 0.46)
const SMOKE := Color(0.9, 0.87, 0.82)
## The pad lights' own warm glow.
const FLAME := Color(1.0, 0.7, 0.3)
## The orange seal on the hull: wax, and the lab's mark pressed into it.
const SEAL_ORANGE := Color(0.95, 0.5, 0.12)
const SEAL_MARK := Color(0.62, 0.27, 0.06)
const SEAL_RADIUS_M: float = 0.3

## The farm to watch and the camera that looks up. Set both before adding this to the tree.
var farm: Node = GameState
var camera: IsoCamera

## The stage this screen last saw, so only a live step counts.
var _stage: int = 0
## Seconds into the launch, or below 0 when there is none.
var _t: float = -1.0
var _rocket: Node3D
var _flame: Node3D
var _light: OmniLight3D
var _count: Label3D
var _dust: CPUParticles3D
var _trail: CPUParticles3D
var _far: Node3D
var _far_trail: CPUParticles3D
var _far_path: PackedVector3Array = []
## The pad was in view at ignition and no key has been pressed since.
var _looking: bool = false
var _look: float = 0.0
## What this node has added to the camera's v_offset, and what that was without it.
var _offset: float = 0.0
var _level: float = 0.0


func _ready() -> void:
	name = "ExportLaunch"
	_stage = _stage_now()
	farm.connect(&"larder_changed", _on_larder_changed)
	farm.connect(&"farm_loaded", _on_farm_loaded)


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	if playing():
		step(delta)


func playing() -> bool:
	return _t >= 0.0


func _stage_now() -> int:
	return int((farm.get(&"larder_state") as Dictionary).get("stage", 0))


func _on_larder_changed() -> void:
	var before: int = _stage
	_stage = _stage_now()
	if before == STAGE_READY and _stage == STAGE_EXPORTED:
		play()


## A load or a join takes the stage as it finds it. It comes before that load's own larder_changed.
func _on_farm_loaded() -> void:
	stop()
	_stage = _stage_now()


## `key`'s line, with the count and the reading filled in.
static func line(key: String) -> String:
	var found: String = str(DataManager.get_value(&"dialogue_dispatches", LINES + key, ""))
	return found.replace("{count}", "%d s" % COUNT_FROM).replace("{reading}", HOLD_READING)


## What the sign over the rocket says `t` seconds in, or "".
static func count_text(t: float) -> String:
	if t < LAND_S or t >= IGNITION_AT_S:
		return ""
	if t >= HOLD_AT_S:
		return HOLD_READING
	return "%d s" % (COUNT_FROM - int(t - LAND_S))


static func trail_amount(reduced: bool) -> int:
	return TRAIL_COUNT_REDUCED if reduced else TRAIL_COUNT


static func dust_amount(reduced: bool) -> int:
	return DUST_COUNT_REDUCED if reduced else DUST_COUNT


## The rocket's height over the slab, `t` seconds in.
static func height_at(t: float) -> float:
	if t < LAND_S:
		return LAND_FROM_M * pow(1.0 - t / LAND_S, 2.0)
	return CLIMB_M * pow(clampf((t - LIFTOFF_AT_S) / CLIMB_S, 0.0, 1.0), 2.0)


func play() -> void:
	stop()
	_t = 0.0
	var reduced: bool = GameSettings.reduced_effects()
	_rocket = build_rocket(sealed())
	add_child(_rocket)
	_flame = _build_flame()
	_rocket.add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = FLAME
	_light.omni_range = 9.0
	_light.light_energy = 2.0
	_light.position.y = FOOT_M
	_rocket.add_child(_light)
	_count = TunnelLook.warning("", _pad() + Vector3.UP * (FOOT_M + HULL_M + 2.6), TunnelLook.CREAM)
	_count.name = "Count"
	add_child(_count)
	_dust = _puffs("Dust", dust_amount(reduced), DUST, 0.55)
	_dust.position = _pad() + Vector3.UP * 0.3
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust.emission_sphere_radius = 0.9
	_dust.spread = 180.0
	_dust.flatness = 0.93
	_dust.initial_velocity_min = 3.0
	_dust.initial_velocity_max = 7.5
	_dust.damping_min = 2.0
	_dust.damping_max = 3.0
	add_child(_dust)
	_trail = _puffs("Trail", trail_amount(reduced), SMOKE, 0.5)
	add_child(_trail)
	_show()


## Ends the launch and takes away all it made. The camera is as it was.
func stop() -> void:
	_t = -1.0
	_looking = false
	_look = 0.0
	_shift_view(0.0)
	for child: Node in get_children():
		child.queue_free()
	_rocket = null
	_flame = null
	_light = null
	_count = null
	_dust = null
	_trail = null
	_far = null
	_far_trail = null


## Moves the launch on by `delta` seconds.
func step(delta: float) -> void:
	var before: float = _t
	_t += delta
	# SPACEFLUX-SI speaks as the sign starts its count, not while the rocket is still coming down.
	if _crossed(before, LAND_S):
		said.emit(line("count"))
		if sealed():
			said.emit(line("seal_read"))
	if _crossed(before, HOLD_AT_S):
		said.emit(line("hold"))
	if _crossed(before, IGNITION_AT_S):
		_looking = pad_in_view() and not Input.is_anything_pressed()
	if _crossed(before, LIFTOFF_AT_S) and camera != null and not pad_in_view():
		_start_far()
	if _crossed(before, LIN_AT_S):
		said.emit(line("lin"))
	if _crossed(before, SEAL_AT_S) and sealed():
		said.emit(line("seal"))
	if _crossed(before, KESTREL_AT_S):
		said.emit(line("kestrel"))
	if _t >= DONE_AT_S:
		stop()
		return
	_show()
	_aim(delta)


func _crossed(before: float, at: float) -> bool:
	return before < at and _t >= at


## Where the rocket stands: the middle of the slab, on its top as the ground lies now.
func _pad() -> Vector3:
	var at: Vector2 = LandingDressing.SLAB_AT
	return Vector3(at.x, LandingDressing.slab_top(farm.get(&"dug")), at.y)


func _show() -> void:
	var climbing: float = clampf((_t - LIFTOFF_AT_S) / CLIMB_S, 0.0, 1.0)
	var burning: bool = _t < LAND_S or (_t >= IGNITION_AT_S and _t < GONE_AT_S)
	_rocket.visible = _t < GONE_AT_S
	_rocket.position = _pad() + Vector3.UP * height_at(_t) + DRIFT_DIRECTION * DRIFT_M * climbing * climbing
	# Nose over a little toward the drift.
	_rocket.rotation = DRIFT_DIRECTION.cross(Vector3.DOWN) * deg_to_rad(12.0) * climbing
	_flame.visible = burning
	_light.visible = burning
	_flame.scale = Vector3(1.0, 0.85 + 0.15 * sin(_t * 47.0), 1.0)
	_count.text = count_text(_t)
	_count.pixel_size = TunnelLook.LABEL_PIXEL_SIZE * (READING_SCALE if _t >= HOLD_AT_S else COUNT_SCALE)
	_dust.emitting = (_t >= LAND_S * 0.6 and _t < LAND_S + 0.2) or (_t >= IGNITION_AT_S and _t < LIFTOFF_AT_S + 1.0)
	_trail.position = _rocket.position + Vector3.UP * 0.2
	_trail.emitting = _t >= LIFTOFF_AT_S and _t < GONE_AT_S
	if _far != null:
		var at: Vector3 = _far_at(climbing)
		var ahead: Vector3 = _far_at(climbing + 0.02) - at
		_far.position = at
		if ahead.length() > 0.001:
			_far.quaternion = Quaternion(Vector3.UP, ahead.normalized())
		_far.visible = _t < GONE_AT_S
		_far_trail.position = at
		_far_trail.emitting = _t < GONE_AT_S


# --- The view ----------------------------------------------------------------

## Whether the slab is on this player's screen, going by what the camera follows.
func pad_in_view() -> bool:
	var away: Vector2 = _pad_on_screen()
	var half: Vector2 = view_half()
	return absf(away.x) <= half.x and absf(away.y) <= half.y


## How far the camera sees from its target, in metres on the screen: to the side, beside the phone,
## and up. Another screen shape sees farther.
func view_half() -> Vector2:
	if not is_instance_valid(camera) or not camera.is_inside_tree():
		return Vector2.ZERO
	var view: Viewport = camera.get_viewport()
	var seen: Vector2 = view.get_visible_rect().size
	var clear: Vector2 = seen
	var beside_phone := view.get_parent() as PhoneWorldView
	if beside_phone != null:
		clear = beside_phone.clear_rect().size
		seen = beside_phone.shown_size()
	return clear * camera.size * 0.5 / maxf(1.0, seen.y)


## The slab from the camera's target, in metres on the screen: right, up.
func _pad_on_screen() -> Vector2:
	if camera == null or not is_instance_valid(camera.target):
		return Vector2.INF
	var away: Vector3 = _pad() - camera.target.global_position
	return Vector2(away.dot(camera.global_basis.x), away.dot(camera.global_basis.y))


## The view tilts up after the rocket and comes back once it is gone, or at once when any
## key, button or stick is pressed. Only the picture moves: the player can always walk.
func _aim(delta: float) -> void:
	if _looking and (_t >= GONE_AT_S or Input.is_anything_pressed()):
		_looking = false
	var seconds: float = LOOK_EASE_S if _looking or _t >= GONE_AT_S else LOOK_RETURN_S
	_look = move_toward(_look, 1.0 if _looking else 0.0, delta / seconds)
	var shake: float = 0.0
	if _looking and not GameSettings.reduced_effects():
		var fade: float = clampf(1.0 - (_t - LIFTOFF_AT_S) / 1.6, 0.0, 1.0)
		shake = SHAKE_M * fade * sin(_t * TAU * SHAKE_HZ)
	_shift_view(LOOK_UP_M * smoothstep(0.0, 1.0, _look) + shake)


func _shift_view(up_m: float) -> void:
	if is_instance_valid(camera) and up_m != _offset:
		if _offset == 0.0:
			_level = camera.v_offset
		camera.v_offset = _level + up_m
	_offset = up_m


## Out of sight of the pad: the climb is drawn past this screen, from the pad's side of it
## and out over the top.
func _start_far() -> void:
	if not is_instance_valid(camera.target):
		return
	var away: Vector2 = _pad_on_screen()
	var half: Vector2 = view_half()
	var edge: Vector2 = away * minf((half.x - FAR_IN_M) / maxf(absf(away.x), 0.001), half.y / maxf(absf(away.y), 0.001))
	# From straight above or below, keep off the player.
	var bend: float = edge.x if absf(edge.x) > 8.0 else (8.0 if edge.x > 0.0 else -8.0)
	_far_path.clear()
	for spot: Vector2 in [edge, Vector2(bend, maxf(edge.y, 0.0) + 4.0), Vector2(bend * 0.3, half.y + FAR_OVER_M)]:
		_far_path.append(camera.target.global_position + camera.global_basis.x * spot.x
			+ camera.global_basis.y * spot.y + camera.global_basis.z * FAR_LIFT_M)
	_far = build_rocket(sealed())
	_far.name = "FarRocket"
	_far.scale = Vector3.ONE * FAR_SCALE
	_far.add_child(_build_flame())
	add_child(_far)
	for mesh: Node in _far.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far_trail = _puffs("FarTrail", trail_amount(GameSettings.reduced_effects()), SMOKE, 0.5 * FAR_SCALE)
	add_child(_far_trail)


func _far_at(along: float) -> Vector3:
	return _far_path[0].lerp(_far_path[1], along).lerp(_far_path[1].lerp(_far_path[2], along), along)


# --- What it is made of ------------------------------------------------------

## The rocket, its feet at the origin. Basic shapes, no collision. `with_seal` puts the orange
## seal on the hull's farm-camera side.
static func build_rocket(with_seal: bool = false) -> Node3D:
	var rocket := Node3D.new()
	rocket.name = "Rocket"
	if CuteLook.enabled():
		_cute_rocket(rocket)
	else:
		_voxel_rocket(rocket)
	if with_seal:
		_orange_seal(rocket)
	return rocket


## A dot of orange wax with the lab's mark pressed in it, made of basic shapes. No new art.
static func _orange_seal(rocket: Node3D) -> void:
	var dot := Node3D.new()
	dot.name = "OrangeSeal"
	var side := Vector3.BACK.rotated(Vector3.UP, PI * 0.25)
	dot.position = Vector3.UP * (FOOT_M + HULL_M * 0.27) + side * HULL_RADIUS_M * 0.97
	dot.rotation.y = PI * 0.25
	rocket.add_child(dot)
	if CuteLook.enabled():
		CuteProps.round_part(dot, Vector3.ZERO, SEAL_RADIUS_M, 0.1, SEAL_ORANGE).rotation.x = PI * 0.5
		CuteProps.round_part(dot, Vector3.BACK * 0.04, SEAL_RADIUS_M * 0.55, 0.1, SEAL_MARK).rotation.x = PI * 0.5
	else:
		dot.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.6, 0.6, 0.12)), Vector3.ZERO, TunnelLook.flat_mat(SEAL_ORANGE)))
		dot.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.28, 0.28, 0.12)), Vector3.BACK * 0.04, TunnelLook.flat_mat(SEAL_MARK)))


## The crate went up sealed: the farm's saved seal, read now.
func sealed() -> bool:
	return str((farm.get(&"larder_state") as Dictionary).get("seal", "")) != ""


static func _cute_rocket(rocket: Node3D) -> void:
	var r: float = HULL_RADIUS_M
	var middle: float = FOOT_M + HULL_M * 0.5
	var top: float = FOOT_M + HULL_M
	CuteProps.round_part(rocket, Vector3.UP * (FOOT_M - 0.15), r * 0.62, 0.4, CuteProps.INK)
	CuteProps.round_part(rocket, Vector3.UP * middle, r, HULL_M, CuteProps.CREAM)
	CuteProps.round_part(rocket, Vector3.UP * FOOT_M, r, 0.7, CuteProps.INK, true)
	CuteProps.round_part(rocket, Vector3.UP * (FOOT_M + 0.35), r * 1.06, 0.28, CuteProps.GOLD)
	CuteProps.round_part(rocket, Vector3.UP * top, r, 2.4, CuteProps.CORAL, true)
	CuteProps.round_part(rocket, Vector3.UP * top, r * 1.07, 0.22, CuteProps.INK)
	CuteProps.round_part(rocket, Vector3.UP * (top + 1.22), 0.13, 0.34, CuteProps.GOLD, true)
	# A window to each side the farm camera can see, and the cargo's band of silk.
	for turn: int in 4:
		var side := Vector3.BACK.rotated(Vector3.UP, PI * 0.25 + PI * 0.5 * turn)
		var window := Node3D.new()
		window.position = Vector3.UP * (top - 0.75) + side * r * 0.94
		window.rotation.y = PI * 0.25 + PI * 0.5 * turn
		rocket.add_child(window)
		CuteProps.round_part(window, Vector3.ZERO, 0.36, 0.2, CuteProps.INK).rotation.x = PI * 0.5
		CuteProps.round_part(window, Vector3.BACK * 0.05, 0.25, 0.2, Color("#96EADB")).rotation.x = PI * 0.5
	for ring: int in 3:
		CuteProps.round_part(rocket, Vector3.UP * (middle - 0.45 + 0.2 * ring), r * 1.03, 0.11, Color.WHITE)
	for turn: int in 4:
		var fin := Node3D.new()
		fin.rotation.y = PI * 0.5 * turn
		rocket.add_child(fin)
		var blade := CuteProps.block(fin, Vector3(r + 0.3, FOOT_M + 0.3, 0.0), Vector3(0.85, 1.25, 0.24), CuteProps.CORAL)
		blade.rotation.z = 0.35
		CuteProps.round_part(fin, Vector3(r + 0.62, 0.16, 0.0), 0.22, 0.32, CuteProps.INK, true)


static func _voxel_rocket(rocket: Node3D) -> void:
	var voxels: Dictionary[Vector3i, Color] = {}
	var hull: int = roundi((FOOT_M + HULL_M) / VOXEL_M)
	var foot: int = roundi(FOOT_M / VOXEL_M)
	var high: int = hull + 6
	for y: int in range(foot - 1, high):
		var radius: float = HULL_RADIUS_M / VOXEL_M
		var tone: Color = STEEL
		if y < foot:
			radius *= 0.6
			tone = STEEL_DARK
		elif y >= hull:
			radius *= sqrt(1.0 - float(y - hull) / 6.5)
			tone = RUST
		elif y == foot or y == hull - 1:
			tone = STEEL_DARK
		elif y in [hull - 9, hull - 7]:
			tone = Color.WHITE
		for x: int in range(-5, 5):
			for z: int in range(-5, 5):
				if Vector2(x + 0.5, z + 0.5).length() <= radius:
					voxels[Vector3i(x, y, z)] = tone
	# Four fins down to the slab, two voxels thick.
	for y: int in foot + 5:
		for out: int in range(3, 7 if y < foot + 2 else 5):
			for wide: int in [-1, 0]:
				for cell: Vector3i in [Vector3i(out, y, wide), Vector3i(-out - 1, y, wide), Vector3i(wide, y, out), Vector3i(wide, y, -out - 1)]:
					if not voxels.has(cell):
						voxels[cell] = RUST
	var body := MeshInstance3D.new()
	body.name = "Hull"
	body.mesh = VoxelRock.mesh_from(voxels, Vector3.ONE * VOXEL_M)
	body.material_override = VoxelRock.material()
	body.position.y = high * VOXEL_M * 0.5
	rocket.add_child(body)


## Hangs under the nozzle, point down.
static func _build_flame() -> Node3D:
	var flame := Node3D.new()
	flame.name = "Flame"
	flame.position.y = FOOT_M - 0.3
	for core: bool in [false, true]:
		var size: float = 0.55 if core else 1.0
		var cone := CylinderMesh.new()
		cone.top_radius = HULL_RADIUS_M * 0.6 * size
		cone.bottom_radius = 0.02
		cone.height = FLAME_M * size
		cone.radial_segments = 16 if CuteLook.enabled() else 4
		var part := TunnelLook.part(cone, Vector3.DOWN * FLAME_M * size * 0.5, TunnelLook.glow_mat(CuteLook.CREAM if core else FLAME, 2.2))
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if core:
			part.position += Vector3.UP * 0.02
			part.scale = Vector3(1.9, 1.0, 1.9)
		flame.add_child(part)
	return flame


## Solid puffs that swell and shrink away: balls in the cute look, cubes in the classic one.
static func _puffs(title: String, amount: int, tint: Color, size_m: float) -> CPUParticles3D:
	var mesh: PrimitiveMesh
	if CuteLook.enabled():
		var ball := SphereMesh.new()
		ball.radius = size_m
		ball.height = size_m * 2.0
		ball.radial_segments = 12
		ball.rings = 6
		mesh = ball
	else:
		mesh = TunnelLook.box(Vector3.ONE * size_m * 1.5)
	mesh.material = TunnelLook.flat_mat(tint)
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.45))
	swell.add_point(Vector2(0.25, 1.0))
	swell.add_point(Vector2(1.0, 0.0))
	var puffs := CPUParticles3D.new()
	puffs.name = title
	puffs.emitting = false
	puffs.amount = amount
	puffs.lifetime = PUFF_LIFE_S
	puffs.mesh = mesh
	puffs.local_coords = false
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.direction = Vector3.DOWN
	puffs.spread = 40.0
	puffs.gravity = Vector3.ZERO
	puffs.initial_velocity_min = size_m
	puffs.initial_velocity_max = size_m * 3.0
	puffs.scale_amount_min = 0.6
	puffs.scale_amount_max = 1.5
	puffs.scale_amount_curve = swell
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puffs.emission_sphere_radius = size_m * 0.5
	return puffs
