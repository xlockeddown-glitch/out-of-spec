extends Node3D
## The camp's drop pole (slice 1120): bells at every meter and a sheet with a bag of beans at the top.
## It goes up when the quest starts and stays. The washing line has the number on its sheet, and later
## Tamsin's thank-you card. Nothing here is solid, and everything is done beside Tamsin.
const AT := Vector2(-88.15, -8.5)
const WOOD := Color("#c98a4b")
const DARK := Color("#7a4d33")
const CREAM := Color("#fff1ca")
const TERRACOTTA := Color("#e0714f")
const GOLD := Color("#ffbf35")
const BLUE := Color("#5ba7cf")
const PAPER := Color("#fffaf0")
## Where the sheet falls, clear of the pole.
const ARM := 1.25

var _pole: Node3D
var _card: Node3D
var _words: Label3D


func _init() -> void:
	name = "DropPole"


func _ready() -> void:
	_pole = Node3D.new()
	_pole.name = "Pole"
	_pole.position = ClaimPatch.ground(AT)
	_pole.rotation.y = ClaimPatch.yaw_for(GroundfallCamp.FACE_VIEW_DEG)
	add_child(_pole)
	RoundKit.node(_pole, "Bells", "drop_pole", _build_pole)
	RoundKit.node(_pole, "Sheet", "drop_sheet", _build_sheet, Vector3(ARM, Bed114Quest.tune().bells + 0.1, 0))
	_pole.add_child(TunnelLook.label(Bed114Quest.line("sign"), Vector3(0, Bed114Quest.tune().bells + 1.3, 0), LavaHubProps.CYAN))
	var rope := Node3D.new()
	rope.name = "OnTheLine"
	rope.position = ClaimPatch.ground(GroundfallCamp.LINE_AT)
	rope.rotation.y = ClaimPatch.yaw_for(GroundfallCamp.FACE_VIEW_DEG)
	add_child(rope)
	_sewn(rope)
	_card = RoundKit.node(rope, "ThankYouCard", "thank_you_card", _build_card, Vector3(2.02, 1.5, -0.16))
	_words = ClaimPatch.label("", 30, 0.0021)
	_words.position = Vector3(0, 0.03, -0.03)
	_words.rotation.y = PI
	_words.width = 250
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_child(_words)
	GameState.side_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var row: Dictionary = GameState.side_state[Bed114Quest.ID]
	_pole.visible = row.stage != ""
	_card.visible = row.stage == "chosen"
	_words.text = Bed114Quest.line(row.pick) if row.pick != "" else ""


## The number that started it, on a patch sewn to the sheet.
static func _sewn(rope: Node3D) -> void:
	var patch: Node3D = RoundKit.node(rope, "Number", "sheet_number", func(k: RoundKit) -> void:
		k.box(Vector3(0.46, 0.25, 0.02), PAPER, Vector3.ZERO, Vector3.ZERO, 0.03)
		for i: int in 5:
			for side: float in [-1.0, 1.0]:
				k.box(Vector3(0.05, 0.012, 0.01), TERRACOTTA, Vector3(-0.16 + i * 0.08, side * 0.1, -0.012)), Vector3(1.25, 0.9, -0.1))
	var number: Label3D = ClaimPatch.label("114", 44, 0.0036)
	number.position.z = -0.025
	number.rotation.y = PI
	patch.add_child(number)


static func _build_pole(k: RoundKit) -> void:
	var bells: int = Bed114Quest.tune().bells
	var high: float = bells + 0.75
	k.can(0.46, 0.4, 0.14, DARK, Vector3.ZERO, Vector3.ZERO, 16, 0.05)
	for i: int in 3:
		k.ball(Vector3(0.34, 0.26, 0.32), [Color("#b9a7a0"), Color("#a08f8a"), Color("#c8b8ae")][i],
			Vector3(cos(i * 2.1 + 0.4) * 0.34, 0.14, sin(i * 2.1 + 0.4) * 0.34), Vector3(0, i * 40, 0))
	var line: Array[Vector2] = []
	var tints: Array[Color] = []
	# One band a meter, so the pole is its own ruler.
	for i: int in bells * 2 + 2:
		line.append(Vector2(0.085 - i * 0.002, minf(high, i * 0.5 + 0.1)))
		tints.append(CREAM if (i / 2) % 2 == 0 else TERRACOTTA)
	k.lathe(line, tints)
	k.ball(Vector3.ONE * 0.24, GOLD, Vector3(0, high + 0.05, 0))
	# The arm with its brace and pulley.
	k.rod(Vector3(-0.3, high - 0.18, 0), Vector3(ARM + 0.12, high - 0.18, 0), 0.06, WOOD)
	k.rod(Vector3(0.05, high - 0.85, 0), Vector3(0.72, high - 0.22, 0), 0.045, WOOD)
	k.can(0.11, 0.11, 0.07, DARK, Vector3(ARM, high - 0.3, -0.035), Vector3(90, 0, 0))
	k.tube([Vector3(ARM, high - 0.35, 0), Vector3(0.5, high - 0.5, -0.1), Vector3(0.1, 3.0, -0.13), Vector3(0.1, 1.1, -0.12)], 0.018, CREAM, 5)
	k.can(0.05, 0.05, 0.3, WOOD, Vector3(0.1, 1.15, -0.28), Vector3(90, 0, 0))
	for i: int in bells:
		var y: float = bells - i - 0.62
		k.rod(Vector3(0, y + 0.2, 0), Vector3(0.44, y + 0.2, 0), 0.03, WOOD)
		k.can(0.14, 0.05, 0.19, GOLD, Vector3(0.44, y - 0.02, 0), Vector3.ZERO, 14, 0.03)
		k.ball(Vector3.ONE * 0.07, DARK, Vector3(0.44, y - 0.04, 0))


## The sheet waits at the top, spread like a small canopy with its bag on four strings.
static func _build_sheet(k: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in 9:
		var row := PackedVector3Array()
		for j: int in 13:
			var x: float = j / 6.0 - 1.0
			var z: float = i / 4.0 - 1.0
			row.append(Vector3(x * 0.72, 0.32 - 0.3 * (x * x + z * z) * 0.5 + 0.03 * sin(j * 1.57), z * 0.5))
		rows.append(row)
	k.cloth(rows, func(_i: int, j: int) -> Color: return BLUE if (j / 2) % 2 == 0 else CREAM)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.rod(Vector3(x * 0.7, 0.03, z * 0.48), Vector3(0, -0.5, 0), 0.012, CREAM, 5)
	k.ball(Vector3(0.36, 0.38, 0.34), TERRACOTTA, Vector3(0, -0.7, 0))
	k.can(0.06, 0.11, 0.1, TERRACOTTA, Vector3(0, -0.55, 0))
	k.ring(0.075, 0.018, GOLD, Vector3(0, -0.53, 0))


static func _build_card(k: RoundKit) -> void:
	k.box(Vector3(0.6, 0.46, 0.025), PAPER, Vector3.ZERO, Vector3.ZERO, 0.04)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.035, 0.12, 0.05), WOOD, Vector3(side * 0.21, 0.22, 0), Vector3(0, 0, side * 5))
	# A small heart in the corner.
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(0.06, 0.06, 0.02), TERRACOTTA, Vector3(0.21 + side * 0.02, -0.15, -0.015))
	k.box(Vector3(0.045, 0.045, 0.015), TERRACOTTA, Vector3(0.21, -0.17, -0.015), Vector3(0, 0, 45))
