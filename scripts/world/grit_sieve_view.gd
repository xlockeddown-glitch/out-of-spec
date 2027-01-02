class_name GritSieveView
extends Node3D

const SAND := KnockStonesView.SAND
const RIM := EggRunsView.ENAMEL
const EDGE := EggRunsView.FELT
const BRASS := EggRunsView.HONEY
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var day: int
var _piles: Array[MeshInstance3D] = []

func _ready() -> void:
	for slot: int in GritSieve.COUNT:
		_piles.append(MeshInstance3D.new())
		add_child(_piles.back())
	for changed: Signal in [GameState.grit_sieve_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed,
			GameState.nails_changed, GameState.well_changed, GameState.boulders_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, GritSieve.COUNT, func() -> Dictionary: return KnockStones.today(GameState.grit_sieve, day),
		func(slot: int) -> Node3D: return _piles[slot])
	refresh()

func _process(_delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	left.clear()
	var done: Array = KnockStones.today(GameState.grit_sieve, day).get("done", {}).get(GameState.local_player_id, [])
	for slot: int in GritSieve.COUNT:
		var at := GritSieve.place(GameState, slot, day)
		var pile := _piles[slot]
		pile.visible = at.is_finite()
		if not pile.visible:
			continue
		pile.position = ForageView._ground(at)
		pile.quaternion = Quaternion(Vector3.UP, ForageView.lean(at)) * Quaternion(Vector3.UP, PI / 4)
		var bank := GritSieve.by_drain(at)
		pile.mesh = RoundKit.made("grit_%s_%s" % [bank, slot in done], _heap.bind(bank, slot in done))
		if slot not in done:
			left[slot] = at
	gone.tidy()

func target() -> Dictionary:
	for slot: int in left:
		if OldShapes.near(GameState, GameState.local_player_id, left[slot]):
			return {"at": _piles[slot].position, "verb": "Sift the loose grit", "action": &"interact", "grit": slot}
	return {}

static func _heap(k: RoundKit, bank: bool, done: bool, detail: int = 12) -> void:
	var simple := detail < 12
	var sand := SAND if bank else SAND.lerp(EggRunsView.WOOD, 0.44)
	k.ball(Vector3(1.58, 0.5 if done else 0.86, 1.39), sand, Vector3(0, 0.08, 0), Vector3.ZERO, detail)
	var pebbles := 8 if simple else 15
	for i: int in pebbles:
		var a := TAU * i / pebbles
		var p := Vector3(0.71 * cos(a), 0.08, 0.66 * sin(a))
		k.ball(Vector3(0.23, 0.21, 0.28) * (0.7 + 0.16 * (i % 3)), sand.lightened(0.12 * (i % 4)), p, Vector3.ZERO, detail)
	if bank:
		var pipe := Vector3(-0.33, 0.36, -0.37)
		k.ring(0.22, 0.075, BRASS, pipe, Vector3(90, 0, 0), detail if simple else 20)
		k.can(0.24, 0.24, 0.28, EDGE, pipe, Vector3(-90, 0, 0), detail if simple else 14)
		k.ball(Vector3(0.35, 0.35, 0.06), PaperPanel.INK, pipe, Vector3.ZERO, detail)
	else:
		for side: int in [-1, 1]:
			k.box(Vector3(0.12, 0.82, 0.14), EggRunsView.WOOD, Vector3(side * 0.39, 0.39, -0.43))
		for y: float in [0.39, 0.65]:
			k.box(Vector3(1.13, 0.21, 0.1), BRASS, Vector3(0, y, -0.33), Vector3(0, 0, -5))
	if not done:
		pan(k, Vector3(0, 0.51, 0.18), detail)

static func pan(k: RoundKit, p: Vector3 = Vector3.ZERO, detail: int = 12) -> void:
	var simple := detail < 12
	var rim_sides := detail if simple else 20
	for side: int in [-1, 1]:
		k.ring(0.126, 0.049, BRASS, p + Vector3(side * 0.56, 0.07, 0), Vector3.ZERO, rim_sides)
	k.ring(0.46, 0.071, EDGE, p, Vector3.ZERO, rim_sides)
	k.ring(0.48, 0.067, RIM, p + Vector3.UP * 0.09, Vector3.ZERO, rim_sides)
	var strands := 2 if simple else 3
	var sides := 4 if simple else 8
	for i: int in range(-strands, strands + 1):
		var d := i * (0.174 if simple else 0.116)
		var w := sqrt(0.21 - d * d)
		k.rod(p + Vector3(d, 0, -w), p + Vector3(d, 0, w), 0.014, EggRunsView.CREAM, sides)
		k.rod(p + Vector3(-w, 0, d), p + Vector3(w, 0, d), 0.014, EggRunsView.CREAM, sides)
	for i: int in (4 if simple else 7):
		k.ball(Vector3(0.18, 0.13, 0.16), SAND.lightened(i * 0.08), p + Vector3(0.22 * cos(i), 0.075, 0.19 * sin(i)), Vector3.ZERO, detail)

static func star(k: RoundKit, tier: int) -> void:
	var tint: Color = [BRASS, RIM, NotebookSticker.COLOURS[4], ScopeTheme.GOLD][tier]
	k.ball(Vector3(0.38, 0.38, 0.21), tint)
	for i: int in 5:
		var a := i * TAU / 5
		k.ball(Vector3(0.15, 0.29, 0.14), tint, Vector3(-sin(a), cos(a), 0) * 0.18, Vector3(0, 0, i * 72))
	for side: int in [-1, 1]:
		k.ball(Vector3(0.045, 0.06, 0.045), PaperPanel.INK, Vector3(side * 0.068, 0, 0.099))
