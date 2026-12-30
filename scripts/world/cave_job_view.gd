class_name CaveJobView
extends Node3D
## Shows one cave job's places in its walk area and opens its screen. Each job's own view extends
## this with its look, its prompt and its page. CaveJobs sets `job` before adding it.

var job: Dictionary
var scene: WalkAreaScene
var day: int
var cells: Array[Vector2i] = []
var _pieces: Array[MeshInstance3D] = []


# The job's own view fills in these four.
func _dress(_piece: MeshInstance3D, _slot: int, _finished: bool) -> void:
	pass


func _prompt() -> String:
	return ""


func _page() -> GatherPanel:
	return null


func _site(_cell: Vector2i, _at: Vector3) -> Dictionary:
	return {}


func _ready() -> void:
	scene = get_parent() as WalkAreaScene
	for slot: int in job.count:
		var piece := MeshInstance3D.new()
		piece.name = "%s_%d" % [job.id, slot]
		add_child(piece)
		_pieces.append(piece)
	for changed: Signal in [Signal(GameState, job.signal), GameState.world_seed_changed, GameState.farm_loaded]:
		changed.connect(layout)
	CoopWalkers.pick_shown.connect(_pose)
	for ended: Signal in [GameState.farm_loaded, CoopSession.lost, CoopSession.session_closed]:
		ended.connect(_clear)
	layout()


func _done(slot: int) -> bool:
	return CaveTurns.done(GameState.get(job.book), slot, day)


func layout() -> void:
	day = GameClock.get_day_index()
	cells = job.script.place_all(GameState, day)
	visible = false
	for slot: int in _pieces.size():
		var piece := _pieces[slot]
		piece.visible = cells[slot] != job.script.NONE
		if piece.visible:
			visible = true
			piece.position = job.script.center(cells[slot])
			_dress(piece, slot, _done(slot))


func show_friend(who: String) -> void:
	var held: Dictionary = CoopWalkers.cave_job_poses.get(who, {})
	if not held.is_empty():
		_pose(who, held.area, held.id, held.phase, held.mode)


## Kneels whoever is at the job. Walkers keep one crawl pose, the marbles' one.
func _pose(who: String, area: String, id: String, phase: String, mode: int) -> void:
	if id != job.id or area != scene.area.id:
		return
	var model: WalkerModel = scene.walker.model if who == GameState.local_player_id else scene.friends.get(who)
	if not is_instance_valid(model):
		return
	var at := model.global_position - model.global_basis.z
	var near := INF
	for piece: MeshInstance3D in _pieces:
		var gap := model.global_position.distance_to(piece.global_position)
		if piece.visible and gap < near:
			near = gap
			at = piece.global_position
	model.marble_turn = {} if phase == "" else {"phase": phase, "mode": mode, "start": Time.get_ticks_msec(),
		"find": {"marble": 0, "at": at}} # the marbles' kneel, facing the piece


func _clear() -> void:
	scene.walker.model.marble_turn = {}
	for model: WalkerModel in scene.friends.values():
		model.marble_turn = {}


func target() -> Dictionary:
	if not visible or day != GameClock.get_day_index():
		return {}
	var best_slot := -1
	var best_dist := WalkArea.REACH_M
	var origin := scene.area.cell_to_world(Vector2i.ZERO)
	for slot: int in _pieces.size():
		var piece := _pieces[slot]
		if not piece.visible or _done(slot):
			continue
		var d := scene._dist(piece.position)
		if d > best_dist:
			continue
		if not HandMining.clear_segment(scene.area.rows, (scene.walker.global_position - origin) / WalkArea.CELL_M,
				(piece.position - origin) / WalkArea.CELL_M, scene.state):
			continue
		best_dist = d
		best_slot = slot
	if best_slot < 0:
		return {}
	return {"at": _pieces[best_slot].position, "call": _open.bind(best_slot), "hint": "[%s] %s" % [Controls.prompt(&"interact"), _prompt()]}


func _open(slot: int) -> void:
	if scene._busy or slot < 0 or slot >= _pieces.size():
		return
	if not _pieces[slot].visible or _done(slot):
		return
	scene._busy = true
	var page := _page()
	scene.get_node("UI").add_child(page)
	page.done.connect(func(words: String) -> void:
		scene._busy = false
		scene._hint_dirty = true
		if words != "":
			scene._toast(words))
	page.call(&"start", slot, day, _site(cells[slot], _pieces[slot].position))


## What a farm game's screen needs to play at `cell` in place of its farm spot. `words` adds its lines.
static func site_of(entry: Dictionary, cell: Vector2i, at: Vector3, words: Dictionary) -> Dictionary:
	return words.merged({
		"cell": cell,
		"at": at,
		"deal": entry.script.DEAL,
		"final": entry.script.FINAL,
		"start": entry.start,
		"finish": entry.finish,
		"cancel": entry.cancel,
		"place": func(s: int, d: int) -> Vector2i: return entry.script.place(GameState, s, d),
		"near": func(who: String) -> bool: return CaveTurns.near(CoopWalkers, who, {"area": entry.area, "at": entry.script.center(cell)}),
		"done": func(s: int, d: int) -> bool: return CaveTurns.done_by(GameState.get(entry.book), GameState.local_player_id, s, d),
	})
