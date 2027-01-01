class_name GreenHats
extends Node3D
## Noor's two shelves in the buried drill hut (slice 1211): one under her own lamp in the bunk room, and
## one under the roof window in the passage. Her nine hats stand on them in the rows the players made.
## Afterwards some of each wool stays on both, so anyone can sort it again.

const Q := preload("res://scripts/quest/green_hats_quest.gd")
const WOOD := Color("#D9904B")
const WOOD_DARK := Color("#A9673B")
const BRASS := Color("#FFB03D")
const CREAM := Color("#FFF8DA")
const INK := Color("#402746")
const SNOW := Color("#F2FBFF")
const ICE := Color("#9FD8F2")
const SIGN_TINT := Color("ffe3a3")
const DARK := Color("#3A2A4B")
const RING := Color("#FF7A59")
## The wall, the light on it and the shelf boards on the page, in each light.
const WALLS: Dictionary[String, Color] = {"lamp": Color("#8A4F3D"), "day": Color("#8FC4DE")}
const LIT: Dictionary[String, Color] = {"lamp": Color("#FFC46B"), "day": Color("#FFFFFF")}
const SHELVES: Dictionary[String, Color] = {"lamp": Color("#E8A255"), "day": Color("#E3B887")}
## The two greens that can be told apart in each light, and the specks in them.
const GREENS: Dictionary[String, Array] = {"lamp": [Color("#A9B23B"), Color("#5E8B34")], "day": [Color("#35B08B"), Color("#8CC63F")]}
const SPECKS: Dictionary[String, Array] = {"lamp": [Color("#5A3A1E"), Color("#FFE9A8")], "day": [Color("#FFF8DA"), Color("#2F5E2B")]}
## The shelf boards, from the top row down, and how far apart the hats are.
const BOARDS: Array[float] = [1.22, 0.84, 0.46]
const APART := 0.2
## From the middle of the cell to the wall behind the shelf.
const BACK := -0.82
const NOOR_OFF: Dictionary[String, Vector3] = {"lamp": Vector3(0.35, 0, -0.35), "day": Vector3(0.45, 0, -0.45)}

var scene: WalkAreaScene
var noor: Node3D
var _body: StaticBody3D
var _shelves: Dictionary[String, Node3D] = {}
var _hats: Dictionary[String, Array] = {}
var _clicks: Dictionary[Vector3, Clickable] = {}
var _card: Node3D
var _stands_at := ""


static func build(in_scene: WalkAreaScene) -> Array[Node3D]:
	var made: Array[Node3D] = []
	if in_scene.area.id == PolarCrawl.ID:
		var hats := GreenHats.new()
		hats.scene = in_scene
		in_scene.add_child(hats)
		made.append(hats)
	return made


func _ready() -> void:
	name = "GreenHats"
	set_process(false)
	for changed: Signal in [GameState.side_changed, GameState.quests_changed, GameState.farm_loaded]:
		changed.connect(layout)
	layout()


func _stage() -> String:
	return GameState.side_state[Q.ID].stage


## Called by the scene on a new day too.
func layout() -> void:
	visible = Q.stands(GameState)
	scene._hint_dirty = true
	if visible and _shelves.is_empty():
		for light: String in Q.LIGHTS:
			_build_shelf(light)
		for place: Vector3 in Q.spots(""):
			_clicks[place] = scene._click(place + Vector3(0, 0, -0.3), "", _open_from.bind(place), "", true)
	_show_noor()
	if not visible:
		for place: Vector3 in _clicks:
			_clicks[place].enabled = false
		return
	var row: Dictionary = GameState.side_state[Q.ID]
	var open := Q.spots(row.stage)
	for place: Vector3 in _clicks:
		_clicks[place].enabled = open.has(place) and _works(open[place])
		_clicks[place].hint = _hint(open.get(place, "lamp"))
	_card.visible = row.stage == "given"
	for light: String in Q.LIGHTS:
		var shown: bool = light == ("lamp" if row.stage in ["", "lamp"] else "day") or row.stage in ["both", "sorted", "given"]
		var wool: bool = _is_wool(row.stage, light)
		for hat: int in Q.count():
			var piece: MeshInstance3D = _hats[light][hat]
			piece.visible = shown
			if shown:
				var look := Q.look(hat, light)
				piece.mesh = RoundKit.made("green_%s_%s_%d" % ["wool" if wool else "hat", light, look], (_wool if wool else _hat).bind(GREENS[light][look], SPECKS[light][look]))
				piece.position = Vector3((hat - (Q.count() - 1) * 0.5) * APART, BOARDS[Q.row_of(row.value, hat)] + 0.02, BACK + 0.16)


