extends Node3D
## Posy's distance stick on its post (slice 1122), pointed at the pod it was tried on, and the basket of
## folded sheets Bram brought back. The stick comes out when the quest starts and stays. Nothing here is solid.
const AT := Vector2(-80.0, -2.0)
const BASKET := Vector3(1.0, 0, 0.85)
const WOOD := Color("#c98a4b")
const DARK := Color("#7a4d33")
const LINE := Color("#12202c")
const CREAM := Color("#fff1ca")
const WHITE := Color("#f6f2e8")
const TERRACOTTA := Color("#e0714f")
const TEAL := Color("#45b7ad")
const BLUE := Color("#5ba7cf")
const HIGH := 1.15

var _basket: Node3D
var _tag: Label3D


func _init() -> void:
	name = "DistanceStick"


func _ready() -> void:
	position = ClaimPatch.ground(AT)
	var post := Node3D.new()
	post.name = "Post"
	var way := GroundfallCamp.POD_AT - AT
	post.rotation.y = atan2(way.x, way.y)
	add_child(post)
	RoundKit.node(post, "Stick", "distance_stick", _build_stick)
	_basket = Node3D.new()
	_basket.name = "Basket"
	_basket.position = BASKET
	add_child(_basket)
	RoundKit.node(_basket, "Sheets", "sheet_basket", _build_basket)
	_tag = ClaimPatch.label("", 28, 0.0032)
	_tag.position = Vector3(0, 0.27, 0.43)
	_basket.rotation.y = ClaimPatch.yaw_for(GroundfallCamp.FACE_VIEW_DEG) + PI
	_basket.add_child(_tag)
	add_child(TunnelLook.label(CloudQuest.line("sign"), Vector3(0, 1.75, 0), LavaHubProps.CYAN))
	GameState.side_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var row: Dictionary = GameState.side_state[CloudQuest.ID]
	visible = row.stage != ""
	_basket.visible = row.stage == "chosen"
	_tag.text = CloudQuest.line("basket", {"first": SP811.integer(CloudQuest.first_sheet(GameState)), "last": SP811.integer(CloudQuest.tune().sheets)})


## Built looking along +z, toward the pod.
static func _build_stick(k: RoundKit) -> void:
	k.can(0.17, 0.13, 0.09, DARK, Vector3.ZERO, Vector3.ZERO, 14, 0.04)
	k.can(0.055, 0.045, HIGH - 0.06, WOOD, Vector3(0, 0.04, 0), Vector3.ZERO, 12, 0.02)
	k.ball(Vector3.ONE * 0.15, TERRACOTTA, Vector3(0, HIGH - 0.02, 0))
	# The long arm, 60 cm from the eyepiece to the wires.
	k.box(Vector3(0.05, 0.05, 0.66), WOOD, Vector3(0, HIGH + 0.02, 0.02), Vector3.ZERO, 0.02)
	k.ring(0.07, 0.022, TEAL, Vector3(0, HIGH + 0.15, -0.3), Vector3(90, 0, 0))
	k.can(0.018, 0.018, 0.08, TEAL, Vector3(0, HIGH + 0.03, -0.3), Vector3.ZERO, 8, 0.005)
	# The cross stick with its two sliding wires.
	k.box(Vector3(0.4, 0.05, 0.05), CREAM, Vector3(0, HIGH + 0.06, 0.3), Vector3.ZERO, 0.02)
	for side: float in [-0.1, 0.1]:
		k.ball(Vector3.ONE * 0.075, TERRACOTTA, Vector3(side, HIGH + 0.06, 0.3))
		k.can(0.01, 0.01, 0.24, DARK, Vector3(side, HIGH + 0.08, 0.3), Vector3.ZERO, 8, 0.003)
		k.ball(Vector3.ONE * 0.035, TERRACOTTA, Vector3(side, HIGH + 0.33, 0.3))
	# Posy's mitten dries on the post.
	k.ball(Vector3(0.13, 0.19, 0.08), TERRACOTTA, Vector3(0.1, 0.66, 0.0), Vector3(0, 0, 10))
	k.ball(Vector3(0.06, 0.1, 0.06), TERRACOTTA, Vector3(0.18, 0.7, 0.0), Vector3(0, 0, -35))
	k.ring(0.05, 0.02, CREAM, Vector3(0.085, 0.78, 0), Vector3(0, 0, 10))


static func _build_basket(k: RoundKit) -> void:
	k.can(0.44, 0.36, 0.34, WOOD, Vector3.ZERO, Vector3.ZERO, 20, 0.06)
	for y: float in [0.1, 0.2]:
		k.ring(0.4 + y * 0.12, 0.02, DARK, Vector3(0, y, 0))
	k.ring(0.43, 0.035, WOOD.lightened(0.15), Vector3(0, 0.35, 0))
	for side: float in [-1.0, 1.0]:
		k.ring(0.1, 0.025, DARK, Vector3(side * 0.44, 0.38, 0), Vector3(90, 0, 0))
	# Folded sheets in three piles, each with a blue seam.
	for pile: int in 3:
		var at := Vector3([-0.17, 0.16, 0.0][pile], 0.3, [-0.1, -0.08, 0.15][pile])
		for i: int in 4:
			k.box(Vector3(0.32, 0.075, 0.26), WHITE if (i + pile) % 2 == 0 else CREAM, at + Vector3(0, i * 0.065, 0), Vector3(0, [8, -12, 4][pile] + i * 2, 0), 0.035)
		k.box(Vector3(0.3, 0.012, 0.02), BLUE, at + Vector3(0, 0.272, 0.0), Vector3(0, [8, -12, 4][pile] + 6, 0), 0.005)
