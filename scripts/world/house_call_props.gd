class_name HouseCallProps
extends Node3D
## The stand of a house call (slice 1190), there only while the call is open: a folding table with the
## lab's orange reference on it, facing away, the friend's own gauge facing the front, and a sign on a
## post. What the gauge is part of comes from `look` in data/house_calls.json.
##
## Scenery: no bodies, nothing saved or sent, worked out alike by host and guest. Sizes are [PLACEHOLDER].

const ORANGE := Color("#ef9a5b")
const RUST := Color("#b9643a")
const CREAM := Color("#fff1d3")
const INK := Color("#3a2c26")
const TEAL := Color("#5f9e97")
const WATER := Color("#7cc4cf")
const DUCK := Color("#ffd24e")
const SCREEN := Color("#24403e")
const DIGITS := Color("#b9f5dd")
const DIGITS_DIM := Color("#b9f5dd", 0.45)
const SHEET := Color("#fffaf0")
const SIGN_UP: float = 1.15
const TABLE_TOP: float = 0.72

var _shown: String = ""


static func install(world: Node) -> HouseCallProps:
	var props := HouseCallProps.new()
	props.name = "HouseCallProps"
	world.add_child(props)
	return props


func _ready() -> void:
	GameState.house_calls_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var place: Dictionary = HouseCall.row_of(GameState)
	var id: String = str(place.get("id", ""))
	if id == _shown:
		return
	_shown = id
	for piece: Node in get_children():
		remove_child(piece)
		piece.queue_free()
	if place.is_empty():
		return
	var at: Vector2 = HouseCall.spot(place)
	position = Vector3(at.x, Terrain.height(at, GameState.dug), at.y)
	rotation.y = deg_to_rad(float(place.face_deg))
	RoundKit.node(self, "Table", "house_call_table", table)
	RoundKit.node(self, "Reference", "house_call_reference", reference, Vector3(-0.34, TABLE_TOP, -0.02))
	match str(place.look):
		"scale":
			RoundKit.node(self, "Gauge", "house_call_scale", hanging_scale, Vector3(0.95, 0, -0.1))
		"bath":
			RoundKit.node(self, "Gauge", "house_call_bath", bath, Vector3(1.05, 0, 0))
		_:
			RoundKit.node(self, "Gauge", "house_call_pressure", pressure, Vector3(0.34, TABLE_TOP, 0))
	_sign(Vector3(-1.1, 0, 0.1))


func _sign(at: Vector3) -> void:
	var card := Node3D.new()
	card.name = "Sign"
	card.position = at + Vector3.UP * SIGN_UP
	add_child(card)
	RoundKit.node(card, "Board", "house_call_sign", board)
	RoundKit.node(card, "Post", "house_call_post", CampSurveyArt.card_post.bind(SIGN_UP))
	var words: Label3D = ClaimPatch.label(HouseCall.line("sign"), 52, 0.0034)
	words.name = "Words"
	words.position = Vector3(0, -0.01, 0.05)
	card.add_child(words)


## Cream letters on a clay board: the sun is behind it in the morning, and a pale board went gray then.
static func board(k: RoundKit) -> void:
	k.box(Vector3(1.1, 0.42, 0.06), CampSurveyArt.TWINE, Vector3.ZERO, Vector3(0, 0, 1.5), 0.15, 0.025)
	k.box(Vector3(1.0, 0.32, 0.03), CampSurveyArt.CLAY, Vector3(0, 0, 0.025), Vector3(0, 0, 1.5), 0.11, 0.012)
	for x: float in [-0.44, 0.44]:
		k.ball(Vector3(0.045, 0.045, 0.03), CampSurveyArt.BRASS, Vector3(x, 0.1 * signf(x), 0.042))


