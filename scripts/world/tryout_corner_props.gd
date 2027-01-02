class_name TryoutCornerProps
extends Node3D
## Nettie Larkspur's Try-Out Corner at Station Square, as it stands on the farm: Nettie, her workbench
## with the book of inventions, the crate, and the rack of hooks with the bell. The inventions of
## slices 1130 and after are its children. Sizes and tints are [PLACEHOLDER].

const SIGN := "TRY-OUT CORNER"
const WOOD := Color("#a8714f")
const WOOD_LIT := Color("#c98f66")
const WOOD_DARK := Color("#7b4f3c")
const TEAL := Color("#3f8f93")
const TEAL_DARK := Color("#2c6b72")
const CREAM := Color("#ffedbd")
const PAPER := Color("#fff8e6")
const CORAL := Color("#e0705f")
const GOLD := Color("#e8b94e")
const INK := Color("#4a3d4f")
const STEEL := Color("#aab4c4")
const SAND := Color("#e6bf86")

const BENCH_TOP_M: float = 0.84
const RACK_WIDE_M: float = 1.76
const HOOKS_ACROSS: int = 8
const HOOK_ROWS: int = 5
const HOOK_GAP := Vector2(0.205, 0.27)
const HOOK_TOP_M: float = 1.72
const BOARD_FRONT: float = -0.045
const SLOTS_ACROSS: int = 5
const SLOT := Vector2(0.222, 0.32)
const CRATE_TURN: float = 100.0

var nettie: NpcFigure
var beetles: BrushBeetles
var umbrellas: SquareUmbrellas
var washer: BootWasher
var helpers: HelperLine
var _stand: Node3D
var _bench: Node3D
var _crate: Node3D
var _rack: Node3D
var _few: Node3D
var _many: Node3D
var _bell: Node3D
var _solids: Array[StaticBody3D] = []
var _look_at: Variant = null
var _look_left_s: float = 0.0
var _stage: String = ""
var _ring_s: float = INF
var _pending: bool = false


func _ready() -> void:
	name = "TryoutCorner"
	_rack = ClaimPatch._piece(self, "Rack", TryoutCorner.RACK, QuillShip.FACE_VIEW_DEG)
	RoundKit.node(_rack, "Board", "tryout_rack", _draw_rack)
	_few = RoundKit.node(_rack, "FewHooks", "tryout_hooks_few", _draw_hooks.bind(1))
	_many = RoundKit.node(_rack, "ManyHooks", "tryout_hooks_many", _draw_hooks.bind(HOOK_ROWS))
	_bell = RoundKit.node(_rack, "Bell", "tryout_bell", _draw_bell, Vector3(-1.02, 1.8, -0.06))
	_bench = ClaimPatch._piece(self, "Bench", TryoutCorner.BENCH, QuillShip.FACE_VIEW_DEG)
	RoundKit.node(_bench, "Bench", "tryout_bench", _draw_bench)
	RoundKit.node(_bench, "Book", "tryout_book", _draw_book)
	RoundKit.node(_bench, "Things", "tryout_things", _draw_things)
	_crate = ClaimPatch._piece(self, "Crate", TryoutCorner.CRATE, CRATE_TURN)
	RoundKit.node(_crate, "Crate", "tryout_crate", _draw_crate)
	_stand = ClaimPatch._piece(self, "Nettie", TryoutCorner.NETTIE_AT, QuillShip.FACE_VIEW_DEG)
	nettie = NpcFigure.make(TryoutCorner.NETTIE, true)
	_stand.add_child(nettie)
	CuteLook.add_blob_shadow(_stand, Vector2(0.38, 0.36))
	CuteLook.add_blob_shadow(_bench, Vector2(0.75, 0.5))
	CuteLook.add_blob_shadow(_crate, Vector2(0.66, 0.46))
	CuteLook.add_blob_shadow(_rack, Vector2(1.0, 0.4))
	for part: Array in [[_stand, Vector3(0.5, 1.4, 0.5)], [_bench, Vector3(1.2, 0.9, 0.62)], [_crate, Vector3(1.2, 0.4, 0.75)], [_rack, Vector3(1.8, 1.9, 0.3)]]:
		var solid: StaticBody3D = ClaimPatch.solid(part[0], part[1])
		solid.collision_layer = 0
		_solids.append(solid)
	var sign_label := ZoomLabel.new()
	sign_label.font_size = 44
	sign_label.pixel_size = 0.012
	ZoomLabel.dress(sign_label, CREAM)
	sign_label.add_to_group(ZoomLabel.GROUP)
	sign_label.text = SIGN
	sign_label.position = Vector3(0, 2.35, 0)
	_rack.add_child(sign_label)
	beetles = BrushBeetles.new()
	beetles.crate_slot = crate_slot
	beetles.rack_slot = rack_slot
	add_child(beetles)
	umbrellas = SquareUmbrellas.new()
	add_child(umbrellas)
	washer = BootWasher.new()
	add_child(washer)
	helpers = HelperLine.new()
	add_child(helpers)
	GameState.npc_moods_changed.connect(_mood)
	GameState.side_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameState.gem_pouch_changed.connect(_post)
	GameClock.day_started.connect(func(_day: int) -> void: _post())
	GuestMorning.watch(self, _post)
	_mood()
	_stage = BeetleQuest.row_of(GameState).stage
	refresh()


