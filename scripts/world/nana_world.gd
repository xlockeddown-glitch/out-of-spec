class_name NanaWorld
extends Node3D
## What Nana at Large puts in the world (slice 460). By the Quills' ship: the radio on its
## crate, with a little dish, and a light that blinks until somebody answers. Out on the
## ground, as each is found: the post she parked by (and, once looked at, the scarf she left
## round it), or the odd places she had just left (a warm tire track, a ball of wool, a tea
## ring on a rock, each with a wool flag once looked at), and the mouth of a cave that hums.
## Nana herself is heard, never seen, until she comes out (NanaHome). Made of plain shapes in
## both looks; nothing here is solid. The way into the cave is SingingCave. Sizes and tints are [PLACEHOLDER].

const FACE_VIEW_DEG: float = QuillShip.FACE_VIEW_DEG
const WOOD := Color("#b08d62")
const WOOL := Color("#c2577a")
const WOOL_GREEN := Color("#5f9a6a")
const WOOL_GOLD := Color("#e2b23c")
const ROCK := Color("#9a6248")
const ROCK_SHADE := Color("#7a4a38")
const HOLLOW := Color("#1c1418")
const WARM := Color("#f0b45a")
const TRACK := Color("#5e3b2e")
const TEA := Color("#6b4a2c")
const LABEL_FONT: int = 20
const BLINK_S: float = 0.6
## A place's name steps aside this close, so it never sits over the face of whoever stands there.
const NAME_HIDE_M: float = 3.0

var _radio: Node3D
var _light: MeshInstance3D
var _places: Node3D
var _shown: String = "-"
var _clock: float = 0.0
var _names: Array[Label3D] = []


static func build() -> NanaWorld:
	var root := NanaWorld.new()
	root.name = "NanaWorld"
	root._radio = QuillShip._piece(root, "Radio", NanaCase.RADIO_AT, FACE_VIEW_DEG)
	root._light = _radio_set(root._radio)
	if CuteLook.enabled():
		CuteLook.add_blob_shadow(root._radio, Vector2(1.1, 0.9))
	root._places = Node3D.new()
	root._places.name = "Places"
	root.add_child(root._places)
	return root


## A crate, the radio on it, its whip and a small dish on a stick. Returns the call light.
static func _radio_set(piece: Node3D) -> MeshInstance3D:
	QuillShip._block(piece, Vector3(0.9, 0.6, 0.7), Vector3(0, 0.3, 0), WOOD)
	QuillShip._block(piece, Vector3(0.94, 0.06, 0.74), Vector3(0, 0.36, 0), QuillShip.HULL_SHADE)
	QuillShip._block(piece, Vector3(0.62, 0.36, 0.34), Vector3(-0.06, 0.78, 0), QuillShip.SAGE)
	QuillShip._block(piece, Vector3(0.3, 0.2, 0.02), Vector3(-0.18, 0.8, -0.18), QuillShip.DARK)
	for knob: float in [0.06, 0.18]:
		QuillShip._round(piece, 0.04, 0.04, Vector3(knob, 0.74, -0.18), QuillShip.BRASS, Vector3(90, 0, 0))
	QuillShip._block(piece, Vector3(0.025, 0.95, 0.025), Vector3(0.2, 1.42, 0.1), QuillShip.STEEL, Vector3(0, 0, -6))
	# The hand set, on its hook, with its curly lead.
	QuillShip._block(piece, Vector3(0.1, 0.3, 0.08), Vector3(-0.42, 0.8, -0.05), QuillShip.DARK, Vector3(0, 0, 10))
	# The dish.
	QuillShip._block(piece, Vector3(0.06, 1.3, 0.06), Vector3(0.62, 0.65, 0.2), QuillShip.STEEL)
	QuillShip._round(piece, 0.34, 0.06, Vector3(0.62, 1.4, 0.14), QuillShip.HULL, Vector3(62, 0, 0))
	QuillShip._round(piece, 0.05, 0.22, Vector3(0.62, 1.47, 0.02), QuillShip.BRASS, Vector3(62, 0, 0))
	var light: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(0.07), Vector3(0.14, 1.02, -0.08), TunnelLook.flat_mat(QuillShip.ROSE))
	piece.add_child(light)
	return light


func _ready() -> void:
	GameState.second_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	refresh()


func _process(delta: float) -> void:
	if _radio.visible and NanaCase.step(NanaCase.of(GameState.second_state)) == "call":
		_clock = fmod(_clock + delta, 2.0 * BLINK_S)
		_light.visible = _clock < BLINK_S
	else:
		_light.visible = false
	var foot: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	for label: Label3D in _names:
		var piece: Node3D = label.get_parent()
		label.visible = not foot.is_finite() or foot.distance_to(Vector2(piece.position.x, piece.position.z)) > NAME_HIDE_M


