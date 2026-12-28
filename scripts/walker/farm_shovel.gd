class_name FarmShovel
extends Node
## One local swing. Only the contact frame asks the host to change the ground.
signal digging
signal refused(why: String)

const BITE := 0.32
const TIP := 0.51
const DURATION := 0.92
var bar: FarmToolbar
var pose: Dictionary = {}:
	set(next):
		if next.get("phase", "") != pose.get("phase", ""):
			var cell: Vector2i = next.get("cell", Vector2i.ZERO)
			var id := "%d,%d" % [cell.x, cell.y]
			CoopWalkers.mining_pose(GameState.local_player_id, "shovel", id if valid_cell(id) else "0,0", next.get("phase", ""))
		pose = next
var _origin: Vector2
var _waiting := false
var _load := 0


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
	GameState.farm_loaded.connect(_reset)


func _reset() -> void:
	_load += 1
	_waiting = false
	pose = {}


func _ready_to_use() -> bool:
	return bar.tools != null and bar.tools.picked() == FarmTools.Tool.SHOVEL and bar.free_to_use() \
		and not CoopWalkers.asking and CoopWalkers.shovel_problem(GameState.local_player_id) == ""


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
		if Pads.is_action_down(&"rover_fill" if fill else &"rover_dig"):
			press(fill)
			return
	if pose.get("phase", "") == "hold":
		pose.cell = aim(at, walk[3])
	else:
		pose = {"cell": aim(at, walk[3]), "phase": "hold", "age": 0.0}


func _send(at: Vector2i, fill: bool) -> void:
	_waiting = true
	var started := _load
	if not fill:
		digging.emit()
	var why: String = await FarmCommands.request(&"fill" if fill else &"dig", [Vector3i(at.x, 0, at.y)])
	if started == _load and is_inside_tree():
		_waiting = false
		if why != "":
			pose = {}
			refused.emit(why)
