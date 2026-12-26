class_name PuckerSounds
extends SceneSounds
## Pucker Lake heard healing: at first the wind and the far hum of the old works, then one new
## sound after another as the stages go by, until water laps and people laugh. The farm builds
## it beside FarmSounds, which has the phone, the spool and the stamp.
##
## It works everything out from the lake's state and this player's own ear, so a guest hears
## the lake from where they stand, and nothing is sent or saved.
## The WAVs come from tools/soundgen/build_pucker_sounds.py; nobody has judged them by ear yet.
## Every loudness, distance and time here is a [PLACEHOLDER].

## The last stage, with the lake healed.
const HEALED: int = 7
## The hum is heard farthest of all the loops. Beyond this from all of the lake there is none.
const FARTHEST_M: float = 34.0

## Each loop: the stream, its first and last stage, the meters from its spot where it is full
## and where it ends, and its loudness in dB. _away_m has the spots.
const LOOPS: Dictionary[StringName, Array] = {
	&"wind": [preload("res://assets/sounds/place_wind.wav"), 0, 7, 2.0, 14.0, -27.0],
	&"hum": [preload("res://assets/sounds/place_hum.wav"), 0, 5, 3.0, FARTHEST_M, -26.0],  # the quest shuts the fan off
	&"radio": [preload("res://assets/sounds/pucker_radio.wav"), 1, 7, 2.0, 12.0, -25.0],
	&"drum": [preload("res://assets/sounds/pucker_drum.wav"), 3, 7, 2.0, 13.0, -23.0],
	&"reeds": [preload("res://assets/sounds/pucker_reeds.wav"), 4, 7, 1.0, 9.0, -27.0],
	&"trickle": [preload("res://assets/sounds/pucker_trickle.wav"), 6, 7, 1.0, 11.0, -24.0],
	&"lap": [preload("res://assets/sounds/pucker_lap.wav"), 7, 7, 1.0, 12.0, -22.0],
}
## From this stage on, this much is left of the wind.
const CALM_FROM: int = 5
const CALM_SHARE: float = 0.5

## See SceneSounds._table.
const SOUNDS: Dictionary[StringName, Array] = {
	&"laugh": [preload("res://assets/sounds/pucker_laugh.wav"), -24.0, 5.0, true],
	&"whistle": [preload("res://assets/sounds/pucker_whistle.wav"), -22.0, 5.0, false],
}
## The one-shots have no distance of their own, so they need the ear this near: to the shore
## for the laughter, to the lake's center for the whistle.
const LAUGH_NEAR_M: float = 16.0
const WHISTLE_NEAR_M: float = 40.0
## The shortest and the longest time between two laughs, s.
const LAUGH_EVERY_S := Vector2(25.0, 60.0)

var rover: RoverController
var _players: Dictionary[StringName, AudioStreamPlayer] = {}
var _shares: Dictionary[StringName, float] = {}
## Whether any loop was above 0 on the last frame.
var _sounding: bool = false
## The lake's stage when last looked at, to tell the moment it heals.
var _stage: int = 0
## Whether the drum stands there. It does from one mark before its loop's first stage.
var _drum: bool = false
## PuckerCase.fan_on, for the hum.
var _fan_on: bool = true
var _laugh_in_s: float = LAUGH_EVERY_S.y
## Its own, so that the game's random numbers do not depend on who stands by the lake.
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_table = SOUNDS


## Add it beside the rover, whose viewport has the scene's camera.
static func build(for_rover: RoverController) -> PuckerSounds:
	var sounds := PuckerSounds.new()
	sounds.name = "PuckerSounds"
	sounds.rover = for_rover
	return sounds


func _ready() -> void:
	super()
	for sound: StringName in LOOPS:
		_players[sound] = AudioStreamPlayer.new()
		_shares[sound] = 0.0
		_add_loop(_players[sound], String(sound).capitalize(), LOOPS[sound][0])


## Without super(): FarmSounds plays the phone, the spool and the stamp already.
func _listen() -> void:
	GameState.pucker_changed.connect(_on_pucker_changed)


