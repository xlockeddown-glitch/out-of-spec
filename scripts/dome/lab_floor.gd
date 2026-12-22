class_name LabFloor
extends Node3D
## The lab's spaces along the dome's back wall (upgradeable lab, Ryan,
## 2026-11-22). One cabinet per space a discipline has, grouped into its area
## and labelled once; free spaces are bare floor pads; a space being cleared,
## and the spaces a growing lab is adding, show amber. The dome grows as the
## lab does: only the spaces the lab has (or is building) are drawn.

const TEAL: Color = Color("38E1C6")
const AMBER: Color = Color("F5A623")
const SPACE_WIDTH: float = 1.15
const SPACE_STEP: float = 1.25
## Spaces sit either side of the airlock, outermost first, left to right.
const FIRST_X: float = -1.95
const BACK_Z: float = -3.25

## [PLACEHOLDER] The names over the spaces. How large an area is stands on the plan board alone.
## Left of the airlock they hang between the status panel and the consoles' own signs; right of
## it a little higher, over the pairing tank's.
const NAME_Y: float = 1.62
const RIGHT_UP: float = 0.17
## Two names that would touch hang this far apart in height, half of it up and half down.
const ROWS_M: float = 0.28
const APART_M: float = 0.06
## A sign's letters before ZoomLabel sizes them by the screen, and about how tall they come out
## at the back wall, m.
const PIXEL: float = 0.004
const FONT: int = 48
const WALL_EM_M: float = 0.242
## [PLACEHOLDER] The areas whose names are wider than their space at that size, as the wall has
## them; the plan board has them in full.
const SHORT_NAMES: Dictionary[String, String] = {"soil moisture": "SOIL", "temperature": "TEMP"}

var _body_material: StandardMaterial3D
var _pad_material: StandardMaterial3D
var _teal_material: StandardMaterial3D
var _amber_material: StandardMaterial3D
var _hung_at: float = 1.0


func _ready() -> void:
	_body_material = _material(Color(0.36, 0.34, 0.33))
	_pad_material = _material(Color(0.3, 0.32, 0.31))
	_teal_material = _material(TEAL, 1.6)
	_amber_material = _material(AMBER, 1.2)
	GameState.lab_changed.connect(rebuild)
	rebuild()


## X of space `index` (0 is the leftmost of `count` spaces laid out), split
## either side of the airlock.
static func space_x(index: int, count: int) -> float:
	var left: int = ceili(count / 2.0)
	if index < left:
		return FIRST_X - SPACE_STEP * float(left - 1 - index)
	return -FIRST_X + SPACE_STEP * float(index - left)


func rebuild() -> void:
	for child: Node in get_children():
		child.queue_free()
	# What each space shows: an area, a free pad or a space being cleared,
	# then the spaces a growing lab is adding.
	# Each space keeps its place on the wall (GameState.lab_layout_slots).
	var slots: Array[Dictionary] = []
	var layout: Array[String] = GameState.lab_layout_slots()
	for i: int in layout.size():
		var slot: String = layout[i]
		if slot == "":
			slots.append({ "kind": "free" })
		elif slot == GameState.LAB_REFIT_SLOT:
			slots.append({ "kind": "refit" })
		else:
			slots.append({ "kind": "area", "discipline": slot, "spaces": GameState.lab_space(slot) })
	if GameState.lab_build.get("kind", "") == "grow":
		var target: Dictionary = GameState.lab_size_record(int(GameState.lab_build.get("size", 0)))
		for i: int in maxi(int(target.get("areas", 0)) - GameState.lab_spaces(), 0):
			slots.append({ "kind": "building" })
	var groups: Dictionary = {}
	for i: int in slots.size():
		_add_space(slots[i], Vector3(space_x(i, _layout_count(slots.size())), 0.0, BACK_Z), groups)
	_hang(_name_groups(groups))


## A larger text size needs the names further apart.
func _process(_delta: float) -> void:
	if not is_equal_approx(GameSettings.text_size(), _hung_at):
		rebuild()


## One row where the names have room beside each other, and up and down in turn where not.
func _hang(names: Array[ZoomLabel]) -> void:
	_hung_at = GameSettings.text_size()
	var side: Array[ZoomLabel] = []
	for i: int in names.size():
		side.append(names[i])
		if i + 1 == names.size() or signf(names[i + 1].position.x) != signf(names[i].position.x):
			_hang_side(side)
			side.clear()


