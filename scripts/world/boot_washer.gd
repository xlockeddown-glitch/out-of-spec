class_name BootWasher
extends Node3D
## Roz Tandy's boot washer at the Works Yard, with the little one it was copied from beside it, and the
## foam that comes out of it (slice 1132). Everybody walks through the foam. How much there is follows
## the quest, so everybody sees the same. Sizes and tints are [PLACEHOLDER].

const SIGN := "BOOT WASHER"
const TEAL_DARK := TryoutCornerProps.TEAL_DARK
const GLASS := Color("#8fd0dc")
const FOAM := Color("#fdf6ff")
const FOAM_SHADE := Color("#d9d3f0")
## The little washer. The big one is `times` as large each way, and is drawn by the same hand.
const LITTLE := Vector3(0.45, 0.4, 0.35)
const BUBBLES: int = 14
const RISE_M_S: float = 0.32
const FALLS_PER_S: float = 0.45
## The heaps: place from the washer's own middle (x to its left, z behind it), width, and height.
const HEAPS: Array[Vector4] = [
	Vector4(0.0, -1.3, 1.5, 0.62), Vector4(-1.25, -1.15, 1.2, 0.5), Vector4(1.3, -1.25, 1.3, 0.56), Vector4(0.7, -2.35, 1.35, 0.46),
	Vector4(-0.8, -2.4, 1.4, 0.5), Vector4(-2.2, -1.8, 1.1, 0.38), Vector4(2.3, -2.1, 1.15, 0.4), Vector4(0.0, -3.4, 1.2, 0.36),
	Vector4(1.6, -3.3, 1.0, 0.3), Vector4(-1.7, -3.3, 1.05, 0.32), Vector4(-0.6, -4.3, 0.9, 0.26), Vector4(0.9, -4.4, 0.8, 0.24)]
## The heap that stays for the jumpers.
const KEPT: int = 1

var big: Node3D
var little: Node3D
var heaps: Array[Node3D] = []
## How much foam is out now, 0 to 1. It follows `WasherQuest.foam` slowly.
var foam: float = 0.0
var _plug: Node3D
var _boots: Node3D
var _wheel: Node3D
var _duck: Node3D
var _bubbles: Array[Node3D] = []
var _solids: Array[StaticBody3D] = []
var _age: float = 0.0
var _pending: bool = false


func _ready() -> void:
	name = "BootWasher"
	var times: float = WasherQuest.tune().times
	big = ClaimPatch._piece(self, "Big", WasherQuest.BIG, QuillShip.FACE_VIEW_DEG)
	RoundKit.node(big, "Washer", "boot_washer_big", _draw_washer.bind(LITTLE * times, TryoutCornerProps.TEAL, TryoutCornerProps.CREAM))
	RoundKit.node(big, "Phone", "boot_washer_phone", _draw_phone, Vector3(-LITTLE.x * times * 0.5 - 0.02, 1.05, -0.3))
	_plug = RoundKit.node(big, "Plug", "boot_washer_plug", _draw_plug, Vector3(0.62, 0.16, -LITTLE.z * times * 0.5))
	little = ClaimPatch._piece(self, "Little", WasherQuest.SMALL, QuillShip.FACE_VIEW_DEG)
	RoundKit.node(little, "Stool", "boot_washer_stool", _draw_stool)
	RoundKit.node(little, "Washer", "boot_washer_little", _draw_washer.bind(LITTLE, TryoutCornerProps.CORAL, TryoutCornerProps.CREAM), Vector3(0, 0.42, 0))
	_boots = RoundKit.node(big, "Boots", "boot_washer_boots", _draw_boots, Vector3(0, LITTLE.y * times, 0))
	_wheel = RoundKit.node(big, "Wheel", "boot_washer_wheel", _draw_wheel, Vector3(-0.58, 0, -LITTLE.z * times * 0.5 - 0.18))
	for nth: int in HEAPS.size():
		var heap: Vector4 = HEAPS[nth]
		heaps.append(RoundKit.node(big, "Foam%d" % nth, "boot_washer_foam_%d" % (nth % 4), _draw_foam.bind(nth % 4), Vector3(heap.x, 0, heap.y), Vector3(0, nth * 73.0, 0)))
	_duck = RoundKit.node(big, "Duck", "boot_washer_duck", _draw_duck, Vector3(HEAPS[KEPT].x, HEAPS[KEPT].w * 0.86, HEAPS[KEPT].y))
	for nth: int in BUBBLES:
		_bubbles.append(RoundKit.node(big, "Bubble%d" % nth, "boot_washer_bubble", _draw_bubble))
	CuteLook.add_blob_shadow(big, Vector2(1.15, 0.95))
	CuteLook.add_blob_shadow(little, Vector2(0.35, 0.3))
	_solids.append(ClaimPatch.solid(big, Vector3(LITTLE.x * times, LITTLE.y * times, LITTLE.z * times)))
	_solids.append(ClaimPatch.solid(little, Vector3(0.5, 0.85, 0.45)))
	for solid: StaticBody3D in _solids:
		solid.collision_layer = 0
	var sign_label := ZoomLabel.new()
	sign_label.font_size = 44
	sign_label.pixel_size = 0.012
	ZoomLabel.dress(sign_label, TryoutCornerProps.CREAM)
	sign_label.add_to_group(ZoomLabel.GROUP)
	sign_label.text = SIGN
	sign_label.position = Vector3(0, LITTLE.y * times + 0.75, 0)
	big.add_child(sign_label)
	GameState.side_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()
	foam = WasherQuest.foam(GameState)
	_pose()