static func table(k: RoundKit) -> void:
	k.box(Vector3(1.28, 0.06, 0.66), CampSurveyArt.TWINE, Vector3(0, TABLE_TOP - 0.03, 0), Vector3.ZERO, 0.12, 0.02)
	k.box(Vector3(0.6, 0.02, 0.69), CampSurveyArt.SAGE, Vector3(0.02, TABLE_TOP - 0.008, 0), Vector3.ZERO, 0.03, 0.005)
	k.box(Vector3(0.6, 0.16, 0.02), CampSurveyArt.SAGE, Vector3(0.02, TABLE_TOP - 0.1, 0.342), Vector3.ZERO, 0.005, 0.005)
	for x: float in [-0.5, 0.5]:
		for z: float in [-1.0, 1.0]:
			k.rod(Vector3(x, TABLE_TOP - 0.05, z * 0.22), Vector3(x * 1.08, 0.0, -z * 0.28), 0.028, CampSurveyArt.HIDE)
		k.ball(Vector3(0.09, 0.09, 0.09), CampSurveyArt.BRASS, Vector3(x * 1.04, TABLE_TOP * 0.53, 0))
	# The lab's tote under it.
	k.box(Vector3(0.5, 0.3, 0.34), TEAL, Vector3(-0.05, 0.16, 0), Vector3(0, 11, 0), 0.08, 0.04)
	k.box(Vector3(0.53, 0.07, 0.37), TEAL.darkened(0.25), Vector3(-0.05, 0.3, 0), Vector3(0, 11, 0), 0.08, 0.03)
	k.tube([Vector3(-0.19, 0.32, 0.03), Vector3(-0.13, 0.41, 0.015), Vector3(0.03, 0.41, -0.015), Vector3(0.09, 0.32, -0.03)], 0.018, INK)


## Its display is on the far side: whoever reads it stands behind the table.
static func reference(k: RoundKit) -> void:
	k.box(Vector3(0.42, 0.3, 0.22), ORANGE, Vector3(0, 0.18, 0), Vector3.ZERO, 0.07, 0.05)
	k.box(Vector3(0.44, 0.06, 0.24), RUST, Vector3(0, 0.09, 0), Vector3.ZERO, 0.07, 0.02)
	k.box(Vector3(0.3, 0.14, 0.02), SCREEN, Vector3(0, 0.21, -0.112), Vector3.ZERO, 0.008, 0.008)
	k.tube([Vector3(-0.15, 0.31, 0), Vector3(-0.13, 0.41, 0), Vector3(0.13, 0.41, 0), Vector3(0.15, 0.31, 0)], 0.022, INK, 8)
	for x: float in [-0.15, 0.15]:
		k.can(0.03, 0.035, 0.04, INK, Vector3(x, 0, 0.06))
		k.can(0.03, 0.035, 0.04, INK, Vector3(x, 0, -0.06))
	# The certificate's sticker on its back.
	k.box(Vector3(0.15, 0.1, 0.012), CREAM, Vector3(-0.07, 0.21, 0.112), Vector3.ZERO, 0.005, 0.005)
	k.can(0.03, 0.03, 0.014, CampSurveyArt.CLAY, Vector3(-0.025, 0.19, 0.112), Vector3(90, 0, 0), 10, 0.003)


## A round dial looking along +Z: `wide` is its radius and `at` its middle.
static func dial(k: RoundKit, at: Vector3, wide: float, needle_deg: float) -> void:
	k.can(wide, wide, 0.11, CampSurveyArt.BRASS, at - Vector3(0, 0, 0.07), Vector3(90, 0, 0), 22, 0.02)
	k.can(wide * 0.86, wide * 0.86, 0.02, CREAM, at + Vector3(0, 0, 0.03), Vector3(90, 0, 0), 22, 0.004)
	var front: float = 0.053
	for i: int in 7:
		var turn: float = deg_to_rad(225.0 - i * 45.0)
		var way := Vector3(cos(turn), sin(turn), 0)
		k.rod(at + way * wide * 0.64 + Vector3(0, 0, front), at + way * wide * 0.78 + Vector3(0, 0, front), 0.008, INK, 5)
	var to := Vector3(cos(deg_to_rad(needle_deg)), sin(deg_to_rad(needle_deg)), 0)
	k.rod(at - to * wide * 0.16 + Vector3(0, 0, front + 0.008), at + to * wide * 0.62 + Vector3(0, 0, front + 0.008), 0.012, CampSurveyArt.CLAY, 6)
	k.ball(Vector3(0.05, 0.05, 0.03), INK, at + Vector3(0, 0, front + 0.01))


static func pressure(k: RoundKit) -> void:
	k.can(0.15, 0.13, 0.05, CampSurveyArt.PINE)
	k.can(0.045, 0.045, 0.22, CampSurveyArt.BRASS, Vector3(0, 0.03, 0))
	dial(k, Vector3(0, 0.42, 0.03), 0.22, 118.0)
	# The valve Rick turns, and the hose both gauges hang on.
	k.rod(Vector3(0, 0.12, 0), Vector3(0.24, 0.12, 0), 0.03, CampSurveyArt.BRASS)
	k.ring(0.085, 0.02, Color("#d8574a"), Vector3(0.25, 0.12, 0), Vector3(0, 0, 90), 14)
	for turn: float in [0.0, PI * 0.5]:
		k.rod(Vector3(0.25, 0.12 - cos(turn) * 0.08, -sin(turn) * 0.08), Vector3(0.25, 0.12 + cos(turn) * 0.08, sin(turn) * 0.08), 0.012, Color("#d8574a"))
	k.tube(RoundKit.curve([Vector3(-0.03, 0.1, 0), Vector3(-0.2, 0.05, 0.14), Vector3(-0.36, 0.05, 0.16), Vector3(-0.56, 0.12, 0.1)]), 0.022, INK, 7)


