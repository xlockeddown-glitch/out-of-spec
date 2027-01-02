class_name CoreHalvesView
extends Node3D

const ROCK := Color("895971")
const MILK := Color("fff1cf")
const HONEY := Color("ffbb52")
const MINT := Color("73decb")
const ROSE := Color("fa8977")
var day: int
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var _pieces: Array[MeshInstance3D] = []

func _ready() -> void:
	for slot: int in CoreHalves.COUNT:
		_pieces.append(MeshInstance3D.new())
		add_child(_pieces.back())
	for changed: Signal in [GameState.core_halves_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, CoreHalves.COUNT, func() -> Dictionary: return KnockStones.today(GameState.core_halves, day),
		func(slot: int) -> Node3D: return _pieces[slot])
	refresh()

func _process(_delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	left.clear()
	var done: Array = KnockStones.today(GameState.core_halves, day).get("done", {}).get(GameState.local_player_id, [])
	for slot: int in CoreHalves.COUNT:
		var stone := _pieces[slot]
		var at := CoreHalves.place(GameState, slot, day)
		stone.visible = at.is_finite()
		if not stone.visible:
			continue
		if slot not in done:
			left[slot] = at
		stone.position = ForageView._ground(at)
		stone.quaternion = Quaternion(Vector3.UP, ForageView.lean(at)) * Quaternion(Vector3.UP, PI / 4)
		stone.mesh = RoundKit.made("split_core_%s" % (slot in done), body.bind(slot in done))
	gone.tidy()

func target() -> Dictionary:
	for slot: int in left:
		if OldShapes.near(GameState, GameState.local_player_id, left[slot]):
			return {"core": slot, "at": _pieces[slot].position, "action": &"interact", "verb": "Join the split drill core"}
	return {}

static func body(k: RoundKit, joined: bool) -> void:
	k.ball(Vector3(1.68, 0.18, 1.1), KnockStonesView.SAND)
	for i: int in 7:
		k.ball(Vector3(0.13, 0.1, 0.1), MILK if i % 3 else ROCK, Vector3(-0.52 + i * 0.17, 0.08, 0.42 - 0.05 * (i % 2)))
	for side: int in [-1, 1]:
		var p := Vector3(side * (0.31 if joined else 0.41), 0.38, 0)
		k.frame = RoundKit.pose(p, Vector3(0, 0 if joined else -side * 19, 0))
		section(k, 0 if joined or side < 0 else 0.95)
	k.frame = Transform3D.IDENTITY

static func section(k: RoundKit, roll: float) -> void:
	var turn := Vector3(0, 0, -90)
	k.can(0.31, 0.31, 0.62, ROCK, Vector3.LEFT * 0.31, turn, 20, 0.048)
	for side: int in [-1, 1]:
		k.can(0.25, 0.25, 0.012, MILK, Vector3.RIGHT * (side * 0.31 - 0.006), turn, 20)
		k.ball(Vector3(0.032, 0.33, 0.33), ROCK.lightened(0.29), Vector3.RIGHT * side * 0.31)
	for i: int in 4:
		var angle: float = roll + [-0.58, 0.08, 0.65, 0.88][i]
		var p := Vector3(0, cos(angle), sin(angle)) * 0.30
		var r: float = [0.036, 0.069, 0.025, 0.025][i]
		k.rod(p + Vector3.LEFT * 0.285, p + Vector3.RIGHT * 0.285, r, [MILK, HONEY, MINT, MINT][i])
		if i == 1:
			for x: float in [-0.18, 0.0, 0.18]:
				k.ball(Vector3.ONE * 0.063, MILK, p * 1.2 + Vector3.RIGHT * x)

static func prize(k: RoundKit, tier: int) -> void:
	if tier == 3:
		k.can(0.068, 0.068, 0.26, ScopeTheme.GOLD, Vector3.DOWN * 0.13)
		for i: int in 4:
			k.ring(0.068, 0.013, MILK, Vector3.UP * (0.04 * i - 0.11))
		k.can(0.15, 0.15, 0.1, HONEY, Vector3.UP * 0.13, Vector3.ZERO, 6)
	else:
		section(k, 0.0)