func refresh() -> void:
	var state: Dictionary = NanaCase.of(GameState.second_state)
	var up: bool = NanaCase.open(GameState)
	_radio.visible = up
	var stamp: String = str([up, state.road, state.spots, state.seen, state.done])
	if stamp == _shown:
		return
	_shown = stamp
	_names.clear()
	for old: Node in _places.get_children():
		_places.remove_child(old)
		old.queue_free()
	if not up:
		return
	var road: String = str(state.road)
	var spots: Array = state.spots
	for index: int in spots.size():
		var at: Vector2 = NanaCase.spot(state, index)
		if not at.is_finite():
			continue
		var piece: Node3D = QuillShip._piece(_places, "Place%d" % index, at, FACE_VIEW_DEG)
		var looked: bool = index < int(state.seen) or bool(state.done)
		var tall: float = 2.7
		if index >= NanaCase.stops(road):
			_cave(piece, bool(state.done))
			tall = 3.9
		elif road == "park":
			_post(piece, looked)
		else:
			_odd(piece, NanaCase.ODD[index])
			if looked:
				_flag(piece, [WOOL, WOOL_GREEN, WOOL_GOLD][index % 3])
		var said: String = NanaCase.name_of(index, road)
		var label: Label3D = TunnelLook.label(said.left(1).to_upper() + said.substr(1), Vector3.UP * tall, QuillShip.HULL)
		label.font_size = LABEL_FONT
		piece.add_child(label)
		_names.append(label)
		if CuteLook.enabled():
			CuteLook.add_blob_shadow(piece, Vector2(3.4, 2.4) if index >= NanaCase.stops(road) else Vector2(1.0, 0.8))


## The post she parked by. Once somebody has looked: one row of scarf, wound round it, with
## its ends hanging and a paper tag.
static func _post(piece: Node3D, scarf: bool) -> void:
	QuillShip._block(piece, Vector3(0.16, 1.7, 0.16), Vector3(0, 0.85, 0), WOOD)
	QuillShip._block(piece, Vector3(0.24, 0.06, 0.24), Vector3(0, 1.72, 0), QuillShip.HULL_SHADE)
	# Her tires, either side, where she sat for a row.
	for x: float in [-0.9, 0.9]:
		QuillShip._block(piece, Vector3(0.34, 0.02, 1.6), Vector3(x, 0.02, -0.9), TRACK)
	if not scarf:
		return
	for turn: int in 3:
		QuillShip._round(piece, 0.17 - turn * 0.01, 0.13, Vector3(0, 1.2 + turn * 0.13, 0), [WOOL, WOOL_GOLD, WOOL][turn])
	QuillShip._block(piece, Vector3(0.2, 0.62, 0.05), Vector3(0.14, 0.92, -0.12), WOOL, Vector3(0, 0, 9))
	QuillShip._block(piece, Vector3(0.2, 0.4, 0.05), Vector3(-0.13, 1.02, -0.12), WOOL_GOLD, Vector3(0, 0, -12))
	for fringe: int in 3:
		QuillShip._block(piece, Vector3(0.04, 0.1, 0.04), Vector3(0.12 + fringe * 0.07, 0.57, -0.12), WOOL_GOLD)
	QuillShip._block(piece, Vector3(0.2, 0.14, 0.02), Vector3(-0.02, 1.5, -0.1), QuillShip.PAPER, Vector3(0, 0, 6))


## One of the three odd places she had just left.
static func _odd(piece: Node3D, what: String) -> void:
	match what:
		"track":
			for x: float in [-0.55, 0.55]:
				for step: int in 5:
					QuillShip._block(piece, Vector3(0.3, 0.02, 0.2), Vector3(x + step * 0.05, 0.02, -1.0 + step * 0.42), TRACK, Vector3(0, 12, 0))
			QuillShip._block(piece, Vector3(0.5, 0.012, 2.0), Vector3(0.1, 0.012, -0.15), Color(WARM, 1.0).darkened(0.25), Vector3(0, 12, 0))
		"wool":
			var ball: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(0.24), Vector3(0, 0.24, 0), TunnelLook.flat_mat(WOOL_GREEN))
			piece.add_child(ball)
			QuillShip._round(piece, 0.245, 0.05, Vector3(0, 0.24, 0), WOOL_GREEN.darkened(0.2), Vector3(0, 0, 35))
			QuillShip._round(piece, 0.245, 0.05, Vector3(0, 0.24, 0), WOOL_GREEN.darkened(0.2), Vector3(70, 0, -20))
			# The end she is still holding, more or less.
			for bit: int in 6:
				QuillShip._block(piece, Vector3(0.05, 0.02, 0.34), Vector3(0.2 + bit * 0.24, 0.02, -0.1 - bit * 0.26 + (bit % 2) * 0.08), WOOL_GREEN, Vector3(0, 40 - (bit % 2) * 30, 0))
		_:
			var rock: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(0.5), Vector3(0, 0.22, 0), TunnelLook.flat_mat(ROCK))
			rock.scale = Vector3(1.2, 0.6, 1.0)
			piece.add_child(rock)
			QuillShip._round(piece, 0.17, 0.02, Vector3(0, 0.525, 0), TEA)
			QuillShip._round(piece, 0.125, 0.024, Vector3(0, 0.525, 0), ROCK)