func _mood() -> void:
	nettie.set_mood(NpcTalk.mood_of(TryoutCorner.NETTIE))


## Nettie isn't here while she shows a small game somewhere else on the farm.
func _post() -> void:
	var here: bool = not ShownFirst.visiting(GameState, TryoutCorner.NETTIE)
	if here == _stand.visible:
		return
	_stand.visible = here
	_solids[0].collision_layer = 0
	set_physics_process(true)


func refresh() -> void:
	_post()
	var stage: String = BeetleQuest.row_of(GameState).stage
	_many.visible = stage in ["hooks", "home", "chosen"]
	_few.visible = not _many.visible
	if stage == "home" and _stage == "hooks":
		_ring_s = 0.0
	_stage = stage


func _process(delta: float) -> void:
	_look_left_s -= delta
	if _look_left_s <= 0.0:
		_look_left_s = ClaimPatch.LOOK_EVERY_S
		_look_at = ClaimPatch.nearest_player(TryoutCorner.NETTIE_AT)
	ClaimPatch.turn_to(_stand, _look_at, delta)
	if _ring_s < INF:
		_ring_s += delta
		_bell.rotation.x = 0.7 * exp(-_ring_s * 0.9) * sin(_ring_s * 11.0)
		if _ring_s > 5.0:
			_ring_s = INF
			_bell.rotation.x = 0.0


## Each is solid once nobody is standing in it: an old save may have left somebody here.
func _physics_process(_delta: float) -> void:
	for solid: StaticBody3D in _solids:
		if solid.collision_layer == 0 and (solid != _solids[0] or _stand.visible) and QuillShip.is_clear(solid):
			solid.collision_layer = 1
	set_physics_process(_solids.any(func(solid: StaticBody3D) -> bool:
		return solid.collision_layer == 0 and (solid != _solids[0] or _stand.visible)))


# --- Where the beetles go ---------------------------------------------------------

## The `nth` place in the crate. A beetle lies on its back there.
func crate_slot(nth: int) -> Transform3D:
	@warning_ignore("integer_division")
	var row: int = nth / SLOTS_ACROSS % 2
	var at := Vector3((nth % SLOTS_ACROSS - 2) * SLOT.x, 0.27, (row - 0.5) * SLOT.y)
	return _crate.transform * Transform3D(Basis.from_euler(Vector3(0, 0, PI)), at)


## The `nth` hook. A beetle hangs there with its head up and its back to the square.
func rack_slot(nth: int) -> Transform3D:
	var at: Vector3 = _hook(nth)
	return _rack.transform * Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), at + Vector3(0, -0.12, -0.02))


