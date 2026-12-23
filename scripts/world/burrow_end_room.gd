class_name BurrowEndRoom
extends Node3D
## What stands in Burrow End (slice 510): a red-lit porch behind an airlock, six beds of soil behind
## knee-high glass, then Taddy Marrow's bench, cards, stove and chairs. Plain boxes for now, one
## named node for each thing. Positions, sizes and colours are [PLACEHOLDER].

const PLASTER := Color("#8a6a52")
const FRAME := Color("#d9d0ba")
const SOIL := Color("#3f2a20")
const WOOD := Color("#935435")
const CREAM := Color("#fff0ce")
const IRON := Color("#3b3d42")
const CLAY := Color("#b5694a")
const DARK := Color("#2a1e1c")
const CLOTH: Array[Color] = [Color("#8f6f62"), Color("#7f9b86")]  # One chair is worn. The other looks new.
const RED := Color("#ff4a34")
const WARM := Color("#ffbf7a")
const ROOM := Vector2(26.0, 14.0)  # The floor, m.
const WALL_M: float = 3.2
const RIM_M: float = 0.2
const BACK_Z: float = -ROOM.y * 0.5
const LEFT_X: float = -ROOM.x * 0.5
const AIRLOCK_X: float = -6.0
const AIRLOCK_M: float = 2.2
## The beds: where along the walk, how far to each side of it, and how big.
const BAY_X: Array[float] = [-3.0, 1.0, 5.0]
const BAY_Z: float = 5.0
const BAY_M: float = 4.0
const SOIL_M: float = 0.6  # Deep. A little stands over the floor.
const SOIL_TOP_M: float = 0.3
const GLASS_M: float = 0.55

var _scene: WalkAreaScene


func build(scene: WalkAreaScene) -> void:
	name = "BurrowEndRoom"
	_scene = scene
	# The whole room fits. Keep it still as the player walks.
	scene.camera.target = self
	scene.camera.follow_smoothing = 0.0
	scene.camera.v_offset = 1.4
	scene.camera.show_height(22.0)
	_walls()
	_porch()
	_red_lamp()
	for i: int in BAY_X.size() * 2:
		_bay(i)
	show_beds()
	GameState.burrow_end_changed.connect(show_beds)
	_bench(_spot("bench") + Vector3(2.0, 0, 0))
	_cards(_spot("cards").x)
	_stove(_spot("stove") + Vector3(0, 0, 2.0))
	_chair("Chair1", _spot("chairs") + Vector3(0, 0, 2.0), CLOTH[0])
	_chair("Chair2", _spot("chairs") + Vector3(2.0, 0, 2.0), CLOTH[1])
	for x: float in [0.0, 9.0]:
		_light(self, Vector3(x, 2.8, 0), WARM, 0.9 if x == 0.0 else 1.5, 9.0)


func _spot(station: String) -> Vector3:
	return _scene.area.cell_to_world(BurrowEnd.CELLS[station])


## What the key does at `station`.
static func hint(station: String) -> String:
	return "[%s] %s" % [Controls.prompt(&"interact"), BurrowCase.line("stations/" + station)]


# --- Small parts -----------------------------------------------------------------------