func refresh() -> void:
	visible = WasherQuest.is_up(GameState)
	set_process(visible)
	set_physics_process(true)
	var row: Dictionary = WasherQuest.row_of(GameState)
	_plug.visible = row.stage in ["", "plug", "home", "chosen"]
	_boots.visible = row.pick == "boots"
	_wheel.visible = row.pick == "wheels"
	_duck.visible = row.pick == "foam"
	_pose()


func _physics_process(_delta: float) -> void:
	var waiting: bool = false
	for solid: StaticBody3D in _solids:
		if not visible:
			solid.collision_layer = 0
		elif solid.collision_layer == 0:
			if QuillShip.is_clear(solid):
				solid.collision_layer = 1
			else:
				waiting = true
	set_physics_process(waiting)


func _process(delta: float) -> void:
	_age += delta
	foam = move_toward(foam, WasherQuest.foam(GameState), FALLS_PER_S * delta)
	_pose()


## The far heaps go first. The heaps breathe a little, and bubbles rise from them while there is foam.
func _pose() -> void:
	var row: Dictionary = WasherQuest.row_of(GameState)
	for nth: int in heaps.size():
		var share: float = clampf(foam * heaps.size() - nth, 0.0, 1.0)
		if nth == KEPT and row.pick == "foam":
			share = 1.0
		heaps[nth].visible = share > 0.01
		var heap: Vector4 = HEAPS[nth]
		var breath: float = 1.0 + 0.035 * sin(_age * 1.7 + nth)
		heaps[nth].scale = Vector3(heap.z * (0.4 + 0.6 * share), heap.w * share * breath, heap.z * (0.4 + 0.6 * share)) if heaps[nth].visible else Vector3.ONE
	for nth: int in _bubbles.size():
		_bubbles[nth].visible = nth < foam * _bubbles.size()
		var heap: Vector4 = HEAPS[nth % HEAPS.size()]
		var life: float = fposmod(_age * RISE_M_S / 1.6 + nth * 0.37, 1.0)
		_bubbles[nth].position = Vector3(heap.x + 0.18 * sin(_age * 1.3 + nth * 2.0), heap.w * 0.7 + life * 1.6, heap.y + 0.12 * cos(_age * 1.1 + nth))
		_bubbles[nth].scale = Vector3.ONE * (0.6 + 0.5 * float(nth % 3) / 2.0) * minf(life * 6.0, 1.0) * minf((1.0 - life) * 12.0, 1.0)


# --- What E does here -------------------------------------------------------------

func target() -> Dictionary:
	if not visible or not CoopWalkers.on_foot() or not WasherQuest.offered(GameState):
		return {}
	var stage: String = WasherQuest.row_of(GameState).stage
	if stage == "" or ClaimCase.foot_of(GameState, GameState.local_player_id).distance_to(WasherQuest.FRONT) > WasherQuest.REACH_M:
		return {}
	return {"at": big.position + Vector3.UP * 1.3, "verb": WasherQuest.line("verb_" + stage if stage in WasherQuest.BY_HAND else "verb_look"), "action": &"interact", "tryout": -1,
		"washer": WasherQuest.STEPS[stage][0] if stage in WasherQuest.BY_HAND else ""}


