class_name BrushBeetles
extends Node3D
## Bram's wind-up brush beetles out in the colony (slice 1130), and the heaps of dust they sweep
## together. BeetleQuest says where each one is from the clock, so everybody sees the same ones. Here a
## beetle also walks out of the crate, jumps into it, and runs home to its hook on the rack.
## Sizes and tints are [PLACEHOLDER].

const SHELLS: Array[Color] = [Color("#d8574b"), Color("#f0b23f"), Color("#3f9aa0"), Color("#9a5fa8"), Color("#7fae4e")]
const SHELLS_DARK: Array[Color] = [Color("#a83c3c"), Color("#c98a2b"), Color("#2c747c"), Color("#74427f"), Color("#5b8539")]
const WOOD := Color("#a8714f")
const BRISTLE := Color("#f0dcae")
const BRISTLE_DARK := Color("#d3b47e")
const FACE := Color("#4a3d4f")
const WIRE := Color("#5d5364")
const BRASS := Color("#e8b94e")
const WHITE := Color("#fffaf0")
const DOT := Color("#2f7fd6")
const DUST := Color("#d98a63")
const DUST_LIT := Color("#eaa77f")

const WALK_M_S: float = 2.5
const RUN_M_S: float = 5.0
## A beetle with a heap further off than this is seen leaving, and then it is there.
const FAR_M: float = 20.0
const LEAVING_S: float = 4.0
const HOP_S: float = 0.35
const HOP_M: float = 0.5
const SEEN_M: float = 60.0
## Out on the ground they are big enough to spot from across the square.
const RUN_SCALE: float = 1.3
const CRATE_SCALE: float = 0.6
const RACK_SCALE: float = 0.55

var beetles: Array[Node3D] = []
## "run", "crate", "rack" or "gone", for each.
var modes: Array[String] = []
## The ids in the crate, in the order they were caught.
var crated: Array[int] = []
var crate_slot: Callable
var rack_slot: Callable
var _keys: Array[Node3D] = []
var _legs: Array[Array] = []
var _dots: Array[Node3D] = []
var _heaps: Array[Node3D] = []
## Seconds since each beetle's mode changed.
var _since: Array[float] = []
var _hop_from: Array[Vector3] = []
## The hook of each beetle that rests: side by side from the top.
var _hooks: Array[int] = []
var _time: float = 0.0
var _ready_once: bool = false


func _ready() -> void:
	name = "BrushBeetles"
	for id: int in BeetleQuest.COUNT:
		_beetle(id)
	for i: int in BeetleQuest.HEAPS.size():
		var heap: Node3D = ClaimPatch._piece(self, "Heap%d" % i, BeetleQuest.HEAPS[i], i * 50.0)
		RoundKit.node(heap, "Dust", "beetle_heap_%d" % (i % 3), _draw_heap.bind(i % 3))
		_heaps.append(heap)
	GameState.side_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	GameState.farm_loaded.connect(_again)
	refresh()


func _again() -> void:
	_ready_once = false
	refresh()


func _beetle(id: int) -> void:
	var beetle := Node3D.new()
	beetle.name = "Beetle%d" % id
	add_child(beetle)
	var tint: int = id % SHELLS.size()
	RoundKit.node(beetle, "Shell", "brush_beetle_%d" % tint, _draw_beetle.bind(tint))
	var legs: Array[Node3D] = []
	for side: int in 2:
		legs.append(RoundKit.node(beetle, "Legs%d" % side, "brush_beetle_legs_%d" % side, _draw_legs.bind(side)))
	_legs.append(legs)
	_keys.append(RoundKit.node(beetle, "Key", "brush_beetle_key", _draw_key, Vector3(0, 0.25, -0.03)))
	var dot: Node3D = RoundKit.node(beetle, "BlueDot", "brush_beetle_dot", func(kit: RoundKit) -> void:
		kit.can(0.06, 0.06, 0.012, DOT, Vector3(0, 0.043, 0), Vector3.ZERO, 16))
	_dots.append(dot)
	beetles.append(beetle)
	modes.append("gone")
	_since.append(INF)
	_hop_from.append(Vector3.ZERO)
	_hooks.append(0)


