class_name FarmSounds
extends SceneSounds
## The farm's sounds: this player's drill, till, dig and refusals, the phone, a new silk
## spool, their own calibrations, and two loops, the tractors' motor and the river. The
## rover zones use it too, without the river and the farm's digging. SceneSounds has what
## the dome shares.
##
## The farm's camera hangs far above the ground, so distance is measured from whoever it
## follows. The WAVs come from tools/soundgen/build_farm_sounds.py.
## Every loudness, pitch, distance and time here is [PLACEHOLDER].

## The stream, its loudness in dB, the shortest time between two in seconds, and whether
## repeats change pitch a little.
const SOUNDS: Dictionary[StringName, Array] = {
	&"drill": [preload("res://assets/sounds/farm_drill.wav"), -7.0, 0.25, true],
	&"till": [preload("res://assets/sounds/farm_till.wav"), -10.0, 0.15, true],
	&"dig": [preload("res://assets/sounds/farm_dig.wav"), -9.0, 0.2, true],
	&"no": [preload("res://assets/sounds/farm_no.wav"), -10.0, 0.6, false],
	&"phone": [preload("res://assets/sounds/farm_phone.wav"), -13.0, 3.0, false],
	&"spool": [preload("res://assets/sounds/farm_spool.wav"), -12.0, 0.5, false],
	&"stamp": [preload("res://assets/sounds/farm_stamp.wav"), -4.0, 0.5, false],
}
## A cell dug or filled within this of the player is heard.
const DIG_NEAR_M: float = 5.0

const MOTOR: AudioStream = preload("res://assets/sounds/farm_motor.wav")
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
const RIVER_DB: float = -18.0
## Meters from the shore. WestRiver knows the shore only this far out.
const RIVER_NEAR_M: float = 1.0
const RIVER_FAR_M: float = WestRiver.REACH_M
## What is left of it by the still lake.
const LAKE_SHARE: float = 0.3

## How fast the motor's pitch moves, per second.
const PITCH_PER_S: float = 2.0

var rover: RoverController
## In a rover zone, whose map is not the farm's: no river, and the farm's digging is far away.
var below: bool = false
var _motor := AudioStreamPlayer.new()
var _river := AudioStreamPlayer.new()
var _motor_share: float = 0.0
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
	super()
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
	super()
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
	if below:
		return
	var ear: Vector3 = _ear()
	_river_share = move_toward(_river_share, river_loudness(Vector2(ear.x, ear.z)), FADE_PER_S * delta)
	_set_loop(_river, _river_share, RIVER_DB)


## One loop for every rover: it follows the loudest one.
func _step_motor(delta: float) -> void:
	var ear: Vector3 = _ear()
	var loudest: float = 0.0
	var speed: float = 0.0
	for node: Node in get_tree().get_nodes_in_group(GameState.LIVE_ROVER_GROUP):
		var other := node as RoverController
		if other == null or not other.visible or other.is_stopped():
			continue
		var mine: bool = other == rover or CoopWalkers.riding_rover(GameState.local_player_id) == other.rover_id
		var share: float = motor_loudness(other.speed_mps(), other.global_position.distance_to(ear), mine)
		if share > loudest:
			loudest = share
			speed = other.speed_mps()
	_motor_share = move_toward(_motor_share, loudest, FADE_PER_S * delta)
	if loudest > 0.0:
		_motor.pitch_scale = move_toward(_motor.pitch_scale, motor_pitch(speed), PITCH_PER_S * delta)
	_set_loop(_motor, _motor_share, MOTOR_DB)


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
