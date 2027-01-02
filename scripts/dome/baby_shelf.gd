class_name BabyShelf
extends Node3D
## The young from the pairing tank, each in a small clear home of its own on a shelf on the dome's back
## wall. It shows what the save holds (GameState.pairing_state "slings": how many of each kind; no age is
## kept), and it isn't there at all without any. More young than homes: every kind gets its turn first.
## One model for the shelf (tools/voxgen/babies1248.py) and one drawn batch for each kind.
## Sizes and places are [PLACEHOLDER].

const COLS: int = 6
const ROWS: int = 2
const HOMES: int = COLS * ROWS
## As in babies1248.py: from one home to the next, the lowest home's floor, and its soil over that.
const STEP := Vector2(0.324, 0.3384)
const FLOOR_Y: float = 0.0552
const SOIL: float = 0.06
const SIZE := Vector3(2.03, 0.69, 0.3)
## A young one's size beside a grown one of her kind.
const YOUNG: float = 0.58
## Where she sits in each of the four gardens, from the middle of her soil: beside the cork, in front of
## the leaves, or up in the hammock.
const SEATS: Array[Vector3] = [Vector3(-0.026, 0.0, 0.02), Vector3(0.0, 0.0, 0.02), Vector3(0.0, 0.06, -0.014), Vector3(0.026, 0.0, 0.02)]

var _shown: Array[String] = []
var _young := Node3D.new()


func _init() -> void:
	name = &"BabyShelf"
	visible = false
	_young.name = &"Young"
	add_child(_young)


func _ready() -> void:
	for part: String in ["body", "lamp", "glass"]:
		var piece := MeshInstance3D.new()
		piece.name = part.capitalize()
		piece.mesh = DomePropArt.mesh("baby_shelf", part)
		if part != "body":
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
	# The wall is in the shade of the hanging tanks, and some of the young are very dark.
	for side: float in [-0.25, 0.25]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Terrarium.LAMP_WARM
		lamp.light_energy = 0.7
		lamp.light_specular = 0.0  # Or each one leaves a bright dot on the glass.
		lamp.omni_range = 1.2
		lamp.position = Vector3(side * SIZE.x, SIZE.y * 0.6, 0.55)
		add_child(lamp)


## The species in the homes, the top row first from the left. `slings` is the save's own count by kind;
## a kind written "a+b" is a cross of an older save, and shows as the one and the other in turn.
static func homes_for(slings: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var most: int = 0
	for key: Variant in slings:
		most = maxi(most, int(slings[key]))
	for i: int in mini(most, HOMES):
		for key: Variant in slings:
			if i < int(slings[key]) and out.size() < HOMES:
				var line_of: PackedStringArray = str(key).split("+")
				out.append(line_of[i % line_of.size()])
	return out


func show_young(slings: Dictionary) -> void:
	var now: Array[String] = homes_for(slings)
	if now == _shown:
		return
	_shown = now
	visible = not now.is_empty()
	for old: Node in _young.get_children():
		_young.remove_child(old)
		old.queue_free()
	var places: Dictionary[String, Array] = {}
	for i: int in now.size():
		places.get_or_add(now[i], []).append(i)
	for species: String in places:
		var made: PlushLooks.Build = PlushLooks.build(species, PlushLooks.Form.YOUNG, PlushSpider.material())
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = made.mesh
		batch.instance_count = places[species].size()
		for n: int in batch.instance_count:
			batch.set_instance_transform(n, seat(places[species][n], made))
		var drawn := MultiMeshInstance3D.new()
		drawn.name = species.to_pascal_case()
		drawn.multimesh = batch
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_young.add_child(drawn)


## Home `i`, counted from the top left. A spider's model looks toward -z, so it is turned about.
static func seat(i: int, made: PlushLooks.Build) -> Transform3D:
	var col: int = i % COLS
	@warning_ignore("integer_division")
	var row: int = ROWS - 1 - i / COLS
	var at := Vector3((col - (COLS - 1) / 2.0) * STEP.x, FLOOR_Y + row * STEP.y + SOIL, 0.0)
	var turn: float = PI + [0.35, -0.2, 0.1, -0.4, 0.25][i % 5]
	return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * PlushSpider.NATURAL * made.size * YOUNG), at + SEATS[(col + row * 2) % 4])