## A wool flag on a knitting needle, with a paper tag.
static func _flag(piece: Node3D, tint: Color) -> void:
	var at := Vector3(0.75, 0, 0.2)
	QuillShip._block(piece, Vector3(0.05, 1.5, 0.05), at + Vector3(0, 0.75, 0), QuillShip.STEEL)
	QuillShip._round(piece, 0.06, 0.05, at + Vector3(0, 1.52, 0), QuillShip.BRASS)
	QuillShip._block(piece, Vector3(0.5, 0.3, 0.04), at + Vector3(0.27, 1.3, 0), tint)
	QuillShip._block(piece, Vector3(0.5, 0.06, 0.045), at + Vector3(0.27, 1.3, 0), QuillShip.PAPER)
	QuillShip._block(piece, Vector3(0.16, 0.12, 0.02), at + Vector3(0.02, 1.02, -0.04), QuillShip.PAPER, Vector3(0, 0, 8))


## A hump of rock with a dark way in. Once she has been found there is a warm light inside,
## and steam: the kettle is on.
static func _cave(piece: Node3D, kettle: bool) -> void:
	if CuteLook.enabled():
		for lump: Array in [[Vector3(0, 0.9, 0.9), 2.0, ROCK], [Vector3(-1.5, 0.5, 0.7), 1.3, ROCK_SHADE], [Vector3(1.5, 0.6, 0.6), 1.4, ROCK_SHADE], [Vector3(0.3, 1.5, 1.3), 1.5, ROCK]]:
			var rock: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(float(lump[1])), lump[0], TunnelLook.flat_mat(lump[2]))
			rock.scale = Vector3(1.0, 0.85, 0.8)
			piece.add_child(rock)
		# The way in: an arch, seen from the front, and darker the further in.
		QuillShip._round(piece, 0.95, 0.5, Vector3(0, 1.0, -0.55), HOLLOW, Vector3(90, 0, 0))
	else:
		# The classic look: a stepped heap of blocks, like everything else out here.
		for slab: Array in [
			[Vector3(4.4, 0.9, 2.4), Vector3(0, 0.45, 0.8), ROCK_SHADE],
			[Vector3(3.6, 0.9, 2.2), Vector3(0, 1.35, 0.8), ROCK],
			[Vector3(2.6, 0.8, 1.8), Vector3(0.2, 2.2, 0.9), ROCK_SHADE],
			[Vector3(1.4, 0.6, 1.2), Vector3(0.4, 2.9, 1.0), ROCK],
			[Vector3(1.0, 0.7, 1.0), Vector3(-2.3, 0.35, 0.3), ROCK],
			[Vector3(0.8, 0.5, 0.8), Vector3(2.4, 0.25, 0.1), ROCK],
		]:
			QuillShip._block(piece, slab[0], slab[1], slab[2])
		# The way in, squared off: a tall dark doorway with a notch each side at the top.
		QuillShip._block(piece, Vector3(1.3, 0.5, 0.5), Vector3(0, 1.25, -0.55), HOLLOW)
	for side: float in [-1.0, 1.0]:
		QuillShip._block(piece, Vector3(0.34, 1.5, 0.5), Vector3(side * 1.08, 0.72, -0.7), ROCK_SHADE, Vector3(0, 0, -side * 7.0))
	QuillShip._block(piece, Vector3(2.3, 0.36, 0.5), Vector3(0, 1.98, -0.68), ROCK_SHADE)
	QuillShip._block(piece, Vector3(1.9, 0.02, 1.3), Vector3(0, 0.012, -1.3), TRACK)
	if not kettle:
		return
	piece.add_child(TunnelLook.part(TunnelLook.sphere(0.2), Vector3(0.3, 0.45, -0.82), TunnelLook.flat_mat(WARM)))
	for puff: int in 3:
		piece.add_child(TunnelLook.part(TunnelLook.sphere(0.1 + puff * 0.04), Vector3(0.3 + puff * 0.12, 0.85 + puff * 0.3, -0.84), TunnelLook.flat_mat(QuillShip.PAPER)))
