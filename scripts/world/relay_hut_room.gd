class_name RelayHutRoom
extends AiringCupboardProps

const Snow := preload("res://scripts/world/snow_fittings.gd")
# Sizes and colors are [PLACEHOLDER].
const WALL := Color("#7d8f96")
const DARK := Color("#2c333a")
const STEEL := Color("#aab6bd")
const WOOD := Color("#9b7350")
const RED := Color("#c8372a")
const SNOW := Color("#eef5fa")
const WARM := Color("#ffcf87")


var _chet: NpcFigure
var _gift: MeshInstance3D

func build(area: WalkArea) -> void:
	name = "RelayHut"
	DailyDialProp.put(self, "hut_cold")
	made(self, "CrawlGroundBoards", _shell)
	_solid(made(self, "Bunk", _bunk))
	_solid(made(self, "Notebook", _book))
	_solid(made(self, "Stove", _stove.bind(area.cell_to_world(RelayHut.CELLS.stove) + Vector3.FORWARD)))
	made(self, "Fan", _fan)
	made(self, "Dish", _dish.bind(area.cell_to_world(RelayHut.CELLS.dish) + Vector3.FORWARD))
	made(self, "Lever", _lever)
	_solid(made(self, "Heater", _heater))
	var door: Vector3 = area.cell_to_world(RelayHut.EXIT) + Vector3.RIGHT
	var table: Vector3 = area.cell_to_world(RelayHut.CELLS.table) + Vector3.FORWARD * 1.5
	made(self, "RelayDoor", _door.bind(door))
	made(self, "GiftShelf", _shelf)
	_solid(made(self, "RoundTable", _table.bind(table)))
	RoundKit.node(self, "HutDetails", "HutDetails", Snow.hut.bind(table))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.1, 0.7)
	lamp.light_color = WARM
	lamp.omni_range = 8
	lamp.light_energy = 1.55
	add_child(lamp)
	GameState.side_changed.connect(_supper)
	_supper()


static func _shell(st: SurfaceTool) -> void:
	for i: int in 14:
		var x: float = (i - 6.5) * 0.72
		UmbraCamp._panel(st, Vector3(x, -0.11, 0), Vector2(0.72, 6.2), 0.22, WOOD.darkened(0.18 * (i % 2)), Basis(Vector3.RIGHT, PI / 2))
	# The back arcs out behind the bed and stove. Low ribs on the two cut sides.
	for i: int in range(-5, 6):
		var recess: float = 0.53 if i < -1 else 0.0
		lump(st, Vector3(i, 1.36, -3.27 - recess), Vector3(1.29, 3.06, 0.58), WALL, 0.48)
		lump(st, Vector3(i - 0.5, 1.4, -3.02 - recess), Vector3(0.16, 2.97, 0.32 + recess), STEEL)
		lump(st, Vector3(i, 2.94 + sin(i * 3.9) * 0.09, -3.24 - recess), Vector3(1.95, 0.53, 1.46), SNOW, 0.89)
	for side: int in [-1, 1]:
		for i: int in range(-3, 4):
			var h: float = 0.45 if side == 1 or i >= 2 else 2.65
			lump(st, Vector3(5.24 * side, h * 0.45, i), Vector3(0.54, h, 1.46), WALL.darkened(0.2))


static func _bunk(st: SurfaceTool) -> void:
	lump(st, Vector3(-4.27, 0.26, -2.08), Vector3(1.48, 0.54, 2.74), WOOD)
	lump(st, Vector3(-4.27, 0.62, -1.87), Vector3(1.39, 0.37, 2.15), SOCK)
	lump(st, Vector3(-4.27, 0.71, -2.97), Vector3(1.19, 0.38, 0.65), SNOW)
	lump(st, Vector3(-4.27, 0.793, -2.48), Vector3(1.35, 0.169, 0.36), RED, 0.42)
	for z: float in [-2.43, -2.35]:
		lump(st, Vector3(-4.27, 0.854, z), Vector3(1.27, 0.053, 0.055), PALE)


static func _book(st: SurfaceTool) -> void:
	lump(st, Vector3(-4.45, 0.38, 1.8), Vector3(0.89, 0.8, 0.97), WOOD)
	lump(st, Vector3(-4.45, 0.81, 1.8), Vector3(0.65, 0.11, 0.75), PALE)
	lump(st, Vector3(-4.73, 0.82, 1.8), Vector3(0.12, 0.14, 0.76), RED)


