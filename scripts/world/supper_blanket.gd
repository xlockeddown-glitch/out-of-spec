extends Node3D
## The supper blanket in the camp's yard (slice 1123): four pegs while it is being laid out, and then the
## blanket of six sheets under the camp table, each with its own pattern and all sewn with the same blue
## thread, with cushions to sit on. It is thin enough to walk over, and it stays.
const SHEET := Color("#f4ecd8")
const LINE := Color("#12202c")
const BLUE := Color("#5b8fc7")
const RED := Color("#d9705f")
const YELLOW := Color("#e6b34a")
const MINT := Color("#8fc7ae")
const THREAD := Color("#3f8fd6")
const WOOD := Color("#c98a4b")
const TERRACOTTA := Color("#e0714f")
const GOLD := Color("#ffbf35")
const TEAL := Color("#45b7ad")
## Squares of cloth in the whole blanket, three sheets wide and two deep.
const ACROSS := 48
const DEEP := 36

var _pegs: Array[Node3D] = []
var _laid: Node3D
var _tag: Label3D
var _tag_cloth: Node3D
var _seat: Node3D
var _radio: Node3D


func _init() -> void:
	name = "SupperBlanket"


func _ready() -> void:
	position = ClaimPatch.ground(VoteCase.TABLE_AT)
	for i: int in 4:
		var peg := Node3D.new()
		peg.name = "Peg%d" % (i + 1)
		add_child(peg)
		RoundKit.node(peg, "Wood", "supper_peg", _build_peg)
		_pegs.append(peg)
	_laid = Node3D.new()
	_laid.name = "Laid"
	add_child(_laid)
	RoundKit.node(_laid, "Cloth", "supper_cloth", _build_cloth)
	RoundKit.node(_laid, "Cushions", "supper_cushions", _build_cushions)
	_tag_cloth = Node3D.new()
	_laid.add_child(_tag_cloth)
	_tag = _flat("", 52, Vector3(0.75, 0.1, 1.3))
	RoundKit.node(_tag_cloth, "Cloth", "supper_tag", _build_tag)
	_seat = Node3D.new()
	_seat.name = "BestSeat"
	_seat.position = Vector3(1.85, 0, 0.15)
	_laid.add_child(_seat)
	RoundKit.node(_seat, "BigCushion", "supper_seat", _build_seat)
	_radio = Node3D.new()
	_radio.name = "Radio"
	_radio.position.y = 0.34
	_radio.rotation.y = ClaimPatch.yaw_for(GroundfallCamp.FACE_VIEW_DEG) + PI
	_seat.add_child(_radio)
	RoundKit.node(_radio, "Set", "supper_radio", _build_radio)
	GameState.side_changed.connect(_refresh)
	GameState.groundfall_changed.connect(_refresh)
	_refresh()


## Words sewn on the cloth, read from the camera's side.
func _flat(words: String, size: int, at: Vector3) -> Label3D:
	var label := ClaimPatch.label(words, size, 0.0045)
	label.position = at
	label.rotation = Vector3(-PI / 2.0, 0, 0)
	label.modulate = Color("#2c5f9a")
	label.outline_size = 0
	_laid.add_child(label)
	return label


func _refresh() -> void:
	var row: Dictionary = GameState.side_state[BlanketQuest.ID]
	visible = row.stage != ""
	_laid.visible = BlanketQuest.is_laid(GameState)
	var lean: float = 0.0 if _laid.visible else row.value if row.stage == "leans" else float(BlanketQuest.tune().start_deg)
	var at := BlanketQuest.pegs(lean)
	for i: int in 4:
		_pegs[i].position = Vector3(at[i].x, 0, at[i].y)
	_tag_cloth.visible = row.pick != ""
	_tag.text = BlanketQuest.line("tag_" + row.pick) if row.pick != "" else ""
	_seat.visible = row.pick == "seat"
	_radio.visible = VoteCase.ending_of(GameState) != VoteCase.DOWN


static func _build_peg(k: RoundKit) -> void:
	k.can(0.07, 0.06, 0.2, WOOD, Vector3.ZERO, Vector3.ZERO, 12, 0.03)
	k.ball(Vector3.ONE * 0.14, TERRACOTTA, Vector3(0, 0.22, 0))
	k.ring(0.075, 0.018, SHEET, Vector3(0, 0.12, 0))


## How high the cloth lies: soft folds, a little puff in every sheet, and edges that touch the ground.
static func _high(x: float, z: float) -> float:
	var puff: float = absf(sin(x * PI * 2.0)) * absf(sin(z * PI * 2.0)) * 0.018
	var fold: float = (sin(x * 2.3 + z * 1.1) + sin(z * 2.9 - x * 0.8)) * 0.008
	return 0.045 + puff + fold


