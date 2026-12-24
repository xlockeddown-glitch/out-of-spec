class_name NumberNoughtRoom
extends Node3D

const N := preload("res://scripts/world/number_nought.gd")
const P := preload("res://scripts/quest/patch_quests.gd")
const Art := preload("res://scripts/world/maybe_yard_props.gd")
const GOLD := Color("#ffbd36")
const JAM := Color("#ff640e")
const SIDE := Vector3(0, 0, 90)
static var _scenery: PackedScene

static func build(scene: WalkAreaScene) -> void:
	var room := NumberNoughtRoom.new()
	scene._root.add_child(room)
	room.name = "NumberNought"
	room.add_child(_fixed_scenery(scene.area))
	for spot: String in N.CELLS:
		var hint: String = "[%s] %s" % [Controls.prompt(&"interact"), P.line("see_" + spot)]
		var use: Callable = scene._toast.bind(P.line(spot))
		if spot in ["mark", "tip"]:
			use = SideCardUI.open_for.bind(scene, P.ID, P.card.bind(spot))
		scene._click(scene.area.cell_to_world(N.CELLS[spot]), hint, use, "nought:" + spot, true)
	var span: float = P.END - P.START
	var tape := Art.box(room, room.get_node("Scenery/Mark").position + Vector3(span / 2, 0.06, 0), Vector3(span, 0.025, 0.11), Art.CREAM)
	GameState.side_changed.connect(room._show_tape.bind(tape))
	room._show_tape(tape)

func _show_tape(tape: MeshInstance3D) -> void:
	tape.visible = (GameState.side_state[P.ID].found & 48) == 48

static func rock_top(area: WalkArea, cell: Vector2i) -> float:
	var rise: float = SingingCaveRoom._wobble(cell)
	for side: Vector2i in [Vector2i.LEFT, Vector2i.UP] + MaybeYardRoom.BEHIND:
		if not area.is_solid(cell + side): return 0.3 + rise * 0.6
	return 2.9 + rise

static func _fixed_scenery(area: WalkArea) -> Node3D:
	if _scenery != null: return _scenery.instantiate() as Node3D
	var root := Node3D.new()
	root.name = "Scenery"
	var mark := Art._group(root, "Mark", area.cell_to_world(N.CELLS.mark))
	var tip := Art._group(root, "Tip", mark.position + Vector3.RIGHT * (P.END - P.START))
	Art.drum(mark, Vector3.ZERO, 0.49, 0.08, GOLD)
	for turn: int in [0, 90]:
		Art.box(mark, Vector3.UP * 0.045, Vector3(0.8, 0.02, 0.055), Art.INK, Vector3(0, turn, 0))
	Art.drum(mark, Vector3.UP * 3.7, 0.25, 1.1, Art.RUST)
	Art.drum(mark, Vector3.UP * 3.2, 0.34, 0.13, Art.STEEL)
	Art.drum(mark, Vector3.UP * 1.78, 0.018, 2.84, Art.INK)
	Art.drum(mark, Vector3.UP * 0.32, 0.015, 0.38, GOLD, Vector3.ZERO, 0.13)
	for i: int in 5:
		Art.drum(tip, Vector3(0, 1, -1.1 + i * 0.23), 0.4 - i * 0.055, 0.34, Art.CREAM if i % 2 else GOLD, Vector3(90, 0, 0), 0.04 if i == 4 else 0.24)
	Art.ball(tip, Vector3.UP * 0.64, Vector3(0.16, 0.38, 0.16), JAM)
	Art.ball(tip, Vector3.ZERO, Vector3(0.58, 0.12, 0.4), JAM)
	_wood(root, area)
	_drum(root)
	JoinedParts.solid(root)
	for at: Vector3 in [Vector3(2, 2.4, -5), Vector3(-10, 3, 3), Vector3(9, 3, 4)]:
		var lamp := OmniLight3D.new()
		lamp.position = at
		lamp.light_color = GOLD
		lamp.omni_range = 11
		lamp.shadow_enabled = at.x == 2
		root.add_child(lamp)
	for part: Node in root.find_children("*", "", true, false): part.owner = root
	_scenery = PackedScene.new()
	_scenery.pack(root)
	return root

