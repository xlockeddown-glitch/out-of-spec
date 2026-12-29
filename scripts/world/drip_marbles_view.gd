class_name DripMarblesView
extends Node3D

const STONE := Color("af7967")
const LIP := Color("eab594")
const WATER := Color("91bedf")
const FOAM := Color("fff4de")
const BRASS := Color("e5bc77")

var scene: WalkAreaScene
var slot: int
var day: int
var cell := DripMarbles.NONE
var drop: MeshInstance3D
var ripple: MeshInstance3D
var age := 0.0

func _ready() -> void:
	scene = get_parent() as WalkAreaScene
	slot = DripMarbles.AREAS.find(scene.area.id)
	RoundKit.node(self, "Bowl", "drip_bowl", bowl)
	RoundKit.node(self, "Seep", "drip_seep", seep)
	drop = RoundKit.node(self, "Drop", "drip_drop", func(k: RoundKit) -> void:
		k.lathe([Vector2.ZERO, Vector2(0.037, 0.012), Vector2(0.045, 0.038),
			Vector2(0.036, 0.065), Vector2(0, 0.135)], [WATER], Vector3.ZERO, Vector3.ZERO, 9)
		k.ball(Vector3(0.03, 0.05, 0.03), FOAM, Vector3(0.02, 0.054, 0.03), Vector3.ZERO, 6))
	ripple = RoundKit.node(self, "Ripple", "drip_ripple", func(k: RoundKit) -> void:
		k.ring(0.29, 0.009, FOAM), Vector3(0, 0.214, 0))
	CoopWalkers.pick_shown.connect(_pose)
	for ended: Signal in [GameState.farm_loaded, CoopSession.lost, CoopSession.session_closed]:
		ended.connect(_clear)
	GameState.world_seed_changed.connect(layout)
	GameState.farm_loaded.connect(layout)
	layout()

func layout() -> void:
	day = GameClock.get_day_index()
	cell = DripMarbles.place(GameState, slot, day)
	visible = cell != DripMarbles.NONE
	set_process(visible)
	if visible:
		position = DripMarbles.center(slot, cell) + Vector3.DOWN * CrawlGround.RELIEF_M * 0.5
		var wall := DripMarbles.wall(slot, cell)
		rotation.y = atan2(-wall.x, -wall.z)
		_process(0)

func _pose(who: String, area: String, id: String, phase: String, _mode: int) -> void:
	if id != DripMarbles.ID or area != scene.area.id:
		return
	var model: WalkerModel = scene.walker.model if who == GameState.local_player_id else scene.friends.get(who)
	if is_instance_valid(model):
		model.marble_turn = {} if phase == "" else {"phase": phase, "start": Time.get_ticks_msec(),
			"find": {"marble": true, "at": position}}

func show_friend(who: String) -> void:
	if CoopWalkers.marble_poses.get(who) == scene.area.id:
		_pose(who, scene.area.id, DripMarbles.ID, "roll", 0)

func _clear() -> void:
	scene.walker.model.marble_turn = {}
	for model: WalkerModel in scene.friends.values():
		model.marble_turn = {}

func target() -> Dictionary:
	if not visible or day != GameClock.get_day_index() or scene._dist(position) > WalkArea.REACH_M \
			or DripMarbles.done(GameState, GameState.local_player_id, slot, day):
		return {}
	var origin := scene.area.cell_to_world(Vector2i.ZERO)
	if not HandMining.clear_segment(scene.area.rows, (scene.walker.global_position - origin) / WalkArea.CELL_M,
			(position - origin) / WalkArea.CELL_M, scene.state):
		return {}
	return {"call": _open, "hint": "[%s] Roll drip marbles" % Controls.prompt(&"interact")}

func _open() -> void:
	if scene._busy or target().is_empty():
		return
	scene._busy = true
	var page := DripMarblesUI.new()
	scene.get_node("UI").add_child(page)
	page.done.connect(func(words: String) -> void:
		scene._busy = false
		scene._hint_dirty = true
		if words != "":
			scene._toast(words))
	page.start(slot, day)

func _process(delta: float) -> void:
	var still := GameSettings.reduced_effects()
	var mode := MinigameSettings.mode()
	var period := MarbleRing.period(mode)
	age = 0.0 if still else fmod(age + delta, period)
	var fall := smoothstep(period - 0.48, period, age)
	var bead := 1.0 if still else maxf(0.01, smoothstep(0.0, period - 1.3, age))
	drop.position = Vector3(0, 0.61 - 0.12 * bead - 0.29 * fall * fall, -0.04)
	drop.scale = Vector3.ONE * bead
	var wave := age / MarbleRing.blur(mode)
	ripple.visible = not still and wave < 1.0
	ripple.scale = Vector3.ONE * (0.1 + 0.89 * minf(wave, 1.0))

static func bowl(k: RoundKit) -> void:
	k.frame = Transform3D(Basis(Vector3.RIGHT, Vector3(0.09, 1, 0), Vector3.BACK * 0.94), Vector3.ZERO)
	k.lathe([Vector2.ZERO, Vector2(0.24, 0), Vector2(0.33, 0.03), Vector2(0.39, 0.13),
		Vector2(0.4, 0.223), Vector2(0.38, 0.26), Vector2(0.34, 0.268), Vector2(0.318, 0.25),
		Vector2(0.29, 0.145), Vector2(0, 0.11)], [STONE, STONE, STONE, STONE, LIP, LIP, LIP, STONE, STONE])
	k.can(0.29, 0.32, 0.047, WATER, Vector3.UP * 0.162, Vector3.ZERO, 18, 0.0, RoundKit.GLASS)
	k.ring(0.384, 0.013, LIP, Vector3.UP * 0.124)
	k.ring(0.082, 0.019, BRASS, Vector3(0.23, 0.255, 0.19), Vector3(16, 0, -15), 14)
	for i: int in 6:
		var at := Vector3(0.19, 0.209, 0).rotated(Vector3.UP, i * TAU / 6.0)
		k.ball(Vector3.ONE * 0.126, [FOAM, LIP, BRASS][i % 3], at, Vector3.ZERO, 9)
		k.ball(Vector3.ONE * 0.03, FOAM, at + Vector3(-0.02, 0.052, 0.02), Vector3.ZERO, 6)

# The wall rises beyond the cell boundary. Root the spout deep in that slope.
static func seep(k: RoundKit) -> void:
	k.tube([Vector3(0, 0.14, -1.38), Vector3(-0.05, 0.54, -0.84),
		Vector3(-0.04, 0.63, -0.5), Vector3(0.02, 0.64, -0.18), Vector3(0, 0.61, -0.04)], 0.24, STONE, 10, 0.23)
	k.tube([Vector3(-0.07, 0.7, -0.92), Vector3(-0.05, 0.762, -0.51),
		Vector3(0.02, 0.735, -0.18), Vector3(0, 0.65, -0.025), Vector3(0, 0.6, -0.04)], 0.037, WATER, 7, 0.67)