static func _hook(nth: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3((nth % HOOKS_ACROSS - 3.5) * -HOOK_GAP.x, HOOK_TOP_M - nth / HOOKS_ACROSS * HOOK_GAP.y, BOARD_FRONT)


# --- What E does here -------------------------------------------------------------

func target() -> Dictionary:
	if not CoopWalkers.on_foot() or GameState.standing_at(GameState.local_player_id) == null:
		return {}
	var foot: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	var id: int = beetles.nearest(foot)
	if id >= 0:
		return {"at": beetles.beetles[id].position + Vector3.UP * 0.5, "verb": "Catch the beetle", "action": &"interact", "tryout": id}
	# Each later invention has its own thing to use, and the nearest of them and Nettie gets the key.
	var out := {}
	var near: float = INF
	for thing: Node in [umbrellas, washer, helpers]:
		var found: Dictionary = thing.target()
		if not found.is_empty() and foot.distance_to(Vector2(found.at.x, found.at.z)) < near:
			out = found
			near = foot.distance_to(Vector2(found.at.x, found.at.z))
	var to_nettie: float = foot.distance_to(TryoutCorner.NETTIE_AT)
	if not _stand.visible or to_nettie > TryoutCorner.TALK_M or to_nettie > near:
		return out
	return {"at": _stand.position + Vector3.UP * 1.2, "verb": "Talk to Nettie", "action": &"interact", "tryout": -1}


## E on a target: what is said, for the log, or "" once Nettie's page is open.
func use(aimed: Dictionary, parent: Node) -> String:
	if aimed.has("meter"):
		return await umbrellas.use(aimed)
	if aimed.has("washer"):
		return await washer.use(aimed, parent)
	if aimed.has("joint"):
		return await helpers.use(aimed)
	if aimed.tryout < 0:
		var quest: String = TryoutCorner.page_for(GameState)
		if quest == "":
			var words: String = TryoutCorner.small_talk(GameState)
			SideCardUI.open_words(parent, "Nettie", words)
			return "NETTIE: " + words
		SideCardUI.open_for(parent, quest, TryoutCorner.card(quest))
		return ""
	if _pending:
		return ""
	_pending = true
	var reply: Variant = await FarmCommands.request(&"side_answer", [BeetleQuest.ID, -1.0 - aimed.tryout])
	_pending = false
	return WellUI.said_by(reply)


# --- The furniture ----------------------------------------------------------------

## Fronts face -Z. A board between two round posts, with a little roof and a shelf for lamps.
static func _draw_rack(kit: RoundKit) -> void:
	kit.box(Vector3(RACK_WIDE_M, 1.5, 0.05), TEAL, Vector3(0, 1.2, 0), Vector3.ZERO, 0.02, 0.015)
	for i: int in 7:
		kit.rod(Vector3(-RACK_WIDE_M * 0.5 + 0.03, 0.56 + i * 0.215, BOARD_FRONT + 0.016), Vector3(RACK_WIDE_M * 0.5 - 0.03, 0.56 + i * 0.215, BOARD_FRONT + 0.016), 0.007, TEAL_DARK, 6)
	for side: float in [-1.0, 1.0]:
		kit.lathe([Vector2(0.10, 0), Vector2(0.105, 0.04), Vector2(0.065, 0.09), Vector2(0.055, 1.0), Vector2(0.055, 1.95), Vector2(0.075, 1.98), Vector2(0.075, 2.02), Vector2(0.0, 2.03)] as Array[Vector2],
			[WOOD_DARK, WOOD_DARK, WOOD, WOOD, GOLD, GOLD, GOLD] as Array[Color], Vector3(side * 0.9, 0, 0), Vector3.ZERO, 14)
		kit.ball(Vector3.ONE * 0.13, CORAL, Vector3(side * 0.9, 2.07, 0), Vector3.ZERO, 14)
	kit.box(Vector3(RACK_WIDE_M + 0.16, 0.07, 0.26), WOOD_LIT, Vector3(0, 1.98, -0.05), Vector3.ZERO, 0.05, 0.025)
	# The bell's arm, and a striped awning edge under the roof.
	kit.tube(RoundKit.curve([Vector3(-0.9, 1.9, 0), Vector3(-0.98, 1.95, -0.04), Vector3(-1.02, 1.86, -0.06)] as Array[Vector3], 4), 0.018, INK, 8)
	for i: int in 11:
		kit.ball(Vector3(0.17, 0.11, 0.04), CREAM if i % 2 else CORAL, Vector3((i - 5) * 0.165, 1.935, -0.165), Vector3.ZERO, 12)


static func _draw_hooks(kit: RoundKit, rows: int) -> void:
	for nth: int in rows * HOOKS_ACROSS:
		var at: Vector3 = _hook(nth)
		kit.can(0.02, 0.02, 0.014, WOOD_LIT, at + Vector3(0, 0.025, 0.012), Vector3(-90, 0, 0), 10)
		kit.tube([at + Vector3(0, 0.025, 0), at + Vector3(0, 0.005, -0.045), at + Vector3(0, -0.012, -0.05), at + Vector3(0, 0.018, -0.075)] as Array[Vector3], 0.008, GOLD, 6)


static func _draw_bell(kit: RoundKit) -> void:
	kit.lathe([Vector2(0.088, -0.16), Vector2(0.094, -0.15), Vector2(0.074, -0.12), Vector2(0.06, -0.06), Vector2(0.045, -0.02), Vector2(0.0, 0.0)] as Array[Vector2],
		[GOLD, GOLD, GOLD, GOLD, Color("#f6d479")] as Array[Color], Vector3.ZERO, Vector3.ZERO, 18)
	kit.ball(Vector3.ONE * 0.045, INK, Vector3(0, -0.165, 0), Vector3.ZERO, 10)
	kit.rod(Vector3(0, -0.18, 0), Vector3(0, -0.36, 0), 0.008, CORAL, 6)
	kit.ball(Vector3(0.04, 0.05, 0.04), CORAL, Vector3(0, -0.37, 0), Vector3.ZERO, 10)


## A stout bench on turned legs, with a drawer and a shelf under it.
static func _draw_bench(kit: RoundKit) -> void:
	kit.box(Vector3(1.24, 0.09, 0.64), WOOD_LIT, Vector3(0, BENCH_TOP_M - 0.045, 0), Vector3.ZERO, 0.08, 0.03)
	kit.box(Vector3(1.08, 0.16, 0.5), CORAL, Vector3(0, BENCH_TOP_M - 0.17, 0), Vector3.ZERO, 0.05, 0.02)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.06, 0.05, 0.05), GOLD, Vector3(side * 0.26, BENCH_TOP_M - 0.17, -0.265), Vector3.ZERO, 10)
		for front: float in [-1.0, 1.0]:
			kit.lathe([Vector2(0.06, 0), Vector2(0.065, 0.04), Vector2(0.04, 0.08), Vector2(0.056, 0.3), Vector2(0.042, 0.56), Vector2(0.055, 0.6), Vector2(0.05, 0.64)] as Array[Vector2],
				[WOOD_DARK, WOOD_DARK, WOOD, WOOD, WOOD, WOOD_DARK] as Array[Color], Vector3(side * 0.5, 0, front * 0.22), Vector3.ZERO, 12)
	kit.rod(Vector3(0, BENCH_TOP_M - 0.1, -0.252), Vector3(0, BENCH_TOP_M - 0.24, -0.252), 0.006, WOOD_DARK, 6)
	kit.box(Vector3(1.04, 0.045, 0.46), WOOD, Vector3(0, 0.2, 0), Vector3.ZERO, 0.05, 0.015)
	# On the shelf: a tin of parts, and a wheel somebody meant to come back for.
	kit.can(0.11, 0.11, 0.15, TEAL, Vector3(-0.28, 0.225, -0.05), Vector3.ZERO, 16)
	kit.can(0.118, 0.118, 0.03, CREAM, Vector3(-0.28, 0.37, -0.05), Vector3.ZERO, 16)
	kit.ring(0.12, 0.038, INK, Vector3(0.24, 0.3, -0.06), Vector3(72, 20, 0), 20)
	kit.can(0.045, 0.045, 0.05, GOLD, Vector3(0.24, 0.285, -0.05), Vector3(72, 20, 0), 12)


