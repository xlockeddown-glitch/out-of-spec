class_name SomewhereWorld
extends Node3D
## What Somewhere to Be leaves (slice 473): the Zero Stone at the datum, with the colony's
## clock on it and both give or takes on its plate, and beside the Quills' ship either the
## launch ring and Pim's shelf or the map room and Nana's tea counter. All round and soft;
## nothing here is solid, and it all stands on ground nothing can be dug or built on.
## Sizes and tints are [PLACEHOLDER].

const STONE := Color("#8b8378")
const STONE_TOP := Color("#aaa397")
const TEAL := Color("#39d8c5")
const BRASS := Color("#c9a13c")
const FACE := Color("#f5edcf")
const INK := Color("#24313b")
const CANVAS := Color("#f1e6c8")
const STRIPE := Color("#c66d58")
const WOOD := Color("#9b754e")
const CUP := Color("#fbf6e6")
const MAP := Color("#d8c59a")
## The clock's middle above the ground, and its face's radius.
const CLOCK_UP_M: float = 1.08
const CLOCK_R: float = 0.45
## The stone's parts face the camera down their own -Z.
const SHELF_SLOTS: int = SomewhereCase.AFTER_LINES

var _stone: Node3D
var _go: Node3D
var _stay: Node3D
var _hour: Node3D
var _minute: Node3D
var _shelf: Array[Node3D] = []
var _cups: Array[Node3D] = []


static func build() -> SomewhereWorld:
	var root := SomewhereWorld.new()
	root.name = "SomewhereWorld"
	root._stone = QuillShip._piece(root, "ZeroStone", SomewhereCase.STONE_AT, QuillShip.FACE_VIEW_DEG)
	root._make_stone(root._stone)
	root._go = QuillShip._piece(root, "TradeRoute", SomewhereCase.KEEP_AT, QuillShip.FACE_VIEW_DEG)
	root._make_go(root._go)
	root._stay = QuillShip._piece(root, "MapRoom", SomewhereCase.KEEP_AT, QuillShip.FACE_VIEW_DEG)
	root._make_stay(root._stay)
	if CuteLook.enabled():
		CuteLook.add_blob_shadow(root._stone, Vector2(0.86, 0.86))
		CuteLook.add_blob_shadow(root._go, Vector2(1.06, 0.86))
		CuteLook.add_blob_shadow(root._stay, Vector2(1.15, 0.88))
	root.refresh()
	return root


func _ready() -> void:
	GameState.second_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	GameClock.time_advanced.connect(_tick.unbind(1))
	GameClock.guest_time_shown.connect(_tick)
	refresh()


func _tick() -> void:
	if _stone.visible:
		set_hands(GameClock.get_hour())


func refresh() -> void:
	var state: Dictionary = SomewhereCase.of(GameState.second_state)
	var open: bool = SomewhereCase.open(GameState)
	_stone.visible = open and bool(state.stone)
	var done: bool = open and bool(state.done)
	_go.visible = done and str(state.choice) == "go"
	_stay.visible = done and str(state.choice) == "stay"
	for i: int in _shelf.size():
		_shelf[i].visible = i < int(state.delivered)
	for i: int in _cups.size():
		_cups[i].visible = i < maxi(2, int(state.delivered))
	set_hands(GameClock.get_hour())


## Turns the clock's hands to `hour`, clockwise as the farm camera sees them.
func set_hands(hour: float) -> void:
	if GameSettings.reduced_effects():
		hour = floorf(hour * 60.0) / 60.0
	_hour.rotation.z = fposmod(hour, 12.0) / 12.0 * TAU
	_minute.rotation.z = fposmod(hour, 1.0) * TAU


# --- Shapes -----------------------------------------------------------------------