static func _stove(st: SurfaceTool, at: Vector3) -> void:
	lump(st, at + Vector3.UP * 0.48, Vector3(2.36, 1.0, 0.94), DARK)
	lump(st, at + Vector3(-0.72, 1, 0), Vector3(0.67, 0.17, 0.69), STEEL)
	for i: int in 8:
		var base: Vector3 = at + Vector3(-0.21 + 0.31 * (i % 4), 0.94 + 0.32 * floorf(i / 4.0), 0)
		UmbraCamp._tube(st, base, base + Vector3.UP * 0.32, Vector2.ONE * 0.143, STEEL, 12)
		UmbraCamp._tube(st, base + Vector3.UP * 0.08, base + Vector3.UP * 0.22, Vector2.ONE * 0.15, SOCK)


static func _fan(st: SurfaceTool) -> void:
	var hub := Vector3(0, 1.67, -2.8)
	lump(st, hub, Vector3(1.6, 1.6, 0.42), DARK, 1)
	for i: int in 3:
		lump(st, hub + Vector3.BACK * 0.24, Vector3(1.35, 0.2, 0.1), STEEL, 0.83, Basis(Vector3.BACK, i * PI / 3))
	lump(st, hub + Vector3.BACK * 0.32, Vector3.ONE * 0.26, CORD)


static func _dish(st: SurfaceTool, at: Vector3) -> void:
	lump(st, at + Vector3(0.38, 1.61, 0.06), Vector3(2.38, 1.66, 0.37), DARK)
	lump(st, at + Vector3(0, 1.65, 0.28), Vector3(1.31, 1.31, 0.13), PALE, 1)
	lump(st, at + Vector3(0.17, 1.81, 0.37), Vector3(0.65, 0.08, 0.07), RED, 0.8, Basis(Vector3.BACK, 0.78))
	for i: int in 5:
		lump(st, at + Vector3(1.14, 1.1 + 0.25 * i, 0.27), Vector3.ONE * 0.2, Color("#6fdc74"))
	UmbraCamp._tube(st, at + Vector3(0, 1.21, 0.43), at + Vector3(0.42, 0.74, 0.43), Vector2.ONE * 0.075, RED)
	lump(st, at + Vector3(0.42, 0.74, 0.51), Vector3(0.18, 0.18, 0.39), RED)
	Snow.puff(st, at + Vector3(0.49, 0.81, 0.56), Vector3(0.13, 0.16, 0.135), RED)
	Snow.puff(st, at + Vector3(0.42, 0.74, 0.437), Vector3(0.232, 0.178, 0.09), PALE)


static func _lever(st: SurfaceTool) -> void:
	UmbraCamp._tube(st, Vector3(4.2, 1.2, -3), Vector3(4.2, 1.93, -2.46), Vector2.ONE * 0.07, RED)
	lump(st, Vector3(4.2, 1.93, -2.46), Vector3.ONE * 0.32, RED)


static func _heater(st: SurfaceTool) -> void:
	lump(st, Vector3(4.23, 0.36, -2.58), Vector3(1.16, 0.78, 0.76), DARK)
	lump(st, Vector3(4.23, 0.39, -2.21), Vector3(0.88, 0.33, 0.11), Color("#ff8a3a"))
	lump(st, Vector3(4, 0.76, -2.4), Vector3(0.28, 0.13, 0.84), SOCK)
	lump(st, Vector3(4, 0.66, -2.03), Vector3(0.28, 0.32, 0.13), SOCK)


static func _door(st: SurfaceTool, at: Vector3) -> void:
	lump(st, at + Vector3.UP * 1.08, Vector3(0.31, 2.33, 1.74), WOOD, 0.48)
	lump(st, at + Vector3(-0.19, 1.14, -0.51), Vector3.ONE * 0.24, WARM)
	# Keep the frame and fittings on the clickable face, inside its old bounds.
	var turn := Basis(Vector3.UP, -PI / 2)
	for side: int in [-1, 1]:
		UmbraCamp._panel(st, at + Vector3(-0.142, 1.03, side * 0.76), Vector2(0.21, 2.1), 0.09, WALL, turn)
	UmbraCamp._panel(st, at + Vector3(-0.15, 2.05, 0), Vector2(1.72, 0.26), 0.1, STEEL, turn)
	for i: int in range(-2, 3):
		UmbraCamp._panel(st, at + Vector3(-0.144, 1, i * 0.284), Vector2(0.28, 2.06), 0.1, WOOD if i & 1 else RUST, turn)
	for y: float in [0.47, 1.65]:
		UmbraCamp._panel(st, at + Vector3(-0.226, y, 0.55), Vector2(0.49, 0.13), 0.096, STEEL, turn)
	UmbraCamp._panel(st, at + Vector3(-0.199, 1.14, -0.51), Vector2(0.23, 0.5), 0.08, INK, turn)