## The book of inventions: as thick as a loaf, open on a page with a drawing of a beetle.
static func _draw_book(kit: RoundKit) -> void:
	kit.frame = Transform3D(Basis.from_euler(Vector3(0.16, 0.0, 0)), Vector3(0.1, BENCH_TOP_M + 0.055, -0.04))
	kit.box(Vector3(0.58, 0.025, 0.4), CORAL.darkened(0.18), Vector3(0, -0.025, 0), Vector3.ZERO, 0.03, 0.01)
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for z: float in [-0.18, 0.18]:
			var row := PackedVector3Array()
			for j: int in 9:
				var u: float = j / 8.0
				row.append(Vector3(side * u * 0.265, 0.012 + 0.05 * sin(PI * minf(u * 1.15 + 0.12, 1.0)) , z))
			rows.append(row)
		kit.skin(rows, [PAPER] as Array[Color], false, RoundKit.MATTE, false, true)
		for edge: int in 3:
			kit.box(Vector3(0.25, 0.012, 0.35), CREAM if edge % 2 else PAPER, Vector3(side * 0.135, -0.008 + edge * 0.011, 0), Vector3.ZERO, 0.01, 0.003)
	# Lines of writing on the left, and the beetle on the right.
	for i: int in 6:
		kit.rod(Vector3(0.05, 0.066, -0.12 + i * 0.045), Vector3(0.21 - 0.05 * (i % 3), 0.06, -0.12 + i * 0.045), 0.004, INK, 5)
	kit.ball(Vector3(0.11, 0.012, 0.14), BrushBeetles.SHELLS[0], Vector3(-0.13, 0.064, 0.01), Vector3.ZERO, 14)
	kit.ball(Vector3(0.07, 0.012, 0.055), INK, Vector3(-0.13, 0.064, -0.07), Vector3.ZERO, 12)
	for side: float in [-1.0, 1.0]:
		for i: int in 3:
			kit.rod(Vector3(-0.13 + side * 0.05, 0.064, -0.03 + i * 0.04), Vector3(-0.13 + side * 0.085, 0.064, -0.045 + i * 0.045), 0.003, INK, 5)
	kit.tube(RoundKit.curve([Vector3(0.01, 0.03, 0.16), Vector3(0.02, 0.02, -0.19), Vector3(0.03, -0.03, -0.25)] as Array[Vector3], 4), 0.008, GOLD, 6)
	kit.frame = Transform3D.IDENTITY


