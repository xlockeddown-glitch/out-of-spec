class_name FeederBox
extends Node3D
## The feeder box and the water tap on the lab floor (SpiderCare). One press takes the feeder cup, and
## then each tank is fed with one press, until the cup goes back: by itself when nobody is hungry any
## more, or with a press on the box. One press of the tap fills every dish. It also hangs a SpiderDish
## in every tank. The cup is this player's alone. Built from plain shapes; places and sizes are
## [PLACEHOLDER].

## What the dome should show as a toast.
signal said(text: String)

## Clear of everyone's rounds and stops (tests/test_npc_rounds.gd): the box beside the Terracotta Knee's
## stand, the tap at the end of the long bench. Nobody who comes in through the airlock faces the tap,
## so the first press never fills the dishes.
const BOX_AT := Vector3(1.84, 0.0, 2.5)
const TAP_AT := Vector3(-1.02, 0.0, -0.76)
const STAND := Vector3(0.52, 0.6, 0.42)
const TUB := Vector3(0.46, 0.2, 0.34)
const WOOD := Color(0.3, 0.16, 0.09)
const BRAN := Color(0.84, 0.68, 0.42)
const METAL := Color(0.62, 0.64, 0.66)
const SIGN_PIXEL: float = 0.0042
const LOOK_S: float = 0.25

var box_click: Clickable
var tap_click: Clickable
## True with the feeder cup in this player's hand.
var carrying: bool = false
## Tank key -> its click target. Set by the dome before this enters the scene.
var clicks: Dictionary[String, Clickable] = {}
## Tank key -> [hint, verb] as the dome had them.
var _usual: Dictionary[String, Array] = {}
var _cup := MeshInstance3D.new()
var _box_sign: Label3D
var _tap_sign: Label3D
var _until_look: float = 0.0
var _busy: bool = false