static func _is_wool(at_stage: String, light: String) -> bool:
	return at_stage == "given" or (at_stage in ["both", "sorted"] and light == "lamp")


## Whether there is something to do in this light now.
func _works(light: String) -> bool:
	return Q.needs(_stage()) in ["", light]


func _hint(light: String) -> String:
	if _stage() == "":
		return Q.line("talk_to")
	return Q.line("look_wool" if _is_wool(_stage(), light) else "look")


# --- What the scene asks of its helpers --------------------------------------------

func target() -> Dictionary:
	if not visible:
		return {}
	var place := Q.place_at(scene.walker.global_position, _stage())
	if place.is_empty() or not _works(place.light):
		return {}
	return {"at": place.at, "call": _open.bind(place.light), "hint": "[%s] %s" % [Controls.prompt(&"interact"), _hint(place.light)]}


func show_friend(_player_id: String) -> void:
	pass


func _open_from(place: Vector3) -> void:
	_open(Q.spots("").get(place, ""))


func _open(light: String) -> void:
	if visible and not scene._busy and _works(light):
		scene.walker.velocity = Vector3.ZERO
		HatUI.show_page(scene, light)


# --- Noor --------------------------------------------------------------------------

func _show_noor() -> void:
	var at := "" if not Q.offered(GameState) else ("lamp" if _stage() in ["", "lamp"] else "day")
	if at == _stands_at:
		return
	_stands_at = at
	if noor != null:
		noor.queue_free()
		noor = null
	set_process(at != "")
	if at == "":
		return
	noor = Node3D.new()
	noor.name = "Noor"
	noor.position = scene.area.cell_to_world(Q.NOOR[at]) + NOOR_OFF[at]
	add_child(noor)
	var figure := NpcFigure.make("noor")
	(figure.get_node(^"NameTag") as Node3D).visible = false
	(figure.get_node(^"MoodIcon") as Node3D).visible = false
	figure.position.y = -CrawlGround.RELIEF_M * 0.5
	figure.rotation.y = ChancePerson.REST
	noor.add_child(figure)
	CuteLook.add_blob_shadow(noor, Vector2(0.75, 0.75))
	noor.add_child(TunnelLook.label(NpcMoods.definition("noor").name.to_upper(), Vector3.UP * ChancePerson.SIGN_M, SIGN_TINT))
	_body = ClaimPatch.solid(noor, Vector3(0.7, 2.0, 0.7))
	_body.collision_layer = 0


## Nobody is caught inside her when she walks over to the window.
func _process(_delta: float) -> void:
	for who: Node3D in [scene.walker] + scene.friends.values():
		if who != null and Vector2(who.position.x - noor.position.x, who.position.z - noor.position.z).length() < 1.1:
			return
	_body.collision_layer = 1
	set_process(false)


# --- Shapes ------------------------------------------------------------------------