func _named(node_name: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	add_child(node)
	return node


func _box(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(tint))
	parent.add_child(part)
	return part


func _pane(parent: Node3D, at: Vector3, size: Vector3) -> void:
	parent.add_child(TunnelLook.part(TunnelLook.box(size), at, BurrowEndDoor.pane_paint()))


func _glow(parent: Node3D, mesh: Mesh, at: Vector3, tint: Color, energy: float) -> void:
	parent.add_child(TunnelLook.part(mesh, at, TunnelLook.glow_mat(tint, energy)))


func _light(parent: Node3D, at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	parent.add_child(light)


func _words(parent: Node3D, text: String, at: Vector3, pixel: float, width_m: float) -> void:
	var label := Label3D.new()
	label.text = PlayerText.glue(text)
	label.font_size = 64
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = CREAM
	label.width = width_m / pixel
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = at
	parent.add_child(label)


# --- The room ----------------------------------------------------------------------------

func _walls() -> void:
	_box(self, Vector3(0, -0.21, 0), Vector3(ROOM.x + 0.4, 0.32, ROOM.y + 0.4), DARK)
	_box(self, Vector3(0, WALL_M * 0.5, BACK_Z - 0.1), Vector3(ROOM.x + 0.4, WALL_M, 0.2), PLASTER)
	_box(self, Vector3(LEFT_X - 0.1, WALL_M * 0.5, 0), Vector3(0.2, WALL_M, ROOM.y), PLASTER)
	_box(self, Vector3(0, RIM_M * 0.5, -BACK_Z + 0.1), Vector3(ROOM.x + 0.4, RIM_M, 0.2), PLASTER)
	_box(self, Vector3(-LEFT_X + 0.1, RIM_M * 0.5, 0), Vector3(0.2, RIM_M, ROOM.y), PLASTER)
	_box(self, Vector3(3.5, 0.01, 0), Vector3(17.0, 0.02, 2.0), WOOD.darkened(0.25))  # The middle walk.


## The way in, the sign over it, and the airlock: glass, so the porch can be seen from the room.
func _porch() -> void:
	var porch: Node3D = _named("Porch")
	_box(porch, Vector3(LEFT_X + 0.05, 1.05, 0), Vector3(0.1, 2.1, 1.4), WOOD)
	_box(porch, Vector3(_spot("sign").x, 1.7, BACK_Z + 0.05), Vector3(4.4, 1.3, 0.1), DARK)
	_words(porch, BurrowCase.line("says/sign"), Vector3(_spot("sign").x, 1.7, BACK_Z + 0.12), 0.0042, 4.1)
	for side: float in [-1.0, 1.0]:
		var length: float = ROOM.y * 0.5 - 1.0
		var middle: float = side * (1.0 + length * 0.5)
		_pane(porch, Vector3(AIRLOCK_X, AIRLOCK_M * 0.5, middle), Vector3(0.08, AIRLOCK_M, length))
		_box(porch, Vector3(AIRLOCK_X, AIRLOCK_M, middle), Vector3(0.14, 0.1, length), FRAME)
		_box(porch, Vector3(AIRLOCK_X, AIRLOCK_M * 0.5, side), Vector3(0.16, AIRLOCK_M, 0.16), FRAME)


func _red_lamp() -> void:
	var lamp: Node3D = _named("RedLamp", Vector3(-10.0, 2.6, 0))
	for z: float in [-3.0, 3.0]:
		_glow(lamp, TunnelLook.sphere(0.18), Vector3(0, 0, z), RED, 1.4)
		_light(lamp, Vector3(0, 0, z), RED, 1.0, 6.0)


## Beds 1 to 3 lie north of the walk from west to east, and 4 to 6 south of it.
func _bay(i: int) -> void:
	var side: float = -1.0 if i < BAY_X.size() else 1.0
	var bay: Node3D = _named("Bay%d" % (i + 1), Vector3(BAY_X[i % BAY_X.size()], 0, side * BAY_Z))
	_box(bay, Vector3(0, SOIL_TOP_M - SOIL_M * 0.5, 0), Vector3(BAY_M - 0.2, SOIL_M, BAY_M - 0.2), SOIL).name = "Soil"
	var glass := Node3D.new()
	glass.name = "Glass"
	bay.add_child(glass)
	var edge: float = BAY_M * 0.5 - 0.05
	for turn: float in [-1.0, 1.0]:
		_pane(glass, Vector3(0, GLASS_M * 0.5, turn * edge), Vector3(BAY_M - 0.1, GLASS_M, 0.05))
		_pane(glass, Vector3(turn * edge, GLASS_M * 0.5, 0), Vector3(0.05, GLASS_M, BAY_M - 0.1))
	_box(glass, Vector3(0, GLASS_M, -side * edge), Vector3(BAY_M - 0.1, 0.05, 0.09), FRAME)
	# A tried bed shows turned earth. A right one has the burrow's mouth and its name on a tag.
	var dug := Node3D.new()
	dug.name = "Dug"
	bay.add_child(dug)
	_box(dug, Vector3(-0.7, SOIL_TOP_M + 0.08, 0), Vector3(1.3, 0.16, 1.1), SOIL.lightened(0.18))
	_box(dug, Vector3(-0.7, SOIL_TOP_M + 0.17, 0), Vector3(0.45, 0.02, 0.4), DARK)
	var tag := Node3D.new()
	tag.name = "Tag"
	tag.position = Vector3(0.6, SOIL_TOP_M, -side * 1.0)
	bay.add_child(tag)
	_box(tag, Vector3(0, 0.25, 0), Vector3(0.08, 0.5, 0.08), WOOD)
	_box(tag, Vector3(0, 0.65, 0), Vector3(1.8, 0.45, 0.06), WOOD.darkened(0.35))
	_words(tag, Substrates.species_name(BurrowSoil.KINDS[i]), Vector3(0, 0.65, 0.05), 0.0035, 1.7)


## Each bay as its bed stands: bare soil, tried, or right.
func show_beds() -> void:
	var bays: Dictionary = GameState.burrow_end_state["bays"]
	for i: int in BurrowSoil.KINDS.size():
		var bay: Node = get_node("Bay%d" % (i + 1))
		var kind: String = BurrowSoil.KINDS[i]
		(bay.get_node("Dug") as Node3D).visible = bays.has(kind)
		(bay.get_node("Tag") as Node3D).visible = bays.has(kind) and BurrowSoil.is_right(GameState, kind)


func _bench(at: Vector3) -> void:
	var bench: Node3D = _named("Bench", at)
	_box(bench, Vector3(0, 0.86, 0), Vector3(1.3, 0.1, 5.4), WOOD)
	for z: float in [-2.5, 2.5]:
		_box(bench, Vector3(0, 0.4, z), Vector3(1.1, 0.82, 0.12), WOOD)
	for z: float in [-1.9, -1.3, -0.7]:
		bench.add_child(TunnelLook.part(TunnelLook.cylinder(0.2, 0.34), Vector3(0.2, 1.08, z), TunnelLook.flat_mat(CLAY)))
	_box(bench, Vector3(0.1, 1.16, 1.3), Vector3(0.6, 0.5, 0.8), FRAME)  # The bag of bark.


## Framed cards in two rows. The one in the middle, bigger than the rest, is the player's.
func _cards(x: float) -> void:
	var cards: Node3D = _named("Cards", Vector3(x, 1.8, BACK_Z + 0.06))
	for column: int in 5:
		for row: int in 2:
			if column != 2:
				_card(cards, Vector3((column - 2) * 1.05, 0.4 - row * 0.8, 0), Vector2(0.74, 0.54))
	_card(cards, Vector3.ZERO, Vector2(1.05, 0.8))


func _card(parent: Node3D, at: Vector3, size: Vector2) -> void:
	_box(parent, at, Vector3(size.x, size.y, 0.06), WOOD)
	_box(parent, at + Vector3(0, 0, 0.03), Vector3(size.x - 0.12, size.y - 0.12, 0.03), CREAM)


func _stove(at: Vector3) -> void:
	var stove: Node3D = _named("Stove", at)
	_box(stove, Vector3(0, 0.5, 0), Vector3(0.9, 0.8, 0.8), IRON)
	_glow(stove, TunnelLook.box(Vector3(0.44, 0.26, 0.04)), Vector3(0, 0.5, -0.41), WARM, 1.0)
	stove.add_child(TunnelLook.part(TunnelLook.cylinder(0.1, 1.9), Vector3(0.2, 1.8, 0.1), TunnelLook.flat_mat(IRON)))


func _chair(node_name: String, at: Vector3, tint: Color) -> void:
	var chair: Node3D = _named(node_name, at)
	_box(chair, Vector3(0, 0.3, 0), Vector3(0.9, 0.36, 0.9), tint)
	_box(chair, Vector3(0, 0.75, 0.4), Vector3(0.9, 0.9, 0.16), tint)
	for side: float in [-1.0, 1.0]:
		_box(chair, Vector3(side * 0.44, 0.5, 0), Vector3(0.14, 0.5, 0.9), WOOD)
