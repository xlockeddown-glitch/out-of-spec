class_name SticksBridge
extends Node3D
## The cold gap south of B Shift's hatch (slice 421): the beam that doesn't fit, the long table
## and its warm hut, and then the bridge with whichever ending the players chose. Its ground is
## kept free on every farm. Everything comes from GameState.sticks_state, so guests, late
## joiners and loads see the same. The deck is solid right down into the ground, so there is no
## "under" to be shut in, and a walker it appears on is lifted onto it. Posts at both ends keep
## rovers off. Nothing here is on the farm's usual ways. Spots and looks are [PLACEHOLDER].

const FACE_VIEW_DEG: float = ClaimPatch.FACE_VIEW_DEG
const Edges = preload("res://scripts/world/water_edges.gd")
const DECK_X: float = 81.0
const DECK_HALF_X: float = 2.0
const SPAN_NORTH: float = -37.0
const SPAN_SOUTH: float = -61.0
const RAMP_M: float = 4.0
const DECK_RISE: float = 0.5  # Above the highest ground under it.
const DECK_DEPTH: float = 2.0  # Down past the lowest ground.
const TOE_M: float = 0.05  # How far a ramp's end goes into the ground.
const POST_XS: Array[float] = [-1.8, -0.6, 0.6, 1.8]  # 1 m gaps: a walker fits, a rover doesn't.
const POST_IN_M: float = 0.3
const POST_SIZE := Vector3(0.2, 0.9, 0.2)
const HUT_AT := Vector2(84.7, -38.5)
const HUT_SIZE := Vector3(2.8, 2.1, 1.6)
const HUT_SOLID := Vector3(2.4, 2.1, 1.6)
const TABLE_SIZE := Vector3(1.6, 0.8, 0.8)
## A clear place beside the table that a rover can reach (LayoutSweep).
const TABLE_STAND_AT := Vector2(87.6, -34.6)
const BEAM_SIZE := Vector3(0.4, 0.4, 24.0)
const BEAM_REST_M: float = 0.8
const BEAM_SOLID := Vector3(0.6, 1.5, 24.8)
const BAR_AT := Vector2(79.75, -49.0)
const BAR_SIZE := Vector3(1.2, 2.2, 2.4)
const BENCH_AT := Vector2(79.65, -46.6)
const BENCH_SIZE := Vector3(0.8, 0.5, 1.8)
const TABLE_STANDS: Dictionary = { "aggie": Vector2(83.9, -36.2), "wendell": Vector2(85.5, -36.2), "juniper": Vector2(82.6, -49.2) }
const DECK_STANDS: Dictionary = { "aggie": Vector2(82.5, -47.2), "wendell": Vector2(82.5, -51.0), "juniper": Vector2(82.6, -49.2) }
const RADIO_AT := Vector2(82.8, -46.0)
const CUP_AT := Vector2(82.8, -50.0)
const FROST := Color("#a9d8ea")
## The shaded side of a drift, and the thin frost round it, where the ground begins to show.
const SNOW_SHADE := Color("#6f97cb")
const THIN := Color("#b3cbe0")
const THIN_EDGE := Color("#a792a6")
const CARBON := Color("#2b2d33")
const PLANK: Array[Color] = [Color("#c79a63"), Color("#b98a55")]
const STEEL := Color("#8fa0a6")
const YELLOW := Color("#e6b34a")
const BLUE := Color("#5b8fc7")
const CREAM := Color("#fff1d3")
const DARK := Color("#241f26")
const RED := Color("#d9503f")
const PEA := Color("#5fae4b")
const LOOK_EVERY_S: float = 0.25
const WALKER_R: float = 0.35
const STUCK_M: float = 0.15  # Deeper in the deck than this is inside it, not on it.
const SETTLE_FRAMES: int = 5

