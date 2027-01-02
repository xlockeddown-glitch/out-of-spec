class_name FrostZippersView
extends Node3D

const ICE := Color("9adcf1")
const SNOW := ScopeTheme.INK
const EDGE := Color("477697")
const BRASS := EggRunsView.HONEY
var day: int
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var _patches: Array[MeshInstance3D] = []

func _ready() -> void:
	for slot: int in FrostZippers.COUNT:
		var patch := MeshInstance3D.new()
		add_child(patch)
		patch.rotation.y = PI / 4
		_patches.append(patch)
	for changed: Signal in [GameState.frost_zippers_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed,
			GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, FrostZippers.COUNT, func() -> Dictionary: return KnockStones.today(GameState.frost_zippers, day),
		func(slot: int) -> Node3D: return _patches[slot])
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	left.clear()
	var done: Array = KnockStones.today(GameState.frost_zippers, day).get("done", {}).get(GameState.local_player_id, [])
	for slot: int in _patches.size():
		var at := FrostZippers.place(GameState, slot, day)
		var patch := _patches[slot]
		patch.visible = at.is_finite()
		if not patch.visible:
			continue
		patch.position = ForageView._ground(at)
		var kind := 0
		if at.distance_to(RoverAutopilot.DOME_AT) < 16.5:
			kind = 1
		for pad: Vector3 in [GameState.ICE_PAD, GameState.MINE_PAD, GameState.AQUIFER_PAD]:
			if at.distance_to(Vector2(pad.x, pad.z)) < 16:
				kind = 2
		var tier := FrostPeel.rarity(GameState.world_seed, day, slot) if slot not in done else ""
		patch.mesh = RoundKit.made("zipper%d_%s" % [kind, tier], _body.bind(kind, tier))
		if slot not in done:
			left[slot] = at
	gone.tidy()

func _process(_delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()

func target() -> Dictionary:
	for slot: int in left:
		if OldShapes.near(GameState, GameState.local_player_id, left[slot]):
			return {"at": _patches[slot].position, "action": &"interact", "verb": "Peel the frost", "frost": slot}
	return {}

# A coil with a white lip, also small enough to hold up in one mitten.
static func curl(k: RoundKit, at: Vector3, tier: String) -> void:
	var path: Array[Vector3] = []
	var lip: Array[Vector3] = []
	for i: int in 41:
		var t := i / 40.0
		var p := Vector2.from_angle(PI * (1.5 + t * 3.3)) * lerpf(0.23, 0.034, t)
		path.append(at + Vector3(p.x, p.y, 0.09 * t))
		lip.append(path[-1] + Vector3(0, 0.022, 0.045))
	k.tube(path, 0.065, BRASS if tier == "legendary" else ICE, 9, 0.7)
	k.tube(lip, 0.024, SNOW, 6, 0.62)

static func _body(k: RoundKit, kind: int, tier: String) -> void:
	k.ball(Vector3(1.56, 0.27, 0.94), KnockStonesView.SAND.darkened(0.18))
	if kind == 0:
		var pipe := RoundKit.curve([Vector3(-0.51, -0.08, 0), Vector3(-0.51, 0.52, 0), Vector3(-0.38, 0.68, 0),
			Vector3(0.38, 0.68, 0), Vector3(0.51, 0.52, 0), Vector3(0.51, -0.08, 0)])
		k.tube(pipe, 0.17, EggRunsView.FELT, 12)
		for side: int in [-1, 1]:
			k.ring(0.18, 0.052, BRASS, Vector3(side * 0.51, 0.26, 0))
	elif kind == 1:
		k.box(Vector3(1.38, 0.85, 0.42), EDGE, Vector3(0, 0.4, 0), Vector3(-9, 0, 0), 0.17)
		k.box(Vector3(1.54, 0.19, 0.63), ScopeTheme.ENAMEL_TOP, Vector3(0, 0.81, -0.05))
		for i: int in 3:
			k.box(Vector3(0.66, 0.06, 0.09), BRASS, Vector3(0, 0.21 + i * 0.14, 0.26))
	else:
		for i: int in 7:
			var a := i * PI / 6
			k.ball(Vector3(0.48, 0.58, 0.65), KnockStonesView.CLAY[i % 2], Vector3(0.53 * cos(a), 0.19 + 0.51 * sin(a), 0))
	if not tier.is_empty():
		frost(k, tier)

# The frost and its curl, on whatever lies under them.
static func frost(k: RoundKit, tier: String) -> void:
	k.ball(Vector3(1.24, 0.42, 0.65), ICE, Vector3(0, 0.79, 0.15))
	for i: int in 7:
		k.ball(Vector3(0.29, 0.25 + 0.11 * (i % 3), 0.33), SNOW, Vector3(0.17 * (i - 3), 0.75, 0.35))
	curl(k, Vector3(0.16, 1.13, 0.19), tier)
	if tier == "rare":
		curl(k, Vector3(-0.31, 1.04, 0.23), tier)
	for side: int in [-1, 1]:
		k.ball(Vector3.ONE * 0.09, MugTraysView.INK, Vector3(0.15 * side, 0.74, 0.51))
	k.ball(Vector3(0.14, 0.09, 0.12), BRASS, Vector3(0, 0.66, 0.51))