## A scrubbing brush for a body, with its bristles down and a round painted back. Its head is at +Z.
static func _draw_beetle(kit: RoundKit, tint: int) -> void:
	kit.box(Vector3(0.25, 0.055, 0.35), WOOD, Vector3(0, 0.083, -0.01), Vector3.ZERO, 0.11, 0.02)
	# The bristles stand in two rows all the way round, so there is a bare place for the dot.
	for row: int in 2:
		var many: int = 22 - row * 5
		for i: int in many:
			var way: float = TAU * (i + row * 0.5) / many
			var out := Vector3(cos(way) * (0.108 - row * 0.03), 0.06, sin(way) * (0.155 - row * 0.035) - 0.01)
			kit.rod(out, out + Vector3(cos(way) * 0.022, -0.06, sin(way) * 0.022), 0.012, BRISTLE if (i + row) % 2 else BRISTLE_DARK, 5)
	# The back: two wing cases with a seam between them, and a spot or two on each.
	kit.ball(Vector3(0.285, 0.25, 0.36), SHELLS[tint], Vector3(0, 0.125, -0.02), Vector3.ZERO, 20)
	var seam: Array[Vector3] = []
	for i: int in 11:
		var way: float = lerpf(0.42, PI - 0.06, i / 10.0)
		seam.append(Vector3(0, 0.125 + sin(way) * 0.126, -0.02 + cos(way) * 0.181))
	kit.tube(seam, 0.009, SHELLS_DARK[tint], 6)
	for side: float in [-1.0, 1.0]:
		for spot: Vector3 in [Vector3(0.095, 0.085, 0.03), Vector3(0.088, 0.078, -0.085)]:
			var on := Vector3(spot.x * side, 0, spot.z)
			var flat := Vector2(on.x / 0.1425, on.z / 0.18)
			on.y = 0.125 * sqrt(maxf(0.0, 1.0 - flat.length_squared()))
			var away := Vector3(on.x / 0.0203, on.y / 0.0156, on.z / 0.0324).normalized()
			kit.ball(Vector3(0.062, 0.012, 0.062), SHELLS_DARK[tint], on + Vector3(0, 0.125, -0.02),
				Basis(Quaternion(Vector3.UP, away)).get_euler() * 180.0 / PI, 12)
	# The head, with big eyes that look up at you.
	kit.ball(Vector3(0.19, 0.165, 0.15), FACE, Vector3(0, 0.125, 0.165), Vector3.ZERO, 16)
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * 0.052, 0.168, 0.212)
		kit.ball(Vector3(0.082, 0.09, 0.07), WHITE, eye, Vector3.ZERO, 14)
		kit.ball(Vector3(0.046, 0.054, 0.03), FACE, eye + Vector3(-side * 0.006, 0.004, 0.026), Vector3.ZERO, 12)
		kit.ball(Vector3(0.016, 0.018, 0.01), WHITE, eye + Vector3(0.008, 0.016, 0.039), Vector3.ZERO, 8)
		kit.ball(Vector3(0.032, 0.02, 0.014), Color("#e88a8a"), Vector3(side * 0.07, 0.112, 0.222), Vector3.ZERO, 8)
		var feeler: Array[Vector3] = [Vector3(side * 0.035, 0.2, 0.17), Vector3(side * 0.055, 0.27, 0.19), Vector3(side * 0.09, 0.305, 0.235)]
		kit.tube(RoundKit.curve(feeler, 4), 0.007, WIRE, 6)
		kit.ball(Vector3.ONE * 0.034, BRASS, feeler[2], Vector3.ZERO, 10)
	kit.tube([Vector3(-0.028, 0.108, 0.236), Vector3(0, 0.099, 0.24), Vector3(0.028, 0.108, 0.236)] as Array[Vector3], 0.005, WHITE, 6)


## Three of its six legs of bent wire: the two sets take turns.
static func _draw_legs(kit: RoundKit, side: int) -> void:
	for i: int in 3:
		var way: float = 1.0 if (i + side) % 2 else -1.0
		var z: float = 0.095 - i * 0.1
		var leg: Array[Vector3] = [Vector3(way * 0.11, 0.085, z), Vector3(way * 0.185, 0.125, z + 0.008), Vector3(way * 0.215, 0.012, z + 0.02)]
		kit.tube(RoundKit.curve(leg, 4), 0.011, WIRE, 6)
		kit.ball(Vector3(0.042, 0.026, 0.052), FACE, leg[2] + Vector3(way * 0.006, 0.001, 0.006), Vector3.ZERO, 8)


static func _draw_key(kit: RoundKit) -> void:
	kit.rod(Vector3(0, -0.02, 0), Vector3(0, 0.06, 0), 0.012, BRASS, 8)
	for side: float in [-1.0, 1.0]:
		kit.ring(0.034, 0.011, BRASS, Vector3(side * 0.036, 0.085, 0), Vector3(90, 0, 0), 14)


