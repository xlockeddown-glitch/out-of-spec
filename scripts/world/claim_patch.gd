class_name ClaimPatch
extends Node3D
## The Marmalade Patch on the farm's surface (slice 381): Roz's stuck rover in its puddle,
## the claim board with its hook scale, the flag, the sighting mark and the check post,
## and Roz. The rules are ClaimCase's; this only stands them up and says what E does there.
## Sizes, colors and copy are [PLACEHOLDER].

const CENTER: Vector2 = ClaimCase.CENTER
const DIG_REFUSAL: String = "Leave the ground under Roz's claim clear."  # [PLACEHOLDER]
## Every model faces -Z. Bearings turn to a yaw by yaw_for().
const FACE_VIEW_DEG: float = 135.0  # south-east, where the farm camera looks from
## Roz's truck, without its puddle: its middle from the model's origin and its size [PLACEHOLDER].
const TRUCK_OFFSET := Vector3(1.0, 0.0, -1.0)
const TRUCK_SIZE := Vector3(3.2, 2.2, 3.8)
const BOARD_SIZE := Vector3(2.6, 2.4, 0.8)
const SIGN_SIZE := Vector3(1.6, 4.2, 0.6)
const POST_SIZE := Vector3(0.6, 2.6, 0.6)
## How far Roz looks round for a player, how often she looks, and how fast she turns.
const LOOK_M: float = 25.0
const LOOK_EVERY_S: float = 0.25
const TURN_RATE: float = 5.0
const FALLBACK := Color("#e0832b")

var roz: NpcFigure
var _look_left_s: float = 0.0
var _look_at: Variant = null


static func footprint() -> Rect2:
	return LandmarkDressing.footprint(CENTER, ClaimCase.FOOTPRINT)


static func post_footprint() -> Rect2:
	return LandmarkDressing.footprint(ClaimCase.POST_AT, Vector2.ONE * ClaimCase.POST_SQUARE * 0.5)


static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"ClaimPatch": footprint(), "ClaimPatchPost": post_footprint()}


## True when the point is on one of the footprints grown by `grow`.
static func covers(at: Vector2, grow: float = 0.0) -> bool:
	return footprint().grow(grow).has_point(at) or post_footprint().grow(grow).has_point(at)


## True when any of the cell's square lies on a footprint (the post's square is smaller than a cell).
static func on_footprint(cell: Vector2i) -> bool:
	var square := Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M)
	return square.intersects(footprint()) or square.intersects(post_footprint())


## The yaw that turns a model's -Z to `bearing` (degrees clockwise from north, -Z).
static func yaw_for(bearing: float) -> float:
	return -deg_to_rad(bearing)


static func ground(at: Vector2) -> Vector3:
	return Vector3(at.x, Terrain.height(at, {}, true), at.y)


## The turn that lays a level thing `half` meters either way on the slope at `at`.
static func lean(at: Vector2, half: float) -> Basis:
	var rise_x: float = ground(at + Vector2(half, 0)).y - ground(at - Vector2(half, 0)).y
	var rise_z: float = ground(at + Vector2(0, half)).y - ground(at - Vector2(0, half)).y
	return Basis(Quaternion(Vector3.UP, Vector3(-rise_x, 2.0 * half, -rise_z).normalized()))


## The model, or a plain box of `fallback` size so nothing breaks when a .glb is missing.
static func model(parent: Node3D, file: String, voxel_m: float, fallback: Vector3) -> Node3D:
	var found: Node3D = MaybeShed.model(parent, file, voxel_m)
	if found != null:
		return found
	var box := TunnelLook.part(TunnelLook.box(fallback), Vector3(0, fallback.y * 0.5, 0), TunnelLook.flat_mat(FALLBACK))
	box.name = "Fallback"
	parent.add_child(box)
	return box