static func _wood(root: Node3D, area: WalkArea) -> void:
	var ladder: Vector3 = area.cell_to_world(N.LADDER) - Vector3.RIGHT * 0.8
	for side: int in [-1, 1]:
		Art.drum(root, ladder + Vector3(0, 1.8, side * 0.48), 0.09, 3.65, Art.WOOD)
	for i: int in 9:
		Art.drum(root, ladder + Vector3.UP * (0.24 + i * 0.39), 0.06, 1.14, Art.BRASS, Vector3(90, 0, 0))
	for x: int in [-6, 6]:
		for i: int in range(-4, 5):
			var a: float = i * 0.24
			Art.box(root, Vector3(x + 6 * sin(a), 1.3 + 3.3 * cos(a), -9.2), Vector3(1.54, 0.29, 1.45), Art.WOOD.lightened(0.04 * (i & 1)), Vector3(0, 0, -rad_to_deg(a) * 0.6))
	var shelf := Art._group(root, "Shelf", area.cell_to_world(N.CELLS.shelf) + Vector3(0, 0, -0.53))
	for x: int in [-4, 0, 2]:
		Art.box(shelf, Vector3(x, 1, 0), Vector3(0.16, 2.06, 0.64), Art.WOOD)
	for level: float in [0.26, 1.26]:
		Art.box(shelf, Vector3(-1, level, 0), Vector3(6.2, 0.15, 0.86), Art.WOOD)
		for i: int in 7:
			Art.drum(shelf, Vector3(-3.5 + i * 0.8, level + 0.43, 0), 0.36, 0.56, GOLD.lerp(JAM, (i % 3) * 0.2), SIDE)
	for x: float in [-7.5, -6.45]:
		Art.box(root, Vector3(x, 0.4, -8), Vector3(0.96, 0.86, 0.92), Art.WOOD)
		Art.box(root, Vector3(x, 0.41, -7.52), Vector3(1.05, 0.1, 0.08), Art.BRASS, Vector3(0, 0, 36))
	for spot: String in ["label", "chalk"]:
		var left: bool = spot == "label"
		var at: Vector3 = area.cell_to_world(N.CELLS[spot]) + (Vector3.LEFT if left else Vector3.FORWARD) * 0.8
		Art.box(root, at + Vector3.UP * 0.57, Vector3(0.16, 1.2, 1.45) if left else Vector3(1.45, 1.2, 0.16), Art.WOOD)
		Art.words(root, "0" if left else "|||| /", at + Vector3.UP * 0.7 + (Vector3.RIGHT if left else Vector3.BACK) * 0.1, Art.CREAM, 0.006, Vector3(0, 90 if left else 0, 0))

static func _drum(root: Node3D) -> void:
	var bed := Art._group(root, "Drum", Vector3(9, 0, 5))
	Art.solid_box(bed, 4, 4)
	Art.box(bed, Vector3.ZERO, Vector3(4, 0.26, 4), Art.WOOD)
	for side: int in [-1, 1]:
		Art.box(bed, Vector3(0, 0.23, side * 1.87), Vector3(4, 0.29, 0.22), Art.BRASS)
	Art.drum(bed, Vector3.UP, 0.86, 2.9, Art.RUST, SIDE)
	for x: float in [-1.4, -0.6, 0.6, 1.4]:
		Art.drum(bed, Vector3(x, 1, 0), 0.89, 0.13, Art.STEEL, SIDE)
	Art.drum(bed, Vector3(-1.78, 1.5, 1), 0.14, 3.0, Art.WOOD)
	Art.drum(bed, Vector3(-2.45, 2.8, 1), 0.13, 2.0, Art.WOOD, SIDE)
	Art.drum(bed, Vector3(-3, 2.61, 1), 0.32, 0.24, GOLD, Vector3(90, 0, 0))
	for i: int in 14:
		Art.drum(bed, Vector3(-3, 0.4 + i * 0.16, 1), 0.07, 0.19, Art.STEEL if i & 1 else Art.INK)
	Art.drum(bed, Vector3(-3, 0.1, 1), 0.68, 0.25, Art.WOOD)