func _build_shelf(light: String) -> void:
	var shelf := Node3D.new()
	shelf.name = "Shelf" + light.capitalize()
	shelf.position = Q.spot(light)
	add_child(shelf)
	_shelves[light] = shelf
	RoundKit.node(shelf, "Boards", "green_shelf", _boards, Vector3(0, 0, BACK))
	TunnelWalker.prop_box(shelf, Vector3(0, 0.7, BACK + 0.12), Vector3(2.0, 1.4, 0.36))
	shelf.add_child(TunnelLook.label(Q.line("sign_" + light), Vector3(0, 2.15, BACK), SIGN_TINT))
	var glow := OmniLight3D.new()
	glow.omni_range = 3.2
	if light == "lamp":
		RoundKit.node(shelf, "Lamp", "green_lamp", _lamp, Vector3(0, 0, BACK))
		glow.position = Vector3(0, 1.75, BACK + 0.75)
		glow.light_color = Color("#FFB45C")
		glow.light_energy = 1.5
	else:
		RoundKit.node(shelf, "Window", "green_window", _window, Vector3(0, 0, BACK))
		glow.position = Vector3(0, 1.8, BACK + 0.8)
		glow.light_color = SNOW
		glow.light_energy = 1.3
		_card = Node3D.new()
		_card.name = "Card"
		_card.position = Vector3(1.3, 0, BACK + 0.1)
		shelf.add_child(_card)
		RoundKit.node(_card, "Board", "green_card", _card_board)
		_card.add_child(TunnelLook.label(Q.line("sign_card"), Vector3(0, 1.5, 0.1), SIGN_TINT))
	shelf.add_child(glow)
	_hats[light] = []
	for hat: int in Q.count():
		var piece := MeshInstance3D.new()
		piece.name = "Hat%d" % (hat + 1)
		shelf.add_child(piece)
		_hats[light].append(piece)


static func _boards(k: RoundKit) -> void:
	k.box(Vector3(1.96, 1.42, 0.06), WOOD_DARK, Vector3(0, 0.74, -0.02), Vector3.ZERO, 0.06, 0.025)
	for side: int in [-1, 1]:
		k.box(Vector3(0.07, 1.5, 0.32), WOOD, Vector3(side * 0.96, 0.75, 0.12), Vector3.ZERO, 0.03, 0.025)
		k.ball(Vector3.ONE * 0.1, BRASS, Vector3(side * 0.96, 1.53, 0.12))
	for y: float in BOARDS:
		k.box(Vector3(1.9, 0.045, 0.32), WOOD, Vector3(0, y, 0.13), Vector3.ZERO, 0.02, 0.018)
	# A basket of yarn ends and two needles under the lowest board.
	k.can(0.17, 0.22, 0.24, BRASS.darkened(0.15), Vector3(-0.55, 0.14, 0.16))
	for i: int in 4:
		k.ring(0.185 + i * 0.01, 0.02, WOOD_DARK, Vector3(-0.55, 0.06 + i * 0.055, 0.16))
	for i: int in 3:
		k.ball(Vector3.ONE * 0.16, [Color("#F58FB4"), Color("#3FA7E0"), CREAM][i], Vector3(-0.64 + i * 0.09, 0.3 + i % 2 * 0.03, 0.14 + i % 2 * 0.06))
	for side: int in [-1, 1]:
		k.rod(Vector3(-0.55, 0.28, 0.17), Vector3(-0.55 + side * 0.13, 0.44, 0.2), 0.012, CREAM, 6)


static func _lamp(k: RoundKit) -> void:
	k.tube(RoundKit.curve([Vector3(0, 1.45, 0.0), Vector3(0, 1.86, 0.02), Vector3(0, 1.98, 0.22), Vector3(0, 1.88, 0.36)] as Array[Vector3]), 0.026, BRASS, 8)
	k.can(0.24, 0.08, 0.2, Color("#F4564E"), Vector3(0, 1.8, 0.36), Vector3.ZERO, 18)
	k.ring(0.235, 0.022, CREAM, Vector3(0, 1.71, 0.36))
	k.ball(Vector3.ONE * 0.17, Color("#FFE08B"), Vector3(0, 1.69, 0.36), Vector3.ZERO, 12, RoundKit.GLOW)


