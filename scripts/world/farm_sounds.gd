class_name FarmSounds
extends SceneSounds
## The farm's sounds: this player's drill, till, dig and refusals, the phone, a new silk
## spool, their own calibrations, and loops for the motor, tyres and river. The
## rover zones use it too, without the river and the farm's digging. SceneSounds has what
## the dome shares.
##
## The farm's camera hangs far above the ground, so distance is measured from whoever it
## follows. The WAVs come from tools/soundgen/build_farm_sounds.py.
## Every loudness, pitch, distance and time here is [PLACEHOLDER].

## The stream, its loudness in dB, the shortest time between two in seconds, and whether
## repeats change pitch a little.
const SOUNDS: Dictionary[StringName, Array] = {
	&"fetch_throw": [preload("res://assets/sounds/farm_fetch_throw.wav"), -17.0, 0.1, false],
	&"fetch_pick": [preload("res://assets/sounds/farm_fetch_pick.wav"), -19.0, 0.1, false],
	&"fetch_catch": [preload("res://assets/sounds/farm_fetch_catch.wav"), -16.0, 0.1, false],
	&"boop": [preload("res://assets/sounds/farm_boop.wav"), -18.0, 0.15, false],
	&"start": [preload("res://assets/sounds/farm_start.wav"), -22.0, 0.6, false],
	&"stop": [preload("res://assets/sounds/farm_stop.wav"), -22.0, 0.6, false],
	&"drill": [preload("res://assets/sounds/farm_drill.wav"), -7.0, 0.25, true],
	&"till": [preload("res://assets/sounds/farm_till.wav"), -10.0, 0.15, true],
	&"dig": [preload("res://assets/sounds/farm_dig.wav"), -9.0, 0.2, true],
	&"no": [preload("res://assets/sounds/farm_no.wav"), -10.0, 0.6, false],
	&"phone": [preload("res://assets/sounds/farm_phone.wav"), -20.0, 3.0, false],
	&"spool": [preload("res://assets/sounds/farm_spool.wav"), -12.0, 0.5, false],
	&"stamp": [preload("res://assets/sounds/farm_stamp.wav"), -4.0, 0.5, false],
}
## A cell dug or filled within this of the player is heard.
const DIG_NEAR_M: float = 5.0

const MOTOR: AudioStream = preload("res://assets/sounds/farm_motor.wav")
const MOTORS: Dictionary[StringName, AudioStream] = {
	&"thermal_diesel_block": MOTOR,
	&"twin_cell_battery_pack": preload("res://assets/sounds/drive_battery.wav"),
	&"folding_solar_array": preload("res://assets/sounds/drive_solar.wav"),
	&"silk_coil_harmonic_cell": preload("res://assets/sounds/drive_silk.wav"),
}
const CAB: Dictionary[StringName, float] = {
	&"standard_utility_cab": 1.0, &"open_roll_cage_surveyor": 1.08,
	&"tunnel_armor_hull": 0.86, &"flatbed_cargo_frame": 0.93,
}
const MOTOR_DB: float = -17.0
## The motor's share of MOTOR_DB, and its pitch, at a crawl and at MOTOR_TOP_MPS.
const MOTOR_LOUD := Vector2(0.45, 1.0)
const MOTOR_PITCH := Vector2(0.75, 1.3)
const MOTOR_TOP_MPS: float = 7.5
const MOTOR_NEAR_M: float = 4.0
const MOTOR_FAR_M: float = 22.0
## Someone else's rover is this loud beside one's own.
const OTHERS_SHARE: float = 0.4

const RIVER: AudioStream = preload("res://assets/sounds/farm_river.wav")
const RIVER_DB: float = -22.0
## Meters from the shore. WestRiver knows the shore only this far out.
const RIVER_NEAR_M: float = 1.0
const RIVER_FAR_M: float = WestRiver.REACH_M
## What is left of it by the still lake.
const LAKE_SHARE: float = 0.3

const ROLL_DB: float = -24.0
## How fast a loop leaves and comes back when its stream changes, per second.
const SWAP_PER_S: float = 6.0

## How fast the motor's pitch moves, per second.
const PITCH_PER_S: float = 2.0

