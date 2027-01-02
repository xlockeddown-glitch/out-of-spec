class_name WashLineView
extends Node3D

const WOOD := EggRunsView.WOOD
const HONEY := EggRunsView.HONEY
const CREAM := EggRunsView.CREAM
const INK := MugTraysView.INK
const CLOTH := [Color("fa7675"), Color("54cabe"), Color("ffc354"), Color("a391ec")]
const PROMPT := "Peg the loose laundry."
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var day: int
var _shown: Dictionary[int, Rack] = {}
var _age := 0.0

# Cut each piece from its top fold. The same fold rests on the helmet.
static func garment(k: RoundKit, kind: int) -> void:
	var tint: Color = CLOTH[kind]
	match kind:
		0:
			k.box(Vector3(0.155, 0.38, 0.085), tint, Vector3(0, -0.18, 0))
			k.box(Vector3(0.18, 0.082, 0.11), CREAM, Vector3(0, -0.03, 0))
			k.ball(Vector3(0.26, 0.156, 0.124), tint, Vector3(0.04, -0.35, 0))
			k.ball(Vector3(0.105, 0.14, 0.118), CREAM, Vector3(0.14, -0.35, 0))
		1:
			for i: int in 4:
				k.box(Vector3(0.236 if i != 1 else 0.193, 0.109, 0.12), tint, Vector3(0, -0.04 - i * 0.089, 0))
			k.box(Vector3(0.026, 0.36, 0.03), CREAM, Vector3(0, -0.172, 0.057))
			k.ball(Vector3(0.058, 0.08, 0.039), HONEY, Vector3(0, -0.06, 0.073))
		2:
			k.box(Vector3(0.241, 0.36, 0.062), tint, Vector3(0, -0.17, 0))
			k.box(Vector3(0.245, 0.032, 0.068), CREAM, Vector3(0, -0.3, 0))
			k.box(Vector3(0.104, 0.108, 0.023), CLOTH[0], Vector3(0.034, -0.186, 0.033), Vector3.BACK * 17)
		3:
			k.box(Vector3(0.233, 0.14, 0.092), tint, Vector3(0, -0.06, 0))
			for s: int in [-1, 1]:
				k.box(Vector3(0.102, 0.31, 0.09), tint, Vector3(s * 0.067, -0.23, 0))
				k.box(Vector3(0.11, 0.058, 0.1), CREAM, Vector3(s * 0.067, -0.36, 0))
				for i: int in 3:
					k.ball(Vector3.ONE * 0.043, CREAM, Vector3(s * 0.067, -0.115 - i * 0.08, 0.042))

class Rack extends Node3D:
	var site: Array
	var rail: MeshInstance3D
	var baskets: MeshInstance3D
	var pieces: Array[MeshInstance3D] = []
	var pegs: Array[MeshInstance3D] = []

	func build(row: Dictionary) -> void:
		baskets = RoundKit.node(self, "Baskets", "wash_baskets", _stand)
		rail = RoundKit.node(self, "Posts", "wash_rail", _posts)
		var count: int = row.items.size()
		for i: int in count:
			var p := Vector3(1.84 * ((i + 0.5) / count - 0.5), 0.79, 0)
			var kind: int = row.items[i]
			var cloth := RoundKit.node(rail, "Laundry", "wash_%d" % kind, WashLineView.garment.bind(kind), p)
			cloth.scale.x = 0.79
			pieces.append(cloth)
			pegs.append(RoundKit.node(rail, "Peg", "wash_peg", func(k: RoundKit) -> void:
				k.box(Vector3(0.063, 0.139, 0.12), HONEY)
				k.ball(Vector3.ONE * 0.042, INK, Vector3.BACK * 0.057), p))

	# A low drying rack across a row of solid hampers. The skirts are sunk into the slope.
	func _stand(k: RoundKit) -> void:
		for i: int in [-1, 0, 1]:
			var foot := Vector3.RIGHT * 0.72 * i
			k.box(Vector3(0.72, 0.35, 0.58), WOOD, foot + Vector3.UP * 0.06, Vector3.ZERO, 0.105)
			k.box(Vector3(0.73, 0.073, 0.6), HONEY, foot + Vector3.UP * 0.236, Vector3.ZERO, 0.1)
			for j: int in 4:
				k.box(Vector3(0.08, 0.046, 0.023), HONEY, foot + Vector3((j - 1.5) * 0.135, 0.151, 0.293))

	func _posts(k: RoundKit) -> void:
		for side: int in [-1, 1]:
			k.can(0.074, 0.056, 0.59, WOOD, Vector3(side, 0.24, 0))
			k.ball(Vector3.ONE * 0.136, CLOTH[0], Vector3(side, 0.818, 0))
		k.rod(Vector3(-1, 0.79, 0), Vector3(1, 0.79, 0), 0.022, CREAM)

	func flutter(time: float, pinned: int, other: int = 0, loose: int = -1) -> void:
		# The posts slide into the baskets underfoot. Nothing stops a walker.
		var gap := INF
		for pose: Array in CoopWalkers.out.values():
			var foot := to_local(CoopWalkers.spot(pose))
			gap = minf(gap, maxf(absf(foot.x) - 1.08, absf(foot.z) - 0.31))
		var open := float(gap > 0.55) if time == 0 else smoothstep(0.52, 0.91, gap)
		rail.position.y = -0.64 * (1.0 - open)
		var wind := 0.93 * pow(maxf(0, sin(time * 1.08)), 10)
		for i: int in pieces.size():
			pegs[i].visible = i < pinned or i >= pieces.size() - other
			pieces[i].visible = i != loose
			pieces[i].rotation.x = 0 if pegs[i].visible or time == 0 else open * (wind + 0.27 * sin(time * 4 + i * 0.53))