## Two panes under the snow, leaning in over the shelf, with daylight behind them.
static func _window(k: RoundKit) -> void:
	var lean := Vector3(-35, 0, 0)
	var at := Vector3(0, 1.78, -0.02)
	k.box(Vector3(1.7, 0.66, 0.08), WOOD, at, lean, 0.08, 0.035)
	for side: int in [-1, 1]:
		k.box(Vector3(0.7, 0.5, 0.05), Color("#D6F1FF"), at + Vector3(side * 0.39, 0.02, 0.04), lean, 0.06, 0.02, RoundKit.GLOW)
	for i: int in 6:
		k.ball(Vector3(0.4, 0.2, 0.3) * (0.85 + 0.25 * sin(i * 2.3)), SNOW.lerp(ICE, 0.12 * (i % 3)), Vector3(-0.85 + i * 0.34, 2.06 + 0.03 * sin(i * 1.7), -0.24), Vector3(0, i * 30, 0), 12)
	for side: int in [-1, 1]:
		k.ball(Vector3(0.28, 0.16, 0.2), SNOW, Vector3(side * 0.78, 1.56, 0.08), Vector3.ZERO, 12)


static func _card_board(k: RoundKit) -> void:
	k.rod(Vector3.ZERO, Vector3(0, 0.95, 0), 0.03, WOOD_DARK, 8)
	k.can(0.16, 0.12, 0.06, WOOD_DARK, Vector3(0, 0.03, 0))
	k.box(Vector3(0.44, 0.34, 0.05), CREAM, Vector3(0, 1.05, 0.02), Vector3(-8, 0, 3), 0.05, 0.022)
	# An arrow toward the window, and a small green hat.
	k.rod(Vector3(0.13, 1.12, 0.06), Vector3(-0.1, 1.12, 0.06), 0.014, INK, 6)
	for side: int in [-1, 1]:
		k.rod(Vector3(-0.11, 1.12, 0.06), Vector3(-0.05, 1.12 + side * 0.05, 0.06), 0.014, INK, 6)
	k.ball(Vector3(0.14, 0.12, 0.05), GREENS.day[0], Vector3(0, 0.99, 0.05))


static func _hat(k: RoundKit, green: Color, speck: Color) -> void:
	hat(k, green, speck)


## A small knitted hat that stands on its brim. Fizz's wall in Ta-Dah has the same ones, larger.
static func hat(k: RoundKit, green: Color, speck: Color, at: Vector3 = Vector3.ZERO, big: float = 1.0) -> void:
	var line: Array[Vector2] = []
	for knot: Vector2 in [Vector2(0.078, 0.0), Vector2(0.092, 0.01), Vector2(0.094, 0.05), Vector2(0.083, 0.062), Vector2(0.082, 0.1), Vector2(0.062, 0.15), Vector2(0.03, 0.178), Vector2(0, 0.184)]:
		line.append(knot * big)
	var brim := green.lightened(0.18)
	k.lathe(line, [brim, brim, brim, green, green, green, green, green] as Array[Color], at, Vector3.ZERO, 18)
	k.ball(Vector3.ONE * 0.06 * big, CREAM, at + Vector3(0, 0.2, 0) * big, Vector3.ZERO, 10)
	for i: int in 9:
		var turn := TAU * i / 9
		var high := 0.085 if i % 2 else 0.12
		var out := 0.083 if i % 2 else 0.076
		k.ball(Vector3.ONE * 0.02 * big, speck, at + Vector3(sin(turn) * out, high, cos(turn) * out) * big, Vector3.ZERO, 6)


static func _wool(k: RoundKit, green: Color, speck: Color) -> void:
	var at := Vector3(0, 0.072, 0)
	k.ball(Vector3.ONE * 0.145, green, at, Vector3.ZERO, 14)
	for i: int in 4:
		k.ring(0.07, 0.012, green.lightened(0.16) if i % 2 else green.darkened(0.14), at, Vector3(30 + i * 42, i * 55, 0), 18)
	for i: int in 7:
		var turn := TAU * i / 7
		k.ball(Vector3.ONE * 0.02, speck, at + Vector3(sin(turn) * 0.065, 0.03 - 0.03 * (i % 2), cos(turn) * 0.065), Vector3.ZERO, 6)
