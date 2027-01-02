class_name SetsParty
extends Node3D
## Slice 1182: on the evening after a finished set (FinishedSets) three visitors stand by the dome
## door with a cake. Nothing here is solid, so nobody gets stuck behind it. Press one of the
## visitors and they say something about that set.

signal inspected(text: String)

## Where the table may stand, from the dome's door. The first place with nothing on it is used.
const SPOTS: Array[Vector2] = [Vector2(4, 1.5), Vector2(4, 3), Vector2(-4, 3), Vector2(4, 5), Vector2(-4, 5), Vector2(0, 5), Vector2(6, 3), Vector2(-6, 3)]
const STANDS: Array[Vector3] = [Vector3(-1.45, 0, 0.1), Vector3(0, 0, -1.0), Vector3(1.45, 0, 0.1)]
const ROOM_M: float = 1.7
const SIGN_M: float = 2.75
const CLOTH := Color("#fff2d9")
const WOOD := Color("#ad6043")
const CAKE := Color("#f4a9b8")
const CREAM := Color("#fffaf0")
const GLOW := Color("#ffcf6b")

var set_id: String = ""
var guests: Dictionary[String, Inspectable] = {}


## A visitor to press. They have no row in data/props.json: what they say depends on the set.
class Guest extends Inspectable:
	var line: String

	func _ready() -> void:
		add_to_group(GROUP)
		clicked.connect(func() -> void: inspected.emit(line))


func _ready() -> void:
	name = "SetsParty"
	GameState.gem_pouch_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func _process(_delta: float) -> void:
	if FinishedSets.party_now(GameState) != set_id:
		refresh()


func refresh() -> void:
	var now: String = FinishedSets.party_now(GameState)
	if now == set_id:
		return
	set_id = now
	guests.clear()
	for node: Node in get_children():
		node.hide()
		node.queue_free()
	if set_id != "":
		_arrive()


static func spot(farm: Node) -> Vector2:
	var door: Vector2 = farm.dome_door_spot()
	for off: Vector2 in SPOTS:
		if _free(farm, door + off):
			return door + off
	return door + SPOTS[0]


static func _free(farm: Node, at: Vector2) -> bool:
	for x: float in [-ROOM_M, 0.0, ROOM_M]:
		for y: float in [-1.0, 0.0, 0.7]:
			if not OldShapes.bare_ground(farm, at + Vector2(x, y)):
				return false
	return true


func _arrive() -> void:
	position = ForageView._ground(spot(GameState))
	RoundKit.node(self, "Table", "sets_party_table", _table)
	add_child(TunnelLook.label(FinishedSets.data.sign, Vector3(0, SIGN_M, 0.2), ChancePerson.SIGN_COLOR))
	var light := OmniLight3D.new()
	light.light_color = GLOW
	light.light_energy = 1.6
	light.omni_range = 5.0
	light.position = Vector3(0, 1.7, 0.5)
	add_child(light)
	for i: int in FinishedSets.data.visitors.size():
		# Somebody who is showing a small game on the farm today stays there.
		if not ShownFirst.visiting(GameState, FinishedSets.data.visitors[i]):
			_visitor(FinishedSets.data.visitors[i], STANDS[i])


func _visitor(who: String, at: Vector3) -> void:
	var person: String = NpcMoods.definition(who).name
	var figure := NpcFigure.make(who)
	figure.position = at
	figure.rotation.y = -at.x * 0.35
	add_child(figure)
	# The prompt says who it is. Three names so close together would lie across the sign.
	for extra: NodePath in [^"MoodIcon", ^"NameTag"]:
		(figure.get_node(extra) as Node3D).visible = false
	CuteLook.add_blob_shadow(figure, Vector2(0.75, 0.75))
	var guest := Guest.new()
	guest.name = "Guest_" + who
	guest.line = "%s: %s" % [person, FinishedSets.data.sets[set_id].lines[who]]
	guest.verb = NpcTalk.verb(who)
	guest.hint = person
	guest.position = at + Vector3.UP
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 2.0, 0.9)
	shape.shape = box
	guest.add_child(shape)
	guest.inspected.connect(func(text: String) -> void: inspected.emit(text))
	add_child(guest)
	guests[who] = guest


## A round table with a cloth, a cake with a candle, and three cups.
static func _table(kit: RoundKit) -> void:
	kit.can(0.07, 0.09, 0.62, WOOD, Vector3(0, 0.31, 0.45))
	kit.can(0.24, 0.28, 0.06, WOOD, Vector3(0, 0.03, 0.45))
	kit.can(0.58, 0.62, 0.1, CLOTH, Vector3(0, 0.64, 0.45), Vector3.ZERO, 26)
	kit.can(0.2, 0.22, 0.13, CAKE, Vector3(0, 0.755, 0.45), Vector3.ZERO, 22)
	kit.can(0.205, 0.205, 0.04, CREAM, Vector3(0, 0.835, 0.45), Vector3.ZERO, 22)
	for i: int in 8:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
		kit.ball(Vector3.ONE * 0.06, CREAM, Vector3(0, 0.865, 0.45) + way * 0.16, Vector3.ZERO, 8)
	kit.rod(Vector3(0, 0.85, 0.45), Vector3(0, 0.98, 0.45), 0.014, Color("#5f86e0"))
	kit.ball(Vector3(0.035, 0.06, 0.035), GLOW, Vector3(0, 1.01, 0.45), Vector3.ZERO, 8, RoundKit.GLASS)
	for i: int in 3:
		var at := Vector3([-0.38, 0.36, 0.1][i], 0.74, [0.4, 0.34, 0.85][i])
		kit.can(0.05, 0.042, 0.1, [Color("#4fb7a5"), Color("#f2b84b"), Color("#e2506a")][i], at, Vector3.ZERO, 14)