## Pulls the plug or fills it again. At every other stage it opens the page on the washer.
func use(aimed: Dictionary, parent: Node) -> String:
	if aimed.washer == "":
		SideCardUI.open_for(parent, WasherQuest.ID, WasherQuest.card)
		return ""
	if _pending:
		return ""
	_pending = true
	var reply: Variant = await FarmCommands.request(&"side_step", [WasherQuest.ID, aimed.washer])
	_pending = false
	return WellUI.said_by(reply)


# --- How they look ------------------------------------------------------------------

## One washer at any size, so the big one is the little one four times over. Its front faces -Z.
static func _draw_washer(kit: RoundKit, size: Vector3, tint: Color, trim: Color) -> void:
	var s: float = size.y / LITTLE.y
	kit.box(Vector3(size.x, size.y * 0.9, size.z), tint, Vector3(0, size.y * 0.5, 0), Vector3.ZERO, 0.07 * s, 0.035 * s)
	kit.box(Vector3(size.x * 1.03, 0.035 * s, size.z * 1.03), trim, Vector3(0, size.y * 0.95, 0), Vector3.ZERO, 0.075 * s, 0.015 * s)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.can(0.032 * s, 0.026 * s, 0.03 * s, TryoutCornerProps.INK, Vector3(x * size.x * 0.38, 0, z * size.z * 0.36), Vector3.ZERO, 14)
	var front: float = -size.z * 0.5
	kit.box(Vector3(size.x * 0.86, 0.062 * s, 0.02 * s), trim, Vector3(0, size.y * 0.83, front), Vector3.ZERO, 0.025 * s, 0.008 * s)
	for i: int in 3:
		kit.can(0.018 * s, 0.015 * s, 0.014 * s, [TryoutCornerProps.CORAL if tint != TryoutCornerProps.CORAL else TryoutCornerProps.TEAL, TryoutCornerProps.GOLD, TryoutCornerProps.TEAL_DARK][i], Vector3((0.145 - i * 0.05) * s, size.y * 0.83, front - 0.008 * s), Vector3(-90, 0, 0), 16)
	kit.box(Vector3(0.09 * s, 0.026 * s, 0.012 * s), TryoutCornerProps.INK, Vector3(-0.11 * s, size.y * 0.83, front - 0.008 * s), Vector3.ZERO, 0.01 * s, 0.004 * s)
	# The round door, bulging a little, with its hinge and handle.
	var door := Vector3(0, size.y * 0.44, front)
	kit.ring(0.112 * s, 0.02 * s, TryoutCornerProps.GOLD, door + Vector3(0, 0, -0.006 * s), Vector3(90, 0, 0), 36)
	kit.ring(0.09 * s, 0.01 * s, trim, door + Vector3(0, 0, -0.012 * s), Vector3(90, 0, 0), 32)
	kit.ball(Vector3(0.18, 0.18, 0.05) * s, GLASS, door + Vector3(0, 0, -0.004 * s), Vector3.ZERO, 26)
	kit.ball(Vector3(0.05, 0.022, 0.012) * s, Color.WHITE, door + Vector3(0.032, 0.042, -0.022) * s, Vector3(0, 0, -35), 12)
	kit.box(Vector3(0.026, 0.06, 0.024) * s, TryoutCornerProps.WOOD_LIT, door + Vector3(-0.125, 0, -0.014) * s, Vector3.ZERO, 0.01 * s, 0.006 * s)
	# A soap funnel on top, and the brushes' crank on the side.
	kit.lathe([Vector2(0.018, 0) * s, Vector2(0.022, 0.025) * s, Vector2(0.05, 0.06) * s, Vector2(0.055, 0.064) * s, Vector2(0.03, 0.034) * s, Vector2(0.0, 0.03) * s] as Array[Vector2],
		[TryoutCornerProps.GOLD] as Array[Color], Vector3(0.12 * s, size.y * 0.97, 0.06 * s), Vector3.ZERO, 20)
	kit.can(0.035 * s, 0.03 * s, 0.018 * s, TryoutCornerProps.WOOD, Vector3(size.x * 0.5 - 0.004 * s, size.y * 0.6, 0.05 * s), Vector3(0, 0, -90), 16)
	# Rivets down the edges.
	for side: float in [-1.0, 1.0]:
		for i: int in 5:
			kit.ball(Vector3.ONE * 0.012 * s, TryoutCornerProps.GOLD, Vector3(side * size.x * 0.43, size.y * (0.16 + i * 0.13), front - 0.001 * s), Vector3.ZERO, 8)


