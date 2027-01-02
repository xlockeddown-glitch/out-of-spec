class_name LinsDisplayView
extends Node3D

const WOOD := EggRunsView.WOOD
const HONEY := EggRunsView.HONEY
const LEAF := Color("62954b")
const PLUM := Color("a7598c")
const CREAM := EggRunsView.CREAM
var day: int
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var _stands: Array[MeshInstance3D] = []

func _ready() -> void:
	for i: int in LinsDisplay.COUNT:
		_stands.append(MeshInstance3D.new())
		add_child(_stands.back())
	for changed: Signal in [GameState.lins_display_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, LinsDisplay.COUNT, func() -> Dictionary: return KnockStones.today(GameState.lins_display, day),
		func(slot: int) -> Node3D: return _stands[slot])
	refresh()

func _process(_delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	left.clear()
	var done: Array = KnockStones.today(GameState.lins_display, day).get("done", {}).get(GameState.local_player_id, [])
	for slot: int in _stands.size():
		var at := LinsDisplay.place(GameState, slot, day)
		var stand := _stands[slot]
		stand.visible = at.is_finite()
		if stand.visible:
			if slot not in done:
				left[slot] = at
			stand.position = ForageView._ground(at)
			stand.quaternion = Quaternion(Vector3.UP, ForageView.lean(at)) * Quaternion(Vector3.UP, PI / 4)
			var tier: String = VegBasket.deal(GameState.world_seed, day, slot, 1).rarity
			stand.mesh = RoundKit.made("lin_stand_%s_%s" % [tier, slot in done], _stand.bind(tier, slot in done))
	gone.tidy()

func target() -> Dictionary:
	for slot: int in left:
		if OldShapes.near(GameState, GameState.local_player_id, left[slot]):
			return {"at": _stands[slot].position, "display": slot, "action": &"interact", "verb": "Pack a basket for Lin"}
	return {}

static func turnip(k: RoundKit, at: Vector3, legs: bool) -> void:
	k.ball(Vector3(0.39, 0.38, 0.37), CREAM, at)
	k.ball(Vector3(0.4, 0.24, 0.38), PLUM, at + Vector3.UP * 0.09)
	for side: int in [-1, 1]:
		k.ball(Vector3(0.12, 0.29, 0.09), LEAF, at + Vector3(side * 0.065, 0.28, 0), Vector3(0, 0, -side * 36))
		if legs:
			var foot := at + Vector3(side * 0.092, -0.32, 0)
			k.rod(foot, at + Vector3(side * 0.065, -0.1, 0), 0.047, CREAM)
			k.ball(Vector3(0.14, 0.095, 0.2), PLUM, foot + Vector3(0, 0, 0.035))

static func _stand(k: RoundKit, tier: String, packed: bool) -> void:
	for x: float in [-0.54, 0.54]:
		for z: float in [-0.29, 0.29]:
			k.box(Vector3(0.16, 0.68, 0.16), WOOD, Vector3(x, 0.29, z))
	k.box(Vector3(1.49, 0.14, 0.94), HONEY, Vector3.UP * 0.65)
	for i: int in 9:
		var cloth := EggRunsView.ENAMEL if i % 2 else CREAM
		k.box(Vector3(0.17, 0.07, 0.93), cloth, Vector3((i - 4) * 0.16, 0.73, 0))
		k.ball(Vector3(0.19, 0.25, 0.07), cloth, Vector3((i - 4) * 0.16, 0.64, 0.46))
	var basket := Vector3(-0.25, 0.78, -0.02)
	k.can(0.28, 0.37, 0.34, WOOD, basket + Vector3.UP * 0.16)
	for i: int in 4:
		k.ring(0.28 + 0.025 * i, 0.038, HONEY, basket + Vector3.UP * (0.05 + i * 0.09))
	k.can(0.33, 0.33, 0.025, WOOD.darkened(0.48), basket + Vector3.UP * 0.33)
	var lid := basket + (Vector3.UP * 0.4 if packed else Vector3(0, 0.56, -0.28))
	k.can(0.4, 0.37, 0.1, HONEY, lid, Vector3(0 if packed else 64, 0, 0))
	if packed:
		k.ring(0.1, 0.04, WOOD, lid + Vector3.UP * 0.09, Vector3(90, 0, 0))
		return
	var legs := tier == "legendary"
	turnip(k, Vector3(0.41, 1.13 if legs else 0.96, 0.17), legs)
	for i: int in 3:
		var p := Vector3(0.24 + 0.13 * i, 0.99, -0.21)
		k.can(0.039, 0.107, 0.42, ScopeTheme.TERRA.lightened(0.13), p, Vector3(0, 0, -16))
		k.ball(Vector3(0.14, 0.23, 0.14), LEAF, p + Vector3(0.07, 0.24, 0))
	k.ball(Vector3.ONE * (0.45 if tier == "rare" else 0.29), LEAF.lightened(0.29), basket + Vector3(0, 0.35, 0.08))