var rover: RoverController
## In a rover zone, whose map is not the farm's: no river, and the farm's digging is far away.
var below: bool = false
var _ground := GroundSounds.new()
var _roll := AudioStreamPlayer.new()
const WHEEL_PITCH := {FirstWheels.TRAIL: 1.02, FirstWheels.ATV: 0.85, FirstWheels.MOTORCYCLE: 0.95, FirstWheels.MINE_CART: 1.1, FirstWheels.BOARD: 1.4, FirstWheels.SCOOTER: 1.55, FirstWheels.ELECTRIC: 1.15}
const HUM_PITCH := {FirstWheels.TRAIL: 0.87, FirstWheels.ATV: 0.72, FirstWheels.MOTORCYCLE: 0.64}
var _wheels: AudioStreamPlayer
var _hum: AudioStreamPlayer
var _fetch_heard: Dictionary = {}
var _seated: Array = []
var _wheel_share: float
var _hum_share: float
var _wheel_fade: float
var _wheel_sample_s: float
var _wheel_candidate: StringName
var _wheel_surface: StringName
var _rolling: RoverController
## Whether a motor was heard on the last frame, even if its rover is gone by now.
var _moving: bool = false
var _check_s: float = 0.0
var _candidate: StringName
var _surface: StringName
var _fade: float = 0.0
var _effort: float = 1.0
var _last_y: float = 0.0
var _distance_share: float = 0.0
var _motor := AudioStreamPlayer.new()
var _river := AudioStreamPlayer.new()
var _motor_share: float = 0.0
## The power unit's sound, once the one playing has faded out.
var _next_motor: AudioStream = MOTOR
var _motor_fade: float = 1.0
var _river_share: float = 0.0
## The digging when last looked at, to tell a changed cell.
var _dug: Dictionary[Vector2i, int] = {}


func _init() -> void:
	_table = SOUNDS


## Add it beside the rover, whose viewport has the scene's camera.
static func build(for_rover: RoverController, in_a_zone: bool = false) -> FarmSounds:
	var sounds := FarmSounds.new()
	sounds.name = "FarmSounds"
	sounds.rover = for_rover
	sounds.below = in_a_zone
	return sounds


func _ready() -> void:
	_wheels = AudioStreamPlayer.new()
	if not below:
		_hum = AudioStreamPlayer.new()
	super()
	CoopSession.lost.connect(_hush)
	_add_loop(_roll, "Tyres", GroundSounds.ROLLS[&"dust"])
	_add_loop(_wheels, "Wheels", GroundSounds.ROLLS[&"dust"])
	if not below:
		_add_loop(_hum, "ScooterHum", MOTORS[&"twin_cell_battery_pack"])
	_add_loop(_motor, "Motor", MOTOR)
	_add_loop(_river, "River", RIVER)
	if not below:
		GameState.terrain_changed.connect(_on_terrain_changed)
		QuestSounds.listen(self, ZonePresence.FARM, _ear)
		DailySounds.listen(self, ZonePresence.FARM, _ear)
	rover.ore_mined.connect(ask.bind(&"drill").unbind(1))
	rover.boulder_hit.connect(ask.bind(&"drill").unbind(1))
	rover.soil_tilled.connect(ask.bind(&"till").unbind(1))
	for refused: Signal in [rover.till_rejected, rover.dig_rejected, rover.fill_rejected, rover.fuel_refused]:
		refused.connect(ask.bind(&"no").unbind(1))


## A shut airlock gets the refusal sound, as it does in the dome, not the phone's.
func _on_phone_message(text: String) -> void:
	ask(&"no" if text.begins_with(DomeSounds.AIRLOCK_REFUSED) else &"phone")


func _hush() -> void:
	_fetch_heard.clear()
	_seated.clear()
	super()
	_motor.stop()
	_roll.stop()
	_wheels.stop()
	_wheel_share = 0.0
	if not below:
		_hum.stop()
		_hum_share = 0.0
		_wheel_fade = 0.0
		_wheel_sample_s = 0.0
		_wheel_candidate = &""
		_wheel_surface = &""
	_river.stop()
	_motor_share = 0.0
	_motor_fade = 1.0
	_river_share = 0.0
	_rolling = null
	_moving = false
	_check_s = 0.0
	_surface = &""
	_fade = 0.0
	_dug = GameState.dug.duplicate()