## Paint pots, brushes in a jar, a vise with a spring in it, and a bucket of sand in case of fire.
static func _draw_things(kit: RoundKit) -> void:
	for pot: Array in [[Vector3(-0.42, BENCH_TOP_M, -0.16), BrushBeetles.DOT], [Vector3(-0.50, BENCH_TOP_M, 0.02), BrushBeetles.SHELLS[1]], [Vector3(-0.35, BENCH_TOP_M, 0.02), BrushBeetles.SHELLS[4]]]:
		kit.can(0.055, 0.055, 0.085, STEEL, pot[0], Vector3.ZERO, 14)
		kit.ring(0.05, 0.009, CREAM, pot[0] + Vector3(0, 0.086, 0), Vector3.ZERO, 14)
		kit.can(0.045, 0.045, 0.01, pot[1], pot[0] + Vector3(0, 0.08, 0), Vector3.ZERO, 14)
		kit.ball(Vector3(0.03, 0.06, 0.012), pot[1], pot[0] + Vector3(0.01, 0.06, -0.054), Vector3.ZERO, 8)
	kit.can(0.06, 0.068, 0.13, TEAL, Vector3(-0.42, BENCH_TOP_M, 0.2), Vector3.ZERO, 14)
	for i: int in 4:
		var lean := Vector3(0.045, 0, 0).rotated(Vector3.UP, i * 1.6)
		var from := Vector3(-0.42, BENCH_TOP_M + 0.06, 0.2)
		kit.rod(from + lean * 0.3, from + lean + Vector3(0, 0.17 + 0.03 * (i % 2), 0), 0.009, WOOD_LIT, 6)
		kit.ball(Vector3(0.028, 0.06, 0.028), BrushBeetles.SHELLS[i], from + lean * 1.1 + Vector3(0, 0.2 + 0.03 * (i % 2), 0), Vector3.ZERO, 8)
	var vise := Vector3(0.48, BENCH_TOP_M, -0.02)
	kit.can(0.07, 0.05, 0.07, INK, vise, Vector3.ZERO, 14)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 0.11, 0.15), STEEL, vise + Vector3(side * 0.055, 0.12, 0), Vector3.ZERO, 0.015, 0.012)
	kit.rod(vise + Vector3(0.05, 0.1, 0), vise + Vector3(0.17, 0.1, 0), 0.014, INK, 8)
	kit.rod(vise + Vector3(0.17, 0.05, 0), vise + Vector3(0.17, 0.15, 0), 0.009, GOLD, 6)
	var coil: Array[Vector3] = []
	for i: int in 41:
		coil.append(vise + Vector3(cos(i * 0.9) * 0.03, 0.15 + i * 0.0035, sin(i * 0.9) * 0.03))
	kit.tube(coil, 0.006, GOLD, 5)
	var pail := Vector3(0.84, 0, 0.0)
	kit.can(0.12, 0.155, 0.26, CORAL, pail, Vector3.ZERO, 18)
	kit.ring(0.152, 0.014, CREAM, pail + Vector3(0, 0.255, 0), Vector3.ZERO, 18)
	kit.ball(Vector3(0.28, 0.11, 0.28), SAND, pail + Vector3(0, 0.25, 0), Vector3.ZERO, 14)
	kit.tube(RoundKit.curve([pail + Vector3(-0.15, 0.24, 0), pail + Vector3(-0.1, 0.17, -0.15), pail + Vector3(0.1, 0.17, -0.15), pail + Vector3(0.15, 0.24, 0)] as Array[Vector3], 4), 0.009, INK, 6)


