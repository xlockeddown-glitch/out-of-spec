class_name RoverController
extends CharacterBody3D
## Satellite-uplinked tractor.
##
## Local input is timestamped and pushed through a simulated uplink whose
## latency depends on line of sight (LOS) to a SatelliteRelay. Driving uses a
## kinematic bicycle model whose steering zero is GameState.steering (a
## DriftingSensor): it drifts with distance driven and with in-game time, until
## the operator sends a ZERO_STEERING command (which also rides the uplink).
## A slotted optical silk spool on the relay multiplies the lag down.

signal uplink_changed(has_los: bool, quality: float, lag_s: float)
## band is a DriftingSensor.Band value.
signal drift_changed(drift_deg: float, band: int)
signal steering_zeroed(record: Dictionary)
signal soil_tilled(cell: Vector3i)
signal till_rejected(reason: String)
## Space on a cell that is already tilled: plant, check or harvest it.
## The seed, set point offset and price are the ones at the press.
signal tilled_cell_used(cell: Vector3i, seed_id: String, offset_steps: int, shown_cost: int)
signal ore_mined(fissure_id: StringName)
## A boulder was drilled, `hits` times by now.
signal boulder_hit(hits: int)
signal dig_rejected(reason: String)
signal fill_rejected(reason: String)
## The local player's rover ran empty, or they tried to drive an empty one.
signal fuel_refused(reason: String)
## The driver set off in a badly worn tractor; once per drive.
signal service_due(text: String)

const SERVICE_HINT := "The tractor is badly worn. Repair it at the fabrication bench in the dome."
## The steering glitch's warning or plain-text line for this screen; "" clears it.
signal steer_glitch_changed(text: String)


## Names the get-out and fuel-can keys. Screens show this when the tank is empty.
static func flat_line() -> String:
	return "TRACTOR: Out of fuel. Hop off (%s) and pour in a can (%s). Bram sells them." % [Controls.prompt(&"get_out_in"), Controls.prompt(&"fuel_can")]

## Set by the menu panel while the game runs on behind it (co-op): this screen
## then reads no driving keys, as with none held. Rover and walker both obey it.
static var input_blocked: bool = false


## While any panel is open (the MODAL_GROUP ones), its keys and the pad's stick move its
## focus and drive nothing: W does not walk the player behind it. Nothing is saved or
## restored: the hold ends the moment the panel is hidden, however it closes, and two
## panels at once cannot leave the player stuck (slice 444).
static func panel_has_stick(tree: SceneTree) -> bool:
	return tree != null and QuestsUI.other_panel_open(tree)
## A panel is open on this screen, so the D-pad and A move its focus, not the rover.
func _panel_open() -> bool:
	return is_inside_tree() and QuestsUI.other_panel_open(get_tree())


## Said when there is no ground to dig; the screens add where to dig.
const ROCK_REFUSAL: String = "This rock can't be dug."
const STOP_FIRST: String = "Stop the rover first."
const MOVED_REFUSAL: String = "You moved away. Dig cancelled."

## Following another player's driving: how fast it closes in, and from how far it
## jumps there instead; and how far ahead of the last word it runs [PLACEHOLDER].
const FOLLOW_PER_S: float = 12.0
const FOLLOW_JUMP_M: float = 4.0
const FOLLOW_LEAD_S: float = 0.15
## Deep water must be at least this far from the body's box.
const PIT_CLEAR_M: float = 0.1
## Where the search for a clear place stops, and how it steps [ASSUMPTION].
const PIT_SEARCH_M: float = 16.0
const PIT_SEARCH_STEP_M: float = 0.25
const PIT_SEARCH_WAYS: int = 24

enum Command { TILL, ZERO_STEERING, DIG, FILL, PLANT }


## One timestamped control sample travelling up the link.
class UplinkFrame:
	var sent_at: float
	var throttle: float
	var steer: float

	func _init(p_sent_at: float, p_throttle: float, p_steer: float) -> void:
		sent_at = p_sent_at
		throttle = p_throttle
		steer = p_steer


## One-shot command travelling up the link.
class UplinkCommand:
	var sent_at: float
	var command: int
	## Seed selected when TILL or PLANT was sent, so switching seeds while the
	## command is in flight doesn't change what gets planted.
	var seed_id: String
	## Planting offset (set point steps) at the same press.
	var offset_steps: int
	var shown_cost: int
	## The soil under the rover or the dig or fill in front when the key was pressed.
	var heading := 0
	var row: Array[Vector2i] = []
	var cell: Vector2i = Vector2i.MAX
	var had_crop: bool = false
	## Where the rover stood, so a small drift keeps the dig and a large one cancels it.
	var origin: Vector3 = Vector3.ZERO

	func _init(p_sent_at: float, p_command: int, p_seed_id: String = "", p_offset_steps: int = 0) -> void:
		sent_at = p_sent_at
		command = p_command
		seed_id = p_seed_id
		offset_steps = p_offset_steps


## Key of this rover in GameState.rover_transforms.
@export var rover_id: String = "rover_1"

@export_group("Scene Links")
@export var satellite_relay: SatelliteRelay
@export var soil_grid: FarmGrid
## LOS ray origin. Falls back to 2 m above the rover origin if unset.
@export var antenna: Node3D
## Parent of OreFissure nodes. The till/drill action mines a fissure in reach
## before it tries to till soil.
@export var ore_fissures_root: Node3D
## Parent of Boulder nodes. One close in front is drilled before soil is tilled.
@export var boulders_root: Node3D
## What VisualRoot lies on. Always level if unset.
@export var ground: TerrainGround
## Greybox wheels (VisualRoot children named Wheel*) widen with Bram's treads.
@export var wheel_width_m: float = 0.3
@export var wide_wheel_width_m: float = 0.55
## Voxel model swapped in once Bram fits the treads (needs tractor.glb loaded too).
@export_file("*.glb", "*.gltf", "*.tscn") var wide_tread_model_path: String = "res://assets/voxels/tractor_wide.glb"

@export_group("Drive")
@export var max_speed_mps: float = 7.5
@export var reverse_speed_mps: float = 4.0
@export var acceleration_mps2: float = 14.0
@export var braking_mps2: float = 20.0
@export var max_steer_deg: float = 34.0
## How fast the wheels swing toward the stick, in full locks per second. Smooths
## keyboard taps into a quick, clean turn-in.
@export var steer_rate_per_s: float = 5.0
## Share of the steering lock left at top speed, so it carves instead of spinning out.
@export_range(0.0, 1.0) var top_speed_steer: float = 0.6
## Body roll into turns and pitch on throttle and brake: a look only.
@export var lean_roll_deg_per_mps2: float = 0.9
@export var lean_pitch_deg_per_mps2: float = 0.35
@export var lean_max_deg: float = 6.0
@export var lean_per_s: float = 6.0
@export var wheelbase_m: float = 2.2
## Half the width between its wheels, for lying on a slope [PLACEHOLDER].
@export var half_track_m: float = 0.8
## How fast it tips onto a new slope [PLACEHOLDER].
@export var tip_per_s: float = 10.0
## It keeps to ground that falls away this far in a tick [PLACEHOLDER].
@export var ground_snap_m: float = 0.5
## It digs the cell this far ahead of its middle [PLACEHOLDER].
@export var dig_reach_m: float = 2.0
## A dig in flight holds while the rover drifts no further than this from where the
## key was pressed, m, and it must roll no faster than this when it lands, m/s
## [PLACEHOLDER]. Past the distance the dig is cancelled.
@export var dig_drift_m: float = 0.75
@export var dig_drift_speed_mps: float = 0.6
## Half the length of its body, for staying above ground that rises.
@export var half_length_m: float = 1.2