static func _build_cloth(k: RoundKit) -> void:
	var wide: float = BlanketQuest.tune().long_m
	var deep: float = BlanketQuest.tune().short_m
	var rows: Array[PackedVector3Array] = []
	for j: int in DEEP + 1:
		var row := PackedVector3Array()
		for i: int in ACROSS + 1:
			var x := (float(i) / ACROSS - 0.5) * wide
			var z := (float(j) / DEEP - 0.5) * deep
			row.append(Vector3(x, 0.008 if i in [0, ACROSS] or j in [0, DEEP] else _high(x, z), z))
		rows.append(row)
	k.cloth(rows, pattern)
	# Blue stitches along every seam.
	for seam: int in range(1, 3):
		for stitch: int in int(deep / 0.25):
			var x := (seam / 3.0 - 0.5) * wide
			var z := -deep * 0.5 + 0.07 + stitch * 0.25
			k.rod(Vector3(x, _high(x, z) + 0.008, z), Vector3(x, _high(x, z + 0.11) + 0.008, z + 0.11), 0.011, THREAD, 5)
	for seam: int in range(1, 2):
		for stitch: int in int(wide / 0.25):
			var z := (seam / 2.0 - 0.5) * deep
			var x := -wide * 0.5 + 0.07 + stitch * 0.25
			k.rod(Vector3(x, _high(x, z) + 0.008, z), Vector3(x + 0.11, _high(x + 0.11, z) + 0.008, z), 0.011, THREAD, 5)


## The cloth the names or the thanks are sewn on.
static func _build_tag(k: RoundKit) -> void:
	k.box(Vector3(1.35, 0.03, 0.62), Color("#fffaf0"), Vector3(0.75, 0.05, 1.3), Vector3.ZERO, 0.06)


## Each sheet had its own bed: stripes, checks and dots, as they came down from the ring.
static func pattern(j: int, i: int) -> Color:
	var x := i % 16
	var z := j % 18
	match i / 16 + j / 18 * 3:
		0: return BLUE if x / 2 % 2 else SHEET
		1: return YELLOW if x % 4 == 1 and z % 4 == 1 else SHEET
		2: return RED.lightened(0.45) if (x / 4 + z / 4) % 2 else SHEET
		3: return MINT if x % 4 == 2 and z % 4 == 2 else SHEET
		4: return RED if z / 2 % 3 == 1 else SHEET
	return BLUE.lightened(0.4) if (x / 4 + z / 4) % 2 else MINT.lightened(0.5)


static func _build_cushions(k: RoundKit) -> void:
	for spot: Array in [[Vector3(-1.9, 0.04, 0.0), TERRACOTTA, 20.0], [Vector3(-1.8, 0.04, -1.15), GOLD, -15.0], [Vector3(-0.85, 0.04, -1.35), TEAL, 30.0]]:
		_cushion(k, spot[0], Vector3(0.56, 0.2, 0.56), spot[1], spot[2])


static func _cushion(k: RoundKit, at: Vector3, size: Vector3, tint: Color, turn: float) -> void:
	k.box(size, tint, at, Vector3(0, turn, 0), size.x * 0.28, size.y * 0.48)
	k.ball(Vector3(0.09, 0.05, 0.09), tint.lightened(0.35), at + Vector3(0, size.y, 0))
	for i: int in 4:
		var out := Vector3(size.x * 0.44, size.y * 0.5, 0).rotated(Vector3.UP, deg_to_rad(turn + 45.0 + i * 90.0))
		k.ball(Vector3.ONE * 0.085, tint.darkened(0.15), at + Vector3(out.x * 1.12, out.y, out.z * 1.12))


static func _build_seat(k: RoundKit) -> void:
	_cushion(k, Vector3(0, 0.05, 0), Vector3(0.84, 0.3, 0.84), Color("#8d6bb5"), 12.0)


static func _build_radio(k: RoundKit) -> void:
	k.box(Vector3(0.4, 0.28, 0.2), TERRACOTTA, Vector3.ZERO, Vector3.ZERO, 0.07, 0.05)
	k.ring(0.08, 0.02, SHEET, Vector3(-0.08, 0.14, 0.1), Vector3(90, 0, 0))
	k.ball(Vector3(0.13, 0.13, 0.03), Color("#3a2f38"), Vector3(-0.08, 0.14, 0.1))
	for i: int in 2:
		k.ball(Vector3.ONE * 0.05, GOLD, Vector3(0.1, 0.1 + i * 0.09, 0.105))
	k.rod(Vector3(0.14, 0.27, 0), Vector3(0.24, 0.58, 0), 0.012, SHEET, 6)
	k.ball(Vector3.ONE * 0.04, GOLD, Vector3(0.24, 0.59, 0))