## Open at the top, with ten places lined with cloth.
static func _draw_crate(kit: RoundKit) -> void:
	kit.box(Vector3(1.16, 0.12, 0.7), WOOD_DARK, Vector3(0, 0.1, 0), Vector3.ZERO, 0.04, 0.02)
	for nth: int in 10:
		@warning_ignore("integer_division")
		var at := Vector3((nth % SLOTS_ACROSS - 2) * SLOT.x, 0.162, (nth / SLOTS_ACROSS - 0.5) * SLOT.y)
		kit.box(Vector3(SLOT.x - 0.015, 0.03, SLOT.y - 0.015), CREAM, at, Vector3.ZERO, 0.05, 0.014)
	for side: float in [-1.0, 1.0]:
		for board: int in 2:
			kit.box(Vector3(1.24, 0.115, 0.045), WOOD_LIT if board else WOOD, Vector3(0, 0.1 + board * 0.13, side * 0.36), Vector3.ZERO, 0.02, 0.015)
			kit.box(Vector3(0.045, 0.115, 0.68), WOOD if board else WOOD_LIT, Vector3(side * 0.6, 0.1 + board * 0.13, 0), Vector3.ZERO, 0.02, 0.015)
		kit.tube(RoundKit.curve([Vector3(side * 0.62, 0.24, -0.12), Vector3(side * 0.68, 0.18, -0.06), Vector3(side * 0.68, 0.18, 0.06), Vector3(side * 0.62, 0.24, 0.12)] as Array[Vector3], 4), 0.016, GOLD, 8)
		for end: float in [-1.0, 1.0]:
			kit.box(Vector3(0.07, 0.3, 0.07), WOOD_DARK, Vector3(side * 0.585, 0.155, end * 0.345), Vector3.ZERO, 0.02, 0.015)
	for i: int in 4:
		kit.box(Vector3(0.012, 0.07, 0.66), WOOD_LIT, Vector3((i - 1.5) * SLOT.x, 0.2, 0), Vector3.ZERO, 0.004, 0.004)
	kit.box(Vector3(1.12, 0.07, 0.012), WOOD_LIT, Vector3(0, 0.2, 0), Vector3.ZERO, 0.004, 0.004)
