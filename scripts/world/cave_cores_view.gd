class_name CaveCoresView
extends Node3D
## Displays old crew drill cores placed by CaveCores in the Colony Mine.

const SCALE := 0.65

var scene: WalkAreaScene
var day: int
var cells: Array[Vector2i] = []
var _pieces: Array[MeshInstance3D] = []


func _ready() -> void:
	scene = get_parent() as WalkAreaScene
	for slot: int in CaveCores.COUNT:
		var stone := MeshInstance3D.new()
		stone.name = "CaveCore_%d" % slot
		stone.scale = Vector3.ONE * SCALE
		add_child(stone)
		_pieces.append(stone)
	for changed: Signal in [GameState.cave_cores_changed, GameState.world_seed_changed, GameState.farm_loaded]:
		changed.connect(layout)
	CoopWalkers.pick_shown.connect(_pose)
	for ended: Signal in [GameState.farm_loaded, CoopSession.lost, CoopSession.session_closed]:
		ended.connect(_clear)
	layout()


func layout() -> void:
	day = GameClock.get_day_index()
	cells = CaveCores.place_all(GameState, day)
	var any_visible := false
	for slot: int in CaveCores.COUNT:
		var stone := _pieces[slot]
		var cell := cells[slot]
		stone.visible = cell != CaveCores.NONE
		if not stone.visible:
			continue
		any_visible = true
		var joined := CaveCores.done(GameState, slot, day)
		stone.position = CaveCores.center(cell) + Vector3.DOWN * CrawlGround.RELIEF_M * 0.5
		stone.rotation.y = PI / 4.0 + slot * 0.6
		stone.mesh = RoundKit.made("split_core_%s" % joined, CoreHalvesView.body.bind(joined))
	visible = any_visible


func show_friend(who: String) -> void:
	var held: Dictionary = CoopWalkers.cave_job_poses.get(who, {})
	if not held.is_empty():
		_pose(who, held.area, held.id, held.phase, held.mode)


## Kneels whoever is joining a core. Walkers keep one crawl pose, the marbles' one.
func _pose(who: String, area: String, id: String, phase: String, mode: int) -> void:
	if id != CaveCores.ID or area != scene.area.id:
		return
	var model: WalkerModel = scene.walker.model if who == GameState.local_player_id else scene.friends.get(who)
	if not is_instance_valid(model):
		return
	var at := model.global_position - model.global_basis.z
	var near := INF
	for stone: MeshInstance3D in _pieces:
		var gap := model.global_position.distance_to(stone.global_position)
		if stone.visible and gap < near:
			near = gap
			at = stone.global_position
	model.marble_turn = {} if phase == "" else {"phase": phase, "mode": mode, "start": Time.get_ticks_msec(),
		"find": {"marble": 0, "at": at}} # the marbles' kneel, facing the stone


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
	for slot: int in CaveCores.COUNT:
		var stone := _pieces[slot]
		if not stone.visible or CaveCores.done(GameState, slot, day):
			continue
		var d := scene._dist(stone.position)
		if d > best_dist:
			continue
		if not HandMining.clear_segment(scene.area.rows, (scene.walker.global_position - origin) / WalkArea.CELL_M,
				(stone.position - origin) / WalkArea.CELL_M, scene.state):
			continue
		best_dist = d
		best_slot = slot
	if best_slot < 0:
		return {}
	return {"at": _pieces[best_slot].position, "call": _open.bind(best_slot), "hint": "[%s] Join the mine drill core" % Controls.prompt(&"interact")}


func _open(slot: int) -> void:
	if scene._busy or slot < 0 or slot >= CaveCores.COUNT:
		return
	var stone := _pieces[slot]
	if not stone.visible or CaveCores.done(GameState, slot, day):
		return
	scene._busy = true
	var page := CoreHalvesUI.new()
	scene.get_node("UI").add_child(page)
	page.done.connect(func(words: String) -> void:
		scene._busy = false
		scene._hint_dirty = true
		if words != "":
			scene._toast(words))
	page.start(slot, day, site(cells[slot], stone.position))


## What CoreHalvesUI needs to play a mine core in place of a farm one.
static func site(cell: Vector2i, at: Vector3) -> Dictionary:
	return {
		"title": "Mine Crew Drill Core",
		"checking": "Checking the old drill core...",
		"goal": "Line up the old crew's bands, then slide it left.",
		"off_hint": "Slide the old core pieces together.",
		"lost_finish": "No reply yet. The mine core may be whole.",
		"done_line": "The crew's bands line up!",
		"cell": cell,
		"at": at,
		"deal": CaveCores.DEAL,
		"final": CaveCores.FINAL,
		"place": func(s: int, d: int) -> Vector2i: return CaveCores.place(GameState, s, d),
		"near": func(who: String) -> bool: return CaveCores.near(CoopWalkers, who, {"area": CaveCores.AREA, "at": CaveCores.center(cell)}),
		"done": func(s: int, d: int) -> bool: return CaveCores.done_by(GameState, GameState.local_player_id, s, d),
	}