func _hush() -> void:
	super()
	_look_at_lake()
	_refresh_motor(true)
	_wait_to_laugh()


func _on_pucker_changed() -> void:
	var before: int = _stage
	_look_at_lake()
	_refresh_motor(_stage == before)
	if before < HEALED and _stage >= HEALED and _ear().distance_to(PuckerLake.CENTER) <= WHISTLE_NEAR_M:
		ask(&"whistle")


func _look_at_lake() -> void:
	_stage = PuckerCase.stage(GameState.pucker_state)
	_drum = "drum" in PuckerCase.features(GameState.pucker_state)


## Keep the usual crossfade between stages. A switch or a load cuts the motor immediately.
func _refresh_motor(immediate: bool) -> void:
	_fan_on = PuckerCase.fan_on(GameState.pucker_state)
	if immediate and not _fan_on and _shares.get(&"hum", 0.0) > 0.0:
		_shares[&"hum"] = 0.0
		_set_loop(_players[&"hum"], 0.0, LOOPS[&"hum"][5])


func is_sounding() -> bool:
	return _sounding


func _step_loops(delta: float) -> void:
	var at: Vector2 = _ear()
	# Every spot lies inside BOUNDS, and so does every point that has a shore.
	if not _sounding and not PuckerLake.BOUNDS.grow(FARTHEST_M).has_point(at):
		return
	_sounding = false
	for sound: StringName in LOOPS:
		var stage: int = maxi(_stage, LOOPS[sound][1]) if sound == &"drum" and _drum else _stage
		var now: float = move_toward(_shares[sound], share(sound, stage, at, _fan_on), FADE_PER_S * delta)
		_shares[sound] = now
		_sounding = _sounding or now > 0.0
		_set_loop(_players[sound], now, LOOPS[sound][5])
	if _stage >= HEALED and _shore_m(at) <= LAUGH_NEAR_M:
		_laugh_in_s -= delta
		if _laugh_in_s <= 0.0:
			ask(&"laugh")
			_wait_to_laugh()


func _wait_to_laugh() -> void:
	_laugh_in_s = _rng.randf_range(LAUGH_EVERY_S.x, LAUGH_EVERY_S.y)


## Where the player is, on the map.
func _ear() -> Vector2:
	var ear: Vector3 = FarmSounds.ear_of(self, rover)
	return Vector2(ear.x, ear.z)


## How much of its loudness a loop has at this stage, heard from `at`: 0 to 1.
## `fan` is PuckerCase.fan_on: the hum is Fan 9's.
static func share(sound: StringName, stage: int, at: Vector2, fan: bool = true) -> float:
	if not LOOPS.has(sound) or (sound == &"hum" and not fan):
		return 0.0
	var row: Array = LOOPS[sound]
	if stage < row[1] or stage > row[2]:
		return 0.0
	var calm: float = CALM_SHARE if sound == &"wind" and stage >= CALM_FROM else 1.0
	return FarmSounds._near(_away_m(sound, at), row[3], row[4]) * calm


## Meters from `at` to where a loop comes from.
static func _away_m(sound: StringName, at: Vector2) -> float:
	match sound:
		&"hum":
			return at.distance_to(PuckerLook.HEADWALL_AT)
		&"radio":
			return at.distance_to(PuckerLook.HUT_AT)
		&"drum":
			return at.distance_to(PuckerLook.DRUM_AT)
		&"trickle":
			return _mouth_m(at)
	return _shore_m(at)


## 0 in the water, and INF away from the bowl, which is out of earshot of everything.
static func _shore_m(at: Vector2) -> float:
	return maxf(0.0, PuckerLake.shore_m(at))


## Meters to the nearest groove's mouth, where it meets the water.
static func _mouth_m(at: Vector2) -> float:
	var nearest: float = INF
	for line: Array in PuckerLake.GROOVES:
		if not line.is_empty() and line[0] is Vector2:
			nearest = minf(nearest, at.distance_to(line[0]))
	return nearest