func _ready() -> void:
	var box := Node3D.new()
	box.name = "Box"
	box.position = BOX_AT
	add_child(box)
	var stand: MeshInstance3D = SpiderDish._box(box, STAND, Vector3(0.0, STAND.y / 2.0, 0.0), WOOD)
	var bran: MeshInstance3D = SpiderDish._box(box, Vector3(TUB.x - 0.02, 0.07, TUB.z - 0.02), Vector3(0.0, STAND.y + 0.045, 0.0), BRAN)
	var tub: MeshInstance3D = SpiderDish._box(box, TUB, Vector3(0.0, STAND.y + TUB.y / 2.0, 0.0), Color(0.85, 0.93, 0.95, 0.22))
	(tub.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	DomePropArt.hang(box, "feeder", [stand, bran, tub])
	for i: int in 4:
		var one: Node3D = SpiderDish.roach()
		one.scale = Vector3.ONE * 0.1
		one.position = Vector3([-0.14, 0.06, 0.13, -0.03][i], STAND.y + 0.08, [0.04, 0.09, -0.05, -0.08][i])
		one.rotation.y = [0.6, 2.4, 4.0, 5.2][i]
		box.add_child(one)
	_cup.name = "Cup"
	var cup := CylinderMesh.new()
	cup.top_radius = 0.055
	cup.bottom_radius = 0.042
	cup.height = 0.1
	_cup.mesh = cup
	_cup.material_override = SpiderDish._paint(ScopeTheme.ENAMEL_TOP)
	_cup.position = Vector3(0.14, STAND.y + TUB.y + 0.05, 0.06)
	box.add_child(_cup)
	_box_sign = _sign(box)
	box_click = _click(box, "FeederBoxClick", Vector3(STAND.x, STAND.y + TUB.y + 0.1, STAND.z))
	box_click.clicked.connect(_on_box)
	var tap := Node3D.new()
	tap.name = "Tap"
	tap.position = TAP_AT
	add_child(tap)
	SpiderDish._box(tap, Vector3(0.34, 0.5, 0.34), Vector3(0.0, 0.25, 0.0), WOOD)
	SpiderDish._box(tap, Vector3(0.3, 0.06, 0.3), Vector3(0.0, 0.53, 0.0), METAL)
	SpiderDish._box(tap, Vector3(0.22, 0.01, 0.2), Vector3(0.0, 0.565, 0.02), SpiderDish.WATER)
	SpiderDish._box(tap, Vector3(0.05, 0.34, 0.05), Vector3(0.0, 0.72, -0.12), METAL)
	SpiderDish._box(tap, Vector3(0.05, 0.05, 0.18), Vector3(0.0, 0.87, -0.05), METAL)
	SpiderDish._box(tap, Vector3(0.05, 0.07, 0.05), Vector3(0.0, 0.83, 0.03), METAL)
	SpiderDish._box(tap, Vector3(0.14, 0.03, 0.03), Vector3(0.0, 0.92, -0.12), ScopeTheme.TERRA)
	var old_tap: Array[Node3D] = []
	old_tap.assign(tap.get_children())
	DomePropArt.hang(tap, "water_tap", old_tap)
	_tap_sign = _sign(tap)
	tap_click = _click(tap, "SpiderTapClick", Vector3(0.36, 0.95, 0.36))
	tap_click.hint = SpiderCare.line("tap_hint")
	tap_click.verb = SpiderCare.line("tap_verb")
	tap_click.clicked.connect(_on_tap)
	for tank: String in clicks:
		SpiderDish.hang(clicks[tank].get_parent() as Node3D, tank)
	GameState.spider_care_changed.connect(_show)
	_show()


func _exit_tree() -> void:
	_let_go()


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOK_S
		_show()
	if carrying:
		_offer()  # the dome words some of its tanks anew as they change


func _show() -> void:
	var hungry: int = SpiderCare.hungry(GameState).size()
	_box_sign.text = SpiderCare.line("box_sign") + ("" if hungry == 0 else "\n%s hungry" % SP811.integer(hungry))
	_tap_sign.text = SpiderCare.line("tap_sign") + ("\nlow" if SpiderCare.water_is_due(GameState) else "")
	_cup.visible = not carrying
	var price: String = SP811.integer(int(SpiderCare.num("feed_credits")))
	box_click.hint = SpiderCare.line("box_back_hint") if carrying else SpiderCare.line("box_hint") % price
	box_click.verb = SpiderCare.line("box_back_verb" if carrying else "box_verb")


# --- The cup -----------------------------------------------------------------------

func _on_box() -> void:
	if carrying:
		_let_go()
		said.emit(SpiderCare.line("put_back"))
	else:
		carrying = true
		_offer()
		said.emit(SpiderCare.line("taken"))
	_show()


## Every tank with somebody home now takes a roach at a press.
func _offer() -> void:
	var price: String = SP811.integer(int(SpiderCare.num("feed_credits")))
	for tank: String in clicks:
		if not SpiderCare.lives_here(GameState, tank):
			continue
		var click: Clickable = clicks[tank]
		if not _usual.has(tank):
			_usual[tank] = [click.hint, click.verb]
			click.instead = _feed.bind(tank)
		click.verb = SpiderCare.line("feed_verb")
		click.hint = SpiderCare.line("feed_hungry_hint" if SpiderCare.is_hungry(GameState, tank) else "feed_hint") % [SpiderCare.name_of(GameState, tank), price]


func _let_go() -> void:
	carrying = false
	for tank: String in _usual:
		if is_instance_valid(clicks[tank]):
			clicks[tank].instead = Callable()
			clicks[tank].hint = _usual[tank][0]
			clicks[tank].verb = _usual[tank][1]
	_usual.clear()


func _feed(tank: String) -> void:
	if _busy:
		return
	_busy = true
	var was_hungry: bool = SpiderCare.is_hungry(GameState, tank)
	var problem: String = await FarmCommands.request(&"feed_spider", [tank])
	_busy = false
	if not is_inside_tree():
		return
	if problem != "":
		said.emit(problem)
		return
	var dish: SpiderDish = clicks[tank].get_parent().get_node("SpiderDish")
	var text: String = SpiderCare.fed_text(GameState, tank, not dish.in_sight())
	# A guest's farm may not show this meal yet, so she is left out by name.
	if carrying and was_hungry and SpiderCare.hungry(GameState).all(func(other: String) -> bool: return other == tank):
		_let_go()
		text += " " + SpiderCare.line("nobody_left")
	said.emit(text)
	_show()


func _on_tap() -> void:
	if _busy:
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"fill_dishes")
	_busy = false
	if is_inside_tree():
		said.emit(problem if problem != "" else SpiderCare.line("filled"))
		_show()


# --- Parts -------------------------------------------------------------------------

func _sign(parent: Node3D) -> Label3D:
	var out: Label3D = LabFloor.station_sign("", Vector3(0.0, 0.26, STAND.z / 2.0 + 0.03), ScopeTheme.INK)
	out.pixel_size = SIGN_PIXEL
	parent.add_child(out)
	return out


func _click(parent: Node3D, named: String, size: Vector3) -> Clickable:
	var out := Clickable.new()
	out.name = named
	out.collision_layer = 8
	out.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = size
	shape.shape = hit
	shape.position.y = size.y / 2.0
	out.add_child(shape)
	parent.add_child(out)
	return out
