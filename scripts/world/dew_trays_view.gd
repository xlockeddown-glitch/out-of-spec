class_name DewTraysView
extends Node3D

const INK := MugTraysView.INK
const CREAM := MugTraysView.CREAM
const COPPER := MugTraysView.WOOD
const WATER := Color("59cfed")
const BLUE := Color("367ca8")
const GOLD := MugTraysView.HONEY
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var day: int
var _stands: Array[MeshInstance3D] = []

func _ready() -> void:
	for slot: int in DewTrays.COUNT:
		_stands.append(MeshInstance3D.new())
		add_child(_stands[slot])
	for changed: Signal in [GameState.dew_trays_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, DewTrays.COUNT, func() -> Dictionary: return KnockStones.today(GameState.dew_trays, day),
		func(slot: int) -> Node3D: return _stands[slot])
	refresh()

func _process(_delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	left.clear()
	var done: Array = KnockStones.today(GameState.dew_trays, day).get("done", {}).get(GameState.local_player_id, [])
	for slot: int in _stands.size():
		var at := DewTrays.place(GameState, slot, day)
		var stand := _stands[slot]
		stand.visible = at.is_finite()
		if not stand.visible:
			continue
		if slot not in done:
			left[slot] = at
		stand.position = ForageView._ground(at)
		stand.rotation.y = PI / 4
		var window := at in DewTrays.WINDOWS
		stand.mesh = RoundKit.made("dew_%s_%s" % [window, slot in done], _tray.bind(window, slot in done))
	gone.tidy()

func target() -> Dictionary:
	for slot: int in left:
		if OldShapes.near(GameState, GameState.local_player_id, left[slot]):
			return {"at": _stands[slot].position, "verb": "Tilt the dew tray", "action": &"interact", "dew": slot}
	return {}

static func bottle(k: RoundKit, full: bool = true) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.12, 0), Vector2(0.15, 0.04), Vector2(0.15, 0.22),
		Vector2(0.085, 0.29), Vector2(0.085, 0.35)], [BLUE, BLUE, WATER if full else CREAM, CREAM, CREAM])
	k.ring(0.09, 0.022, BLUE, Vector3.UP * 0.35)
	k.ball(Vector3(0.04, 0.105, 0.04), ScopeTheme.INK, Vector3(-0.07, 0.17, 0.13))
	if full:
		k.can(0.074, 0.084, 0.07, GOLD, Vector3.UP * 0.34)

static func _tray(k: RoundKit, window: bool, done: bool) -> void:
	for side: int in [-1, 1]:
		k.can(0.1, 0.08, 0.68, COPPER, Vector3(side * 0.43, -0.06, 0))
		k.box(Vector3(0.22, 0.12, 0.63), GOLD, Vector3(side * 0.43, 0.05, 0))
	k.box(Vector3(1.36, 0.18, 0.92), BLUE, Vector3(0, 0.62, 0), Vector3.ZERO, 0.21)
	k.box(Vector3(1.2, 0.06, 0.78), CREAM, Vector3(0, 0.71, 0), Vector3.ZERO, 0.16)
	if window:
		k.box(Vector3(1.03, 0.77, 0.14), COPPER, Vector3(0, 1.02, -0.36), Vector3.ZERO, 0.06, 0.06)
		for side: int in [-1, 1]:
			k.box(Vector3(0.39, 0.52, 0.1), WATER, Vector3(0.225 * side, 1.08, -0.3))
			k.rod(Vector3(0.225 * side - 0.08, 1.11, -0.24), Vector3(0.225 * side + 0.06, 1.25, -0.24), 0.024, CREAM)
	else:
		k.tube(RoundKit.curve([Vector3(-0.49, 0, -0.27), Vector3(-0.49, 1.1, -0.27),
			Vector3(-0.32, 1.32, -0.25), Vector3(0.01, 1.32, -0.08), Vector3(0.02, 1.2, 0)]), 0.09, COPPER, 10)
		k.can(0.125, 0.125, 0.09, GOLD, Vector3(0.02, 1.14, 0))
		k.ring(0.17, 0.038, EggRunsView.RED, Vector3(-0.49, 1.02, -0.12), Vector3.RIGHT * 90)
	for x: float in [-0.49, 0.49]:
		k.ball(Vector3(0.12, 0.1, 0.12), GOLD, Vector3(x, 0.74, 0.26))
	if not done:
		for at: Vector3 in [Vector3(-0.28, 0.78, 0.08), Vector3(0.02, 0.82, 0.01), Vector3(0.2, 0.77, 0.23)]:
			var r := 0.34 if at.y > 0.8 else 0.19
			k.ball(Vector3(r, r * 0.86, r), WATER, at)
			k.ball(Vector3.ONE * r * 0.29, ScopeTheme.INK, at + Vector3(-0.17, 0.36, 0.17) * r)
	k.frame = RoundKit.pose(Vector3(0.41, 0.74, -0.02))
	bottle(k, done)
