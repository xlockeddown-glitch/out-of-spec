class_name QuietHouseSounds
extends Node
## What the Quiet House sounds like (slice 423): its music, until the farm chooses one shelter;
## after that only the fan, which has the music's power. On the night of the storm the wind goes
## over the roof, a long way up. The WAVs come from tools/soundgen/build_house_sounds.py. Every
## loudness here is [PLACEHOLDER].

const LOOPS: Dictionary[String, AudioStream] = {
	"Music": preload("res://assets/sounds/house_music.wav"),
	"Fan": preload("res://assets/sounds/house_fan.wav"),
	"Storm": preload("res://assets/sounds/house_storm.wav"),
}
const DB: Dictionary[String, float] = { "Music": -24.0, "Fan": -25.0, "Storm": -22.0 }
const FADE_PER_S: float = 0.5

var _players: Dictionary[String, AudioStreamPlayer] = {}
var _shares: Dictionary[String, float] = {}


## The loops that play in this state.
static func playing(state: Dictionary) -> Array[String]:
	var loops: Array[String] = ["Fan" if BedsCase.is_plain(state) else "Music"]
	if BedsCase.is_night(state):
		loops.append("Storm")
	return loops


func _ready() -> void:
	name = "QuietHouseSounds"
	for loop: String in LOOPS:
		var player := AudioStreamPlayer.new()
		player.name = loop
		player.stream = LOOPS[loop]
		add_child(player)
		_players[loop] = player
		_shares[loop] = 0.0


func _process(delta: float) -> void:
	var wanted: Array[String] = playing(GameState.quiet_state)
	for loop: String in _players:
		_shares[loop] = move_toward(_shares[loop], 1.0 if loop in wanted else 0.0, FADE_PER_S * delta)
		var player: AudioStreamPlayer = _players[loop]
		player.volume_linear = db_to_linear(DB[loop]) * _shares[loop]
		if _shares[loop] > 0.0 and not player.playing:
			player.play()
		elif _shares[loop] <= 0.0 and player.playing:
			player.stop()