static func hanging_scale(k: RoundKit) -> void:
	var top := Vector3(0, 1.95, 0)
	for foot: Vector3 in [Vector3(-0.42, 0, 0.3), Vector3(0.42, 0, 0.3), Vector3(0, 0, -0.5)]:
		k.rod(foot, top + (top - foot) * 0.06, 0.038, CampSurveyArt.HIDE)
		k.ball(Vector3(0.13, 0.07, 0.13), CampSurveyArt.CLAY, foot)
	k.ring(0.06, 0.028, CampSurveyArt.TWINE, top, Vector3.ZERO, 12)
	k.ring(0.06, 0.024, CampSurveyArt.TWINE, top - Vector3(0, 0.06, 0), Vector3.ZERO, 12)
	k.rod(top, Vector3(0, 1.66, 0), 0.016, INK)
	dial(k, Vector3(0, 1.4, 0.02), 0.25, 60.0)
	k.rod(Vector3(0, 1.17, 0), Vector3(0, 1.02, 0), 0.018, INK)
	k.ring(0.045, 0.014, INK, Vector3(0, 0.99, 0), Vector3(90, 0, 0), 10)
	# The sack of ore on the hook.
	k.lathe([Vector2(0, 0.36), Vector2(0.16, 0.37), Vector2(0.24, 0.46), Vector2(0.24, 0.6), Vector2(0.17, 0.74), Vector2(0.06, 0.85),
			Vector2(0.05, 0.88), Vector2(0.11, 0.97), Vector2(0, 0.95)], [CampSurveyArt.TWINE], Vector3.ZERO, Vector3.ZERO, 14)
	k.ring(0.06, 0.02, CampSurveyArt.CLAY, Vector3(0, 0.865, 0), Vector3.ZERO, 12)
	k.box(Vector3(0.15, 0.13, 0.02), CampSurveyArt.SAGE, Vector3(0.03, 0.55, 0.235), Vector3(0, 0, 9), 0.01, 0.01)


static func bath(k: RoundKit) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.4, 0), Vector2(0.44, 0.03), Vector2(0.5, 0.5), Vector2(0.52, 0.53), Vector2(0.48, 0.55), Vector2(0.45, 0.5),
			Vector2(0.44, 0.44), Vector2(0, 0.44)], [CampSurveyArt.PEACH, CampSurveyArt.PEACH, CampSurveyArt.PEACH, CampSurveyArt.OAT, CampSurveyArt.OAT, CampSurveyArt.OAT, WATER, WATER], Vector3.ZERO, Vector3.ZERO, 22)
	for y: float in [0.13, 0.38]:
		k.ring(0.425 + y * 0.13, 0.02, CampSurveyArt.BRASS, Vector3(0, y, 0), Vector3.ZERO, 22)
	for i: int in 12:  # The staves.
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0)
		k.rod(way * 0.44 + Vector3(0, 0.05, 0), way * 0.497 + Vector3(0, 0.49, 0), 0.01, CampSurveyArt.CLAY, 4)
	# The thermometer stands in the water, its face over the rim.
	k.rod(Vector3(0.12, 0.3, -0.2), Vector3(0.12, 0.88, -0.2), 0.022, CampSurveyArt.BRASS)
	dial(k, Vector3(0.12, 1.02, -0.18), 0.22, 100.0)
	# Steam would hide the dial. A duck does not.
	k.ball(Vector3(0.2, 0.13, 0.15), DUCK, Vector3(-0.16, 0.49, 0.16), Vector3(0, 28, 0))
	k.ball(Vector3(0.11, 0.11, 0.11), DUCK, Vector3(-0.1, 0.6, 0.13))
	k.ball(Vector3(0.06, 0.03, 0.05), ORANGE, Vector3(-0.045, 0.595, 0.11), Vector3(0, 28, 0))
	for z: float in [0.045, -0.03]:
		k.ball(Vector3(0.018, 0.022, 0.018), INK, Vector3(-0.065, 0.625, 0.13 + z))
	k.ball(Vector3(0.07, 0.08, 0.05), DUCK, Vector3(-0.26, 0.54, 0.21), Vector3(0, 28, 34))
