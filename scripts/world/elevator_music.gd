class_name ElevatorMusic
extends Node
## Hugo's trio in the car at dusk (slice 538b): the Quiet House's music, quieter, on the bus it uses
## there. Only the car's room has this node, so it stops with the room. The WAV loops by itself.

const LOOP: AudioStream = preload("res://assets/sounds/house_music.wav")
## [PLACEHOLDER] The Quiet House plays it at -24.
const DB: float = -28.0
const FADE_PER_S: float = 2.0
## Out of the bell's way at once.
const HUSH_PER_S: float = 8.0

## The bell is ringing: the room sets this.
var hushed: bool = false
var player := AudioStreamPlayer.new()
var _share: float = 0.0


func _ready() -> void:
	name = "ElevatorMusic"
	player.name = "Music"
	player.stream = LOOP
	add_child(player)


func _process(delta: float) -> void:
	var due: bool = ElevatorLasts.music(GameState.elevator_state, GameClock.get_hour())
	_share = move_toward(_share, 1.0 if due and not hushed else 0.0, (HUSH_PER_S if hushed else FADE_PER_S) * delta)
	player.volume_linear = db_to_linear(DB) * _share
	if _share > 0.0:
		player.stream_paused = false
		if not player.playing:
			player.play()
	elif not due:
		player.stream_paused = false
		if player.playing:
			player.stop()
	elif player.playing:
		# Behind the bell it keeps its place in the tune.
		player.stream_paused = true