@export_group("Uplink")
@export var lag_clear_s: float = 0.05
@export var lag_occluded_s: float = 0.45
## Link quality (0..1) while occluded. Clear LOS = 1.0.
@export_range(0.0, 1.0) var occluded_link_quality: float = 0.25
## Quality change per second. Lag is derived from quality, so this also sets
## how fast lag ramps between clear and occluded. Set very high to snap.
@export var link_slew_per_s: float = 3.0
@export_flags_3d_physics var los_collision_mask: int = 4

## Steering zero error (lives in GameState). Use queue_command() to zero it.
var steering: DriftingSensor
var steering_drift_deg: float:
	get:
		return steering.error if steering else 0.0
var link_quality: float = 1.0
var has_line_of_sight: bool = true

var _uplink_clock: float = 0.0
var _speed_mps: float = 0.0
var _applied_throttle: float = 0.0
var _applied_steer: float = 0.0
var _frames: Array[UplinkFrame] = []
var _commands: Array[UplinkCommand] = []
## Keep the cell and seed from each press until the next physics tick.
var _till_presses: Array[UplinkCommand] = []
## Where the scene puts this rover, for a farm that has not parked it yet.
var _start_transform: Transform3D
## Stays with this scene even while the next zone is loading.
var _zone: String = ""
## Another player drives, or on a guest nobody does: it shows where it is told.
var _following: bool = false
var _glitch := SteerGlitch.new()
var _glitch_on: bool = false
var _glitch_wait: float = 0.0
var _glitch_text: String = ""
var _hazard: bool = false
var _hazard_wait: float = 0.0
var _was_flat: bool = false
var _service_hinted: bool = false
const Digger := preload("res://scripts/rover/tractor_digger.gd")
var _digger: Digger
var _swing: UplinkCommand
var _age := 0.0
var _visit := 0
var _visual: Node3D
var _rack_can: ModelSlot
var _drum: ModelSlot
var _dipstick: ModelSlot
var _dip_timer: Timer
## The picker's parts this rover is drawn and driven with, and whose they are (Loadout).
## A new one is drawn when the driver or their parts change. The defaults are all 1.
var _look_of: String = ""
var _look_parts: Dictionary = Loadout.default_parts()
var _look_node: Node3D
## The paint this tractor has on (FinishLook).
var _finish: String = ""
var _trim_node: MeshInstance3D
var _factors: Dictionary = Loadout.drive(Loadout.default_parts())
var _loadouts_dirty: bool = true
var _tip := Quaternion.IDENTITY
var _steer_now: float = 0.0
var _lean_roll: float = 0.0
var _lean_pitch: float = 0.0
var _last_yaw: float = 0.0
var _last_speed: float = 0.0
var _last_pos := Vector3.ZERO
var _lean_ready: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _ready() -> void:
	if rover_id == GameState.TUNNEL_ROVER:
		_zone = owner.call("_zone_id") if owner != null and owner.has_method("_zone_id") else ZoneDepth.local_zone
	steering = GameState.steering
	# Bound methods (not lambdas) so Godot drops these connections when the
	# rover is freed on a scene swap; the sensor outlives us.
	steering.error_changed.connect(_on_steering_error_changed)
	GameState.upgrades_changed.connect(_apply_upgrades)
	GameState.loadouts_changed.connect(_on_loadouts_changed)
	SaveGame.saving.connect(_park)
	add_to_group(GameState.LIVE_ROVER_GROUP)
	GameState.farm_loaded.connect(_on_farm_loaded)
	GameState.farm_loaded.connect(_refresh_rack)
	GameState.farm_loaded.connect(_refresh_badge)
	GameState.workshop_changed.connect(_refresh_badge)
	GameState.diggers_changed.connect(_fit_digger)
	GameState.fuel_changed.connect(_refresh_rack)
	GameState.marmalade_changed.connect(_refresh_rack)
	GameState.rover_place_changed.connect(_show_place)
	_apply_upgrades()
	floor_snap_length = ground_snap_m
	_visual = get_node_or_null("VisualRoot") as Node3D
	# Soft contact shadow sized to the wheelbase. Parented to the body, not VisualRoot,
	# so it does not inherit the acceleration/cornering lean and stays on the ground.
	CuteLook.add_blob_shadow(self, Vector2(1.2, 1.55) * CuteLook.rover_scale, 0.8, CuteLook.BLOB_LIFT_M)
	_cute_rover_parts()
	_start_transform = global_transform
	_apply_player_tint()
	_show_place()
	if satellite_relay == null:
		push_warning("%s: no SatelliteRelay linked; uplink will read as occluded." % name)
	# The tunnels have no soil and no ground to dig.
	if soil_grid == null and ground != null:
		push_warning("%s: no FarmGrid linked; tilling disabled." % name)


var keep_parked_on_exit: bool = false


func _exit_tree() -> void:
	if not keep_parked_on_exit:
		_park()


func _on_farm_loaded() -> void:
	_service_hinted = false
	_unpark()


func _unpark() -> void:
	_cancel_swing()
	_visit += 1
	_commands = _commands.filter(func(cmd: UplinkCommand) -> bool: return cmd.command not in [Command.PLANT, Command.DIG, Command.FILL])
	CoopRovers.reset_biome_crossing(rover_id)
	global_transform = CoopRovers.place(rover_id) if CoopRovers.together() and CoopRovers.has_place(rover_id) else GameState.parked_rover_transform(rover_id, _start_transform)
	_put_back_on_land()


## Out of water that has become too deep, after a dig or a stone changed it: to the
## nearest place where the whole body is clear, not just its middle.
func leave_deep_water() -> void:
	if ground == null or _following:
		return
	var at := Vector2(global_position.x, global_position.z)
	var to: Vector2 = clear_of_pit_water(at, Vector2(-global_basis.z.x, -global_basis.z.z), Terrain.HALF_M - wheelbase_m)
	if to == at:
		return
	global_position.x = to.x
	global_position.z = to.y
	var ground_m: float = ground.height_at(global_position)
	if global_position.y < ground_m - 0.1:
		global_position.y = ground_m + ground_snap_m


## `at` if a rover facing `ahead` there touches no deep pit water; else the nearest
## place, any way round, where it touches no deep water, rock or wall and stays
## on the land. With none in reach, `at`.
static func clear_of_pit_water(at: Vector2, ahead: Vector2, edge_m: float) -> Vector2:
	var heading: Vector2 = ahead.normalized() if not ahead.is_zero_approx() else Vector2.UP
	if not _touches_pit_water(at, heading):
		return at
	var radius: float = PIT_SEARCH_STEP_M
	while radius <= PIT_SEARCH_M:
		var best: Vector2 = at
		var best_gap: float = -1.0
		for way: int in PIT_SEARCH_WAYS:
			var spot: Vector2 = at + Vector2.from_angle(TAU * way / PIT_SEARCH_WAYS) * radius
			if maxf(absf(spot.x), absf(spot.y)) > edge_m or not _stands_clear(spot, heading):
				continue
			var gap: float = PitWater.gap_m(spot)
			if gap > best_gap:
				best = spot
				best_gap = gap
		if best_gap >= 0.0:
			return best
		radius += PIT_SEARCH_STEP_M
	return at


static func _touches_pit_water(at: Vector2, heading: Vector2) -> bool:
	var half: Vector2 = StonePieces.ROVER_HALF + Vector2.ONE * PIT_CLEAR_M
	if PitWater.box_hits(PitWater.blocks(), at, heading, half) or PitWater.box_hits(Ford.blocks(), at, heading, half):
		return true
	if is_finite(WestRiver.gap_m(at)) and PitWater.box_hits(WestRiver.blocks(), at, heading, half):
		return true
	return is_finite(PuckerLake.gap_m(at)) and PitWater.box_hits(PuckerLake.blocks(), at, heading, half)


