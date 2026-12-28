class_name SceneSounds
extends Node
## What the farm's and the dome's sounds share: a small pool of voices, the shortest time
## between two of a kind, the hush after a load, loops that fade, and the three sounds heard
## in both: the phone, a new silk spool and this player's own calibrations. It only listens:
## nothing is saved or sent, and every calibration sounds the same, pass or fail.
## Every loudness, pitch and time here is [PLACEHOLDER].

## A one-shot started, for the tests.
signal played(sound: StringName)

const PITCHES: Array[float] = [1.0, 0.94, 1.05, 0.97]
## One-shots that can sound at once.
const VOICES: int = 4
## Nothing but the loops sounds this long after the scene opens or a farm loads.
const HUSH_S: float = 0.5
## How fast a loop's loudness (0 to 1) moves, per second.
const FADE_PER_S: float = 3.0

## Every boot on the ground, wherever it walks.
const STEP_DB: float = -31.0

## The scene's one-shots: the stream, its loudness in dB, the shortest time between two in
## seconds, and whether repeats change pitch a little. A fifth value gives a fixed pitch.
var _table: Dictionary[StringName, Array] = {}
var _voices: Array[AudioStreamPlayer] = []
var _voice: int = 0
## Boots have a voice of their own, made on the first step, so that they never cut off a one-shot.
var _boots_voice: AudioStreamPlayer
var _clock_s: float = 0.0
var _hush_s: float = HUSH_S
## Asked for since the last frame.
var _wanted: Dictionary[StringName, bool] = {}
var _next_s: Dictionary[StringName, float] = {}
var _times: Dictionary[StringName, int] = {}
## The spools when last looked at, to tell a gain.
var _spools: int = 0


func _ready() -> void:
	for i: int in VOICES:
		_voices.append(AudioStreamPlayer.new())
		add_child(_voices[i])
	_listen()
	GameState.farm_loaded.connect(_hush)
	_hush()


## What a scene's sounds hear; EverydaySounds hears other things.
func _listen() -> void:
	GameState.phone_message.connect(_on_phone_message)
	GameState.silk_changed.connect(_on_silk_changed)
	GameState.calibration_recorded.connect(_on_calibration_recorded)


## A load and a guest's first sync both end in farm_loaded, with the farm in place and its
## signals still to come: what is there now is not news. A scene that watches more notes it here.
func _hush() -> void:
	_hush_s = HUSH_S
	_wanted.clear()
	_spools = GameState.optical_silk_spools


## Plays a sound of the table on the next frame, unless it is hushed or played a moment ago.
func ask(sound: StringName) -> void:
	if _hush_s <= 0.0:
		_wanted[sound] = true


func _on_phone_message(_text: String) -> void:
	if _text.begins_with("NEW THINGS:"):
		return
	ask(&"phone")


func _on_silk_changed(spools: int) -> void:
	if spools > _spools:
		ask(&"spool")
	_spools = spools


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
	_step_loops(delta)


## A scene's loops, every frame.
func _step_loops(_delta: float) -> void:
	pass


func _play(sound: StringName) -> void:
	var player: AudioStreamPlayer = _voices[_voice]
	_voice = (_voice + 1) % VOICES
	_start(player, sound)


func _start(player: AudioStreamPlayer, sound: StringName) -> void:
	var row: Array = _table[sound]
	_next_s[sound] = _clock_s + row[2]
	player.stream = row[0]
	player.volume_db = row[1]
	var pitch: float = row[4] if row.size() > 4 else 1.0
	player.pitch_scale = PITCHES[_times.get(sound, 0) % PITCHES.size()] if row[3] else pitch
	_times[sound] = _times.get(sound, 0) + 1
	player.play()
	played.emit(sound)


## Each contact has its own take.
func _boot(stream: AudioStream) -> void:
	if _hush_s > 0.0:
		return
	if _boots_voice == null:
		_boots_voice = AudioStreamPlayer.new()
		_boots_voice.name = "Boots"
		_boots_voice.volume_db = STEP_DB
		add_child(_boots_voice)
	_boots_voice.stream = stream
	_boots_voice.play()
	played.emit(&"step")


func _add_loop(player: AudioStreamPlayer, called: String, stream: AudioStream) -> void:
	player.name = called
	player.stream = stream
	add_child(player)


func _set_loop(player: AudioStreamPlayer, share: float, db: float) -> void:
	player.volume_linear = db_to_linear(db) * share
	if share > 0.0 and not player.playing:
		player.play()
	elif share <= 0.0 and player.playing:
		player.stop()
