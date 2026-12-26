class_name NumberNoughtRoom
extends Node3D

const D := preload("res://scripts/quest/dipstick_quest.gd")
const N := preload("res://scripts/world/number_nought.gd")
const P := preload("res://scripts/quest/patch_quests.gd")
const Art := preload("res://scripts/world/maybe_yard_props.gd")
const Fittings := preload("res://scripts/world/cellar_fittings.gd")
const GOLD := Color("#ffbd36")
const JAM := Color("#ff640e")
static var _scenery: PackedScene
var _where: String
var _night: bool
var _marks: int = -1

static func build(scene: WalkAreaScene) -> void:
	var room := NumberNoughtRoom.new()
	scene._root.add_child(room)
	room.name = "NumberNought"
	room.add_child(_fixed_scenery(scene.area))
	for spot: String in N.CELLS:
		var hint: String = "[%s] %s" % [Controls.prompt(&"interact"), P.line("see_" + spot)]
		if spot == "tank":
			var click := scene._click(scene.area.cell_to_world(N.CELLS.tank), hint, room._open.bind(scene), "nought:tank", true)
			click.position.z -= 0.8
			continue
		var use: Callable = scene._toast.bind(P.line(spot))
		if spot in ["mark", "tip"]:
			use = SideCardUI.open_for.bind(scene, P.ID, P.card.bind(spot))
		scene._click(scene.area.cell_to_world(N.CELLS[spot]), hint, use, "nought:" + spot, true)
	var span: float = P.END - P.START
	var tape := Art.box(room, room.get_node("Scenery/Mark").position + Vector3(span / 2, 0.06, 0), Vector3(span, 0.025, 0.11), Art.CREAM)
	GameState.side_changed.connect(room._show_tape.bind(tape))
	room._show_tape(tape)
	GameState.side_changed.connect(room.refresh)
	GameState.farm_loaded.connect(room.refresh)
	GameClock.time_advanced.connect(room._clock)
	GameClock.guest_time_shown.connect(room._clock)
	room.refresh()

func _clock(_days: float = 0.0) -> void:
	if _night != GameState.forage_night(): refresh()

func refresh(farm: Node = GameState) -> void:
	_night = farm.forage_night()
	var where: String = D.location(farm)
	if where != _where:
		_where = where
		if has_node("Visitor"): get_node("Visitor").free()
		if where in ["tank", "jar"]:
			DipstickProps.visitor(Art._group(self, "Visitor", get_node("Scenery/Tank").position), where)
	var count: int = D.marks(farm.side_state[D.ID]) if where == "tank" else -1
	if _marks == count: return
	_marks = count
	if has_node("Rule"): get_node("Rule").free()
	if count >= 0:
		RoundKit.node(self, "Rule", "wax_rule_%d" % count, DipstickProps.rule.bind(count),
			get_node("Scenery/Tank").position + Vector3(-1.99, 0, 0.54))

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
	var art := Fittings.new()
	art.plumb(mark.position)
	art.frame = RoundKit.pose(tip.position)
	for i: int in 5:
		var foot := Vector3(0, 1, -1.27 + i * 0.23)
		art.can(0.4 - i * 0.055, 0.04 if i == 4 else 0.24, 0.34, Art.CREAM if i % 2 else GOLD, foot, Vector3(90, 0, 0), 16, 0.012)
	art.ball(Vector3(0.16, 0.38, 0.16), JAM, Vector3.UP * 0.64)
	art.ball(Vector3(0.58, 0.12, 0.4), JAM)
	_wood(root, area, art)
	_drum(root, art)
	var tank := Art._group(root, "Tank", area.cell_to_world(N.CELLS.tank) + Vector3.FORWARD)
	art.frame = RoundKit.pose(tank.position)
	DipstickProps.tank(art)
	Art.solid_box(tank, 1.8, 1.28)
	Art.solid_box(Art._group(tank, "Book", Vector3(1.41, 0, 0)), 1.0, 1.24)
	var solid := MeshInstance3D.new()
	solid.name = "Solid"
	solid.mesh = art.mesh()
	solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(solid)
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