func _ready() -> void:
	for changed: Signal in [GameState.wash_lines_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, WashLine.COUNT, func() -> Dictionary: return KnockStones.today(GameState.wash_lines, day),
		func(slot: int) -> Node3D: return _shown.get(slot))
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	var done: Array = KnockStones.today(GameState.wash_lines, day).get("done", {}).get(GameState.local_player_id, [])
	left.clear()
	for slot: int in WashLine.COUNT:
		var at := WashLine.place(GameState, slot, day)
		if at.is_finite() and slot not in done:
			left[slot] = at
		var pos := ForageView._ground(at) if at.is_finite() else Vector3.INF
		var key := [GameState.world_seed, day, pos, slot in done]
		if slot in _shown:
			if _shown[slot].site == key:
				continue
			_shown[slot].hide()
			_shown[slot].queue_free()
			_shown.erase(slot)
		if at.is_finite():
			var stand := Rack.new()
			_shown[slot] = stand
			add_child(stand)
			stand.site = key
			stand.position = pos
			stand.rotation.y = PI / 4
			stand.build(WashLine.deal(GameState.world_seed, day, slot))
	gone.tidy(true)

func target() -> Dictionary:
	var who := GameState.local_player_id
	if not CoopWalkers.on_farm(who) or who in CoopWalkers.driving or who in CoopWalkers.rolling:
		return {}
	var foot := ClaimCase.foot_of(GameState, who)
	var nearest := {}
	var best := INF
	for slot: int in left:
		var at := left[slot]
		if foot.distance_to(at) < best and OldShapes.near(GameState, who, at):
			best = foot.distance_to(at)
			nearest = {"at": ForageView._ground(at), "wash": slot, "action": &"interact", "verb": PROMPT}
	return nearest

func _process(delta: float) -> void:
	# A guest can hear the morning's news before its own clock turns.
	if day != GameClock.get_day_index():
		refresh()
	_age += delta
	for slot: int in _shown:
		var rack := _shown[slot]
		var pinned := 0
		var other := 0
		var loose := -1
		var active := false
		for play: Dictionary in CoopWalkers.gathering.values():
			var find: Dictionary = play.find
			if not find.has("wash") or find.at != Vector2(rack.position.x, rack.position.z):
				continue
			active = true
			if find.reverse:
				other = maxi(other, find.wash)
			else:
				pinned = maxi(pinned, find.wash)
			if find.hat != "":
				loose = rack.pieces.size() - 1 - find.wash if find.reverse else find.wash
		if not active and slot not in left:
			pinned = rack.pieces.size()
		rack.flutter(0.0 if GameSettings.reduced_effects() else _age, pinned, other, loose)