## One of Roz's three phones, hanging on a strap by the washer's side.
static func _draw_phone(kit: RoundKit) -> void:
	kit.tube(RoundKit.curve([Vector3(0.06, 0.3, 0), Vector3(-0.03, 0.26, 0), Vector3(-0.04, 0.1, 0)] as Array[Vector3], 4), 0.01, TryoutCornerProps.WOOD_DARK, 8)
	kit.box(Vector3(0.05, 0.2, 0.12), TryoutCornerProps.CORAL, Vector3(-0.045, 0.0, 0), Vector3.ZERO, 0.02, 0.014)
	kit.box(Vector3(0.012, 0.08, 0.085), GLASS, Vector3(-0.07, 0.035, 0), Vector3.ZERO, 0.01, 0.004)
	for i: int in 3:
		kit.ball(Vector3(0.012, 0.018, 0.018), TryoutCornerProps.CREAM, Vector3(-0.07, -0.045, (i - 1) * 0.03), Vector3.ZERO, 8)
	kit.rod(Vector3(-0.045, 0.09, 0.04), Vector3(-0.045, 0.19, 0.045), 0.006, TryoutCornerProps.INK, 6)
	kit.ball(Vector3.ONE * 0.022, TryoutCornerProps.GOLD, Vector3(-0.045, 0.195, 0.045), Vector3.ZERO, 8)


## A cork in the drain, on a chain.
static func _draw_plug(kit: RoundKit) -> void:
	kit.ring(0.07, 0.018, TryoutCornerProps.GOLD, Vector3(0, 0, -0.01), Vector3(90, 0, 0), 20)
	kit.can(0.06, 0.05, 0.08, TryoutCornerProps.WOOD_LIT, Vector3(0, 0, -0.01), Vector3(-90, 0, 0), 16)
	kit.ring(0.03, 0.008, TryoutCornerProps.INK, Vector3(0, 0, -0.11), Vector3(0, 90, 90), 14)


static func _draw_stool(kit: RoundKit) -> void:
	kit.box(Vector3(0.54, 0.05, 0.44), TryoutCornerProps.WOOD_LIT, Vector3(0, 0.395, 0), Vector3.ZERO, 0.06, 0.018)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.rod(Vector3(x * 0.22, 0.0, z * 0.17), Vector3(x * 0.19, 0.38, z * 0.14), 0.026, TryoutCornerProps.WOOD, 10)
	kit.rod(Vector3(-0.2, 0.16, -0.155), Vector3(0.2, 0.16, -0.155), 0.016, TryoutCornerProps.WOOD_DARK, 8)


## Everybody's boots in a row on top, all clean.
static func _draw_boots(kit: RoundKit) -> void:
	for pair: int in 4:
		for side: float in [-1.0, 1.0]:
			var at := Vector3((pair - 1.5) * 0.4 + side * 0.07, 0.0, -0.3 + 0.04 * (pair % 2))
			var tint: Color = [TryoutCornerProps.CORAL, TryoutCornerProps.GOLD, Color("#8c6bb0"), TryoutCornerProps.TEAL][pair]
			kit.can(0.055, 0.06, 0.2, tint, at + Vector3(0, 0.05, 0), Vector3.ZERO, 16)
			kit.ball(Vector3(0.12, 0.11, 0.21), tint, at + Vector3(0, 0.06, -0.06), Vector3.ZERO, 16)
			kit.box(Vector3(0.12, 0.03, 0.24), TryoutCornerProps.INK, at + Vector3(0, 0.015, -0.04), Vector3.ZERO, 0.05, 0.01)
			kit.ring(0.058, 0.014, TryoutCornerProps.CREAM, at + Vector3(0, 0.25, 0), Vector3.ZERO, 16)


