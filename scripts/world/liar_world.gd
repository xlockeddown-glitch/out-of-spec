class_name LiarWorld
extends Node3D
## What The Kindest Liar leaves beside the Quills' ship (slice 456), by the road taken. Told
## today: the page of Ballast's log, put right in the captain's pencil and pinned to a post.
## Told by Ballast in the morning: its own chalk board, full size, with Pim's wool rosette.
## Made of plain shapes in both looks; nothing here is solid. It stands on the ground the ship
## keeps, so nothing is built or dug under it.
## Sizes and tints are [PLACEHOLDER].

const FACE_VIEW_DEG: float = QuillShip.FACE_VIEW_DEG
const WOOD := Color("#b08d62")
const SLATE := Color("#3b4450")
const CHALK := Color("#f3f1e6")
const PENCIL := Color("#e2b23c")
const WOOL := Color("#d9667a")
const RIBBON := Color("#7b5a86")
const LABEL_UP_M: float = 2.4
const LABEL_FONT: int = 20  ## Smaller than a place's name: it is a caption, not a place.

var _pinned: Node3D
var _chalked: Node3D
var _label: Label3D


static func build() -> LiarWorld:
	var root := LiarWorld.new()
	root.name = "LiarWorld"
	var piece: Node3D = QuillShip._piece(root, "Board", LiarCase.BOARD_AT, FACE_VIEW_DEG)
	root._pinned = Node3D.new()
	root._pinned.name = "Pinned"
	piece.add_child(root._pinned)
	_pinned_page(root._pinned)
	root._chalked = Node3D.new()
	root._chalked.name = "Chalked"
	piece.add_child(root._chalked)
	_chalk_board(root._chalked)
	root._label = TunnelLook.label("", Vector3.UP * LABEL_UP_M, QuillShip.HULL)
	root._label.font_size = LABEL_FONT
	piece.add_child(root._label)
	if CuteLook.enabled():
		CuteLook.add_blob_shadow(piece, Vector2(1.5, 1.0))
	return root


## A post, a cork board, and one page with twenty pencilled bars: wide ones, nearly all of
## them over the line. The pencil hangs on its string.
static func _pinned_page(piece: Node3D) -> void:
	QuillShip._block(piece, Vector3(0.12, 1.9, 0.12), Vector3(0, 0.95, 0.08), WOOD)
	QuillShip._block(piece, Vector3(1.3, 1.05, 0.08), Vector3(0, 1.55, 0), WOOD)
	QuillShip._block(piece, Vector3(0.86, 0.94, 0.03), Vector3(-0.12, 1.55, -0.05), QuillShip.PAPER, Vector3(0, 0, 2))
	QuillShip._block(piece, Vector3(0.03, 0.8, 0.02), Vector3(-0.12, 1.53, -0.07), QuillShip.ROSE, Vector3(0, 0, 2))
	for i: int in 8:
		var wide: float = 0.5 + 0.1 * float((i * 5) % 3)
		var off: float = 0.07 * float((i * 3) % 4 - 1.5)
		QuillShip._block(piece, Vector3(wide, 0.035, 0.02), Vector3(-0.12 + off, 1.88 - i * 0.095, -0.075), QuillShip.COAT, Vector3(0, 0, 2))
	QuillShip._round(piece, 0.045, 0.05, Vector3(-0.12, 1.98, -0.08), QuillShip.BRASS, Vector3(90, 0, 0))
	QuillShip._block(piece, Vector3(0.015, 0.5, 0.015), Vector3(0.48, 1.72, -0.06), QuillShip.COAT)
	QuillShip._block(piece, Vector3(0.05, 0.34, 0.05), Vector3(0.48, 1.32, -0.06), PENCIL, Vector3(0, 0, 8))


## A slate on an easel, chalked very large, and a wool rosette on its corner.
static func _chalk_board(piece: Node3D) -> void:
	for x: float in [-0.55, 0.55]:
		QuillShip._block(piece, Vector3(0.09, 2.0, 0.09), Vector3(x, 0.98, 0.1), WOOD, Vector3(-9, 0, 0))
	QuillShip._block(piece, Vector3(0.09, 1.9, 0.09), Vector3(0, 0.9, 0.5), WOOD, Vector3(16, 0, 0))
	QuillShip._block(piece, Vector3(1.5, 1.1, 0.07), Vector3(0, 1.45, 0), WOOD, Vector3(-9, 0, 0))
	QuillShip._block(piece, Vector3(1.36, 0.96, 0.03), Vector3(0, 1.45, -0.04), SLATE, Vector3(-9, 0, 0))
	# One enormous bar, with ends on it, and the line it holds.
	QuillShip._block(piece, Vector3(1.0, 0.09, 0.02), Vector3(0, 1.58, -0.085), CHALK, Vector3(-9, 0, 0))
	for x: float in [-0.5, 0.5]:
		QuillShip._block(piece, Vector3(0.06, 0.3, 0.02), Vector3(x, 1.58, -0.085), CHALK, Vector3(-9, 0, 0))
	QuillShip._block(piece, Vector3(0.05, 0.62, 0.02), Vector3(0.12, 1.5, -0.075), PENCIL, Vector3(-9, 0, 0))
	for i: int in 3:
		QuillShip._block(piece, Vector3(0.5 - i * 0.12, 0.045, 0.02), Vector3(-0.3, 1.3 - i * 0.1, -0.035), CHALK, Vector3(-9, 0, 0))
	QuillShip._block(piece, Vector3(1.5, 0.06, 0.16), Vector3(0, 0.9, -0.1), WOOD)
	QuillShip._block(piece, Vector3(0.16, 0.05, 0.05), Vector3(0.3, 0.955, -0.12), CHALK)
	# Pim's rosette: BIGGEST HONEST ERROR, in wool.
	var at := Vector3(0.66, 1.95, -0.16)
	for ribbon: float in [-16.0, 16.0]:
		QuillShip._block(piece, Vector3(0.11, 0.42, 0.03), at + Vector3(ribbon * 0.005, -0.27, 0.01), RIBBON, Vector3(0, 0, ribbon))
	QuillShip._round(piece, 0.24, 0.05, at, WOOL, Vector3(90, 0, 0))
	QuillShip._round(piece, 0.17, 0.07, at, RIBBON, Vector3(90, 0, 0))
	QuillShip._round(piece, 0.11, 0.09, at, QuillShip.PAPER, Vector3(90, 0, 0))


func _ready() -> void:
	GameState.second_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var state: Dictionary = LiarCase.of(GameState.second_state)
	var up: bool = bool(state.done) and LiarCase.open(GameState)
	visible = up
	_pinned.visible = up and str(state.choice) == "now"
	_chalked.visible = up and str(state.choice) == "morning"
	_label.text = LiarCase.board_line(state) if up else ""
