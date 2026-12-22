class_name DomeSounds
extends SceneSounds
## The dome's sounds: the airlock, the Loom and the kitchen, a refused press, the phone, a
## new silk spool, this player's own calibrations, and two soft loops, the dome's air and the
## rain over the bench. A sulking spider, a drifted instrument and a wrong reading make no
## sound: nothing here tells more than the screen does.
##
## Everything is quieter than on the farm. The new WAVs come from
## tools/soundgen/build_dome_sounds.py. Every loudness and time here is [PLACEHOLDER].

## See SceneSounds._table.
const SOUNDS: Dictionary[StringName, Array] = {
	&"airlock": [preload("res://assets/sounds/dome_airlock.wav"), -13.0, 0.5, false],
	&"loom": [preload("res://assets/sounds/dome_loom.wav"), -16.0, 0.5, false],
	&"kitchen": [preload("res://assets/sounds/dome_kitchen.wav"), -16.0, 0.8, true],
	&"no": [preload("res://assets/sounds/farm_no.wav"), -13.0, 0.6, false],
	&"phone": [preload("res://assets/sounds/farm_phone.wav"), -17.0, 3.0, false],
	&"spool": [preload("res://assets/sounds/farm_spool.wav"), -15.0, 0.5, false],
	&"stamp": [preload("res://assets/sounds/farm_stamp.wav"), -7.0, 0.5, false],
}
const AIR: AudioStream = preload("res://assets/sounds/dome_air.wav")
const AIR_DB: float = -22.0
const RAIN: AudioStream = preload("res://assets/sounds/dome_rain.wav")
const RAIN_DB: float = -21.0
## How SceneSwitcher starts the phone line of an airlock that stays shut.
const AIRLOCK_REFUSED: String = "AIRLOCK: "
const DOOR: String = "AirlockSound"

var _dome: Node
var _air := AudioStreamPlayer.new()
var _rain := AudioStreamPlayer.new()
var _air_share: float = 0.0
var _rain_share: float = 0.0
## A scene swap was running when last looked at.
var _swapping: bool = false
## How often this player had cooked when last looked at.
var _cooked: int = 0


func _init() -> void:
	_table = SOUNDS


## Add it once the dome's Loom and bench are in place.
static func build(dome: Node) -> DomeSounds:
	var sounds := DomeSounds.new()
	sounds.name = "DomeSounds"
	sounds._dome = dome
	return sounds


func _ready() -> void:
	super()
	_add_loop(_air, "Air", AIR)
	_add_loop(_rain, "Rain", RAIN)
	(_dome.get_node("LoomConsole") as LoomConsole).clicked.connect(_on_loom_clicked)
	GameState.cooking_changed.connect(_on_cooking_changed)
	# Someone walked in: not news from the farm, so the hush does not hold it.
	_swapping = SceneSwitcher.is_busy()
	if _swapping:
		_start(_door(), &"airlock")


## The airlock's one player stays with SceneSwitcher: a swap takes the dome away long before
## the door has shut.
func _door() -> AudioStreamPlayer:
	var door := SceneSwitcher.get_node_or_null(DOOR) as AudioStreamPlayer
	if door == null:
		door = AudioStreamPlayer.new()
		door.name = DOOR
		SceneSwitcher.add_child(door)
	return door


func _hush() -> void:
	super()
	_cooked = _times_cooked()


func _process(delta: float) -> void:
	super(delta)
	# Every way out goes through a swap: the airlock, its key, the Loom's DRIVE.
	var swapping: bool = SceneSwitcher.is_busy()
	# A load's own swap is no one walking out: the hush after a load keeps the door shut.
	if swapping and not _swapping and _hush_s <= 0.0:
		_start(_door(), &"airlock")
	_swapping = swapping


func _on_phone_message(text: String) -> void:
	ask(&"no" if text.begins_with(AIRLOCK_REFUSED) else &"phone")


func _on_loom_clicked() -> void:
	ask(&"loom" if GameState.lab_gate_note(LoomUI.GATE) == "" else &"no")


func _on_cooking_changed() -> void:
	var cooked: int = _times_cooked()
	if cooked > _cooked:
		ask(&"kitchen")
	_cooked = cooked


## The dishes this player has cooked, not the ones in hand: one back from the shelf is not cooked.
func _times_cooked() -> int:
	var sum: int = 0
	for times: Variant in (GameState.recipes_known.get(GameState.local_player_id, {}) as Dictionary).values():
		sum += int(times)
	return sum


func _step_loops(delta: float) -> void:
	_air_share = move_toward(_air_share, 1.0, FADE_PER_S * delta)
	_set_loop(_air, _air_share, AIR_DB)
	var cloud := _dome.get_node_or_null("CalStation/BenchRain") as BenchRain
	_rain_share = move_toward(_rain_share, 1.0 if cloud != null and cloud.cause != "" else 0.0, FADE_PER_S * delta)
	_set_loop(_rain, _rain_share, RAIN_DB)