## Rocks, at the middle and both ends of the body.
static func _touches_rock(at: Vector2, heading: Vector2) -> bool:
	for along: float in [-StonePieces.ROVER_HALF.y, 0.0, StonePieces.ROVER_HALF.y]:
		var point: Vector2 = at + heading * along
		if HillDressing.clear_of_rocks(point) != point:
			return true
	return false


## Whether a rover facing `heading` at `at` is clear of deep water, rocks and walls.
static func _stands_clear(at: Vector2, heading: Vector2) -> bool:
	if _touches_pit_water(at, heading) or _touches_rock(at, heading):
		return false
	var pose := Transform3D(
		Basis(Vector3(-heading.y, 0.0, heading.x), Vector3.UP, Vector3(-heading.x, 0.0, -heading.y)), Vector3(at.x, 0.0, at.y)
	)
	var middle: Vector2i = Terrain.cell_at(at)
	for x: int in range(-2, 3):
		for z: int in range(-2, 3):
			var cell: Vector2i = middle + Vector2i(x, z)
			if GameState.stone_pieces.get(cell, -1) == StonePieces.WALL and StonePieces.covers(cell, pose):
				return false
	return true


## A farm saved before the hills may have it parked inside one, or off the land.
## In the tunnels, one in the rock is back at the mouth.
func _put_back_on_land() -> void:
	if rover_id == GameState.TUNNEL_ROVER and (not TunnelRock.holds(global_position) or (TunnelRock.has_sump() and TunnelRock.in_deep(global_position))):
		global_transform = GameState.TUNNEL_START
	if ground == null:
		return
	_keep_off_edge()
	# Or where a rock now stands.
	var clear: Vector2 = HillDressing.clear_of_rocks(Vector2(global_position.x, global_position.z))
	# Or in water too deep to wade.
	clear = Terrain.clear_of_deep(clear)
	global_position.x = clear.x
	global_position.z = clear.y
	var ground_m: float = ground.height_at(global_position)
	# Resting on level ground it may be a hair under.
	if global_position.y < ground_m - 0.1:
		# Above its uphill corners; it drops the rest of the way.
		global_position.y = ground_m + ground_snap_m


## The land ends, with nothing under a rover beyond it.
func _keep_off_edge() -> void:
	var edge_m: float = Terrain.HALF_M - wheelbase_m
	global_position.x = clampf(global_position.x, -edge_m, edge_m)
	global_position.z = clampf(global_position.z, -edge_m, edge_m)


## Where this rover is now, for a check that must not park it; null while it only
## follows the cache (then the cache is the newer word).
func live_transform() -> Variant:
	if _following or not is_inside_tree() or GameState.rover_is_away(rover_id, _zone) or (rover_id == GameState.TUNNEL_ROVER and GameState.trip_on_foot):
		return null
	return global_transform


func _park() -> void:
	# Whoever drives says where it is.
	# Out of the tree global_transform is the identity, which would park it at the origin.
	if live_transform() == null:
		return
	FarmCommands.rover_parked(rover_id, global_transform)


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if not is_local_rover():
		return
	if event.is_action_pressed(&"rover_till", false) and not input_blocked and not _panel_open() and not CoopWalkers.away_from_own_rover():
		_till_presses.append(_make_command(Command.TILL))


func _physics_process(delta: float) -> void:
	_uplink_clock += delta
	_step_digger(delta)
	_update_line_of_sight(delta)
	if not is_local_rover():
		_service_hinted = false
		CoopRovers.moves_here(rover_id, false)
		if not _following:
			_set_following(true)
		_refresh_loadout()
		_follow(delta)
		_lie_on_ground(delta)
		return
	# The keys move whoever is out, and nothing sent before reaches the rover.
	var on_foot: bool = CoopWalkers.away_from_own_rover()
	if on_foot:
		_frames.clear()
		_commands.clear()
		_till_presses.clear()
		_applied_throttle = 0.0
		_applied_steer = 0.0
	var throttle: float = 0.0 if on_foot else 0.0 if PlaytestNotes.is_typing() or input_blocked or panel_has_stick(get_tree()) else Input.get_axis(&"rover_reverse", &"rover_forward")
	var flat: bool = is_flat()
	if on_foot:
		_was_flat = false
	else:
		if flat and (not _was_flat or (throttle != 0.0 and (Input.is_action_just_pressed(&"rover_forward") or Input.is_action_just_pressed(&"rover_reverse")))):
			fuel_refused.emit(flat_line())
		_was_flat = flat
	# Only manual motion asks for the wheel. Autopilot must not cancel itself.
	var rolling: bool = not _following and speed_mps() >= CoopWalkers.STOPPED_MPS
	var moves: bool = CoopRovers.moves_here(rover_id, (throttle != 0.0 and not flat) or rolling)
	if moves == _following:
		_set_following(not moves)
	if not on_foot:
		_sample_local_input(throttle if moves else 0.0)
	_cancel_drifted_digs()
	_deliver_uplink()
	_refresh_loadout()
	_step_glitch(delta, on_foot, moves)
	_hint_service(on_foot, moves and throttle != 0.0)
	if moves:
		_drive(delta)
		CoopRovers.moved(rover_id, global_transform, _speed_mps, has_line_of_sight)
		FarmCommands.rover_at(rover_id, global_position, _speed_mps)
	else:
		_follow(delta)
	_lie_on_ground(delta)


## A drive ends when the driver gets out.
func _hint_service(on_foot: bool, setting_off: bool) -> void:
	if on_foot:
		_service_hinted = false
	elif setting_off and not _service_hinted and _zone == "" \
			and MechRules.condition(GameState, MechRules.ROVER_TARGET, rover_id) < MechRules.WARN_AT:
		_service_hinted = true
		service_due.emit(SERVICE_HINT)


# --- Public API -------------------------------------------------------------

## True if this rover is controlled by this screen's player (their own farm rover,
## or the shared zone trip rover).
func is_local_rover() -> bool:
	return (_zone == "" or _zone == GameState.rover_zone) and GameState.can_drive_rover(GameState.local_player_id, rover_id)


## Reassigns this rover node to `new_id` (used by MainFarm so %Rover tracks the
## local player's own rover on guests as well as the host).
func set_rover_id(new_id: String) -> void:
	if new_id == "" or new_id == rover_id:
		return
	rover_id = new_id
	_service_hinted = false
	_loadouts_dirty = true
	_apply_player_tint()
	_show_place()


## Queue a one-shot command. It executes after the current uplink lag. TILL and PLANT
## carry `seed_id` and `offset_steps`, or the current ones if no seed is given.
func queue_command(command: Command, seed_id: String = "", offset_steps: int = 0) -> void:
	if _can_send_command():
		var sent: UplinkCommand = _make_command(command, seed_id, offset_steps)
		if sent != null:
			_commands.append(sent)


func _can_send_command() -> bool:
	return is_local_rover() and not GameState.rover_is_away(rover_id) and not CoopWalkers.away_from_own_rover()