static func solid(parent: Node3D, size: Vector3, at: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at + Vector3(0, size.y * 0.5, 0)
	body.add_child(shape)
	parent.add_child(body)
	return body


static func label(text: String, font_size: int, pixel: float) -> Label3D:
	var out := Label3D.new()
	out.text = text
	out.font_size = font_size
	out.pixel_size = pixel
	out.outline_size = 10  # Cream on a dark edge reads on the boards in sun and shade.
	out.outline_modulate = Color("#3a2414")
	out.modulate = Color("#fff1d3")
	out.double_sided = false
	return out


static func _piece(root: Node3D, node_name: String, at: Vector2, bearing: float) -> Node3D:
	var piece := Node3D.new()
	piece.name = node_name
	piece.position = ground(at)
	piece.rotation.y = yaw_for(bearing)
	root.add_child(piece)
	return piece


static func build() -> ClaimPatch:
	var root := ClaimPatch.new()
	root.name = "ClaimPatch"
	var truck := _piece(root, "RozRover", ClaimCase.ROVER_AT, 0.0)
	# The ground slopes here. A level puddle met it at the uphill edge, and the two flickered.
	var body := model(truck, "marmalade_rover", 0.1, Vector3(6.0, 2.2, 6.0))
	body.transform = Transform3D(lean(ClaimCase.ROVER_AT, 3.0), Vector3.ZERO) * body.transform
	solid(truck, TRUCK_SIZE, TRUCK_OFFSET)
	var board := _piece(root, "ClaimBoard", ClaimCase.BOARD_AT, FACE_VIEW_DEG)
	model(board, "claim_board", 0.05, BOARD_SIZE)
	solid(board, BOARD_SIZE)
	var flag := _piece(root, "PatchSign", ClaimCase.FLAG_AT, FACE_VIEW_DEG)
	model(flag, "patch_sign", 0.05, SIGN_SIZE)
	solid(flag, SIGN_SIZE)
	var sign_label := label(ClaimCase.line("sign_text"), 40, 0.004)
	sign_label.name = "SignText"
	sign_label.position = Vector3(0, 1.85, -0.32)
	sign_label.rotation.y = PI  # The board face looks along -Z; a Label3D reads from +Z.
	flag.add_child(sign_label)
	# The mark's arrow (-Z) points along the painted bearing, at the post.
	var mark := _piece(root, "SightingMark", ClaimCase.MARK_AT, ClaimCase.POST_BEARING)
	model(mark, "sighting_mark", 0.05, Vector3(3.2, 0.1, 3.6))
	var plate := label(ClaimCase.line("mark_text") % SP811.number(ClaimCase.POST_BEARING, 1), 32, 0.0035)
	plate.name = "MarkText"
	plate.position = Vector3(1.15, 0.875, -1.33)
	mark.add_child(plate)
	# The bullseye (+Z) looks back at the mark: the post's -Z points along the same bearing.
	var post := _piece(root, "CheckPost", ClaimCase.POST_AT, ClaimCase.POST_BEARING)
	model(post, "check_post", 0.05, POST_SIZE)
	solid(post, POST_SIZE)
	root.roz = NpcFigure.make("roz")
	root.roz.name = "Roz"
	root.roz.position = ground(ClaimCase.ROZ_AT)
	root.roz.rotation.y = yaw_for(FACE_VIEW_DEG)
	root.add_child(root.roz)
	root.add_child(PatchQuestProps.new())
	return root


func _ready() -> void:
	GameState.npc_moods_changed.connect(_mood)
	GameState.claim_changed.connect(_mood)
	_mood()


func _mood() -> void:
	roz.set_mood(NpcTalk.mood_of("roz"))


## Roz turns to the nearest player within LOOK_M; who is nearest is asked a few times a second.
func _process(delta: float) -> void:
	_look_left_s -= delta
	if _look_left_s <= 0.0:
		_look_left_s = LOOK_EVERY_S
		_look_at = nearest_player(ClaimCase.ROZ_AT)
	turn_to(roz, _look_at, delta)


## Turns a standing figure a little further towards `at` (a Vector3, or null for nobody).
static func turn_to(who: Node3D, at: Variant, delta: float) -> void:
	if at == null:
		return
	var offset: Vector3 = (at as Vector3) - who.position
	if Vector2(offset.x, offset.z).length_squared() > 0.01:
		who.rotation.y = lerp_angle(who.rotation.y, atan2(-offset.x, -offset.z), 1.0 - exp(-TURN_RATE * delta))


## Where the nearest player on the farm stands within LOOK_M of `spot`, or null.
static func nearest_player(spot: Vector2) -> Variant:
	var best: Variant = null
	var best_m: float = LOOK_M
	for id: String in GameState.players_present():
		var at: Variant = GameState.standing_at(id)
		if not at is Vector3:
			continue
		var gap: float = Vector2((at as Vector3).x, (at as Vector3).z).distance_to(spot)
		if gap < best_m:
			best_m = gap
			best = at
	return best


# --- What E does here, on foot -------------------------------------------------

## The use on foot at `at` for this state, as { claim, at, verb } (at is a Vector2), or {}.
## In this order: scoop, hook scale or claim board (one spot), plant, pull. Each only when
## pressing E there would do it.
static func use_at(state: Dictionary, at: Vector2) -> Dictionary:
	if bool(state.met) and not bool(state.scooped) and at.distance_to(ClaimCase.PUDDLE_AT) <= ClaimCase.SCOOP_M:
		return _use("scoop", ClaimCase.PUDDLE_AT)
	# Roz stands close by: nearer to her, E talks to her instead.
	if bool(state.scooped) and at.distance_to(ClaimCase.BOARD_AT) <= minf(ClaimCase.BOARD_M, at.distance_to(ClaimCase.ROZ_AT)):
		return _use("board" if bool(state.weighed) else "hook", ClaimCase.BOARD_AT)
	var stake: Dictionary = state.stake
	var cross: Vector2 = ClaimCase.crossing(state.lines)
	if stake.is_empty() and ClaimCase.crosses(cross) and at.distance_to(cross) <= ClaimCase.PLANT_M:
		return _use("plant", cross)
	if not stake.is_empty() and not bool(stake.good):
		var stake_at := Vector2(float(stake.at[0]), float(stake.at[1]))
		if at.distance_to(stake_at) <= ClaimCase.PULL_M:
			return _use("pull", stake_at)
	return {}


static func _use(kind: String, spot: Vector2) -> Dictionary:
	return {"claim": kind, "at": spot, "verb": ClaimCase.line("verb_" + kind)}


## The log line after E's `kind` came back with `why` ("" when done). A planted stake's
## verdict is told on every screen by ClaimLines, so it says nothing here.
static func use_log(kind: String, why: String) -> String:
	if why != "":
		return "CLAIM: " + why
	if kind == "scoop":
		return ClaimCase.line("scooped_log")
	if kind == "pull":
		return ClaimCase.line("pulled_log")
	return ""


## The log lines for a claim survey's `record` (ClaimCase.survey), with the state after it.
static func survey_log(record: Dictionary) -> Array[String]:
	if bool(record.get("refused", false)):
		return ["CLAIM: " + str(record.get("reason", ""))]
	var bearing: float = float(record["bearing"])
	if str(record["kind"]) == "post":
		return [ClaimCase.post_line(bearing), ClaimCase.line("roz_post")]
	var out: Array[String] = [ClaimCase.line("line_log") % [SP811.number(bearing, 1), SP811.number(float(record["mpe"]), 1)]]
	if str(record.get("problem", "")) != "":
		out.append(str(record["problem"]))
	elif int(record["lines"]) >= 2:
		out.append(ClaimCase.line("roz_second_line"))
	else:
		out.append(ClaimCase.line("roz_first_line"))
	return out


## The V prompt from a rover at `at`: { verb } when V there is the claim's, else {}.
static func sight_at(state: Dictionary, at: Vector2) -> Dictionary:
	var kind: String = ClaimCase.survey_kind(state, at)
	if kind == "":
		return {}
	return {"kind": kind, "verb": ClaimCase.line("verb_sight_" + kind)}
