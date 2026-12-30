class_name UmbraSounds
extends SceneSounds
## The Umbra Society's sounds. Only listens to state every player already has.
## The WAVs come from tools/soundgen/build_umbra_sounds.py. Levels are [PLACEHOLDER].

## One-shot or loop: the file and its dB.
const FILES: Dictionary[StringName, Array] = {
	&"poncho": ["umbra_poncho", -15.0], &"now_0": ["umbra_now", -16.0], &"now_1": ["umbra_now", -16.0],
	&"now_2": ["umbra_now", -16.0], &"now_3": ["umbra_now", -16.0], &"breath": ["quest_breath", -16.0],
	&"lamp": ["place_lever", -18.0], &"clap": ["umbra_clap", -15.0],
}
const LOOPS: Dictionary[StringName, Array] = {
	&"canvas": ["umbra_canvas", -27.0], &"tick": ["umbra_tick", -24.0],
	&"scratch": ["umbra_scratch", -27.0], &"hold": ["umbra_hold", -27.0],
}
## The words on screen at each sound's moment, as keys of data/umbra.json.
const HEARD: Dictionary[StringName, String] = {
	&"canvas": "society/board", &"poncho": "line_test/clocks",
	&"now_0": "line_test/marks", &"now_1": "line_test/marks", &"now_2": "line_test/marks", &"now_3": "line_test/marks",
	&"tick": "meter_pages/writing_now", &"scratch": "meter_pages/writing_now",
	&"breath": "dark/lines/8/Hester", &"hold": "dark/lines/8/Hester",
	&"lamp": "dark/lines/16/Desmond", &"clap": "dark/lines/29/Hester",
}

## Each loop's loudness to reach, 0 to 1.
var want: Dictionary[StringName, float] = {}
var _shares: Dictionary[StringName, float] = {}
var _loops: Dictionary[StringName, AudioStreamPlayer] = {}
var _camp: UmbraCamp
var _stone: UmbraStonePlace
var _ear: Callable
var _writing: Label3D


static func num(key: String) -> float:
	return UmbraCase.num("sounds/" + key)


static func at_camp(camp: UmbraCamp, ear: Callable) -> UmbraSounds:
	var sounds := UmbraSounds.new()
	sounds._camp = camp
	sounds._ear = ear
	sounds._label(ClaimPatch.ground(UmbraMeters.rack_at()))
	return sounds


static func at_stone(stone: UmbraStonePlace, shelf: Vector3, ear: Callable) -> UmbraSounds:
	var sounds := UmbraSounds.new()
	sounds._stone = stone
	sounds._ear = ear
	sounds._label(shelf)
	return sounds


## Null until the file is built, which plays nothing.
static func clip(file: String, looped: bool = false) -> AudioStream:
	var path := "res://assets/sounds/%s.wav" % file
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStreamWAV
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream


## 1 within `near` meters, 0 from `far`.
static func nearness(away: float, key: String) -> float:
	return clampf(inverse_lerp(num(key + "_far_m"), num(key + "_near_m"), away), 0.0, 1.0)


func _label(at: Vector3) -> void:
	_writing = TunnelLook.label(UmbraMeters.line("writing_now"), at + Vector3.UP * 2.2, LavaHubProps.CYAN)
	_writing.visible = false
	add_child(_writing)


func _listen() -> void:
	pass


func _ready() -> void:
	var pitches: Array = DataManager.get_value(UmbraCase.TABLE, "sounds/now_pitch", [])
	for sound: StringName in FILES:
		var row: Array = FILES[sound]
		_table[sound] = [clip(row[0]), row[1], 0.1, false]
		if String(sound).begins_with("now_"):
			_table[sound].append(float(pitches[String(sound).right(1).to_int()]))
	super()
	for sound: StringName in LOOPS:
		_loops[sound] = AudioStreamPlayer.new()
		_add_loop(_loops[sound], String(sound), clip(LOOPS[sound][0], true))
	CoopSession.lost.connect(_hush)


func _hush() -> void:
	super()
	want.clear()
	_shares.clear()
	for player: AudioStreamPlayer in _loops.values():
		player.stop()


func _step_loops(delta: float) -> void:
	if _camp != null:
		_step_camp()
	elif _stone != null:
		_step_meter(_stone.is_out(), _writing.position, "meter")
	for sound: StringName in _loops:
		_shares[sound] = move_toward(_shares.get(sound, 0.0), want.get(sound, 0.0), FADE_PER_S * delta)
		_set_loop(_loops[sound], _shares[sound], LOOPS[sound][1])


func _step_camp() -> void:
	var at: Vector3 = _ear.call()
	var away := INF
	for tent: Vector2 in UmbraCamp.TENT_AT:
		away = minf(away, Vector2(at.x, at.z).distance_to(UmbraCamp.CENTER + tent))
	want[&"canvas"] = nearness(away, "canvas") if _camp.is_open() else 0.0
	var racked := false
	for post: int in UmbraSky.POSTS:
		if int(GameState.umbra_state["out"]) & (1 << post) != 0 and UmbraMeters.place_of(GameState.umbra_state, post).is_finite():
			racked = true
	_step_meter(racked and _camp.is_open(), _writing.position, "meter")


func _step_meter(out: bool, at: Vector3, key: String) -> void:
	var ear: Vector3 = _ear.call()
	var share := 0.0
	if out and UmbraMeters.writing(GameState.umbra_state, GameClock.elapsed_days):
		share = nearness(Vector2(ear.x, ear.z).distance_to(Vector2(at.x, at.z)), key)
	want[&"tick"] = share
	want[&"scratch"] = share
	_writing.visible = share > 0.0