## The command as it is now, or null if the digger can't take it.
func _make_command(command: Command, seed_id: String = "", offset_steps: int = 0) -> UplinkCommand:
	if command in [Command.PLANT, Command.TILL] and seed_id == "":
		seed_id = GameState.current_seed()
		offset_steps = GameState.planting_offset_steps
	var sent := UplinkCommand.new(_uplink_clock, command, seed_id, offset_steps)
	if command in [Command.PLANT, Command.TILL]:
		sent.shown_cost = GameState.seed_cost(seed_id)
		var under: Vector3i = cell_under()
		sent.cell = Vector2i(under.x, under.z)
		sent.had_crop = GameState.plantings.has(under)
	if command in [Command.DIG, Command.FILL]:
		if _swing != null:
			return null
		if ground != null and not has_digger():
			(dig_rejected if command == Command.DIG else fill_rejected).emit(BuiltWheels.NO_DIGGER)
			return null
		sent.heading = dig_heading()
		sent.row = dig_row(dig_cell(), sent.heading)
		sent.cell = sent.row[0]
		sent.origin = global_position
	return sent


func get_current_lag() -> float:
	var t: float = inverse_lerp(occluded_link_quality, 1.0, link_quality)
	var base_lag: float = lerpf(lag_occluded_s, lag_clear_s, clampf(t, 0.0, 1.0))
	return base_lag * GameState.get_relay_lag_multiplier()


## Observed band, for the HUD (Ryan, 2026-11-22: displays show what the bench
## last measured, so a bad standard can fool the player).
func get_drift_band() -> DriftingSensor.Band:
	return steering.get_observed_band()


func speed_mps() -> float:
	return absf(_speed_mps)


## True once the rover has braked to a standstill (the field cal pad needs it).
func is_stopped() -> bool:
	return speed_mps() < CoopWalkers.STOPPED_MPS and not GameState.is_autopilot_moving(rover_id)


## True when its tank is empty, so it cannot drive.
func is_flat() -> bool:
	return RoverFuel.is_empty(GameState.rover_fuel_liters(rover_id))


## "" if the rover is in this scene, or where it is.
func away_text() -> String:
	if not GameState.rover_is_away(rover_id, _zone):
		return ""
	if rover_id == GameState.TUNNEL_ROVER and GameState.rover_zone != "":
		return "The rover is %s. Press %s to go to the farm." % [GameState.rover_place_phrase(), Controls.prompt(&"interact")]
	return "The rover is %s. Press %s to go there." % [(GameState.rover_place_phrase() if GameState.rover_in_tunnels else "on the farm"), Controls.prompt(&"interact")]


## The one rover is on the farm or in the tunnels. In the other scene it is gone.
func _show_place() -> void:
	# A change that is another rover's alone (a field rover starting or going) leaves
	# this one, and whoever is driving it, as it is.
	var only: String = GameState.rover_place_scope
	if only != "" and only != rover_id:
		return
	_refresh_rack()
	_refresh_badge()
	_fit_digger()
	var away: bool = GameState.rover_is_away(rover_id, _zone) or (rover_id == GameState.TUNNEL_ROVER and GameState.trip_on_foot)
	visible = not away
	process_mode = Node.PROCESS_MODE_DISABLED if away else Node.PROCESS_MODE_INHERIT
	# Nothing sent before counts after.
	_frames.clear()
	_commands.clear()
	_till_presses.clear()
	_applied_throttle = 0.0
	_applied_steer = 0.0
	_speed_mps = 0.0
	velocity = Vector3.ZERO
	if away:
		_cancel_swing()
	else:
		_unpark()
	broadcast_state()


## Re-emit current state, e.g. right after a HUD connects.
func broadcast_state() -> void:
	uplink_changed.emit(has_line_of_sight, link_quality, get_current_lag())
	drift_changed.emit(steering.observed_error, get_drift_band())


# --- Uplink -----------------------------------------------------------------

func _update_line_of_sight(delta: float) -> void:
	var los: bool = _raycast_to_relay()
	if satellite_relay != null:
		FarmCommands.rover_uplink(rover_id, los)
	var target_quality: float = 1.0 if los else occluded_link_quality
	var new_quality: float = move_toward(link_quality, target_quality, link_slew_per_s * delta)
	if los == has_line_of_sight and is_equal_approx(new_quality, link_quality):
		return
	has_line_of_sight = los
	link_quality = new_quality
	uplink_changed.emit(has_line_of_sight, link_quality, get_current_lag())


