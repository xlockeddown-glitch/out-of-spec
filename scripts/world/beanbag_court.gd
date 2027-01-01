extends Node3D
## The camp's beanbag court (slice 1121), on the quiet side of the pod and the shelter: a throwing mat, a post
## at every meter, the peg with the last two bags beside it, and the sign with the camp's rule. It comes out
## when the quest starts and stays. Nothing here is solid, and everything is done beside Dov.
const AT := Vector2(-86.9, -9.3)
const WOOD := Color("#c98a4b")
const DARK := Color("#7a4d33")
const CREAM := Color("#fff1ca")
const TERRACOTTA := Color("#e0714f")
const GOLD := Color("#ffbf35")
const BLUE := Color("#5ba7cf")
const LONG := 5.0

var _rule: Label3D
var _peg: Node3D
var _day := -1


func _init() -> void:
	name = "BeanbagCourt"


func _ready() -> void:
	position = ClaimPatch.ground(AT)
	RoundKit.node(self, "Lane", "beanbag_lane", _build_lane)
	_peg = Node3D.new()
	_peg.name = "Peg"
	add_child(_peg)
	RoundKit.node(_peg, "Bags", "beanbag_peg", _build_peg)
	var sign := Node3D.new()
	sign.name = "Sign"
	sign.position = Vector3(LONG + 0.75, 0, 0.1)
	sign.rotation.y = ClaimPatch.yaw_for(GroundfallCamp.FACE_VIEW_DEG)
	add_child(sign)
	RoundKit.node(sign, "Board", "beanbag_board", _build_board)
	_rule = ClaimPatch.label("", 30, 0.0036)
	_rule.position = Vector3(0, 1.12, -0.06)
	_rule.rotation.y = PI
	_rule.width = 250
	_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sign.add_child(_rule)
	add_child(TunnelLook.label(BeanbagQuest.line("sign"), Vector3(LONG * 0.5, 1.5, 0), LavaHubProps.CYAN))
	GameState.side_changed.connect(_refresh)
	GameClock.day_started.connect(_new_day.unbind(1))
	GameClock.guest_time_shown.connect(_new_day)  # A guest gets no day_started.
	_refresh()


func _new_day() -> void:
	if _day != GameClock.get_day_index():
		_refresh()


func _refresh() -> void:
	_day = GameClock.get_day_index()
	var row: Dictionary = GameState.side_state[BeanbagQuest.ID]
	visible = row.stage != ""
	_rule.text = BeanbagQuest.line("sign_" + row.pick if row.pick != "" else "sign_none")
	# The peg moves in the morning, once there is a round every day.
	_peg.position.x = BeanbagQuest.peg_m(GameState) if row.stage == "chosen" else 3.2


static func _build_lane(k: RoundKit) -> void:
	# A striped mat to stand on.
	for i: int in 5:
		k.box(Vector3(0.14, 0.05, 0.84), CREAM if i % 2 == 0 else TERRACOTTA, Vector3(-0.3 + i * 0.13, 0.0, 0), Vector3.ZERO, 0.03)
	# A post on both sides at every meter, with a rope between them.
	for side: float in [-0.5, 0.5]:
		var rope: Array[Vector3] = []
		for i: int in int(LONG) + 1:
			var x := float(i) if i > 0 else 0.42
			k.can(0.055, 0.045, 0.2, WOOD, Vector3(x, 0, side), Vector3.ZERO, 10, 0.02)
			k.ball(Vector3.ONE * 0.11, GOLD if i % 2 == 0 else BLUE, Vector3(x, 0.17, side))
			rope.append(Vector3(x, 0.13, side))
			if i < int(LONG):
				rope.append(Vector3((x + i + 1.0) * 0.5, 0.05, side))
		k.tube(RoundKit.curve(rope, 4), 0.014, CREAM, 5)


static func _build_peg(k: RoundKit) -> void:
	k.can(0.14, 0.11, 0.06, DARK, Vector3.ZERO, Vector3.ZERO, 14, 0.03)
	for i: int in 4:
		k.can(0.05, 0.048, 0.11, TERRACOTTA if i % 2 == 0 else CREAM, Vector3(0, 0.05 + i * 0.1, 0), Vector3.ZERO, 12, 0.01)
	k.ball(Vector3.ONE * 0.16, GOLD, Vector3(0, 0.45, 0))
	# Ferro's wide bag and Dov's small one, slumped the way full bags lie.
	_bag(k, Vector3(-0.38, 0, 0.16), 0.36, TERRACOTTA)
	_bag(k, Vector3(0.24, 0, -0.18), 0.17, BLUE)


static func _bag(k: RoundKit, at: Vector3, wide: float, tint: Color) -> void:
	k.ball(Vector3(wide, wide * 0.42, wide), tint, at + Vector3(0, wide * 0.02, 0))
	k.ball(Vector3(wide * 0.62, wide * 0.34, wide * 0.6), tint.lightened(0.12), at + Vector3(wide * 0.08, wide * 0.12, 0), Vector3(0, 30, 8))
	k.ring(wide * 0.16, wide * 0.04, CREAM, at + Vector3(wide * 0.12, wide * 0.3, 0))


static func _build_board(k: RoundKit) -> void:
	for side: float in [-1.0, 1.0]:
		k.can(0.055, 0.045, 1.5, WOOD, Vector3(side * 0.44, 0, 0.02), Vector3.ZERO, 10, 0.02)
		k.ball(Vector3.ONE * 0.13, GOLD, Vector3(side * 0.44, 1.5, 0.02))
	k.box(Vector3(1.1, 0.72, 0.06), DARK, Vector3(0, 0.76, 0), Vector3.ZERO, 0.08)
	k.box(Vector3(1.0, 0.62, 0.04), CREAM, Vector3(0, 0.81, -0.025), Vector3.ZERO, 0.06)