## Gives the walker this PC moves, or null. The farm sets it.
var own_walker: Callable = func() -> Node3D: return null
var _called: Node3D  # From Odalys's call on.
var _misfit: Node3D  # The beam on its pins, until the bridge is there.
var _bridge: Node3D
var _bar: Node3D
var _cards: Node3D
var _cup: Node3D
var _beam: Node3D
var _half_north: Node3D
var _half_south: Node3D
var _beam_sign: Label3D
var _label: Label3D
var _radio: Node3D
var _deck_body: StaticBody3D
var _people: Dictionary[String, NpcFigure] = {}
var _look_at: Dictionary[String, Variant] = {}
var _look_left_s: float = 0.0
var _settling: int = SETTLE_FRAMES
## Solids waiting for a rover or player to leave before they turn on.
var _waiting: Array[StaticBody3D] = []
var _solids: Dictionary[StaticBody3D, Node3D] = {}


static func footprint() -> Rect2:
	return LandmarkDressing.footprint(BridgeCase.CENTER, BridgeCase.FOOTPRINT)


## The deck and both ramps, from above.
static func deck_rect() -> Rect2:
	return Rect2(DECK_X - DECK_HALF_X, SPAN_SOUTH - RAMP_M, DECK_HALF_X * 2.0, SPAN_NORTH - SPAN_SOUTH + RAMP_M * 2.0)


static func _low_high() -> Vector2:
	var out := Vector2(INF, -INF)
	var rect: Rect2 = deck_rect()
	for z: int in range(int(rect.position.y), int(rect.end.y) + 1):
		for x: int in range(int(rect.position.x), int(rect.end.x) + 1):
			var y: float = ClaimPatch.ground(Vector2(x, z)).y
			out = Vector2(minf(out.x, y), maxf(out.y, y))
	return out


static func deck_top() -> float:
	return _low_high().y + DECK_RISE


static func _toe(z: float) -> float:
	var low: float = INF
	for x: float in [-DECK_HALF_X, 0.0, DECK_HALF_X]:
		low = minf(low, ClaimPatch.ground(Vector2(DECK_X + x, z)).y)
	return low - TOE_M


## The height a walker stands at on the bridge at `at`, or NAN off it.
static func surface_y(at: Vector2) -> float:
	var rect: Rect2 = deck_rect()
	if not rect.has_point(at):
		return NAN
	var out_m: float = maxf(at.y - SPAN_NORTH, SPAN_SOUTH - at.y)
	if out_m <= 0.0:
		return deck_top()
	return lerpf(deck_top(), _toe(rect.end.y if at.y > SPAN_NORTH else rect.position.y), out_m / RAMP_M)


## Where the work is now: the table, or the middle of the deck.
static func work_at() -> Vector3:
	var at: Vector2 = BridgeCase.spot(GameState)
	return (Vector3(at.x, deck_top(), at.y) if BridgeCase.is_built(GameState) else ClaimPatch.ground(at)) + Vector3.UP


## The whole site, with every solid there (LayoutSweep reads it so). In the tree it then shows
## only what the farm's state has.
static func build() -> SticksBridge:
	var root := SticksBridge.new()
	root.name = "SticksBridge"
	root._called = root._group("Called")
	root._misfit = root._group("Misfit")
	root._bridge = root._group("Bridge")
	root._bar = root._group("BarHouse")
	root._cards = root._group("Cards")
	root._cup = root._group("Cup")
	root._build_table()
	root._build_beam()
	root._build_bridge()
	root._build_bar()
	root._build_cards()
	root._build_cup()
	for who: String in SticksCase.PEOPLE:
		var figure: NpcFigure = NpcFigure.make(who)
		figure.name = who.capitalize()
		figure.rotation.y = ClaimPatch.yaw_for(FACE_VIEW_DEG)
		root.add_child(figure)
		root._people[who] = figure
	root._label = TunnelLook.label("", ClaimPatch.ground(Vector2(DECK_X, BridgeCase.CENTER.y)) + Vector3.UP * 4.4, LavaHubProps.CYAN)
	root._called.add_child(root._label)
	return root