func _raycast_to_relay() -> bool:
	if satellite_relay == null:
		return false
	var from: Vector3 = antenna.global_position if antenna else global_position + Vector3.UP * 2.0
	var query := PhysicsRayQueryParameters3D.create(
		from, satellite_relay.get_uplink_point(), los_collision_mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _sample_local_input(throttle: float) -> void:
	# +steer = left = +yaw about Y.
	var steer: float = 0.0 if PlaytestNotes.is_typing() or input_blocked or panel_has_stick(get_tree()) else Input.get_axis(&"rover_steer_right", &"rover_steer_left")
	_frames.append(UplinkFrame.new(_uplink_clock, throttle, steer))
	if not _till_presses.is_empty() and _can_send_command():
		for press: UplinkCommand in _till_presses:
			press.sent_at = _uplink_clock
			_commands.append(press)
	_till_presses.clear()
	if not PlaytestNotes.is_typing() and not input_blocked and not _panel_open() and Input.is_action_just_pressed(&"rover_zero_steering"):
		queue_command(Command.ZERO_STEERING)


## Releases everything sent at or before (now - lag). If lag shrinks, several
## frames arrive at once and the newest wins; if lag grows, the rover holds the
## last command it received. Same as a real buffered link.
func _deliver_uplink() -> void:
	var arrival_cutoff: float = _uplink_clock - get_current_lag()
	while not _frames.is_empty() and _frames[0].sent_at <= arrival_cutoff:
		var frame: UplinkFrame = _frames.pop_front()
		_applied_throttle = frame.throttle
		_applied_steer = frame.steer
	while not _commands.is_empty() and _commands[0].sent_at <= arrival_cutoff:
		var cmd: UplinkCommand = _commands.pop_front()
		if cmd.command in [Command.DIG, Command.FILL] and _digger != null:
			if _swing == null:
				_swing = cmd
				_age = 0
		else:
			_execute(cmd)


func _fit_digger() -> void:
	if _visual == null:
		return
	if GameState.owner_of_rover(rover_id) not in GameState.diggers:
		if _digger != null:
			_digger.free()
			_digger = null
		_swing = null
	elif _digger == null:
		_digger = Digger.new()
		_digger.name = "Digger"
		_visual.add_child(_digger)


func _cancel_swing() -> void:
	_swing = null
	if _digger != null:
		_digger.pose(0, false)


func _step_digger(delta: float) -> void:
	if _digger == null:
		return
	if not is_local_rover():
		var play: Dictionary = CoopWalkers.scoops.get(GameState.owner_of_rover(rover_id), {})
		if not play.is_empty():
			var elapsed: float = (Time.get_ticks_msec() - play.start) * 0.001
			if elapsed < Digger.DURATION or _age > 0:
				_age = elapsed if elapsed < Digger.DURATION else 0.0
				_digger.pose(_age, play.phase == "fill")
		return
	if _swing == null:
		return
	var fill := _swing.command == Command.FILL
	var contact: float = Digger.TIP if fill else Digger.BITE
	var before := _age
	_age += delta
	if before < contact and (CoopWalkers.away_from_own_rover() or _drift_from(_swing.origin) > dig_drift_m):
		if not CoopWalkers.away_from_own_rover():
			(fill_rejected if fill else dig_rejected).emit(MOVED_REFUSAL)
		_cancel_swing()
		return
	_digger.pose(_age, fill)
	if before < contact and _age >= contact:
		_execute(_swing)
	if _age >= Digger.DURATION:
		_swing = null


func _execute(cmd: UplinkCommand) -> void:
	match cmd.command:
		Command.PLANT:
			# Keep the uplink lag, but never drill, harvest or plant a different
			# cell if the rover moved while the seed was on its way.
			var cell: Vector3i = cell_under()
			if cmd.cell != Vector2i(cell.x, cell.z) or not GameState.tilled_cells.has(cell) or GameState.plantings.has(cell):
				till_rejected.emit("The planting spot changed.")
			else:
				tilled_cell_used.emit(cell, cmd.seed_id, cmd.offset_steps, cmd.shown_cost)
		Command.TILL:
			var cell: Vector3i = cell_under()
			if cmd.cell != Vector2i(cell.x, cell.z) or (cmd.had_crop and not GameState.plantings.has(cell)):
				till_rejected.emit("The spot changed.")
			else:
				_till_under_rover(cmd.seed_id, cmd.offset_steps, cmd.shown_cost)
		Command.ZERO_STEERING:
			_zero_steering()
		Command.DIG, Command.FILL:
			_change_ground(cmd.command == Command.DIG, cmd.cell, cmd.heading)


# --- Steering glitch --------------------------------------------------------

## Slice 411: an overdue steering encoder swaps left and right for a moment, on the open
## farm only, after a warning, and never near anything to hit or fall in.
func _step_glitch(delta: float, out_of_seat: bool, moves: bool) -> void:
	_glitch_wait -= delta
	if _glitch_wait <= 0.0 or _glitch.phase != SteerGlitch.Phase.WAITING:
		_glitch_wait = 0.5
		_glitch_on = Glitches.of(GameState, GameClock.get_day_index())["rover"] != ""
	var farm_rover: bool = ground != null and rover_id != GameState.TUNNEL_ROVER
	var reduced: bool = GameSettings.reduced_effects()
	var active: bool = _glitch_on and farm_rover and not reduced
	_hazard_wait -= delta
	if active and _glitch.due_soon() and _hazard_wait <= 0.0:
		_hazard_wait = 0.1
		_hazard = near_hazard()
	var safe: bool = active and not GameState.rover_routes.has(rover_id) and not input_blocked \
			and not panel_has_stick(get_tree()) and not PlaytestNotes.is_typing() \
			and not (_glitch.due_soon() and _hazard)
	var flipped: bool = _glitch.phase == SteerGlitch.Phase.FLIPPING
	_glitch.step(delta, GameState.world_seed, GameClock.get_day_index(), active, not out_of_seat,
			moves and not is_stopped(), safe)
	# The wheel comes straight back: no inverted lock lingers after the flip.
	if flipped and _glitch.phase != SteerGlitch.Phase.FLIPPING:
		_steer_now = _applied_steer
	var text: String = ""
	if _glitch_on and farm_rover and not out_of_seat:
		text = SteerGlitch.line(GameState.instrument_name(GameState.STEERING_ID), _glitch.phase, reduced)
	if text != _glitch_text:
		_glitch_text = text
		steer_glitch_changed.emit(text)


## Deep water, a pit, a rock, a wall, a building or the land's edge within reach.
func near_hazard() -> bool:
	var reach: float = Glitches.number("rover/hazard_m", 8.0)
	var lifted: Transform3D = global_transform.translated(Vector3.UP * 0.4)
	for way: int in 16:
		var aim: Vector2 = Vector2.from_angle(TAU * way / 16.0)
		if test_move(lifted, Vector3(aim.x, 0.0, aim.y) * reach):
			return true
	return ground_hazard(Vector2(global_position.x, global_position.z))


## What the ground itself holds around `at`: the edge, water, dug cells, stonework and rocks.
func ground_hazard(at: Vector2) -> bool:
	var reach: float = Glitches.number("rover/hazard_m", 8.0)
	if maxf(absf(at.x), absf(at.y)) > Terrain.HALF_M - wheelbase_m - reach:
		return true
	if boulders_root != null:
		for child: Node in boulders_root.get_children():
			var rock := child as Node3D
			if rock != null and Vector2(rock.position.x, rock.position.z).distance_to(at) < reach:
				return true
	for way: int in 16:
		var aim: Vector2 = Vector2.from_angle(TAU * way / 16.0)
		for metre: int in ceili(reach) + 1:
			var spot: Vector2 = at + aim * minf(metre, reach)
			var cell: Vector2i = Terrain.cell_at(spot)
			if GameState.dug.get(cell, 0) > 0 or GameState.stone_pieces.has(cell) \
					or Terrain.is_deep(spot) or PitWater.is_deep(spot) or HillDressing.clear_of_rocks(spot) != spot:
				return true
	return false


# --- Drive & drift ----------------------------------------------------------

func _drive(delta: float) -> void:
	var top_speed: float = (max_speed_mps if _applied_throttle >= 0.0 else reverse_speed_mps) * _factors[&"speed"]
	var worn := MechRules.condition(GameState, MechRules.ROVER_TARGET, rover_id) < MechRules.WARN_AT
	if worn:
		top_speed *= 0.9
	# Slower wading [PLACEHOLDER].
	var here := Vector2(global_position.x, global_position.z)
	if Terrain.water_depth_m(here) > 0.0 or PitWater.is_wading(here) or AquiferDepth.wading_at(here):
		top_speed *= minf(1.0, Terrain.WATER_SPEED * _factors[&"wade"])
	top_speed *= VallesDepth.wind_factor_at(here)  # gusts on Valles open floor [PLACEHOLDER]
	top_speed = _glitch.top_speed(top_speed)
	var target_speed: float = 0.0 if is_flat() else _applied_throttle * top_speed  # a dry rover only brakes
	var rate: float = acceleration_mps2 * _factors[&"accel"] if absf(target_speed) > absf(_speed_mps) else braking_mps2 * _factors[&"brake"]
	_speed_mps = move_toward(_speed_mps, target_speed, rate * delta)
	_steer_now = move_toward(_steer_now, _applied_steer * _glitch.steer_sign(), steer_rate_per_s * delta)

	if absf(_speed_mps) > 0.01:
		# Kinematic bicycle model: yaw rate = v / L * tan(steer angle).
		# Drift is an offset on the steering zero, so a hands-off rover curves.
		var grip: float = lerpf(1.0, top_speed_steer, clampf(absf(_speed_mps) / max_speed_mps, 0.0, 1.0))
		var steer_rad: float = deg_to_rad(_steer_now * grip * max_steer_deg * _factors[&"turn"] + steering_drift_deg)
		if worn and _applied_steer == 0.0 and _steer_now == 0.0:
			steer_rad += deg_to_rad(0.6) * sin(_uplink_clock * PI)
		rotate_y(_speed_mps / wheelbase_m * tan(steer_rad) * delta)

	var forward: Vector3 = -global_transform.basis.z
	velocity.x = forward.x * _speed_mps
	velocity.z = forward.z * _speed_mps
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta

	var before: Vector3 = global_position
	move_and_slide()
	# The tunnels have no land.
	if ground != null:
		_keep_off_edge()
	# Horizontal displacement actually achieved; pushing into a rock adds no drift.
	var driven: float = Vector2(global_position.x - before.x, global_position.z - before.z).length()
	FarmCommands.rover_drove(driven, rover_id)


func _set_following(following: bool) -> void:
	_following = following
	# No key pressed before counts after. Commands on their way still arrive.
	_frames.clear()
	_applied_throttle = 0.0
	_applied_steer = 0.0
	_speed_mps = 0.0
	velocity = Vector3.ZERO
	# The host goes on from the very place, a guest from where it shows it.
	if not following and not FarmCommands.guest:
		global_transform = CoopRovers.place(rover_id)
	if not following:
		# The ground may have risen while it was shown.
		keep_above_ground()
		_put_back_on_land()


func _follow(delta: float) -> void:
	_speed_mps = CoopRovers.speed(rover_id)
	if not CoopRovers.has_place(rover_id):
		return
	var to: Transform3D = CoopRovers.place(rover_id, FOLLOW_LEAD_S)
	if global_position.distance_to(to.origin) > FOLLOW_JUMP_M:
		global_transform = to
	else:
		global_transform = global_transform.interpolate_with(to, 1.0 - exp(-FOLLOW_PER_S * delta))


## Only what is seen lies on a slope. The body stays upright, so its heading is
## its yaw, and it rests on its highest corner, so what is seen sits lower.
func _lie_on_ground(delta: float) -> void:
	if ground == null or _visual == null:
		return
	var lies: Basis = ground.lie_at(global_position, -global_basis.z, wheelbase_m * 0.5, half_track_m)
	var share: float = 1.0 - exp(-tip_per_s * delta)
	_tip = _tip.slerp((global_basis.inverse() * lies).get_rotation_quaternion(), share)
	_visual.basis = Basis(_tip * _lean(delta))
	if _digger != null:
		_visual.rotate_object_local(Vector3.RIGHT, _digger.dip)
	var highest_m: float = ground.height_at(global_position)
	var middle_m: float = highest_m
	for side: float in [-half_track_m, half_track_m]:
		for end: float in [-wheelbase_m * 0.5, wheelbase_m * 0.5]:
			highest_m = maxf(highest_m, ground.height_at(to_global(Vector3(side, 0.0, end))))
	# Another player's rover is told its height late, so it is seen on the ground.
	var sits_m: float = middle_m - (global_position.y if _following else highest_m)
	_visual.position.y = lerpf(_visual.position.y, sits_m, share)
	# The contact shadow lies on the ground like the tyres, but without the lean.
	var blob := get_node_or_null(^"CuteBlobShadow") as Node3D
	if blob != null:
		blob.basis = Basis(_tip)
		blob.position.y = _visual.position.y + CuteLook.BLOB_LIFT_M


## The mascot model is drawn bigger than the collision, and the
## parts outside the ModelSlot follow it. The Antenna marker stays put (the uplink
## line-of-sight ray starts there), so gameplay is unchanged.
func _cute_rover_parts() -> void:
	# A copy of a live rover inherits its slot scale and lamp position. The
	# readout resets its own position in _ready(), so always seat it again.
	var scaled := has_meta(&"cute_rover_scaled")
	var slot := _visual as ModelSlot
	if slot != null and not scaled:
		slot.model_scale *= CuteLook.rover_scale
		if slot.has_model():
			slot.swap_model(slot.model_path)
	for child: Node in get_children():
		if child is CabReadout and slot != null and slot.has_model():
			# Off the hood (it sat on the eyes), onto the back of the cab roof.
			(child as Node3D).position = CuteLook.ROVER_READOUT_AT * CuteLook.rover_scale
		elif child is RoverLights and not scaled:
			(child as Node3D).position *= CuteLook.rover_scale
	set_meta(&"cute_rover_scaled", true)


## Roll into turns and pitch on throttle and brake, measured from how the body
## actually moved, so another player's rover leans the same way. A look only.
func _lean(delta: float) -> Quaternion:
	var yaw: float = global_rotation.y
	var forward: Vector3 = -global_basis.z
	var moved: Vector3 = global_position - _last_pos
	if delta <= 0.0 and _lean_ready:
		return Quaternion(Basis.from_euler(Vector3(_lean_pitch, 0.0, _lean_roll)))
	if not _lean_ready or delta <= 0.0 or moved.length() > 5.0:
		# First frame or a teleport: start fresh, standing level and still.
		_lean_ready = true
		_lean_roll = 0.0
		_lean_pitch = 0.0
		_last_yaw = yaw
		_last_speed = 0.0
		_last_pos = global_position
		return Quaternion.IDENTITY
	var speed: float = Vector2(moved.x, moved.z).dot(Vector2(forward.x, forward.z)) / delta
	var turn_rate: float = angle_difference(_last_yaw, yaw) / delta
	var sideways: float = speed * turn_rate  # m/s2 toward the inside of the turn
	var surge: float = (speed - _last_speed) / delta
	var most: float = deg_to_rad(lean_max_deg)
	var roll_to: float = clampf(-sideways * deg_to_rad(lean_roll_deg_per_mps2), -most, most)
	var pitch_to: float = clampf(surge * deg_to_rad(lean_pitch_deg_per_mps2), -most, most)
	var share: float = 1.0 - exp(-lean_per_s * delta)
	_lean_roll = lerpf(_lean_roll, roll_to, share)
	_lean_pitch = lerpf(_lean_pitch, pitch_to, share)
	_last_yaw = yaw
	_last_speed = speed
	_last_pos = global_position
	return Quaternion(Basis.from_euler(Vector3(_lean_pitch, 0.0, _lean_roll)))


## Lifts it out of ground that rose under it. To ground that sank it falls.
func keep_above_ground() -> void:
	if ground != null:
		global_position.y = maxf(global_position.y, ground.highest_under(global_transform, half_length_m, half_track_m))


func _zero_steering() -> void:
	var record: Dictionary = await FarmCommands.request(&"zero_steering")
	if is_inside_tree():
		steering_zeroed.emit(record)


func _on_steering_error_changed(_error: float, _band: int) -> void:
	# The HUD gets the observed error; the steering pull keeps the true one.
	drift_changed.emit(steering.observed_error, get_drift_band())


# --- Tilling ----------------------------------------------------------------

func _till_under_rover(seed_id: String, offset_steps: int, shown_cost: int = 0) -> void:
	if await _try_mine() or not is_inside_tree():
		return
	if await _try_boulder() or not is_inside_tree():
		return
	if soil_grid == null:
		till_rejected.emit("This is rock, not soil.")
		return
	var cell: Vector3i = soil_grid.world_to_cell(global_position)
	var result: FarmGrid.TillResult = await soil_grid.till_cell(cell)
	if not is_inside_tree():
		return
	match result:
		FarmGrid.TillResult.TILLED:
			soil_tilled.emit(cell)
		FarmGrid.TillResult.ALREADY_TILLED:
			tilled_cell_used.emit(cell, seed_id, offset_steps, shown_cost)
		FarmGrid.TillResult.NOT_SOIL:
			till_rejected.emit(GameState.field_problem(cell))
		FarmGrid.TillResult.REFUSED:
			till_rejected.emit("The host did not till it.")


## The cell of Terrain it digs: the one in front of it.
func dig_cell() -> Vector2i:
	var at: Vector3 = to_global(Vector3.FORWARD * dig_reach_m)
	return Terrain.cell_at(Vector2(at.x, at.z))


## The outline lights the first dig or fill in flight, else the cell in front now.
func dig_target() -> Vector2i:
	var cmd := ground_press()
	return cmd.cell if cmd != null else dig_cell()


func ground_press() -> UplinkCommand:
	if _swing != null:
		return _swing
	for cmd: UplinkCommand in _commands:
		if cmd.command in [Command.DIG, Command.FILL]:
			return cmd
	return null


func has_digger() -> bool:
	return GameState.local_player_id in GameState.diggers and GameState.local_player_id not in CoopWalkers.borrowed


func dig_heading() -> int:
	return posmod(roundi(-global_rotation.y / (PI * 0.5)), 4)


func dig_row(at: Vector2i, heading: int) -> Array[Vector2i]:
	var grade: int = GameState.diggers.get(GameState.local_player_id, 0)
	return BuiltWheels.row(at, heading, maxi(1, grade) if MinigameSettings.mode() == MinigameSettings.Mode.OFF else grade)


## True when this rover can dig at all on this screen (the outline is shown, teal or
## amber): on the farm's ground, in the world, not out on foot or away.
func can_aim_dig() -> bool:
	return visible and is_local_rover() and has_digger() and ground != null and not CoopWalkers.away_from_own_rover() and not GameState.rover_is_away(rover_id)


## Why a dig pressed now would not work, or "": the rover rolling too fast, then the
## host's own rule for the cell (GameState.dig_problem, the same call dig() makes).
func dig_problem() -> String:
	var cmd := ground_press()
	if cmd != null and cmd.command == Command.FILL:
		return GameState.fill_problem(cmd.cell) if is_stopped() else STOP_FIRST
	if absf(_speed_mps) > dig_drift_speed_mps:
		return STOP_FIRST
	return GameState.dig_problem(dig_target(), true)


## Drops a dig in flight once the rover has drifted past the allowance, and says so.
func _cancel_drifted_digs() -> void:
	var dropped := -1
	for i: int in range(_commands.size() - 1, -1, -1):
		var cmd: UplinkCommand = _commands[i]
		if cmd.command in [Command.DIG, Command.FILL] and _drift_from(cmd.origin) > dig_drift_m:
			_commands.remove_at(i)
			dropped = cmd.command
	if dropped >= 0:
		(dig_rejected if dropped == Command.DIG else fill_rejected).emit(MOVED_REFUSAL)


func _drift_from(origin: Vector3) -> float:
	return Vector2(global_position.x - origin.x, global_position.z - origin.z).length()


## Digs or fills in front of it. A fill must stand, so that the cell outlined is the
## cell filled [ASSUMPTION]. A dig may roll a little (dig_drift_speed_mps) and
## digs the cell it was pressed for (`pressed`, else the one in front).
func _change_ground(deeper: bool, pressed: Vector2i = Vector2i.MAX, heading: int = -1) -> void:
	var rejected: Signal = dig_rejected if deeper else fill_rejected
	if ground == null:
		rejected.emit(ROCK_REFUSAL if deeper else "There is nothing to fill here.")
		return
	if (absf(_speed_mps) > dig_drift_speed_mps) if deeper else not is_stopped():
		_cancel_swing()
		rejected.emit(STOP_FIRST)
		return
	var target: Vector2i = pressed if pressed != Vector2i.MAX else dig_cell()
	if not deeper and target != dig_cell():
		_cancel_swing()
		rejected.emit("The fill spot changed.")
		return
	var ticket := _visit
	var swing := _swing
	var args := [Vector3i(target.x, 0, target.y), dig_heading() if heading < 0 else heading]
	if FarmCommands.guest:
		args.append(MinigameSettings.mode() == MinigameSettings.Mode.OFF)
	var problem: String = await FarmCommands.request(&"dig" if deeper else &"fill", args)
	if problem != "" and ticket == _visit and is_inside_tree():
		if _swing == swing:
			_cancel_swing()
		rejected.emit(problem)


## The soil cell under the rover (y = 0), or (0, -1, 0) without a grid.
func cell_under() -> Vector3i:
	if soil_grid == null:
		return Vector3i(0, -1, 0)
	return soil_grid.world_to_cell(global_position)


## True if a fissure in reach was tried, so the ground is not tilled.
func _try_mine() -> bool:
	var nearest: OreFissure = _fissure_in_reach()
	if nearest == null:
		return false
	var id: StringName = nearest.fissure_id
	var mined: bool = await FarmCommands.request(&"mine_fissure", [id])
	if not is_inside_tree():
		return true
	if mined:
		ore_mined.emit(id)
	else:
		till_rejected.emit("The fissure was not drilled.")
	return true


## The fissure Space would drill from here, or null.
func _fissure_in_reach() -> OreFissure:
	if ore_fissures_root == null:
		return null
	var nearest: OreFissure = null
	var best: float = INF
	for child: Node in ore_fissures_root.get_children():
		var fissure := child as OreFissure
		if fissure and fissure.is_available() and fissure.is_in_reach(global_position):
			var d: float = fissure.global_position.distance_squared_to(global_position)
			if d < best:
				best = d
				nearest = fissure
	return nearest


## True if a boulder close in front was tried, so the ground is not tilled.
func _try_boulder() -> bool:
	var boulder: Boulder = _boulder_in_reach()
	if boulder == null:
		return false
	var hits: int = await FarmCommands.request(&"hit_boulder", [boulder.name])
	if is_inside_tree():
		if hits > 0:
			boulder_hit.emit(hits)
		else:
			till_rejected.emit("The boulder was not drilled.")
	return true


## The boulder Space would drill from here, or null.
func _boulder_in_reach() -> Boulder:
	if boulders_root == null:
		return null
	for child: Node in boulders_root.get_children():
		var boulder := child as Boulder
		if boulder != null and boulder.is_in_reach(to_global(Vector3.FORWARD * half_length_m)):
			return boulder
	return null


## Whether Space, pressed now, works the soil of cell_under(): tills it, plants it or
## harvests it, in the order _till_under_rover() asks. False when it would drill instead,
## on rock, over a crop still growing, or when this player isn't at the wheel. The till
## outline shows on it. It looks at every fissure and boulder, so don't ask in every frame.
func space_works_soil() -> bool:
	if not visible or not is_local_rover() or soil_grid == null or CoopWalkers.away_from_own_rover() or GameState.rover_is_away(rover_id):
		return false
	return soil_grid.takes_work(cell_under()) and _fissure_in_reach() == null and _boulder_in_reach() == null


## Whose parts the rover wears and drives with: for a guest's own farm rover, its
## owner; otherwise the driver's, or the last driver's while they are still in the
## game, else the host's or the local player's.
func loadout_owner() -> String:
	if rover_id != GameState.TUNNEL_ROVER and rover_id != GameState.ROVER and GameState.rover_owners.has(rover_id):
		return str(GameState.rover_owners[rover_id])
	var driver: String = CoopRovers.driver(rover_id)
	if driver != "":
		return driver
	if _look_of != "" and (CoopSession.players.has(_look_of) or (CoopSession.players.is_empty() and _look_of == GameState.local_player_id)):
		return _look_of
	return CoopSession.players[0] if not CoopSession.players.is_empty() else GameState.local_player_id


## Gives each guest's farm rover a colored cab trim bar matching their suit color
## (WalkerModel.GUEST_SUITS) so players can tell rovers apart at a glance [PLACEHOLDER].
func _apply_player_tint() -> void:
	if _trim_node != null and is_instance_valid(_trim_node):
		if _trim_node.get_parent() != null:
			_trim_node.get_parent().remove_child(_trim_node)
		_trim_node.free()
		_trim_node = null
	var owner_id: String = GameState.owner_of_rover(rover_id)
	if owner_id == "" or owner_id == GameState.HOST_PLAYER_ID or rover_id == GameState.TUNNEL_ROVER:
		return
	var color: Color = WalkerModel.GUEST_SUITS[WalkerModel._preferred(owner_id)]
	var trim := MeshInstance3D.new()
	trim.name = "OwnerTrim"
	var box := BoxMesh.new()
	box.size = Vector3(0.9, 0.1, 0.25)  # [PLACEHOLDER]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6
	box.material = mat
	trim.mesh = box
	trim.position = Vector3(0.0, 1.56, 0.45)  # [PLACEHOLDER]
	(_visual if _visual != null else self).add_child(trim)
	_trim_node = trim


## Builds another player's rover node on the farm by duplicating `template` (the
## scene's Rover) without carrying over runtime ModelSlot/Loadout/OwnerTrim children.
static func spawn_peer_from(template: RoverController, peer_rover_id: String) -> RoverController:
	var peer: RoverController = template.duplicate(Node.DUPLICATE_SCRIPTS) as RoverController
	peer.name = "Rover_" + peer_rover_id
	peer.unique_name_in_owner = false
	peer.rover_id = peer_rover_id
	peer.satellite_relay = template.satellite_relay
	peer.soil_grid = template.soil_grid
	peer.ore_fissures_root = template.ore_fissures_root
	peer.boulders_root = template.boulders_root
	peer.ground = template.ground
	peer.antenna = peer.get_node_or_null("Antenna") as Node3D
	var peer_visual: Node = peer.get_node_or_null("VisualRoot")
	if peer_visual != null:
		var runtime_names: Array[String] = ["OwnerTrim", "FuelCan", "FuelDipstick", "GradeBadge", "MarmaladeDrum", "Digger"]
		if template._visual != null:
			if template._visual is ModelSlot and (template._visual as ModelSlot)._model != null:
				runtime_names.append((template._visual as ModelSlot)._model.name)
			if template._look_node != null:
				runtime_names.append(template._look_node.name)
		for child: Node in peer_visual.get_children():
			if child.name in runtime_names:
				peer_visual.remove_child(child)
				child.free()
			elif child is GeometryInstance3D:
				(child as GeometryInstance3D).visible = true
		if peer_visual is ModelSlot:
			(peer_visual as ModelSlot)._model = null
	var readout: CabReadout = peer.get_node_or_null("CabReadout") as CabReadout
	if readout != null and peer_visual is ModelSlot:
		readout.model_slot = peer_visual as ModelSlot
	var lamps: RoverLights = peer.get_node_or_null("Headlights") as RoverLights
	if lamps != null and peer_visual is ModelSlot:
		lamps.model_slot = peer_visual as ModelSlot
	var beam: UplinkBeam = peer.get_node_or_null("Antenna/UplinkBeam") as UplinkBeam
	if beam != null:
		beam.rover = peer
	return peer


## A little enamel plate on the cab side, clear of the rear power packs. Each step adds a dark stud.
func _refresh_badge() -> void:
	if _visual == null:
		return
	var grade: String = GameState.rover_grade(rover_id)
	var old := _visual.get_node_or_null("GradeBadge") as MeshInstance3D
	if old != null:
		if old.get_meta(&"grade", "") == grade:
			# ModelSlot hides direct meshes when it fits the wide treads.
			old.show()
			return
		old.free()
	CuteLook.add_grade_badge(_visual, grade, Vector3(0.48, 1.23, 0.5) * CuteLook.rover_scale,
		Vector3(0, 0, -1.42), CuteLook.rover_scale)


func _refresh_rack() -> void:
	if _visual == null:
		return
	var stowed: bool = GameState.fuel_can_on_rover(rover_id) > 0.0
	if stowed and _rack_can == null:
		_rack_can = RoverFuel.make_can()
		_rack_can.rotation.y = PI / 2.0
		_visual.add_child(_rack_can)
	if _rack_can != null:
		_rack_can.visible = stowed
	var loaded: bool = rover_id != "" and GameState.marmalade_state.get("drum_at") == rover_id
	if loaded and _drum == null:
		_drum = BarrelSite.make_drum()
		_visual.add_child(_drum)
	if _drum != null:
		_drum.visible = loaded
	_place_cargo()


## Only VisualRoot follows the slope and suspension.
func passenger_place(slot: int) -> Transform3D:
	var frame: Transform3D = _visual.global_transform if _visual != null else global_transform
	var facing := Basis(Vector3.UP, PI) if slot == 2 else Basis.IDENTITY
	return frame * Transform3D(facing, CoopWalkers.seat_offset(slot))


func _place_cargo() -> void:
	if _rack_can == null and _drum == null:
		return
	# Rear right fender, outside the power packs and hitch. The wide tractor's
	# deck drops from 13 to 9 voxels, unless the rock wheels rise above it.
	var wide: bool = _visual is ModelSlot and _visual.model_path == wide_tread_model_path
	var height: float = 1.1 if _look_parts[Loadout.WHEELS] == &"rock_climber_wheels" else 0.9
	var fender := Vector3(0.8, height, 1.0) if wide else Vector3(0.75, 1.3, 1.0)
	if _rack_can != null:
		_rack_can.position = fender
	if _drum != null:
		_drum.position = Vector3(-fender.x, fender.y, fender.z)


## Only the screen receiving a successful dip shows the tool.
func show_dipstick() -> void:
	if _visual == null:
		return
	if _dipstick == null:
		_dipstick = ModelSlot.new()
		_dipstick.name = "FuelDipstick"
		_dipstick.model_path = "res://assets/voxels/fuel_dipstick.glb"
		_dipstick.model_scale = 0.05
		_dipstick.position = Vector3(0.22, 0.9, -0.8)
		_dipstick.rotation.z = -0.25
		_dip_timer = Timer.new()
		_dip_timer.one_shot = true
		_dip_timer.timeout.connect(_dipstick.hide)
		_dipstick.add_child(_dip_timer)
		_visual.add_child(_dipstick)
	_dipstick.show()
	_dip_timer.start(1.5)


func _on_loadouts_changed() -> void:
	_loadouts_dirty = true


## The drive multipliers now in use (Loadout.DRIVE_KEYS).
func drive_factors() -> Dictionary:
	return _factors


## The parts the rover is drawn with now.
func look_parts() -> Dictionary:
	return _look_parts


## Draws the chassis, power unit and wheels of `loadout_owner()` and takes their drive
## multipliers, when either changed. Nothing is drawn for the default parts.
func _refresh_loadout() -> void:
	var who: String = loadout_owner()
	if who == _look_of and not _loadouts_dirty:
		return
	_loadouts_dirty = false
	_paint(GameState.finish_worn(FinishLook.TRACTOR, who))
	var parts: Dictionary = GameState.loadout_of(who)["parts"]
	if who == _look_of and parts == _look_parts:
		return
	_look_of = who
	_look_parts = parts
	_place_cargo()
	_factors = Loadout.drive(parts)
	if _look_node != null:
		_look_node.get_parent().remove_child(_look_node)
		_look_node.free()
		_look_node = null
	_look_node = Loadout.build_look(parts)
	if _look_node == null:
		return
	_look_node.scale *= CuteLook.rover_scale
	(_visual if _visual != null else self).add_child(_look_node)


## Paints the model in `finish_id`. Also after another model took its place.
func _paint(finish_id: String, again: bool = false) -> void:
	if finish_id == _finish and not again:
		return
	_finish = finish_id
	FinishLook.paint_tractor(get_node_or_null("VisualRoot"), finish_id)


## The finish the rover is drawn with now.
func finish() -> String:
	return _finish


func _apply_upgrades() -> void:
	var width: float = wide_wheel_width_m if GameState.has_wide_treads else wheel_width_m
	var visual: Node = get_node_or_null("VisualRoot")
	if visual == null:
		return
	var slot := visual as ModelSlot
	if GameState.has_wide_treads and slot and slot.has_model() and slot.model_path != wide_tread_model_path:
		slot.swap_model(wide_tread_model_path)
		_paint(_finish, true)
		if is_instance_valid(_trim_node):
			_trim_node.show()
		_refresh_badge()
		_place_cargo()
	for child: Node in visual.get_children():
		if child is CSGCylinder3D and child.name.begins_with("Wheel"):
			(child as CSGCylinder3D).height = width
