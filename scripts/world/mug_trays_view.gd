class_name MugTraysView
extends Node3D

const WOOD := Color("b96542")
const HONEY := Color("eda65e")
const INK := Color("483350")
const CREAM := Color("fff1d2")
const CLAY := [Color("ffa980"), Color("85d6cf"), Color("ffc85e"), Color("c6a1e9")]
const SIZE := Vector3(1.14, 0.1, 0.68)
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var day: int
var _shown: Dictionary = {}

func _ready() -> void:
	for changed: Signal in [GameState.mug_trays_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, MugTrays.COUNT, func() -> Dictionary: return KnockStones.today(GameState.mug_trays, day),
		func(slot: int) -> Node3D: return _shown.get(slot, {}).get("node"))
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	left.clear()
	var done: Array = KnockStones.today(GameState.mug_trays, day).get("done", {}).get(GameState.local_player_id, [])
	for slot: int in MugTrays.COUNT:
		var at := MugTrays.place(GameState, slot, day)
		var row := MugCall.deal(GameState.world_seed, day, slot)
		var helped := slot in done
		if at.is_finite() and not helped:
			left[slot] = at
		var pos := ForageView._ground(at) if at.is_finite() else Vector3.INF
		var key := [pos, row.id, helped]
		if _shown.get(slot, {}).get("key") == key:
			continue
		if slot in _shown:
			_shown[slot].node.hide()
			_shown[slot].node.queue_free()
			_shown.erase(slot)
		if not at.is_finite():
			continue
		var stand := RoundKit.node(self, "Mugs", "mug_tray", tray, pos, Vector3(0, 45, 0))
		_shown[slot] = {"key": key, "node": stand}
		_card(stand, "Lost mugs", Vector3(0, 0.65, 0.36), 0.6)
		for i: int in row.mugs.size():
			var p := Vector3((i - (row.mugs.size() - 1) * 0.5) * 0.264, 0.77, -0.095)
			if helped and row.calls.any(func(c: Dictionary) -> bool: return int(c.right) == i + 1):
				if int(row.calls[0].right) == i + 1:
					_card(stand, "Thanks!", p + Vector3.UP * 0.1, 0.29)
				continue
			var cup := make(stand, row, i)
			cup.position = p
			cup.rotation.y = -0.44 if i == 1 else 0.07
			cup.scale *= 0.71
	gone.tidy(true)

func target() -> Dictionary:
	var who := GameState.local_player_id
	var foot := ClaimCase.foot_of(GameState, who)
	var nearest := {}
	var best := INF
	for slot: int in left:
		var at := left[slot]
		if foot.distance_to(at) < best and OldShapes.near(GameState, who, at):
			best = foot.distance_to(at)
			nearest = {"at": ForageView._ground(at), "mug": slot, "action": &"interact", "verb": "Someone's left a mug. Find out whose."}
	return nearest

static func _card(parent: Node3D, words: String, p: Vector3, width: float) -> void:
	var card := RoundKit.node(parent, "Card", "mug_" + words, func(k: RoundKit) -> void:
		k.box(Vector3(width, 0.19, 0.022), CREAM), p, Vector3(-19, 0, -4))
	var label := Label3D.new()
	label.font = NotebookUI.hand_font()
	label.text = words
	label.font_size = 64
	label.pixel_size = width / 268
	label.outline_size = 0
	label.modulate = INK
	label.position.z = 0.014
	card.add_child(label)

static func tray(k: RoundKit) -> void:
	k.can(0.31, 0.21, 0.68, WOOD)
	for i: int in 9:
		var a := TAU * i / 9
		k.rod(Vector3(cos(a), 0, sin(a)) * 0.255 + Vector3.UP * 0.1,
			Vector3(cos(a), 0, sin(a)) * 0.22 + Vector3.UP * 0.63, 0.035, WOOD.lightened(0.16))
	k.box(SIZE, HONEY, Vector3.UP * 0.72, Vector3.ZERO, 0.12)
	k.box(SIZE - Vector3(0.06, 0.04, 0.06), WOOD, Vector3.UP * 0.66)
	for side: int in [-1, 1]:
		k.box(Vector3(1.03, 0.07, 0.04), WOOD, Vector3(0, 0.782, side * 0.31))
		k.box(Vector3(0.04, 0.07, 0.56), WOOD, Vector3(side * 0.54, 0.782, 0))
	var bell := Vector3(0.36, 0.77, 0.16)
	k.can(0.123, 0.12, 0.05, INK, bell)
	k.ball(Vector3(0.21, 0.17, 0.21), ScopeTheme.GOLD, bell + Vector3.UP * 0.06)
	k.can(0.021, 0.024, 0.06, INK, bell + Vector3.UP * 0.12)
	k.can(0.045, 0.04, 0.03, CREAM, bell + Vector3.UP * 0.17)