## A little hill of red dust with the rings round it that the brushes have left.
static func _draw_heap(kit: RoundKit, kind: int) -> void:
	var rows: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(0.56, -0.02), Vector2(0.52, 0.03), Vector2(0.42, 0.09), Vector2(0.28, 0.17), Vector2(0.13, 0.225), Vector2(0.0, 0.235)]:
		var row := PackedVector3Array()
		for j: int in 20:
			var way: float = j * TAU / 20.0
			var wide: float = ring.x * (1.0 + 0.08 * sin(way * 3.0 + kind * 2.0) + 0.05 * sin(way * 5.0 + kind))
			row.append(Vector3(cos(way) * wide, ring.y, sin(way) * wide))
		rows.append(row)
	kit.skin(rows, [DUST, DUST, DUST, DUST_LIT, DUST_LIT] as Array[Color])
	kit.ball(Vector3(0.26, 0.14, 0.24), DUST_LIT, Vector3(0.4, 0.02, 0.22).rotated(Vector3.UP, kind * 2.0), Vector3.ZERO, 12)
	kit.ball(Vector3(0.18, 0.1, 0.17), DUST, Vector3(-0.3, 0.02, 0.42).rotated(Vector3.UP, kind * 2.0), Vector3.ZERO, 12)
	# A bolt, and a leaf off somebody's tomatoes.
	kit.can(0.045, 0.045, 0.035, WIRE, Vector3(0.12, 0.2, 0.06), Vector3(24, 0, -20), 6)
	kit.leaf(0.17, 0.09, Color("#8fbf5a"), Vector3(-0.2, 0.17, 0.1), Vector3(0, 40, -18))
	for i: int in 3:
		kit.ring(0.84 + i * 0.27, 0.05, DUST_LIT if i % 2 else DUST, Vector3.ZERO, Vector3.ZERO, 32, RoundKit.MATTE, 0.2)


# --- Following the quest ----------------------------------------------------------

## Sets each beetle to what the saved quest says. The first time they are simply there.
func refresh() -> void:
	var row: Dictionary = BeetleQuest.row_of(GameState)
	var out: Array[int] = BeetleQuest.running(GameState)
	crated.assign(crated.filter(func(id: int) -> bool: return BeetleQuest.is_caught(row, id)))
	for id: int in BeetleQuest.COUNT:
		if BeetleQuest.is_caught(row, id) and id not in crated:
			crated.append(id)
		var mode: String = "gone"
		if id in out:
			mode = "run"
		elif id in crated:
			mode = "crate"
		elif row.stage in ["home", "chosen"]:
			mode = "rack"
		_set_mode(id, mode)
	var nth: int = 0
	for id: int in BeetleQuest.COUNT:
		if modes[id] == "rack":
			_hooks[id] = nth
			nth += 1
			if _since[id] == INF:
				_put(id, rack_slot.call(_hooks[id]), RACK_SCALE)
	var swept: bool = not BeetleQuest.offered(GameState) or row.stage in ["home", "chosen"]
	for heap: Node3D in _heaps:
		heap.visible = not swept
	_ready_once = true


func _set_mode(id: int, mode: String) -> void:
	var old: String = modes[id]
	if mode == old and _ready_once:
		return
	modes[id] = mode
	_dots[id].visible = false
	_hop_from[id] = beetles[id].position
	_since[id] = 0.0 if _ready_once and old != "gone" else INF
	if _since[id] == INF and mode == "run":
		beetles[id].position = _spot(id)
	elif old == "crate" and mode == "run":
		beetles[id].position = crate_slot.call(crated.size() + id % 6).origin


func _spot(id: int) -> Vector3:
	return ClaimPatch.ground(BeetleQuest.at(id, GameClock.elapsed_days))


func _process(delta: float) -> void:
	_time += delta
	var here: Variant = GameState.standing_at(GameState.local_player_id)
	for id: int in beetles.size():
		_since[id] += delta
		var beetle: Node3D = beetles[id]
		match modes[id]:
			"run":
				if here is Vector3 and _is_far(id, here):
					continue
				_run(id, delta)
			"crate":
				_put(id, crate_slot.call(crated.find(id)), CRATE_SCALE)
				_dots[id].visible = _in_crate_with_dot(id)
			"rack":
				if _since[id] < INF:  # One that hangs on its hook already stays as it is.
					_go_home(id, delta)
		beetle.visible = modes[id] != "gone" and (not here is Vector3 or (here as Vector3).distance_to(beetle.position) < SEEN_M)
		if beetle.visible:
			_wiggle(id)


## A beetle that nobody here can see, and that isn't on its way into view, only keeps its place.
func _is_far(id: int, here: Vector3) -> bool:
	var beetle: Node3D = beetles[id]
	var to: Vector2 = BeetleQuest.at(id, GameClock.elapsed_days)
	var me := Vector2(here.x, here.z)
	if me.distance_to(to) < SEEN_M or me.distance_to(Vector2(beetle.position.x, beetle.position.z)) < SEEN_M:
		return false
	beetle.position = Vector3(to.x, beetle.position.y, to.y)
	beetle.visible = false
	return true