func _on_terrain_changed() -> void:
	var ear: Vector3 = _ear()
	# Each cell once: those dug now, then those that were dug and are filled in.
	var heard: bool = false
	for cell: Vector2i in GameState.dug:
		heard = heard or _dug_by_ear(cell, ear)
	for cell: Vector2i in _dug:
		heard = heard or (not GameState.dug.has(cell) and _dug_by_ear(cell, ear))
	if heard:
		ask(&"dig")
	_dug = GameState.dug.duplicate()


## Whether `cell` changed since last looked at, near enough to the ear to hear.
func _dug_by_ear(cell: Vector2i, ear: Vector3) -> bool:
	if GameState.dug.get(cell, 0) == _dug.get(cell, 0):
		return false
	return ((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M).distance_to(Vector2(ear.x, ear.z)) <= DIG_NEAR_M


func _step_loops(delta: float) -> void:
	_step_motor(delta)
	var camera := get_viewport().get_camera_3d() as IsoCamera
	var walker := camera.target as Walker if camera != null else null
	var walking: bool = walker != null and not CoopWalkers.is_riding(GameState.local_player_id) and not CoopWalkers.rolling.has(GameState.local_player_id) and not CoopWalkers.driving.has(GameState.local_player_id)
	if _ground.landed(walker.model if walking else null, walking and (walker is TunnelWalker or walker.is_on_floor())):
		_boot(_ground.take(_under(walker.global_position)))
	var ear: Vector3 = _ear()
	if below:
		_step_mine_cart(ear, delta)
		return
	_step_wheels(ear, delta)
	_fetch_sounds(GolfCart.flat(ear))
	_river_share = move_toward(_river_share, river_loudness(Vector2(ear.x, ear.z)), FADE_PER_S * delta)
	_set_loop(_river, _river_share, RIVER_DB)


## Remember the last cue by throw so a fresh snapshot cannot repeat it.
func _fetch_sounds(ear: Vector2) -> void:
	for who: String in _fetch_heard.keys():
		if not GameState.fetch_runs.has(who):
			_fetch_heard.erase(who)
	for who: String in GameState.fetch_runs:
		var run: Dictionary = GameState.fetch_runs[who]
		var cue: int = 2 if run.caught != "" else int(run.age >= (PetFetch.toss(run) - 0.9) * 0.5)
		var mark: int = run.number * 3 + cue
		if mark <= _fetch_heard.get(who, 0):
			continue
		_fetch_heard[who] = mark
		if ear.distance_to(run.toy if cue == 1 else run.home) < 16:
			ask([&"fetch_throw", &"fetch_pick", &"fetch_catch"][cue])


## Follow the loudest moving board or scooter, fading through silence at a surface change.
## The hum follows the loudest one with a charged battery.
func _step_wheels(ear: Vector3, delta: float) -> void:
	var seated: Array = CoopWalkers.driving.keys()
	for who: String in CoopWalkers.riding:
		if GolfCart.owner_of(CoopWalkers.riding_rover(who)) != "":
			seated.append(who)
	for who: String in seated:
		if not who in _seated:
			ask(&"boop")
	_seated = seated
	if CoopWalkers.rolling.is_empty() and seated.is_empty() and _wheel_share == 0.0 and _hum_share == 0.0:
		return
	var best: String = ""
	var loudest: float = 0.0
	var powered: float = 0.0
	var hum_db: float = MOTOR_DB - 12.0
	for who: String in CoopWalkers.rolling.keys() + CoopWalkers.driving.keys():
		if not CoopWalkers.out.has(who):
			continue
		var pose: Array = CoopWalkers.out[who]
		var distance: float = CoopWalkers.spot(pose).distance_to(ear)
		var share: float = motor_loudness(absf(pose[4]), distance, who == GameState.local_player_id)
		if share > loudest:
			loudest = share
			best = who
		var cart: bool = CoopWalkers.driving.has(who)
		var kind: String = CoopWalkers.rolling.get(who, "")
		if (cart or FirstWheels.powered(kind) and GameState.ride_charge(who, kind) > 0.0) and share > powered:
			powered = share
			_hum.pitch_scale = 0.8 if cart else HUM_PITCH.get(kind, 1.0)
			hum_db = MOTOR_DB - 15.0 if not cart and kind in [FirstWheels.ATV, FirstWheels.MOTORCYCLE] else MOTOR_DB - 12.0
	_hum_share = move_toward(_hum_share, powered, FADE_PER_S * delta)
	_set_loop(_hum, _hum_share, hum_db)
	_wheel_sample_s -= delta
	if best != "":
		var pose: Array = CoopWalkers.out[best]
		_wheels.pitch_scale = WHEEL_PITCH.get(CoopWalkers.rolling.get(best), 0.9) + absf(pose[4]) * 0.035
		if _wheel_sample_s <= 0.0:
			_wheel_sample_s = 0.2
			var surface: StringName = _under(CoopWalkers.spot(pose))
			if _wheel_surface == &"":
				_wheels.stream = GroundSounds.ROLLS[surface]
				_wheel_surface = surface
			elif surface == _wheel_candidate:
				_wheel_surface = surface
			_wheel_candidate = surface
	_wheel_share = move_toward(_wheel_share, loudest, FADE_PER_S * delta)
	var swap: bool = _wheel_surface != &"" and _wheels.stream != GroundSounds.ROLLS[_wheel_surface]
	_wheel_fade = move_toward(_wheel_fade, 0.0 if swap else 1.0, SWAP_PER_S * delta)
	if swap and _wheel_fade == 0.0:
		_wheels.stream = GroundSounds.ROLLS[_wheel_surface]
	_set_loop(_wheels, _wheel_share * _wheel_fade, ROLL_DB - 9.0)
	if _wheel_share == 0.0:
		_wheel_surface = &""
		_wheel_sample_s = 0.0


## Below, only a mine cart rolls. The loop follows the loudest one.
func _step_mine_cart(ear: Vector3, delta: float) -> void:
	var loudest: float = 0.0
	var pose: Array = []
	for who: String in CoopWalkers.rolling:
		if not MineCart.riding(CoopWalkers, who) or not MineCart.here(CoopWalkers, who) or CoopWalkers.in_zone[who].depth != ZoneDepth.local_depth:
			continue
		var theirs: Array = CoopWalkers.pose_of(who)
		var share: float = motor_loudness(absf(theirs[4]), CoopWalkers.spot(theirs).distance_to(ear), who == GameState.local_player_id)
		if share > loudest:
			loudest = share
			pose = theirs
	if not pose.is_empty():
		if _wheel_share == 0.0:
			_wheels.stream = GroundSounds.ROLLS[_under(CoopWalkers.spot(pose))]
		_wheels.pitch_scale = WHEEL_PITCH[FirstWheels.MINE_CART] + absf(pose[4]) * 0.035
	_wheel_share = move_toward(_wheel_share, loudest, FADE_PER_S * delta)
	_set_loop(_wheels, _wheel_share, ROLL_DB - 9.0)


## One loop for every rover: it follows the loudest one.
func _step_motor(delta: float) -> void:
	var ear: Vector3 = _ear()
	var loudest: float = 0.0
	var best: RoverController
	var ride: String = CoopWalkers.riding_rover(GameState.local_player_id)
	for node: Node in get_tree().get_nodes_in_group(GameState.LIVE_ROVER_GROUP):
		var other := node as RoverController
		if other == null or not other.visible or other.is_stopped():
			continue
		var mine: bool = other == rover or ride == other.rover_id
		var share: float = motor_loudness(other.speed_mps(), other.global_position.distance_to(ear), mine)
		if share > loudest:
			loudest = share
			best = other
	if best != null and not _moving:
		ask(&"start")
	elif best == null and _moving and is_instance_valid(_rolling) and _rolling.is_stopped() and _rolling.visible:
		ask(&"stop")
	_check_s -= delta
	if best != null:
		_distance_share = loudest / motor_loudness(best.speed_mps(), 0.0, true)
		if _check_s <= 0.0:
			_check_s = 0.22
			_sample(best)
		var pitch: float = motor_pitch(best.speed_mps()) * _effort
		_motor.pitch_scale = move_toward(_motor.pitch_scale, pitch, PITCH_PER_S * delta)
		_roll.pitch_scale = motor_pitch(best.speed_mps())
	_rolling = best
	_moving = best != null
	_motor_share = move_toward(_motor_share, loudest, FADE_PER_S * delta)
	# Fade out then back in on the same player, as the tyres do below.
	var swapping: bool = _motor.stream != _next_motor
	_motor_fade = move_toward(_motor_fade, 0.0 if swapping else 1.0, SWAP_PER_S * delta)
	if swapping and (_motor_fade == 0.0 or not _motor.playing):
		_motor.stream = _next_motor
	_set_loop(_motor, _motor_share * _motor_fade, MOTOR_DB)
	# Fade out then back in on the same player, even with several drivers.
	var changing: bool = _surface != &"" and _roll.stream != GroundSounds.ROLLS[_surface]
	_fade = move_toward(_fade, 0.0 if changing else 1.0, SWAP_PER_S * delta)
	if changing and _fade == 0.0:
		_roll.stream = GroundSounds.ROLLS[_surface]
	_set_loop(_roll, _motor_share * _fade if _surface != &"" else 0.0, ROLL_DB)
	if _motor_share == 0.0:
		_surface = &""
		_check_s = 0.0


func _play(sound: StringName) -> void:
	var voice: AudioStreamPlayer = _voices[_voice]
	super(sound)
	if sound == &"start" or sound == &"stop":
		voice.volume_linear *= _distance_share
		voice.pitch_scale = _motor.pitch_scale


func _under(pos: Vector3) -> StringName:
	return GroundSounds.surface(pos, rover.soil_grid, ZoneDepth.local_zone if below else "")


func _sample(best: RoverController) -> void:
	var pos: Vector3 = best.global_position
	var kind: StringName = _under(pos)
	if _surface == &"":
		_roll.stream = GroundSounds.ROLLS[kind]
		_surface = kind
	elif kind == _candidate:  # Two readings on the new side of a border.
		_surface = kind
	_candidate = kind
	var parts: Dictionary = best.look_parts()
	# A part this build does not know, from a newer friend, gets the plain motor.
	_next_motor = MOTORS.get(parts.get(Loadout.POWER, &""), MOTOR)
	_effort = CAB.get(parts.get(Loadout.CHASSIS, &""), 1.0)
	if (best == _rolling and pos.y > _last_y + 0.06) or GameState.marmalade_state.get("drum_at") == best.rover_id:
		_effort *= 0.87
	_last_y = pos.y


## Where the player is: the walker or rover the camera follows.
func _ear() -> Vector3:
	return ear_of(self, rover)


## The same for any node beside the player's own rover, which stands in when nobody is followed.
static func ear_of(from: Node, own_rover: RoverController) -> Vector3:
	var camera: Camera3D = from.get_viewport().get_camera_3d() if from.is_inside_tree() else null
	var followed: Node3D = camera.get("target") as Node3D if camera != null else null
	if followed == null or not followed.is_inside_tree():
		followed = own_rover
	return followed.global_position if followed.is_inside_tree() else Vector3.ZERO


## 0 for a rover that stands still or is out of earshot, 1 for one's own at full speed.
static func motor_loudness(speed_mps: float, away_m: float, mine: bool) -> float:
	if speed_mps <= 0.0:
		return 0.0
	var going: float = lerpf(MOTOR_LOUD.x, MOTOR_LOUD.y, clampf(speed_mps / MOTOR_TOP_MPS, 0.0, 1.0))
	return going * _near(away_m, MOTOR_NEAR_M, MOTOR_FAR_M) * (1.0 if mine else OTHERS_SHARE)


static func motor_pitch(speed_mps: float) -> float:
	return lerpf(MOTOR_PITCH.x, MOTOR_PITCH.y, clampf(speed_mps / MOTOR_TOP_MPS, 0.0, 1.0))


## 1 at the water's edge, 0 where the river's land ends, and less by the lake.
static func river_loudness(at: Vector2) -> float:
	return _near(WestRiver.shore_m(at), RIVER_NEAR_M, RIVER_FAR_M) * lerpf(LAKE_SHARE, 1.0, WestRiver.current(at))


static func _near(away_m: float, near_m: float, far_m: float) -> float:
	return pow(clampf(inverse_lerp(far_m, near_m, away_m), 0.0, 1.0), 2.0)
