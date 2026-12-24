class_name BurrowSounds
extends SceneSounds
## Burrow End heard: warm, still air, a small stove that ticks when one stands near it, a trowel
## when a bed or a lead changes, and many tiny feet while the young walk out. PlaceSounds builds
## it there and keeps the footsteps.
##
## It works everything out from the farm's burrow_end_state, the clock and this player's own
## walker, so a guest hears it too, and nothing is sent or saved. Nothing here gives an answer
## away: right or wrong, every bed and every lead sounds the same, and nothing answers the glass.
## The WAVs come from tools/soundgen/build_burrow_sounds.py; nobody has judged them by ear yet.
## Every loudness, distance and time here is a [PLACEHOLDER].

## Each loop: the stream, its loudness in dB, and the meters from the stove where it is full and
## where it ends. The room is the same everywhere in it.
const LOOPS: Dictionary[StringName, Array] = {
	&"room": [preload("res://assets/sounds/burrow_room.wav"), -28.0, 0.0, INF],
	&"stove": [preload("res://assets/sounds/burrow_stove.wav"), -30.0, 1.5, 8.0],
}
## See SceneSounds._table.
const SOUNDS: Dictionary[StringName, Array] = {
	&"trowel": [preload("res://assets/sounds/burrow_trowel.wav"), -25.0, 0.4, true],
	&"chair": [preload("res://assets/sounds/burrow_chair.wav"), -28.0, 0.0, false],
	&"feet": [preload("res://assets/sounds/burrow_feet.wav"), -34.0, 4.0, true],
}

var _scene: WalkAreaScene
var _players: Dictionary[StringName, AudioStreamPlayer] = {}
var _shares: Dictionary[StringName, float] = {}
## The beds and the leads when last looked at, to tell a change.
var _soil: Array = []


func _init() -> void:
	_table = SOUNDS


static func build(scene: WalkAreaScene) -> BurrowSounds:
	var sounds := BurrowSounds.new()
	sounds.name = "BurrowSounds"
	sounds._scene = scene
	return sounds


func _ready() -> void:
	super()
	for sound: StringName in LOOPS:
		_players[sound] = AudioStreamPlayer.new()
		_shares[sound] = 0.0
		_add_loop(_players[sound], String(sound).capitalize(), LOOPS[sound][0])


## Without super(): what else sounds here, like the phone, has its sound elsewhere already.
func _listen() -> void:
	GameState.burrow_end_changed.connect(_on_burrow_end_changed)


func _hush() -> void:
	super()
	_soil = _soil_now()


## Anybody's bed or lead. What changed is never judged.
func _on_burrow_end_changed() -> void:
	var now: Array = _soil_now()
	if now != _soil:
		ask(&"trowel")
	_soil = now


static func _soil_now() -> Array:
	return [GameState.burrow_end_state["bays"], GameState.burrow_end_state["probes"]].duplicate(true)


func _step_loops(delta: float) -> void:
	var away: float = _stove_m()
	for sound: StringName in LOOPS:
		_shares[sound] = move_toward(_shares[sound], share(sound, away), FADE_PER_S * delta)
		_set_loop(_players[sound], _shares[sound], LOOPS[sound][1])
	if walking():
		ask(&"feet")  # the table's gap keeps it now and then


## Meters along the floor from this player's own walker to the stove.
func _stove_m() -> float:
	var stove: Vector3 = _scene.area.cell_to_world(BurrowEnd.CELLS["stove"]) + Vector3(0.0, 0.0, 2.0)  # where BurrowEndRoom stands it
	var at: Vector3 = _scene.walker.global_position
	return Vector2(at.x, at.z).distance_to(Vector2(stove.x, stove.z))


## How much of its loudness a loop has this far from the stove: 0 to 1.
static func share(sound: StringName, away_m: float) -> float:
	return 1.0 if sound == &"room" else FarmSounds._near(away_m, LOOPS[sound][2], LOOPS[sound][3])


## True while any group is out on its walk, as BurrowEndRoom._walking tells it for each kind.
static func walking() -> bool:
	for home: Dictionary in GameState.burrow_end_state["homes"].values():
		var gone: float = BurrowHomes.progress(home)
		if gone >= 0.0 and gone < 1.0:
			return true
	return false
