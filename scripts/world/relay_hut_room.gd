class_name RelayHutRoom
extends AiringCupboardProps

const Snow := preload("res://scripts/world/snow_fittings.gd")
const Art := preload("res://scripts/world/relay_hut_art.gd")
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
	Art.draw_shell(st)


static func _bunk(st: SurfaceTool) -> void:
	Art.draw_bunk(st)


static func _book(st: SurfaceTool) -> void:
	Art.draw_book(st)


static func _stove(st: SurfaceTool, at: Vector3) -> void:
	Art.draw_stove(st, at)


static func _fan(st: SurfaceTool) -> void:
	Art.draw_fan(st)


static func _dish(st: SurfaceTool, at: Vector3) -> void:
	Art.draw_dish(st, at)


static func _lever(st: SurfaceTool) -> void:
	Art.draw_lever(st)


static func _heater(st: SurfaceTool) -> void:
	Art.draw_heater(st)


static func _door(st: SurfaceTool, at: Vector3) -> void:
	Art.draw_door(st, at)


static func _shelf(st: SurfaceTool) -> void:
	Art.draw_shelf(st)


static func _table(st: SurfaceTool, at: Vector3) -> void:
	Art.draw_table(st, at)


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
