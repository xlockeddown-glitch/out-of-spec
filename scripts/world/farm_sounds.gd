class_name FarmSounds
extends Node
## The farm's sounds: this player's drill, till, dig and refusals, the phone, a new silk
## spool, their own calibrations, and two loops, the tractors' motor and the river. It only
## listens. Nothing is saved or sent, and every calibration sounds the same, pass or fail.
##
## The farm's camera hangs far above the ground, so distance is measured from whoever it
## follows. The WAVs come from tools/soundgen/build_farm_sounds.py.
## Every loudness, pitch, distance and time here is [PLACEHOLDER].

## A one-shot started, for the tests.
signal played(sound: StringName)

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
const PITCHES: Array[float] = [1.0, 0.94, 1.05, 0.97]
## One-shots that can sound at once.
const VOICES: int = 4
## Nothing but the loops sounds this long after the farm opens or loads.
const HUSH_S: float = 0.5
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

## How fast a loop's loudness (0 to 1) and the motor's pitch move, per second.
const FADE_PER_S: float = 3.0
const PITCH_PER_S: float = 2.0

var rover: RoverController
var _voices: Array[AudioStreamPlayer] = []
var _voice: int = 0
var _motor := AudioStreamPlayer.new()
var _river := AudioStreamPlayer.new()
var _motor_share: float = 0.0
var _river_share: float = 0.0
var _clock_s: float = 0.0
var _hush_s: float = HUSH_S
## Asked for since the last frame.
var _wanted: Dictionary[StringName, bool] = {}
var _next_s: Dictionary[StringName, float] = {}
var _times: Dictionary[StringName, int] = {}
## The spools and the digging when last looked at, to tell a gain and a changed cell.
var _spools: int = 0
var _dug: Dictionary[Vector2i, int] = {}


## Add it under the farm's World, whose viewport has the farm's camera.
static func build(for_rover: RoverController) -> FarmSounds:
	var sounds := FarmSounds.new()
	sounds.name = "FarmSounds"
	sounds.rover = for_rover
	return sounds


func _ready() -> void:
	for i: int in VOICES:
		_voices.append(AudioStreamPlayer.new())
		add_child(_voices[i])
	_motor.name = "Motor"
	_motor.stream = MOTOR
	add_child(_motor)
	_river.name = "River"
	_river.stream = RIVER
	add_child(_river)
	rover.ore_mined.connect(ask.bind(&"drill").unbind(1))
	rover.boulder_hit.connect(ask.bind(&"drill").unbind(1))
	rover.soil_tilled.connect(ask.bind(&"till").unbind(1))
	for refused: Signal in [rover.till_rejected, rover.dig_rejected, rover.fill_rejected, rover.fuel_refused]:
		refused.connect(ask.bind(&"no").unbind(1))
	GameState.phone_message.connect(ask.bind(&"phone").unbind(1))
	GameState.silk_changed.connect(_on_silk_changed)
	GameState.terrain_changed.connect(_on_terrain_changed)
	GameState.calibration_recorded.connect(_on_calibration_recorded)
	GameState.farm_loaded.connect(_hush)
	_hush()


## A load and a guest's first sync both end in farm_loaded, with the farm in place and its
## signals still to come: what is there now is not news.
func _hush() -> void:
	_hush_s = HUSH_S
	_wanted.clear()
	_spools = GameState.optical_silk_spools
	_dug = GameState.dug.duplicate()


## Plays a sound of SOUNDS on the next frame, unless it is hushed or played a moment ago.
func ask(sound: StringName) -> void:
	if _hush_s <= 0.0:
		_wanted[sound] = true


func _on_silk_changed(spools: int) -> void:
	if spools > _spools:
		ask(&"spool")
	_spools = spools


func _on_terrain_changed() -> void:
	var ear: Vector3 = _ear()
	for cells: Dictionary[Vector2i, int] in [GameState.dug, _dug]:
		for cell: Vector2i in cells:
			if GameState.dug.get(cell, 0) == _dug.get(cell, 0):
				continue
			if ((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M).distance_to(Vector2(ear.x, ear.z)) <= DIG_NEAR_M:
				ask(&"dig")
	_dug = GameState.dug.duplicate()


## Only this player's own work, not a robot's, a friend's or the lab manager's.
func _on_calibration_recorded(record: Dictionary) -> void:
	if record.get("performed_by", "") == GameState.local_player_id:
		ask(&"stamp")


func _process(delta: float) -> void:
	_hush_s -= minf(delta, 0.1)  # the long first frame of a load counts for little
	_clock_s += delta
	for sound: StringName in _wanted:
		if _clock_s >= _next_s.get(sound, 0.0):
			_play(sound)
	_wanted.clear()
	_step_motor(delta)
	var ear: Vector3 = _ear()
	_river_share = move_toward(_river_share, river_loudness(Vector2(ear.x, ear.z)), FADE_PER_S * delta)
	_set_loop(_river, _river_share, RIVER_DB)


func _play(sound: StringName) -> void:
	var row: Array = SOUNDS[sound]
	_next_s[sound] = _clock_s + row[2]
	var player: AudioStreamPlayer = _voices[_voice]
	_voice = (_voice + 1) % VOICES
	player.stream = row[0]
	player.volume_db = row[1]
	player.pitch_scale = PITCHES[_times.get(sound, 0) % PITCHES.size()] if row[3] else 1.0
	_times[sound] = _times.get(sound, 0) + 1
	player.play()
	played.emit(sound)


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


func _set_loop(player: AudioStreamPlayer, share: float, db: float) -> void:
	player.volume_linear = db_to_linear(db) * share
	if share > 0.0 and not player.playing:
		player.play()
	elif share <= 0.0 and player.playing:
		player.stop()


## Where the player is: the walker or rover the camera follows.
func _ear() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var followed: Node3D = camera.get("target") as Node3D if camera != null else null
	if followed == null or not followed.is_inside_tree():
		followed = rover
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
