class_name FarmShovel
extends Node
## One local swing. Only the contact frame asks the host to change the ground.
signal digging
signal refused(why: String)

const BITE := 0.32
const TIP := 0.51
const DURATION := 0.92
## The shovel in the hands is told again this often: the host drops it while it still thinks
## this player is indoors or has full hands, as when the first step comes after it.
const TELL_AGAIN_S := 2.0
var bar: FarmToolbar
var pose: Dictionary = {}:
	set(next):
		if next.get("phase", "") != pose.get("phase", ""):
			_tell(next)
		pose = next
var _origin: Vector2
var _waiting := false
var _load := 0
var _told_s := 0.0
## The key held through a swing: the next one waits for the host's answer to this one.
var _again: StringName
var _sound := AudioStreamPlayer.new()
static var _thud: AudioStreamWAV


func _tell(play: Dictionary) -> void:
	_told_s = 0.0
	var cell: Vector2i = play.get("cell", Vector2i.ZERO)
	var id := "%d,%d" % [cell.x, cell.y]
	CoopWalkers.mining_pose(GameState.local_player_id, "shovel", id if valid_cell(id) else "0,0", play.get("phase", ""))


static func valid_cell(id: String) -> bool:
	if id.length() > 7 or id.count(",") != 1:
		return false
	var cell := Vector2i(id.get_slice(",", 0).to_int(), id.get_slice(",", 1).to_int())
	@warning_ignore("integer_division")
	var limit := Vector2i.ONE * Terrain.HALF_M / Terrain.CELL_M
	return id == "%d,%d" % [cell.x, cell.y] and Rect2i(-limit, limit * 2).has_point(cell)


func _exit_tree() -> void:
	pose = {}


static func aim(at: Vector2, yaw: float) -> Vector2i:
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var feet := Terrain.cell_at(at)
	var target := Terrain.cell_at(at + ahead * 1.6)
	if target != feet:
		return target
	# Still inside the same square. Follow the ray to its first edge.
	var corner := Vector2(feet * Terrain.CELL_M)
	var edge := corner + ahead.sign().maxf(0.0) * Terrain.CELL_M
	var gap := (edge - at).abs()
	if is_zero_approx(ahead.y) or (not is_zero_approx(ahead.x) and gap.x * absf(ahead.y) < gap.y * absf(ahead.x)):
		return feet + Vector2i(int(signf(ahead.x)), 0)
	return feet + Vector2i(0, int(signf(ahead.y)))


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = -1
	_sound.volume_db = -9.0
	add_child(_sound)
	GameState.farm_loaded.connect(_reset)


func _reset() -> void:
	_load += 1
	_waiting = false
	_again = &""
	pose = {}


## A soft crunch into soil: a low knock under a short rustle.
static func thud() -> AudioStreamWAV:
	if _thud == null:
		_thud = AudioStreamWAV.new()
		_thud.format = AudioStreamWAV.FORMAT_16_BITS
		_thud.mix_rate = 16000
		var noise := RandomNumberGenerator.new()
		noise.seed = 834
		var data := PackedByteArray()
		data.resize(7040)
		var grit := 0.0
		for i: int in 3520:
			var s := i / 16000.0
			grit = lerpf(grit, noise.randf_range(-1.0, 1.0), 0.32)
			var value := minf(s * 400.0, 1.0) * (0.55 * sin(TAU * 92.0 * s) * exp(-s * 26.0) + grit * exp(-s * 19.0))
			data.encode_s16(2 * i, int(value * 15000.0))
		_thud.data = data
	return _thud


func _ready_to_use() -> bool:
	return bar.tools != null and bar.tools.picked() == FarmTools.Tool.SHOVEL and bar.free_to_use() \
		and not SceneSwitcher.swap_pending() and not CoopWalkers.asking and CoopWalkers.shovel_problem(GameState.local_player_id) == ""


func press(fill: bool) -> void:
	if _waiting or pose.get("phase", "") in ["dig", "fill"] or not _ready_to_use():
		return
	var walk: Array = CoopWalkers.out[GameState.local_player_id]
	_origin = Vector2(walk[0], walk[2])
	var cell := aim(_origin, walk[3])
	var why := GameState.fill_problem(cell) if fill else GameState.dig_problem(cell)
	if why != "":
		refused.emit(why)
		return
	pose = {"cell": cell, "phase": "fill" if fill else "dig", "age": 0.0}


func _process(delta: float) -> void:
	if not _ready_to_use():
		_again = &""
		if not pose.is_empty():
			pose = {}
		return
	var walk: Array = CoopWalkers.out[GameState.local_player_id]
	var at := Vector2(walk[0], walk[2])
	if pose.get("phase", "hold") != "hold" and at.distance_to(_origin) < 0.09:
		var fill: bool = pose.phase == "fill"
		var contact := TIP if fill else BITE
		var before: float = pose.age
		pose.age += delta
		if before < contact and pose.age >= contact:
			_send(pose.cell, fill)
		if before + delta < DURATION:
			return
		pose = {}
		_again = &"rover_fill" if fill else &"rover_dig"
	if _again != &"" and not _waiting:
		var held: bool = Pads.is_action_down(_again) and at.distance_to(_origin) < 0.09
		var fill: bool = _again == &"rover_fill"
		_again = &""
		if held:
			press(fill)
			if pose.get("phase", "") in ["dig", "fill"]:
				return
	if pose.get("phase", "") == "hold":
		pose.cell = aim(at, walk[3])
		_told_s += delta
		if _told_s >= TELL_AGAIN_S:
			_tell(pose)
	else:
		pose = {"cell": aim(at, walk[3]), "phase": "hold", "age": 0.0}


func _send(at: Vector2i, fill: bool) -> void:
	_waiting = true
	_sound.stream = thud()
	_sound.pitch_scale = 0.84 if fill else 1.0
	_sound.play()
	var started := _load
	if not fill:
		digging.emit()
	var why: String = await FarmCommands.request(&"fill" if fill else &"dig", [Vector3i(at.x, 0, at.y)])
	if started == _load and is_inside_tree():
		_waiting = false
		if why != "":
			_again = &""  # a held key must not repeat what failed or may have worked
			pose = {}
			refused.emit(why)