## A clean rover wheel leaning on the front of the washer.
static func _draw_wheel(kit: RoundKit) -> void:
	kit.frame = RoundKit.pose(Vector3(0, 0.36, 0), Vector3(-76, 0, 0))
	kit.ring(0.27, 0.09, TryoutCornerProps.INK, Vector3.ZERO, Vector3.ZERO, 30)
	kit.can(0.19, 0.19, 0.07, TryoutCornerProps.CREAM, Vector3(0, -0.035, 0), Vector3.ZERO, 26)
	kit.can(0.07, 0.06, 0.12, TryoutCornerProps.GOLD, Vector3(0, -0.06, 0), Vector3.ZERO, 18)
	for i: int in 14:
		var turn: float = i * TAU / 14.0
		kit.box(Vector3(0.05, 0.13, 0.07), TryoutCornerProps.INK.lightened(0.14), Vector3(cos(turn) * 0.345, 0, sin(turn) * 0.345), Vector3(0, -rad_to_deg(turn), 0), 0.015, 0.012)
	for i: int in 5:
		var turn: float = i * TAU / 5.0
		kit.ball(Vector3(0.04, 0.02, 0.04), TryoutCornerProps.TEAL, Vector3(cos(turn) * 0.125, 0.036, sin(turn) * 0.125), Vector3.ZERO, 10)
		kit.ball(Vector3(0.04, 0.02, 0.04), TryoutCornerProps.TEAL, Vector3(cos(turn) * 0.125, -0.036, sin(turn) * 0.125), Vector3.ZERO, 10)
	kit.frame = Transform3D.IDENTITY


## A heap one meter wide and one high, made of round puffs. Each of the four is piled differently.
static func _draw_foam(kit: RoundKit, kind: int) -> void:
	kit.ball(Vector3(1.0, 1.3, 1.0), FOAM_SHADE, Vector3(0, 0.12, 0), Vector3.ZERO, 22)
	for ring: int in 3:
		var count: int = [9, 7, 4][ring]
		for i: int in count:
			var turn: float = (i + ring * 0.5 + kind * 0.23) * TAU / count
			var out: float = [0.43, 0.29, 0.13][ring]
			var wide: float = [0.3, 0.34, 0.33][ring] * (1.0 + 0.16 * sin(i * 2.4 + kind * 1.7))
			kit.ball(Vector3(wide, wide * 1.35, wide), FOAM if (i + ring) % 3 else FOAM_SHADE.lightened(0.45), Vector3(cos(turn) * out, [0.14, 0.42, 0.68][ring], sin(turn) * out), Vector3.ZERO, 16)
	for i: int in 7:
		var turn: float = i * 2.4 + kind
		var out: float = 0.2 + 0.05 * (i % 4)
		kit.ball(Vector3.ONE * (0.07 + 0.02 * (i % 3)), Color("#cfeaf6") if i % 2 else Color("#f6d7ee"), Vector3(cos(turn) * out, 0.78 - out * 0.9, sin(turn) * out), Vector3.ZERO, 12)


static func _draw_bubble(kit: RoundKit) -> void:
	kit.ball(Vector3.ONE * 0.13, Color("#bfe6f4"), Vector3.ZERO, Vector3.ZERO, 16, RoundKit.GLASS)
	kit.ball(Vector3(0.035, 0.02, 0.012), Color.WHITE, Vector3(0.025, 0.035, -0.055), Vector3(0, 0, -30), 8)


## A yellow bath duck on the heap that stays.
static func _draw_duck(kit: RoundKit) -> void:
	kit.ball(Vector3(0.22, 0.17, 0.3), Color("#f5cf52"), Vector3(0, 0.07, 0), Vector3.ZERO, 20)
	kit.ball(Vector3(0.12, 0.1, 0.12), Color("#f5cf52"), Vector3(0, 0.12, 0.14), Vector3(35, 0, 0), 14)
	kit.ball(Vector3.ONE * 0.16, Color("#f9da6b"), Vector3(0, 0.2, -0.09), Vector3.ZERO, 20)
	kit.ball(Vector3(0.08, 0.03, 0.08), TryoutCornerProps.CORAL, Vector3(0, 0.185, -0.175), Vector3.ZERO, 12)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3.ONE * 0.026, TryoutCornerProps.INK, Vector3(side * 0.042, 0.225, -0.155), Vector3.ZERO, 10)
		kit.ball(Vector3(0.05, 0.1, 0.17), Color("#eebf3c"), Vector3(side * 0.1, 0.085, 0.02), Vector3(-10, side * 8, 0), 14)