func _group(node_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	add_child(node)
	return node


static func _piece(parent: Node3D, node_name: String, at: Vector3, bearing: float = 0.0) -> Node3D:
	var piece := Node3D.new()
	piece.name = node_name
	piece.position = at
	piece.rotation.y = ClaimPatch.yaw_for(bearing)
	parent.add_child(piece)
	return piece


func _solid(group: Node3D, piece: Node3D, size: Vector3, at: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body: StaticBody3D = ClaimPatch.solid(piece, size, at)
	body.collision_layer = 0  # refresh() asks for it and _physics_process() turns it on.
	_solids[body] = group
	return body


static func _block(parent: Node3D, size: Vector3, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(CuteLook.box_mesh(size, 0.3), at, TunnelLook.flat_mat(tint), turn_deg)
	parent.add_child(part)
	return part


## A prop in meters, or a box when its file is missing.
static func _prop(parent: Node3D, file: String, size: Vector3, tint: Color) -> void:
	var path: String = "res://assets/voxels_cute/" + file + ".glb"
	if ResourceLoader.exists(path):
		parent.add_child((load(path) as PackedScene).instantiate())
		return
	_block(parent, size, Vector3(0, size.y * 0.5, 0), tint)


## Lettering that faces the usual camera.
static func _sign(parent: Node3D, text: String, at: Vector3, pixel: float = 0.006) -> Label3D:
	var out: Label3D = ClaimPatch.label(text, 64, pixel)
	out.position = at
	out.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(out)
	return out


# --- The table and the beam ---------------------------------------------------

func _build_table() -> void:
	var frost := MeshInstance3D.new()
	frost.name = "Frost"
	frost.mesh = _frost_mesh()
	frost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_called.add_child(frost)
	var hut: Node3D = _piece(_called, "WarmHut", ClaimPatch.ground(HUT_AT))
	_prop(hut, "cute_fill_shelter", HUT_SIZE, CREAM)
	_solid(_called, hut, HUT_SOLID)
	_thermometer(hut, Vector3(-1.0, 1.1, 0.86), 0.8)
	var table: Node3D = _piece(_called, "LongTable", ClaimPatch.ground(BridgeCase.TABLE_AT))
	BridgeProps.table(table, TABLE_SIZE)
	_solid(_called, table, TABLE_SIZE)
	_radio = _piece(self, "Radio", Vector3.ZERO)
	_block(_radio, Vector3(0.4, 0.3, 0.25), Vector3(0, 0.15, 0), BLUE)
	_block(_radio, Vector3(0.16, 0.16, 0.03), Vector3(-0.08, 0.15, 0.13), DARK)
	_block(_radio, Vector3(0.03, 0.7, 0.03), Vector3(0.16, 0.6, 0), STEEL)
	_block(_radio, Vector3(0.3, 0.2, 0.03), Vector3(0.32, 0.84, 0), RED).name = "Flag"
	_sign(_radio, BridgeCase.line("sign_radio"), Vector3(0, 1.15, 0), 0.004)


## How high frost lies at `at`: a skin where people walk, in the middle and at the ends, and deeper beside it.
static func _frost_m(at: Vector2) -> float:
	var beside := smoothstep(0.0, 0.45, maxf(78.98 - at.x, at.x - 83.1))
	return 0.036 + 0.12 * beside * smoothstep(-60.0, -58.6, at.y) * (1.0 - smoothstep(-42.2, -40.1, at.y))


## One heap: a thin skin of frost that breaks up over the ground, and on it a drift with a round back,
## steep and blue on the side away from the wind.
static func _drift(edges: Edges, at: Vector2, half: Vector2, turn: float, room: Rect2) -> void:
	const AROUND: int = 26
	const REACH: Array[float] = [0.22, 0.44, 0.60, 0.70, 0.78, 0.90, 1.0]
	const RISE: Array[float] = [0.98, 0.93, 0.78, 0.36, 0.12, 0.09, 0.0]
	var lee := Vector2(0.16, 0.2) * half.x
	# Each heap keeps its own distance from the room's edge, so they don't end on one line.
	var inside: Rect2 = room.grow(-0.6 * Edges.wind(at * 1.7))
	var least: float = 1.0
	var toes := PackedVector2Array()
	var lees := PackedFloat32Array()
	var grains := PackedFloat32Array()
	for i: int in AROUND:
		var way := Vector2.from_angle(TAU * i / AROUND)
		var lobe: float = 0.72 + 0.40 * Edges.wind(at + way * 1.6) + 0.045 * sin(i * 2.7 + at.y)
		var spoke: Vector2 = (way * half * lobe).rotated(turn)
		# A spoke gets shorter the nearer it comes to the room's edge, and never bends: the drift stays
		# round there, and its rings can't cross.
		var past := spoke / Vector2(inside.end.x - at.x if spoke.x > 0.0 else at.x - inside.position.x, inside.end.y - at.y if spoke.y > 0.0 else at.y - inside.position.y)
		var cut: float = pow(1.0 + pow(past.x, 4.0) + pow(past.y, 4.0), -0.25)
		least = minf(least, cut)
		toes.append(at + spoke * cut)
		lees.append(smoothstep(-0.2, 0.9, way.rotated(turn).dot(Vector2(0.55, 0.83))))
		grains.append(0.0)
	lee *= least
	for ring: int in REACH.size():
		var out: float = smoothstep(0.15, 0.5, REACH[ring])
		for i: int in AROUND:
			var p: Vector2 = (at + lee * (1.0 - REACH[ring])).lerp(toes[i], REACH[ring])
			if ring < 4:  # The thin skin goes on with the drift's grain.
				grains[i] = Edges.wind(p * 3.1)
			var grain: float = grains[i]
			var high: float = -0.03 if ring == REACH.size() - 1 else _frost_m(p) * RISE[ring] * (0.88 + 0.12 * grain)
			var tint: Color = Edges.CAP.lerp(Edges.FROST, 0.35 + 0.35 * grain + 0.4 * REACH[ring]).lerp(SNOW_SHADE, 0.95 * lees[i] * out)
			if ring >= 4:
				tint = [SNOW_SHADE.lerp(THIN, 0.4), THIN.lerp(Edges.FROST, 0.4 * grain), THIN_EDGE][ring - 4]
			edges.tool.set_color(tint)
			edges.tool.add_vertex(Vector3(p.x, CuteNearLook._ground_m(p) + high, p.y))
			var a: int = edges.first + ring * AROUND + i
			var b: int = edges.first + ring * AROUND + (i + 1) % AROUND
			for index: int in ([a, b, edges.first + REACH.size() * AROUND] if ring == 0 else [a - AROUND, a, b - AROUND, b - AROUND, a, b]):
				edges.tool.add_index(index)
	at += lee
	edges.tool.set_color(Edges.CAP)
	edges.tool.add_vertex(Vector3(at.x, CuteNearLook._ground_m(at) + _frost_m(at), at.y))
	edges.first += REACH.size() * AROUND + 1


## Heaps of frost with bare runs between them, where the wind has cleared the ledge down to its rocks.
static func _frost_mesh() -> ArrayMesh:
	const ROOM := Rect2(78.02, -59.98, 7.96, 21.96)
	# x, z, half across, half along.
	const HEAPS: Array[Vector4] = [
		Vector4(84.6, -57.3, 1.1, 1.6), Vector4(84.0, -56.0, 0.9, 1.3), Vector4(84.9, -54.4, 0.95, 1.5),
		Vector4(84.5, -50.0, 1.35, 1.9), Vector4(85.1, -47.7, 0.8, 1.3), Vector4(84.4, -43.3, 1.3, 1.7), Vector4(84.9, -41.5, 0.95, 1.1),
		Vector4(79.3, -57.4, 1.1, 1.5), Vector4(79.6, -55.9, 1.3, 1.7), Vector4(79.1, -51.2, 1.05, 1.6),
		Vector4(79.9, -49.0, 1.3, 1.5), Vector4(79.2, -46.2, 1.1, 1.8), Vector4(79.5, -41.3, 1.3, 1.9),
		Vector4(82.0, -57.0, 0.9, 1.3), Vector4(82.2, -49.4, 0.8, 1.4), Vector4(81.6, -43.6, 1.0, 1.5), Vector4(81.4, -52.7, 0.7, 1.0)]
	# x, z, half width.
	const ROCKS: Array[Vector3] = [
		Vector3(84.7, -52.1, 0.42), Vector3(85.3, -51.6, 0.27), Vector3(84.1, -52.6, 0.20),
		Vector3(84.8, -45.5, 0.44), Vector3(84.2, -45.0, 0.28), Vector3(85.3, -46.0, 0.18),
		Vector3(78.46, -53.6, 0.34), Vector3(78.5, -52.95, 0.20), Vector3(78.46, -43.7, 0.34), Vector3(78.5, -44.4, 0.22)]
	var edges := Edges.new()
	for heap: Vector4 in HEAPS:
		_drift(edges, Vector2(heap.x, heap.y), Vector2(heap.z * 1.2, heap.w * 1.7), 0.5 * (Edges.wind(Vector2(heap.x, heap.y)) - 0.5), ROOM)
	edges.iron = Color("#7a4d52")
	edges.dust = Color("#d3a195")
	edges.tallest = 0.10
	for rock: Vector3 in ROCKS:
		var at := Vector2(rock.x, rock.y)
		edges._stone(at, rock.z, rock.y * 2.0, CuteNearLook._ground_m(at) - 0.03)
	return edges.mesh()


func _build_beam() -> void:
	var middle := Vector3(DECK_X, 0, (SPAN_NORTH + SPAN_SOUTH) * 0.5)
	var low_high: Vector2 = _low_high()
	middle.y = low_high.y
	var site: Node3D = _piece(_misfit, "BeamSite", middle)
	for end: int in [-1, 1]:
		BridgeProps.pin_rest(site, BEAM_REST_M, Vector3(0, 0, end * BridgeProps.HALF_M))
	_beam = _piece(site, "Beam", Vector3(0, BEAM_REST_M + BEAM_SIZE.y * 0.5, 0))
	_half_north = BridgeProps.half(_beam, "HalfNorth", BridgeProps.MUSTARD)
	var turned: Node3D = _piece(_beam, "South", Vector3.ZERO)
	turned.rotation.y = PI
	_half_south = BridgeProps.half(turned, "HalfSouth", BridgeProps.GREEN)
	_beam_sign = _sign(site, "", Vector3(0, 2.4, 11.6), 0.009)
	_solid(_misfit, site, BEAM_SOLID, Vector3(0, low_high.x - low_high.y - 0.2, 0))


# --- The bridge ---------------------------------------------------------------

func _build_bridge() -> void:
	var top: float = deck_top()
	var low: float = _low_high().x
	var span: float = SPAN_NORTH - SPAN_SOUTH
	var site: Node3D = _piece(_bridge, "Deck", Vector3(DECK_X, top, (SPAN_NORTH + SPAN_SOUTH) * 0.5))
	var deep: float = top - low + DECK_DEPTH
	_deck_body = _solid(_bridge, site, Vector3(DECK_HALF_X * 2.0, deep, span), Vector3(0, -deep, 0))
	BridgeProps.deck(site, DECK_HALF_X, span, top - low + 0.1)
	for end: int in [-1, 1]:
		_ramp(site, end, top, span)


## One ramp, in the deck's own body, with its row of posts.
func _ramp(site: Node3D, end: int, top: float, span: float) -> void:
	const THICK: float = 1.0
	var toe_z: float = SPAN_NORTH + RAMP_M if end > 0 else SPAN_SOUTH - RAMP_M
	var drop: float = top - _toe(toe_z)
	var tilt: float = atan2(drop, RAMP_M) * end
	var turn := Basis(Vector3.RIGHT, tilt)
	var size := Vector3(DECK_HALF_X * 2.0, THICK, Vector2(RAMP_M, drop).length())
	var middle := Vector3(0, -drop * 0.5, end * (span + RAMP_M) * 0.5) + turn * Vector3(0, -THICK * 0.5, 0)
	var shape := CollisionShape3D.new()
	shape.name = "RampShape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(turn, middle)
	_deck_body.add_child(shape)
	BridgeProps.ramp(site, size, BridgeProps.MUSTARD if end > 0 else BridgeProps.GREEN, middle, Vector3(rad_to_deg(tilt), 0, 0))
	var row_z: float = toe_z - end * POST_IN_M
	for x: float in POST_XS:
		var foot: Vector3 = Vector3(DECK_X + x, surface_y(Vector2(DECK_X + x, row_z)), row_z)
		var post: Node3D = _piece(_bridge, "Post", foot)
		BridgeProps.post(post, POST_SIZE)
		_solid(_bridge, post, POST_SIZE)


static func _on_deck(at: Vector2) -> Vector3:
	return Vector3(at.x, deck_top(), at.y)


## A thermometer whose red column is `full` of its glass (0 to 1).
static func _thermometer(parent: Node3D, at: Vector3, full: float) -> void:
	_block(parent, Vector3(0.18, 0.7, 0.04), at, CREAM).name = "Thermometer"
	_block(parent, Vector3(0.05, 0.6 * full, 0.03), at + Vector3(0, -0.3 + 0.3 * full, 0.03), RED)


## One bar in the middle: a little glass house, warm inside, and a bench.
func _build_bar() -> void:
	var house: Node3D = _piece(_bar, "BarHouse", _on_deck(BAR_AT))
	_solid(_bar, house, BAR_SIZE)
	var glass: StandardMaterial3D = TunnelLook.flat_mat_unique(Color(0.75, 0.93, 1.0, 0.28))
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	house.add_child(TunnelLook.part(TunnelLook.box(Vector3(BAR_SIZE.x - 0.1, 1.5, BAR_SIZE.z - 0.1)), Vector3(0, 1.1, 0), glass))
	_block(house, Vector3(BAR_SIZE.x, 0.35, BAR_SIZE.z), Vector3(0, 0.175, 0), PLANK[0])
	_block(house, Vector3(BAR_SIZE.x + 0.2, 0.2, BAR_SIZE.z + 0.2), Vector3(0, 1.95, 0), YELLOW).name = "Roof"
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			_block(house, Vector3(0.1, 1.6, 0.1), Vector3(x * (BAR_SIZE.x * 0.5 - 0.05), 1.1, z * (BAR_SIZE.z * 0.5 - 0.05)), CREAM)
	_block(house, Vector3(0.12, 0.12, 1.0), Vector3(0, 0.95, 0), STEEL).name = "MeterBar"
	for z: float in [-0.4, 0.4]:
		_block(house, Vector3(0.2, 0.55, 0.1), Vector3(0, 0.6, z), PLANK[1])
	house.add_child(TunnelLook.part(TunnelLook.sphere(0.12), Vector3(0, 1.7, 0), TunnelLook.glow_mat(Color("#ffca81"), 1.2)))
	_thermometer(house, Vector3(0.64, 1.2, 0.7), 0.8)
	_sign(house, BridgeCase.line("sign_bar") % BridgeCase.say(BridgeCase.num("WARM_C")), Vector3(0, 2.4, 0))
	var bench: Node3D = _piece(_bar, "Bench", _on_deck(BENCH_AT), 90.0)
	ClaimPatch.model(bench, "dome_bench", 0.05, Vector3(BENCH_SIZE.z, BENCH_SIZE.y, BENCH_SIZE.x))
	_solid(_bar, bench, Vector3(BENCH_SIZE.z, BENCH_SIZE.y, BENCH_SIZE.x))


## Two sticks and a card: a flag, a card and a thermometer at each painted end. These stand on
## the kerbs and none is solid, so nothing narrows the deck.
func _build_cards() -> void:
	for end: int in 2:
		var tint: Color = YELLOW if end == 0 else BLUE
		var z: float = SPAN_NORTH - 0.8 if end == 0 else SPAN_SOUTH + 0.8
		var site: Node3D = _piece(_cards, "BShiftEnd" if end == 0 else "SurfaceEnd", _on_deck(Vector2(DECK_X, z)))
		_block(site, Vector3(DECK_HALF_X * 2.0, 0.03, 1.4), Vector3(0, 0.01, 0), tint).name = "Paint"
		var pole: float = -DECK_HALF_X + 0.1
		_block(site, Vector3(0.08, 2.6, 0.08), Vector3(pole, 1.3, 0), STEEL)
		_block(site, Vector3(0.05, 0.5, 0.8), Vector3(pole, 2.3, 0.44), tint).name = "Flag"
		var card: float = DECK_HALF_X - 0.1
		_block(site, Vector3(0.08, 1.2, 0.08), Vector3(card, 0.6, 0), STEEL)
		_block(site, Vector3(0.06, 0.5, 0.7), Vector3(card, 1.4, 0), CREAM).name = "Card"
		_block(site, Vector3(0.05, 1.7, 0.05), Vector3(card, 0.85, 0.6), STEEL)
		_thermometer(site, Vector3(card, 1.6, 0.66), 0.25)
		_block(site, Vector3(0.12, 0.05, 1.0), Vector3(pole, 0.6, 0), STEEL).name = "Stick"
		_sign(site, BridgeCase.line("sign_card"), Vector3(card, 2.2, 0), 0.0045)


## A pea in a paper cup, from Posy.
func _build_cup() -> void:
	var cup: Node3D = _piece(_cup, "PaperCup", _on_deck(CUP_AT))
	_block(cup, Vector3(0.12, 0.8, 0.12), Vector3(0, 0.4, 0), PLANK[1])
	cup.add_child(TunnelLook.part(TunnelLook.cylinder(0.1, 0.18), Vector3(0, 0.89, 0), TunnelLook.flat_mat(CREAM)))
	cup.add_child(TunnelLook.part(TunnelLook.sphere(0.06), Vector3(0, 1.0, 0), TunnelLook.flat_mat(PEA)))
	_sign(cup, BridgeCase.line("sign_cup"), Vector3(0, 1.3, 0), 0.0035)


# --- Following the farm -------------------------------------------------------

func _ready() -> void:
	GameState.sticks_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	GameState.side_changed.connect(refresh)
	GameClock.day_started.connect(refresh.unbind(1))
	GameClock.guest_time_shown.connect(_guest_day)
	GameState.groundfall_changed.connect(refresh)
	refresh()


func _guest_day() -> void:
	if SticksCase.PEOPLE.any(func(who: String) -> bool: return _people[who].visible != BridgeCase.is_up(GameState, who)):
		refresh()


func refresh() -> void:
	var stage: String = GameState.bridge_stage
	var built: bool = BridgeCase.is_built(GameState)
	_called.visible = stage != ""
	_misfit.visible = stage != "" and not built
	_bridge.visible = built
	_bar.visible = built and GameState.bridge_choice == "bar"
	_cards.visible = built and GameState.bridge_choice == "cards"
	_cup.visible = stage == "relieved" and BridgeCase.them(GameState) == "TAMSIN"
	_label.text = BridgeCase.line("map_label_bridge" if built else "map_label")
	_radio.visible = _called.visible
	_radio.position = _on_deck(RADIO_AT) if built else ClaimPatch.ground(BridgeCase.TABLE_AT) + Vector3(0.45, TABLE_SIZE.y + 0.04, 0.2)
	for who: String in _people:
		_people[who].visible = _called.visible and BridgeCase.is_up(GameState, who)
		_people[who].position = stand_of(who)
	var ruler := _people.wendell.find_child("Ruler", true, false) as Node3D
	if ruler:
		ruler.visible = GameState.side_state[RulerQuest.ID].stage != "kept"
	_rest_beam(float(BridgeCase.state_of(GameState).get("cut", BridgeCase.read_mm())) - BridgeCase.true_mm())
	_waiting.clear()
	for body: StaticBody3D in _solids:
		if not _solids[body].visible:
			body.collision_layer = 0
		elif body.collision_layer == 0:
			_waiting.append(body)
	set_physics_process(_settling > 0 or built or not _waiting.is_empty())


static func stand_of(who: String) -> Vector3:
	return _on_deck(DECK_STANDS[who]) if BridgeCase.is_built(GameState) else ClaimPatch.ground(TABLE_STANDS[who])


## Lays the beam as it was last cut. One that is too long rides up on the near pin, and one that
## is too short drops off its rest. The tilt is much more than 33 mm would give; the sign says
## the real number.
func _rest_beam(off_mm: float) -> void:
	var long: bool = off_mm > 0.0
	_beam.rotation_degrees.x = -1.3 if long else 1.6
	_beam.position = Vector3(0, BEAM_REST_M + BEAM_SIZE.y * 0.5 + (0.27 if long else -0.33), 0.35 if long else -0.35)
	BridgeProps.show_miss(_half_north, _half_south, off_mm)
	_beam_sign.text = BridgeCase.line("sign_beam_long" if long else "sign_beam_short") % BridgeCase.say(absf(off_mm))


## Everyone looks at whoever is nearest.
func _process(delta: float) -> void:
	_look_left_s -= delta
	var look: bool = _look_left_s <= 0.0
	if look:
		_look_left_s = LOOK_EVERY_S
	for who: String in _people:
		var figure: NpcFigure = _people[who]
		if not figure.visible:
			continue
		if look:
			_look_at[who] = ClaimPatch.nearest_player(Vector2(figure.position.x, figure.position.z))
		ClaimPatch.turn_to(figure, _look_at.get(who), delta)


## A solid turns on once no rover or player is inside it, so nothing here can trap anyone. The
## deck doesn't wait for this PC's own walker: it lifts it.
func _physics_process(_delta: float) -> void:
	if _settling > 0:
		_settling -= 1
		return
	for body: StaticBody3D in _waiting.duplicate():
		if _is_clear(body):
			body.collision_layer = 1
			_waiting.erase(body)
	if _deck_body.collision_layer != 0:
		_lift()
	set_physics_process(_bridge.visible or not _waiting.is_empty())


## Puts this PC's walker on top when the deck came up around it, or when it got out of a rover
## or came back from a save inside it. Everybody else's walker is lifted on their own PC.
func _lift() -> void:
	var walker: Node3D = own_walker.call()
	if not is_instance_valid(walker):
		return
	var at: Vector3 = walker.global_position
	var top: float = surface_y(Vector2(at.x, at.z))
	if not is_nan(top) and at.y < top - STUCK_M:
		walker.global_position.y = top + 0.05
		if walker is CharacterBody3D:
			(walker as CharacterBody3D).velocity.y = 0.0
		# Said at once, or the farm takes this screen's walker back down to where it was.
		CoopWalkers.moved(walker.global_position, walker.rotation.y, 0.0)


func _is_clear(body: StaticBody3D) -> bool:
	var walker: Node3D = own_walker.call()
	for shape: Node in body.get_children():
		if not shape is CollisionShape3D:
			continue
		var ask := PhysicsShapeQueryParameters3D.new()
		ask.shape = shape.shape
		ask.transform = shape.global_transform
		ask.exclude = [body.get_rid()]
		for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(ask):
			if not hit["collider"] is StaticBody3D:
				return false
		if body != _deck_body and is_instance_valid(walker):
			var at: Vector3 = shape.global_transform.affine_inverse() * walker.global_position
			var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
			if absf(at.x) < half.x + WALKER_R and absf(at.z) < half.z + WALKER_R and at.y < half.y and at.y > -half.y - 2.0:
				return false
	return true