static func _shelf(st: SurfaceTool) -> void:
	lump(st, Vector3(-4.91, 1.31, 0.34), Vector3(0.62, 0.2, 1.73), CORD, 0.42)
	for i: int in 3:
		var h: float = 0.38 + 0.072 * i
		lump(st, Vector3(-4.81, 1.406 + h * 0.5, -0.28 + 0.142 * i), Vector3(0.32, h, 0.135), [SOCK, PALE, WALL][i], 0.39)
		lump(st, Vector3(-4.656, 1.51, -0.28 + 0.142 * i), Vector3(0.024, 0.064, 0.108), WARM)


static func _table(st: SurfaceTool, at: Vector3) -> void:
	for side: int in [-1, 1]:
		for end: int in [-1, 1]:
			var foot := at + Vector3(0.365 * side, 0.06, 0.342 * end)
			var joint := at + Vector3(0.274 * side, 0.8, 0.26 * end)
			UmbraCamp._tube(st, foot, joint, Vector2.ONE * 0.102, WOOD)
			Snow.puff(st, foot, Vector3(0.254, 0.19, 0.254), WOOD)
			Snow.puff(st, joint + Vector3.DOWN * 0.13, Vector3(0.261, 0.154, 0.261), CORD)
	lump(st, at + Vector3.UP * 0.773, Vector3(1.45, 0.155, 1.31), WOOD, 0.92)
	lump(st, at + Vector3.UP * 0.86, Vector3(1.62, 0.23, 1.49), CORD, 0.88)


func _supper() -> void:
	var row: Dictionary = GameState.side_state[SupperQuest.ID]
	var here: bool = row.stage not in ["", "home"]
	if here and not _chet:
		_chet = NpcFigure.make("chet")
		_chet.name = "Chet"
		_chet.position = Vector3(-1.15, 0, 0.27)
		_chet.rotation.y = -2.2
		add_child(_chet)
		ClaimPatch.solid(_chet, Vector3(0.55, 1.4, 0.55))
		made(self, "SoupBowls", _bowls)
	if _chet:
		_chet.visible = here
		_chet.get_node("Solid").collision_layer = 1 if here else 0
		get_node("SoupBowls").visible = here
	var pick: String = row.pick if row.stage in ["eaten", "home"] else ""
	if _gift and _gift.name != "Supper_" + pick:
		_gift.free()
		_gift = null
	if pick and not _gift:
		_gift = made(self, "Supper_" + pick, _present.bind(pick))


static func _bowls(st: SurfaceTool) -> void:
	for side: int in [-1, 1]:
		var at := Vector3(0.39 * side, 1.065, 0.56)
		Snow.puff(st, at, Vector3(0.43, 0.26, 0.43), SNOW)
		Snow.puff(st, at + Vector3.UP * 0.085, Vector3(0.39, 0.08, 0.39), Color("#f59338"))


static func _present(st: SurfaceTool, pick: String) -> void:
	var at := Vector3(-4.77, 1.62, 0.53)
	match pick:
		"bread":
			lump(st, at, Vector3(0.54, 0.47, 0.76), Color("#cf7939"), 0.95)
			for i: int in range(-1, 2):
				lump(st, at + Vector3(0.05, 0.208 - 0.035 * absi(i), i * 0.17), Vector3(0.31, 0.066, 0.068), WARM, 0.9, Basis(Vector3.UP, 0.34))
		"lemon":
			var yellow := Color("#ffdc28")
			lump(st, at, Vector3(0.45, 0.45, 0.61), yellow, 1)
			for end: int in [-1, 1]:
				Snow.puff(st, at + Vector3.BACK * end * 0.29, Vector3.ONE * 0.12, yellow)
			lump(st, at + Vector3(0.05, 0.22, -0.14), Vector3(0.21, 0.085, 0.34), Color("#66ad41"), 1, Basis(Vector3.RIGHT, -0.52))
		"spoons":
			for z: float in [0.38, 0.8]:
				var hook := Vector3(-4.54, 1.32, z)
				Snow.puff(st, hook, Vector3.ONE * 0.14, WARM)
				lump(st, hook + Vector3.DOWN * 0.28, Vector3(0.08, 0.62, 0.09), SNOW)
				lump(st, hook + Vector3.DOWN * 0.64, Vector3(0.13, 0.4, 0.28), STEEL, 1)
				lump(st, hook + Vector3(0.05, -0.64, 0.03), Vector3(0.064, 0.29, 0.18), SNOW, 1)