## Nettie has painted the first six. Of the next ten, she found a dot under some.
func _in_crate_with_dot(id: int) -> bool:
	var stage: String = BeetleQuest.row_of(GameState).stage
	return stage in ["mark", "loose"] or (stage == "second" and BeetleQuest.has_dot(crated.find(id) + 1))


func _run(id: int, delta: float) -> void:
	var beetle: Node3D = beetles[id]
	var to: Vector3 = _spot(id)
	beetle.scale = Vector3.ONE * RUN_SCALE
	var gap := Vector2(to.x - beetle.position.x, to.z - beetle.position.z)
	if gap.length() > FAR_M and _since[id] > LEAVING_S:
		beetle.position = to
		gap = Vector2.ZERO
	var far: float = gap.length()
	var on: Vector2 = Vector2(beetle.position.x, beetle.position.z) + gap.limit_length(WALK_M_S * delta)
	beetle.position = ClaimPatch.ground(on)
	var facing: float = atan2(gap.x, gap.y) if far > 0.3 else BeetleQuest.pose(id, GameClock.elapsed_days).z
	beetle.rotation = Vector3(0, lerp_angle(beetle.rotation.y, facing, 1.0 - exp(-8.0 * delta)), 0)


## A hop into `slot`, or simply there when it was so before this page was loaded.
func _put(id: int, slot: Transform3D, size: float) -> void:
	var share: float = clampf(_since[id] / HOP_S, 0.0, 1.0)
	var beetle: Node3D = beetles[id]
	beetle.transform = slot.scaled_local(Vector3.ONE * lerpf(RUN_SCALE, size, share))
	beetle.position = _hop_from[id].lerp(slot.origin, share) + Vector3.UP * HOP_M * sin(PI * share)


## Out of wherever it was and up to the rack. Those from the other plazas come in a little later.
func _go_home(id: int, delta: float) -> void:
	var slot: Transform3D = rack_slot.call(_hooks[id])
	var beetle: Node3D = beetles[id]
	var foot := Vector2(TryoutCorner.RACK.x, TryoutCorner.RACK.y) + Vector2(0.5, 0.5)
	var at := Vector2(beetle.position.x, beetle.position.z)
	if at.distance_to(foot) > FAR_M:
		if _since[id] > 2.0 + (id - BeetleQuest.AT_THE_SQUARE) * 0.25:
			at = foot + Vector2.from_angle(id * 0.5) * 4.0
			beetle.position = ClaimPatch.ground(at)
		return
	# Once it is at the rack, `_since` counts below nothing to the end of its hop.
	if at.distance_to(foot) > 0.3 and not beetle.has_meta("hangs"):
		at = at.move_toward(foot, RUN_M_S * delta)
		beetle.scale = Vector3.ONE * RUN_SCALE
		beetle.rotation = Vector3(0, atan2(foot.x - at.x, foot.y - at.y), 0)
		beetle.position = ClaimPatch.ground(at)
		return
	if not beetle.has_meta("hangs"):
		beetle.set_meta("hangs", true)
		_hop_from[id] = beetle.position
		_since[id] = 0.0
	_put(id, slot, RACK_SCALE)
	if _since[id] >= HOP_S:
		beetle.remove_meta("hangs")
		_since[id] = INF


## The key turns and the legs go, on the ground and in the crate. On its hook a beetle has run down.
func _wiggle(id: int) -> void:
	var calm: bool = GameSettings.reduced_effects()
	var goes: bool = modes[id] == "run" or _since[id] < INF
	if modes[id] == "crate":
		goes = not calm
	if not goes:
		return
	var step: float = _time * 11.0 + id
	_keys[id].rotation.y = -_time * 3.0 - id
	for side: int in 2:
		var leg: Node3D = _legs[id][side]
		leg.rotation.y = 0.24 * sin(step + side * PI)
		leg.position.y = 0.012 * maxf(0.0, cos(step + side * PI))
	if modes[id] == "run" and not calm:
		beetles[id].rotation.z = 0.06 * sin(step)


# --- Picking one up ---------------------------------------------------------------

## The beetle nearest `foot` that can be picked up now, or -1.
func nearest(foot: Vector2) -> int:
	var row: Dictionary = BeetleQuest.row_of(GameState)
	if not BeetleQuest.offered(GameState) or row.stage not in BeetleQuest.CATCHING or BeetleQuest.is_mixing(row):
		return -1
	var best: int = -1
	var best_m: float = BeetleQuest.CATCH_M
	for id: int in beetles.size():
		var away: float = foot.distance_to(Vector2(beetles[id].position.x, beetles[id].position.z))
		if modes[id] == "run" and away <= best_m:
			best = id
			best_m = away
	return best