static func make(parent: Node3D, row: Dictionary, i: int) -> MeshInstance3D:
	var cup := RoundKit.node(parent, "Mug", "cup_%s_%d" % [row.id, i], pottery.bind(row.mugs[i], CLAY[i]))
	if row.has("sizes"):
		cup.scale *= MugCall.SCALE[row.sizes[i]]
	if row.rarity == "legendary" and row.calls[0].right == i + 1:
		cup.scale *= 1.28
		var tiny := MeshInstance3D.new()
		tiny.mesh = cup.mesh
		tiny.scale *= 0.35
		tiny.position.y = 0.05
		cup.add_child(tiny)
	return cup

static func height(body: String) -> float:
	return 0.3 if body == "tall" else (0.17 if body == "squat" else 0.24)

static func rim(body: String) -> float:
	return 0.13 if body == "squat" else 0.107

static func foot(body: String) -> float:
	return 0.067 if body == "tapered" else rim(body)

static func pottery(k: RoundKit, f: Array, clay: Color) -> void:
	var h := height(f[0])
	var r := rim(f[0])
	var b := foot(f[0])
	var mid := (r + b) * 0.5
	# Keep the rim and both walls on the same rings so the glaze meets cleanly.
	k.lathe([Vector2(0, 0.014), Vector2(b * 0.77, 0.014), Vector2(b, 0.037), Vector2(r, h - 0.016),
			Vector2(r + 0.004, h - 0.008), Vector2(r, h), Vector2(r - 0.014, h),
			Vector2(r - 0.02, h - 0.008), Vector2(b - 0.02, 0.04), Vector2(0, 0.04)],
			[clay, clay, clay, CREAM, CREAM, CREAM, CREAM, clay.darkened(0.24), clay.darkened(0.24)])
	k.ring(b * 0.79, 0.012, CREAM, Vector3(0.003, 0.013, 0))
	for side: int in ([-1, 1] if f[1] == "double" else [1]):
		var handle: Array[Vector3] = []
		if f[1] == "square":
			for x: Vector2 in [Vector2(0.88, 0.24), Vector2(1.63, 0.24), Vector2(1.63, 0.77), Vector2(0.88, 0.77)]:
				handle.append(Vector3(x.x * side * mid, x.y * h, 0))
		else:
			for j: int in 15:
				var a := lerpf(-1.87, 1.87, j / 14.0)
				handle.append(Vector3(side * (mid + 0.066 * cos(a)), h * (0.5 + 0.29 * sin(a)), 0))
		k.tube(handle, 0.019, clay.darkened(0.16), 9)
	var p := Vector3(0, h * 0.52, mid)
	match f[2]:
		"stripe":
			k.ring(mid, 0.012, INK, Vector3.UP * p.y, Vector3.ZERO, 16, RoundKit.MATTE, 1.65)
		"leaf":
			k.ball(Vector3(0.068, 0.115, 0.027), INK, p, Vector3(-9, 0, -38))
			k.rod(p + Vector3(-0.04, -0.04, 0.013), p + Vector3(0.021, 0.022, 0.013), 0.005, CREAM)
		"rocket":
			k.ball(Vector3(0.06, 0.112, 0.03), INK, p)
			for side: int in [-1, 1]:
				k.ball(Vector3(0.028, 0.064, 0.027), INK, p + Vector3(side * 0.028, -0.023, -0.003), Vector3(0, 0, side * 34))
			k.ball(Vector3.ONE * 0.026, CREAM, p + Vector3(0, 0.014, 0.014))
			k.ball(Vector3(0.024, 0.04, 0.02), ScopeTheme.GOLD, p + Vector3.DOWN * 0.052)
	k.can(b * 0.71, b * 0.71, 0.013, CREAM, Vector3.UP * 0.005)
	match f[3]:
		"star":
			for j: int in 5:
				var a := TAU * j / 5
				k.rod(Vector3.ZERO, Vector3(sin(a), 0, cos(a)) * b * 0.51, b * 0.108, INK)
		"line":
			k.rod(Vector3.LEFT * b * 0.54, Vector3.RIGHT * b * 0.54, b * 0.12, INK)
		"circle":
			k.ring(b * 0.41, b * 0.085, INK)