func _hang_side(side: Array[ZoomLabel]) -> void:
	var wide: Callable = func(label: ZoomLabel) -> float:
		return ThemeDB.fallback_font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x / FONT * WALL_EM_M * _hung_at
	var tight: bool = false
	for i: int in range(1, side.size()):
		var gap: float = side[i].position.x - side[i - 1].position.x
		tight = tight or gap < (wide.call(side[i]) + wide.call(side[i - 1])) / 2.0 + APART_M
	if tight:
		for i: int in side.size():
			side[i].position.y += ROWS_M * _hung_at * (0.5 if i % 2 == 0 else -0.5)


## Spaces are laid out as in the largest lab, so a space never moves as the
## lab grows: new spaces appear further along the wall.
func _layout_count(drawn: int) -> int:
	var most: int = drawn
	for size: Dictionary in GameState.lab_sizes():
		most = maxi(most, int(size.get("areas", 0)))
	return most


## Draws a space and notes it in `groups`, where its sign is shared with the like spaces on its side of the airlock.
func _add_space(slot: Dictionary, at: Vector3, groups: Dictionary) -> void:
	var kind: String = slot["kind"]
	var name_at: Vector3 = at + Vector3(0.0, NAME_Y + (RIGHT_UP if at.x > 0.0 else 0.0), 0.2)
	if kind == "area":
		_box(at + Vector3(0, 0.45, 0), Vector3(SPACE_WIDTH, 0.9, 0.7), _body_material)
		_box(at + Vector3(0, 0.92, 0.2), Vector3(SPACE_WIDTH - 0.1, 0.04, 0.2), _teal_material)
		_group(groups, area_name(str(slot["discipline"])), TEAL, name_at)
		return
	var material: StandardMaterial3D = _pad_material if kind == "free" else _amber_material
	# Free spaces are bare pads; work under way is a low amber frame.
	var height: float = 0.04 if kind == "free" else 0.3
	_box(at + Vector3(0, height / 2.0, 0), Vector3(SPACE_WIDTH, height, 0.7), material)
	var text: String = { "free": "FREE", "refit": "CLEARING", "building": "BUILDING" }[kind]
	_group(groups, text, Color(0.75, 0.78, 0.76) if kind == "free" else AMBER, name_at)


## Notes a space whose sign is `text`. Like spaces on one side of the airlock share one sign, however they lie.
func _group(groups: Dictionary, text: String, color: Color, name_at: Vector3) -> void:
	var key: String = "%s%s" % ["R" if name_at.x > 0.0 else "L", text]
	if not groups.has(key):
		groups[key] = { "text": text, "color": color, "at": [] as Array[Vector3] }
	(groups[key]["at"] as Array[Vector3]).append(name_at)


## One sign for each group of like spaces, over the middle one, left to right.
func _name_groups(groups: Dictionary) -> Array[ZoomLabel]:
	var names: Array[ZoomLabel] = []
	for group: Dictionary in groups.values():
		var at: Array[Vector3] = group["at"]
		at.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
		names.append(_name(at[(at.size() - 1) >> 1], group["text"], group["color"]))
	names.sort_custom(func(a: ZoomLabel, b: ZoomLabel) -> bool: return a.position.x < b.position.x)
	return names


func _box(at: Vector3, size: Vector3, material: StandardMaterial3D) -> void:
	var box := CSGBox3D.new()
	box.size = size
	box.position = at
	box.material = material
	add_child(box)


## An area's name as the wall has it.
static func area_name(discipline: String) -> String:
	return SHORT_NAMES.get(discipline, discipline.to_upper())


## A station's sign, facing the camera.
static func station_sign(text: String, at: Vector3, color: Color) -> Label3D:
	var made := ZoomLabel.new()
	made.text = text
	made.position = at
	dress(made, color)
	return made


## The dome's signs: ZoomLabel's one look, as large at the back wall as on the nearest table.
static func dress(sign: ZoomLabel, color: Color) -> void:
	sign.pixel_size = PIXEL
	sign.font_size = FONT
	sign.by_screen = true
	ZoomLabel.dress(sign, color)
	sign.add_to_group(ZoomLabel.GROUP)


func _name(at: Vector3, text: String, color: Color) -> ZoomLabel:
	var made: ZoomLabel = station_sign(text, at, color) as ZoomLabel
	add_child(made)
	return made


static func _material(color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material