static func _wood(root: Node3D, area: WalkArea, art: Fittings) -> void:
	art.frame = RoundKit.pose(area.cell_to_world(N.LADDER) - Vector3.RIGHT * 0.8)
	for side: int in [-1, 1]:
		art.rod(Vector3(0, -0.025, side * 0.48), Vector3(0, 3.625, side * 0.48), 0.09, Art.WOOD)
	for i: int in 9:
		art.rod(Vector3(0, 0.24 + i * 0.39, -0.57), Vector3(0, 0.24 + i * 0.39, 0.57), 0.06, Art.BRASS)
	art.vault()
	var shelf := Art._group(root, "Shelf", area.cell_to_world(N.CELLS.shelf) + Vector3(0, 0, -0.53))
	art.rack(shelf.position)
	for x: float in [-7.5, -6.45]:
		art.crate(Vector3(x, 0, -8))
	for spot: String in ["label", "chalk"]:
		var left: bool = spot == "label"
		var at: Vector3 = area.cell_to_world(N.CELLS[spot]) + (Vector3.LEFT if left else Vector3.FORWARD) * 0.8
		art.board(at, left)
		Art.words(root, "0" if left else "|||| /", at + Vector3.UP * 0.7 + (Vector3.RIGHT if left else Vector3.BACK) * 0.1, Art.CREAM, 0.006, Vector3(0, 90 if left else 0, 0))

static func _drum(root: Node3D, art: Fittings) -> void:
	var bed := Art._group(root, "Drum", Vector3(9, 0, 5))
	Art.solid_box(bed, 4, 4)
	art.hoist(bed.position)
	art.rod(Vector3(-1.78, 0, 1), Vector3(-1.78, 3, 1), 0.14, Art.WOOD)
	art.rod(Vector3(-3.45, 2.8, 1), Vector3(-1.45, 2.8, 1), 0.13, Art.WOOD)
	art.can(0.32, 0.32, 0.24, GOLD, Vector3(-3, 2.61, 0.88), Vector3(90, 0, 0))
	for i: int in 14:
		var foot := Vector3(-3, 0.305 + i * 0.16, 1)
		art.can(0.07, 0.07, 0.19, Art.STEEL if i & 1 else Art.INK, foot, Vector3.ZERO, 8, 0.018)
	art.can(0.68, 0.68, 0.25, Art.WOOD, Vector3(-3, -0.025, 1))

func _open(scene: WalkAreaScene) -> void:
	if QuestsUI.other_panel_open(scene.get_tree()): return
	if GameState.side_state[D.ID].stage in ["", "given"]:
		scene._toast(P.line("see_tank"))
		return
	var page := TankCard.new()
	page.quest = D.ID
	page.describe = D.card
	scene.add_child(page)

class TankCard extends SideCardUI:
	func _ready() -> void:
		super()
		GameState.farm_loaded.connect(_loaded)
		_pictures = EndView.new()
		_lines.get_parent().add_child(_pictures)
		_lines.get_parent().move_child(_pictures, _actions.get_index())
		GameState.side_changed.connect(_pictures.queue_redraw)

class EndView extends SideCardUI.Pictures:
	func _ready() -> void:
		custom_minimum_size.y = 140
		set_process(false)

	func _draw() -> void:
		var row: Dictionary = GameState.side_state[D.ID]
		var count: int = D.marks(row)
		var old: bool = row.stage in ["asked", "looked"]
		var level: float = D.QUARTER if old else D.height(count) / D.TANK_CM
		var center := Vector2(size.x / 2 - 20, 70)
		var radius: float = 60.0
		draw_circle(center, radius + 5, Art.STEEL, true, -1, true)
		draw_circle(center, radius, ScopeTheme.ENAMEL_TOP, true, -1, true)
		if level > 0 and (not old or row.found & 2):
			var angle: float = acos(1 - 2 * level)
			var wax := PackedVector2Array()
			for i: int in 49:
				wax.append(center + Vector2.DOWN.rotated(angle * (i / 24.0 - 1)) * radius)
			draw_colored_polygon(wax, DipstickProps.HONEY)
		var foot := center + Vector2(radius + 30, radius)
		draw_line(foot, foot + Vector2.UP * radius * 2, Art.WOOD, 9)
		for i: int in range(1, (4 if old else count) + 1):
			var fraction: float = i * D.QUARTER if old else D.height(i) / D.TANK_CM
			var at := foot + Vector2.UP * fraction * radius * 2
			draw_line(at - Vector2.RIGHT * 9, at + Vector2.RIGHT * 9, ScopeTheme.INK, 3)
