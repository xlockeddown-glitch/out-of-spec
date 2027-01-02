class_name StrangerFigure
extends Node3D
## Somebody in a hooded field suit who is not a player: Dot Plimsoll and the people who walk in at the
## airlock. They stand, breathe, blink and look around. Players are WalkerModel.
## Faces -Z with the origin at the feet. Looks only. Every number here is a [PLACEHOLDER].

const BREATH_RAD_S: float = 2.3
const BREATH_M: float = 0.012
## Where it looks, in turn, this long each.
const GLANCES: Array[float] = [0.0, 0.0, 0.55, 0.25, 0.0, -0.6, 0.0]
const GLANCE_S: float = 1.5
const GLANCE_EASE_PER_S: float = 5.0
const BLINK_EVERY_S: float = 3.7
const BLINK_S: float = 0.13
const ELBOW_RAD: float = 0.21
## The parts that stand still, and the ones that breathe.
const STANDING: Array[String] = ["leg_l_suit", "leg_r_suit", "leg_l_detail", "leg_r_detail", "boot_l", "boot_r", "boot_l_detail", "boot_r_detail"]
const TRUNK: Array[String] = ["torso_suit", "torso_detail", "scarf", "pack", "wrench", "needle"]
const HEAD: Array[String] = ["hood_suit", "head_detail", "goggles", "hair_out", "eyes", "eyes_shut"]

## The body in its own units. What somebody carries hangs on it.
var figure := Node3D.new()
var _upper := Node3D.new()
var _head := Node3D.new()
var _eyes: Array[MeshInstance3D] = []
var _suit := OperatorArt.edged(StandardMaterial3D.new())
var _name_tag: NameTag
var _time: float = 0.0
var _glance: float = 0.0


func _init() -> void:
	figure.name = "Figure"
	figure.scale = Vector3.ONE * WalkerModel.FIGURE_SCALE
	add_child(figure)
	_upper.name = "Upper"
	figure.add_child(_upper)
	_head.name = "Head"
	_head.position = OperatorArt.at("hood_suit")
	_upper.add_child(_head)
	for part: String in STANDING:
		_hang(figure, part)
	for part: String in TRUNK:
		_hang(_upper, part)
	for part: String in HEAD:
		_hang(_head, part, _head.position)
	for side: String in OperatorArt.SIDES:
		_hang(_upper, "arm%s_suit" % side)
		_hang(_upper, "arm%s_detail" % side)
		var elbow := Node3D.new()
		elbow.name = "Elbow" + side.to_pascal_case()
		elbow.position = OperatorArt.at("forearm%s_suit" % side)
		elbow.rotation.x = ELBOW_RAD
		_upper.add_child(elbow)
		_hang(elbow, "forearm%s_suit" % side, elbow.position)
		_hang(elbow, "forearm%s_detail" % side, elbow.position)
	_eyes = [_head.get_node(^"Eyes"), _head.get_node(^"EyesShut")]
	_eyes[1].visible = false
	CuteLook.add_blob_shadow(figure, Vector2(0.62, 0.62), 0.6)
	_suit.roughness = 0.9


func _hang(on: Node3D, part: String, from: Vector3 = Vector3.ZERO) -> void:
	var piece: MeshInstance3D = OperatorArt.made(part, from)
	if part.ends_with("_suit"):
		piece.material_override = _suit
	on.add_child(piece)


func set_suit(color: Color) -> void:
	_suit.albedo_color = color


func set_name_tag(text: String, close: bool = false) -> void:
	if _name_tag == null:
		_name_tag = NameTag.make(text, close)
		_name_tag.position.y = WalkerModel.NAME_TAG_CLOSE_M if close else WalkerModel.NAME_TAG_M
		add_child(_name_tag)
	_name_tag.words = text
	_name_tag.visible = text != ""


func _process(delta: float) -> void:
	if GameClock.paused or not is_visible_in_tree():
		return
	_time += delta
	_eyes[1].visible = fmod(_time, BLINK_EVERY_S) > BLINK_EVERY_S - BLINK_S
	_eyes[0].visible = not _eyes[1].visible
	if GameSettings.reduced_effects():
		return
	_upper.position.y = sin(_time * BREATH_RAD_S) * BREATH_M
	_glance = lerpf(_glance, GLANCES[int(_time / GLANCE_S) % GLANCES.size()], 1.0 - exp(-GLANCE_EASE_PER_S * delta))
	_head.rotation = Vector3(0.0, _glance, -_glance * 0.08)