static func _add(parent: Node3D, mesh: Mesh, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node: MeshInstance3D = TunnelLook.part(mesh, at, TunnelLook.flat_mat(tint), turn_deg)
	parent.add_child(node)
	return node


static func _ring(parent: Node3D, radius: float, thick: float, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thick
	mesh.outer_radius = radius + thick
	return _add(parent, mesh, at, tint, turn_deg)


static func _capsule(radius: float, length: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = length
	return mesh


## A rounded bar from `from` to `to`, for a thing that leans or curves in the piece's own XY.
static func _rod(parent: Node3D, from: Vector3, to: Vector3, radius: float, tint: Color) -> void:
	var along: Vector3 = to - from
	var turn: float = rad_to_deg(atan2(-along.x, along.y))
	_add(parent, _capsule(radius, along.length() + radius * 2.0), (from + to) * 0.5, tint, Vector3(0, 0, turn))


func _make_stone(piece: Node3D) -> void:
	_add(piece, TunnelLook.cylinder(0.8, 0.34), Vector3(0, 0.17, 0), STONE)
	_ring(piece, 0.74, 0.06, Vector3(0, 0.34, 0), STONE)
	_add(piece, TunnelLook.cylinder(0.74, 0.06), Vector3(0, 0.37, 0), STONE_TOP)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = TEAL
	glow.emission_enabled = true
	glow.emission = TEAL
	var ring: MeshInstance3D = _ring(piece, 0.6, 0.035, Vector3(0, 0.4, 0), TEAL)
	ring.name = "TealRing"
	ring.material_override = glow
	# Two short curved arms hold the clock by its sides.
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(0.34 * side, 0.4, 0)
		var elbow := Vector3(0.75 * side, 0.52, 0)
		var wrist := Vector3(0.51 * side, 1.0, 0)
		var previous := foot
		for step: int in range(1, 7):
			var point := foot.bezier_interpolate(elbow, Vector3(0.65 * side, 0.94, 0), wrist, step / 6.0)
			_rod(piece, previous, point, 0.055, BRASS)
			previous = point
		_add(piece, TunnelLook.sphere(0.085), wrist, BRASS)
	var middle := Vector3(0, CLOCK_UP_M, 0)
	_add(piece, TunnelLook.cylinder(CLOCK_R + 0.03, 0.12), middle, BRASS, Vector3(90, 0, 0))
	var rim: MeshInstance3D = _ring(piece, CLOCK_R + 0.02, 0.055, middle + Vector3(0, 0, -0.05), BRASS, Vector3(90, 0, 0))
	rim.name = "ClockRim"
	_add(piece, TunnelLook.cylinder(CLOCK_R - 0.02, 0.02), middle + Vector3(0, 0, -0.065), FACE, Vector3(90, 0, 0))
	for mark: int in 12:
		var turn: float = TAU * mark / 12.0
		var at := Vector3(-sin(turn), cos(turn), 0) * (CLOCK_R - 0.09)
		_add(piece, TunnelLook.sphere(0.03 if mark % 3 == 0 else 0.018), middle + at + Vector3(0, 0, -0.08), INK)
	_hour = _hand(piece, "HourHand", 0.22, 0.032, -0.095)
	_minute = _hand(piece, "MinuteHand", 0.34, 0.02, -0.11)
	_add(piece, TunnelLook.sphere(0.045), middle + Vector3(0, 0, -0.11), BRASS)
	_make_plate(piece)


func _hand(piece: Node3D, node_name: String, length: float, radius: float, out: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = Vector3(0, CLOCK_UP_M, out)
	piece.add_child(pivot)
	_add(pivot, _capsule(radius, length), Vector3(0, length * 0.5 - radius, 0), INK)
	return pivot


## The plate leans on the front of the stone: both give or takes, large and proud.
func _make_plate(piece: Node3D) -> void:
	var plate := Node3D.new()
	plate.name = "Plate"
	plate.position = Vector3(0, 0.3, -0.87)
	plate.rotation_degrees.x = 28.0
	piece.add_child(plate)
	for row: float in [-0.11, 0.11]:
		var back: MeshInstance3D = _add(plate, _capsule(0.14, 1.04), Vector3(0, row, 0), FACE, Vector3(0, 0, 90))
		back.scale = Vector3(1, 1, 0.25)
	var words := Label3D.new()
	words.name = "Numbers"
	words.text = SomewhereCase.line("plate") % [SP811.number(SomewhereCase.total_m(), 1), SP811.number(SomewhereCase.clock_s(), 3)]
	words.font = ScopeTheme.display_font()
	words.font_size = 50
	words.pixel_size = 0.0046
	words.modulate = INK
	words.outline_size = 0
	words.position = Vector3(0, 0, -0.05)
	words.rotation_degrees.y = 180.0
	plate.add_child(words)


func _make_go(piece: Node3D) -> void:
	_ring(piece, 1.03, 0.06, Vector3(0, 0.05, 0), BRASS).name = "LaunchRing"
	_add(piece, _capsule(0.035, 1.1), Vector3(-1.03, 0.55, 0), WOOD)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.16
	cone.height = 0.42
	var flag: MeshInstance3D = _add(piece, cone, Vector3(-0.82, 0.94, 0), STRIPE, Vector3(0, 0, -90))
	flag.scale = Vector3(1, 1, 0.2)
	# Pim's shelf: two rounded boards, filled as the things come.
	for post: float in [-0.66, 0.66]:
		_add(piece, _capsule(0.055, 1.2), Vector3(post, 0.6, 0.2), WOOD)
	for board: float in [0.5, 0.96]:
		var plank: MeshInstance3D = _add(piece, _capsule(0.06, 1.5), Vector3(0, board, 0.1), WOOD, Vector3(0, 0, 90))
		plank.scale = Vector3(1, 1, 2.4)
	for i: int in SHELF_SLOTS:
		var thing := Node3D.new()
		thing.name = "Find%d" % i
		thing.position = Vector3(0.48 - 0.32 * (i % 4), 0.56 if i < 4 else 1.02, 0.08)
		piece.add_child(thing)
		# Each delivery matches Pim's note. The clocks and compass have brass rims.
		if i in [1, 3, 5]:
			var center := Vector3(0, 0.12, 0)
			_add(thing, TunnelLook.cylinder(0.11, 0.06), center, FACE, Vector3(90, 0, 0))
			_ring(thing, 0.11, 0.015, center, BRASS, Vector3(90, 0, 0))
			_rod(thing, center + Vector3(0, 0, -0.04), center + Vector3(0.05, 0.06, -0.04), 0.01, STRIPE)
			var tip := Vector3(-0.05, -0.06 if i == 3 else 0.0, -0.04)
			_rod(thing, center + Vector3(0, 0, -0.04), center + tip, 0.01, INK)
		elif i == 4:
			_add(thing, _capsule(0.04, 0.35), Vector3(0, 0.17, 0), WOOD)
			for tick: int in 5:
				_rod(thing, Vector3(-0.02, 0.07 + tick * 0.05, -0.04), Vector3(0.01, 0.07 + tick * 0.05, -0.04), 0.006, INK)
		else:
			_add(thing, _capsule(0.06, 0.3), Vector3(0, 0.14, 0), MAP, Vector3(0, 0, 14))
			_ring(thing, 0.062, 0.012, Vector3(0, 0.14, 0), TEAL if i < 4 else STRIPE, Vector3(0, 0, 14))
		_shelf.append(thing)


func _make_stay(piece: Node3D) -> void:
	for post: float in [-1.05, 1.05]:
		_add(piece, _capsule(0.07, 2.0), Vector3(post, 0.99, 0.7), WOOD)
	for i: int in 9:
		var stripe: MeshInstance3D = _add(piece, _capsule(0.135, 0.9), Vector3(-1.04 + 0.26 * i, 1.96, 0.5), STRIPE if i % 2 == 0 else CANVAS, Vector3(78, 0, 0))
		stripe.scale = Vector3(1, 1, 0.5)
		_add(piece, TunnelLook.sphere(0.1), Vector3(-1.04 + 0.26 * i, 1.84, 0.08), STRIPE if i % 2 == 0 else CANVAS)
	# The map board, with the true position ringed and dotted.
	var board := Vector3(0, 1.05, 0.6)
	_add(piece, TunnelLook.cylinder(0.56, 0.1), board, WOOD, Vector3(90, 0, 0))
	_ring(piece, 0.56, 0.05, board + Vector3(0, 0, -0.04), WOOD, Vector3(90, 0, 0))
	_add(piece, TunnelLook.cylinder(0.5, 0.02), board + Vector3(0, 0, -0.06), MAP, Vector3(90, 0, 0))
	for line: float in [-0.18, 0.18]:
		_add(piece, _capsule(0.012, 0.86), board + Vector3(0, line, -0.075), STONE_TOP, Vector3(0, 0, 90))
		_add(piece, _capsule(0.012, 0.86), board + Vector3(line, 0, -0.075), STONE_TOP)
	_ring(piece, 0.11, 0.022, board + Vector3(0.18, 0.18, -0.09), TEAL, Vector3(90, 0, 0)).name = "TruePosition"
	_add(piece, TunnelLook.sphere(0.04), board + Vector3(0.18, 0.18, -0.09), STRIPE)
	# Nana's tea counter.
	var counter: MeshInstance3D = _add(piece, TunnelLook.cylinder(0.9, 0.7), Vector3(0, 0.35, -0.45), WOOD)
	counter.scale = Vector3(1, 1, 0.42)
	var top: MeshInstance3D = _ring(piece, 0.9, 0.06, Vector3(0, 0.7, -0.45), CANVAS)
	top.scale = Vector3(1, 1, 0.42)
	var cloth: MeshInstance3D = _add(piece, TunnelLook.cylinder(0.9, 0.04), Vector3(0, 0.72, -0.45), CANVAS)
	cloth.scale = Vector3(1, 1, 0.42)
	_add(piece, TunnelLook.sphere(0.16), Vector3(0.66, 0.88, -0.45), STRIPE)
	_add(piece, _capsule(0.035, 0.24), Vector3(0.49, 0.91, -0.45), STRIPE, Vector3(0, 0, 50))
	for i: int in SomewhereCase.AFTER_LINES:
		var cup := Node3D.new()
		cup.name = "Cup%d" % i
		cup.position = Vector3(-0.66 + 0.14 * i, 0.74, -0.56 if i % 2 == 0 else -0.34)
		piece.add_child(cup)
		_add(cup, TunnelLook.cylinder(0.055, 0.1), Vector3(0, 0.05, 0), CUP)
		_ring(cup, 0.055, 0.012, Vector3(0, 0.1, 0), STRIPE)
		_cups.append(cup)
