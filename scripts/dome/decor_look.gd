class_name DecorLook
extends RefCounted
## What the dear decor pieces and the bought rooms look like (HouseWing puts them in place).
## This file draws the dear pieces and the rooms, DecorLookFurniture and DecorLookFinds the older
## pieces. Greybox made of plain shapes [PLACEHOLDER]: a real model takes a piece's place in
## build(), or a room's in room(). View only: nothing here changes the farm. All that is a box in a piece is
## one MultiMesh, and so are its rods and its balls, so a full house stays cheap.
## No teal, amber or red: here those mean a reading (README, Palette).

## Height of each drawn piece in metres, for the ghost and the label.
const HEIGHTS: Dictionary = {
	"decor_dear_jars": 1.5, "decor_dear_globe": 1.15, "decor_dear_rug": 0.03, "decor_dear_tree": 1.9,
	"decor_dear_certificates": 1.1, "decor_dear_clock": 2.0, "decor_dear_telescope": 1.6,
	"decor_dear_fireplace": 1.5, "decor_dear_model": 1.0, "decor_dear_piano": 1.35,
}
const WOOD := Color("#8A5A38")
const WOOD_DARK := Color("#54331F")
const WOOD_PALE := Color("#B98A5E")
const BRASS := Color("#C9A24C")
const CREAM := Color("#ECE0C6")
const PAPER := Color("#F6F1E4")
const INK := Color("#2A2622")
const STONE := Color("#8B8680")
const STONE_DARK := Color("#5E5A57")
const MARS := Color("#B0623C")
const MARS_DARK := Color("#8C4A2D")
const LEAF := Color("#4D7A3E")
const ORANGE := Color("#D9803B")
const LAMP := Color("#FFE2AD")
const FRAMES: int = 12
## room() knows the old floors by these names, in the order of their numbers.
const OLD_FLOORS: Array[String] = ["ground", "loft", "storey"]


## Boxes, rods (upright cylinders) and balls, gathered and then drawn as one mesh of each.
class Shapes extends RefCounted:
	var _boxes: Array[Array] = []
	var _rods: Array[Array] = []
	var _balls: Array[Array] = []
	var _lit: Shapes

	## Shapes put in here glow, in the color of every lamp in the house.
	func lit() -> Shapes:
		if _lit == null:
			_lit = Shapes.new()
		return _lit

	func box(at: Vector3, size: Vector3, color: Color, turn: Basis = Basis.IDENTITY) -> void:
		_boxes.append([Transform3D(turn * Basis.from_scale(size), at), color])

	func rod(at: Vector3, radius: float, height: float, color: Color, turn: Basis = Basis.IDENTITY) -> void:
		_rods.append([Transform3D(turn * Basis.from_scale(Vector3(radius * 2.0, height, radius * 2.0)), at), color])

	func ball(at: Vector3, size: Vector3, color: Color) -> void:
		_balls.append([Transform3D(Basis.from_scale(size), at), color])

	## The meshes that are in use now, shared by every look: { sort: weak reference }.
	static var _shared: Dictionary[String, WeakRef] = {}

	func draw(parent: Node3D, glowing: bool = false) -> void:
		for group: Array in [["Boxes", _boxes], ["Rods", _rods], ["Balls", _balls]]:
			var parts: Array = group[1]
			if parts.is_empty():
				continue
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_colors = true
			many.mesh = _mesh(group[0], glowing)
			many.instance_count = parts.size()
			var around := AABB((parts[0][0] as Transform3D).origin, Vector3.ZERO)
			for i: int in parts.size():
				many.set_instance_transform(i, parts[i][0])
				many.set_instance_color(i, parts[i][1])
				around = around.merge((parts[i][0] as Transform3D) * AABB(Vector3.ONE * -0.5, Vector3.ONE))
			var node := MultiMeshInstance3D.new()
			node.name = ("Lit" if glowing else "") + str(group[0])
			node.multimesh = many
			node.custom_aabb = around
			parent.add_child(node)
		if _lit != null:
			_lit.draw(parent, true)

	static func _mesh(sort: String, glowing: bool) -> PrimitiveMesh:
		var key: String = sort + (" lit" if glowing else "")
		var made: PrimitiveMesh = _shared[key].get_ref() if _shared.has(key) else null
		if made != null:
			return made
		match sort:
			"Boxes":
				made = BoxMesh.new()
			"Balls":
				var ball := SphereMesh.new()
				ball.radial_segments = 24
				ball.rings = 12
				made = ball
			_:
				var rod := CylinderMesh.new()
				rod.top_radius = 0.5
				rod.bottom_radius = 0.5
				rod.height = 1.0
				rod.radial_segments = 20
				rod.rings = 1
				made = rod
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.8
		if glowing:
			material.emission_enabled = true
			material.emission = LAMP
			material.emission_energy_multiplier = 0.8
		made.material = material
		_shared[key] = weakref(made)
		return made


## The clock's hands: the farm's time, the same for everybody.
class Hands extends Node3D:
	var hour_hand := Node3D.new()
	var minute_hand := Node3D.new()

	func _init() -> void:
		for part: Array in [[hour_hand, 0.10, 0.022], [minute_hand, 0.15, 0.014]]:
			var shapes := Shapes.new()
			shapes.box(Vector3(0, float(part[1]) * 0.5, 0), Vector3(part[2], part[1], 0.01), INK)
			shapes.draw(part[0])
			add_child(part[0])
		minute_hand.position.z = 0.012

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			show_hour(GameClock.get_hour())

	func show_hour(hour: float) -> void:
		hour_hand.rotation.z = -fposmod(hour, 12.0) / 12.0 * TAU
		minute_hand.rotation.z = -fposmod(hour, 1.0) * TAU


## As many papers as the lab has earned (CertificateWall), and empty frames for the rest.
class Certificates extends Node3D:
	var _papers: int = -1

	func _init() -> void:
		show_earned()

	func _ready() -> void:
		for changed: Signal in [GameState.quests_changed, GameState.farm_loaded, GameState.recal_changed, GameState.certainty_changed]:
			changed.connect(show_earned)
		GameState.audit_completed.connect(func(_report: Dictionary) -> void: show_earned())

	func show_earned() -> void:
		var earned: int = mini(FRAMES, CertificateWall.earned_from(GameState).size())
		if earned == _papers:
			return
		_papers = earned
		for child: Node in get_children():
			remove_child(child)
			child.queue_free()
		var shapes := Shapes.new()
		DecorLook._certificates(shapes, earned)
		shapes.draw(self)


## The farm in small: the dome, the soil, the tractors, and everything that was built, where it stands.
class SmallFarm extends Node3D:
	const BOARD_M: float = 1.14
	## At least this much of the farm is on the table, in metres [PLACEHOLDER].
	const LEAST_M: float = 44.0
	## Nothing is drawn smaller than this, or a fence post would be a speck [PLACEHOLDER].
	const LEAST_SIZE: float = 0.045
	var _shown: Node3D

	func _ready() -> void:
		GameState.structures_changed.connect(show_farm)
		GameState.farm_loaded.connect(show_farm)
		show_farm()

	func show_farm() -> void:
		if _shown != null:
			remove_child(_shown)
			_shown.queue_free()
		_shown = Node3D.new()
		add_child(_shown)
		var area := Rect2(PlaceLabels.DOME_AT, Vector2.ZERO)
		var built: Array[Array] = []
		for origin: Vector2i in GameState.structures:
			var record: Dictionary = GameState.structures[origin]
			var kind: String = str(record.get("kind", ""))
			var ground := Rect2(Vector2(origin) * Terrain.CELL_M, Vector2(Structures.footprint_size(kind, int(record.get("rot", 0)))) * Terrain.CELL_M)
			area = area.merge(ground)
			built.append([ground, kind])
		for cell: Vector3i in GameState.tilled_cells:
			if GameState.field_problem(cell) != "" and not GameState.plantings.has(cell):
				continue
			area = area.expand((Vector2(cell.x, cell.z) + Vector2(0.5, 0.5)) * Terrain.CELL_M)
		var side: float = maxf(LEAST_M, maxf(area.size.x, area.size.y) + 12.0)
		var scale_by: float = BOARD_M / side
		var place: Callable = func(at: Vector2, up: float) -> Vector3:
			var from: Vector2 = (at - area.get_center()) * scale_by
			return Vector3(from.x, up, from.y)
		var shapes := Shapes.new()
		for cell: Vector3i in GameState.tilled_cells:
			if GameState.field_problem(cell) != "" and not GameState.plantings.has(cell):
				continue
			shapes.box(place.call((Vector2(cell.x, cell.z) + Vector2(0.5, 0.5)) * Terrain.CELL_M, 0.004), Vector3(1.8 * scale_by, 0.008, 1.8 * scale_by), MARS_DARK)
			if GameState.plantings.has(cell):
				shapes.box(place.call((Vector2(cell.x, cell.z) + Vector2(0.5, 0.5)) * Terrain.CELL_M, 0.012), Vector3(1.0 * scale_by, 0.016, 1.0 * scale_by), LEAF)
		shapes.ball(place.call(PlaceLabels.DOME_AT, 0.0), Vector3.ONE * maxf(0.2, 9.0 * scale_by), CREAM)
		for one: Array in built:
			var ground: Rect2 = one[0]
			var flat: bool = Structures.family_of(one[1]) == "path"
			var tall: float = 0.008 if flat else maxf(LEAST_SIZE, Structures.height_of(one[1]) * scale_by * 2.0)
			var color: Color = { "greenhouse": Color("#CFE0D2"), "path": STONE, "planter": LEAF, "light": LAMP }.get(Structures.family_of(one[1]), WOOD_PALE)
			shapes.box(place.call(ground.get_center(), tall * 0.5), Vector3(maxf(LEAST_SIZE, ground.size.x * 0.85 * scale_by), tall, maxf(LEAST_SIZE, ground.size.y * 0.85 * scale_by)), color)
		for rover: Variant in GameState.rover_transforms:
			var stands: Variant = GameState.rover_transforms[rover]
			if stands is Transform3D:
				var at := Vector2(stands.origin.x, stands.origin.z)
				if area.grow(6.0).has_point(at):
					shapes.box(place.call(at, 0.02), Vector3(0.05, 0.045, 0.075), ORANGE, Basis(Vector3.UP, stands.basis.get_euler().y))
		shapes.draw(_shown)


static func has(piece_id: String) -> bool:
	return height(piece_id) > 0.0


static func height(piece_id: String) -> float:
	return HEIGHTS.get(piece_id, DecorLookFurniture.HEIGHTS.get(piece_id, DecorLookFinds.HEIGHTS.get(piece_id, 0.0)))


## The piece, its foot at the middle of its cells and its front toward +Z. A wall piece has the
## wall at Z = 0 and its middle at Y = 0. `extra` is what it holds (a fish or a dish).
static func build(piece_id: String, extra: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "Look"
	var shapes := Shapes.new()
	if DecorLookFurniture.HEIGHTS.has(piece_id):
		DecorLookFurniture.build(piece_id, root, shapes, extra)
	elif DecorLookFinds.HEIGHTS.has(piece_id):
		DecorLookFinds.build(piece_id, root, shapes, extra)
	match piece_id:
		"decor_dear_jars":
			_jars(shapes)
		"decor_dear_globe":
			_globe(shapes)
		"decor_dear_rug":
			_rug(shapes)
		"decor_dear_tree":
			_tree(shapes)
		"decor_dear_certificates":
			var frames := Certificates.new()
			frames.name = "Certificates"
			root.add_child(frames)
		"decor_dear_clock":
			_clock(shapes)
			var hands := Hands.new()
			hands.name = "Hands"
			hands.position = Vector3(0, 1.62, 0.235)
			root.add_child(hands)
		"decor_dear_telescope":
			_telescope(shapes)
		"decor_dear_fireplace":
			_fireplace(root, shapes)
		"decor_dear_model":
			_table(shapes)
			var farm := SmallFarm.new()
			farm.name = "SmallFarm"
			farm.position.y = 0.88
			root.add_child(farm)
		"decor_dear_piano":
			_piano(shapes)
	shapes.draw(root)
	return root


static func _jars(shapes: Shapes) -> void:
	for x: float in [-0.62, 0.62]:
		shapes.box(Vector3(x, 0.75, 0), Vector3(0.05, 1.5, 0.36), WOOD_DARK)
	shapes.box(Vector3(0, 0.75, -0.17), Vector3(1.24, 1.5, 0.03), WOOD)
	for shelf: int in 4:
		var y: float = 0.08 + shelf * 0.36
		shapes.box(Vector3(0, y, 0), Vector3(1.24, 0.04, 0.36), WOOD_DARK)
		for jar: int in 10:
			var x: float = -0.53 + jar * 0.118
			shapes.rod(Vector3(x, y + 0.11, 0.05), 0.045, 0.17, Color("#C9762B") if (jar + shelf) % 3 != 0 else Color("#A85A22"))
			shapes.rod(Vector3(x, y + 0.21, 0.05), 0.047, 0.03, BRASS)
			shapes.box(Vector3(x, y + 0.11, 0.094), Vector3(0.05, 0.06, 0.01), PAPER)
	shapes.box(Vector3(0, 1.49, 0), Vector3(1.32, 0.05, 0.4), WOOD_DARK)


static func _globe(shapes: Shapes) -> void:
	shapes.rod(Vector3(0, 0.03, 0), 0.24, 0.06, WOOD_DARK)
	shapes.rod(Vector3(0, 0.3, 0), 0.03, 0.55, BRASS)
	shapes.rod(Vector3(0, 0.72, 0), 0.3, 0.02, BRASS)
	shapes.ball(Vector3(0, 0.72, 0), Vector3(0.5, 0.5, 0.5), MARS)
	for spot: Array in [[Vector3(0.10, 0.80, 0.19), 0.16], [Vector3(-0.13, 0.66, 0.18), 0.13], [Vector3(-0.02, 0.86, 0.14), 0.12]]:
		shapes.ball(spot[0], Vector3.ONE * float(spot[1]), MARS_DARK)
	shapes.ball(Vector3(0, 0.945, 0), Vector3(0.18, 0.06, 0.18), PAPER)
	# The two moons, on their wires.
	shapes.box(Vector3(0.25, 1.0, 0.0), Vector3(0.01, 0.2, 0.01), BRASS)
	shapes.ball(Vector3(0.25, 1.1, 0.0), Vector3(0.09, 0.07, 0.07), STONE)
	shapes.box(Vector3(-0.27, 0.95, 0.05), Vector3(0.01, 0.3, 0.01), BRASS)
	shapes.ball(Vector3(-0.27, 1.1, 0.05), Vector3(0.06, 0.05, 0.05), CREAM)


## A redknee from above: two body parts, eight legs with orange knees, two feelers.
static func _rug(shapes: Shapes) -> void:
	shapes.box(Vector3(0, 0.008, 0), Vector3(2.0, 0.016, 1.3), WOOD_DARK)
	shapes.box(Vector3(0, 0.012, 0), Vector3(1.88, 0.018, 1.18), CREAM)
	shapes.box(Vector3(0, 0.014, 0), Vector3(1.76, 0.02, 1.06), Color("#CDB896"))
	var dark := Color("#37251D")
	shapes.rod(Vector3(0, 0.018, -0.2), 0.17, 0.024, dark)
	shapes.rod(Vector3(0, 0.018, 0.1), 0.13, 0.026, Color("#5A3A28"))
	for side: float in [-1.0, 1.0]:
		for leg: int in 4:
			var lean: float = [-0.75, -0.25, 0.25, 0.75][leg]
			var out := Vector3(side, 0, -lean).normalized()
			var hip := Vector3(side * 0.1, 0.019, 0.1)
			var knee: Vector3 = hip + out * 0.3
			var down := Vector3(side, 0, -lean * 1.6 + signf(-lean) * 0.25).normalized()
			var foot: Vector3 = knee + down * 0.32
			_strip(shapes, hip, knee, 0.05, dark)
			_strip(shapes, knee, foot, 0.04, dark)
			shapes.rod(knee, 0.04, 0.026, ORANGE)
			shapes.rod(knee.lerp(foot, 0.5), 0.028, 0.026, ORANGE)
		_strip(shapes, Vector3(side * 0.05, 0.019, 0.2), Vector3(side * 0.09, 0.019, 0.38), 0.035, dark)


## A flat strip on the floor from one point to another.
static func _strip(shapes: Shapes, from: Vector3, to: Vector3, wide: float, color: Color) -> void:
	var along: Vector3 = to - from
	shapes.box((from + to) * 0.5, Vector3(along.length() + wide * 0.5, 0.022, wide), color, Basis(Vector3.UP, atan2(-along.z, along.x)))


static func _tree(shapes: Shapes) -> void:
	shapes.rod(Vector3(0, 0.22, 0), 0.32, 0.44, Color("#A8623F"))
	shapes.rod(Vector3(0, 0.43, 0), 0.36, 0.06, Color("#8C4A2D"))
	shapes.rod(Vector3(0, 0.45, 0), 0.31, 0.05, INK)
	shapes.rod(Vector3(0, 0.8, 0), 0.045, 0.75, WOOD_DARK)
	var crown: Array[Vector3] = [Vector3(0, 1.45, 0), Vector3(0.28, 1.3, 0.1), Vector3(-0.27, 1.32, 0.08), Vector3(0.05, 1.3, 0.28), Vector3(-0.05, 1.35, -0.26)]
	for i: int in crown.size():
		shapes.ball(crown[i], Vector3.ONE * (0.72 if i == 0 else 0.5), LEAF if i % 2 == 0 else Color("#5F8F4B"))
	for i: int in 14:
		var around: float = i * 2.4
		var up: float = 1.2 + fmod(i * 0.37, 1.0) * 0.45
		shapes.ball(Vector3(cos(around) * 0.42, up, sin(around) * 0.42), Vector3.ONE * 0.1, ORANGE)


static func _certificates(shapes: Shapes, earned: int) -> void:
	for i: int in FRAMES:
		var at := Vector3(-0.78 + (i % 4) * 0.52, 0.36 - (i / 4) * 0.36, 0.03)
		shapes.box(at, Vector3(0.46, 0.31, 0.04), BRASS if i % 5 == 0 else WOOD_DARK)
		shapes.box(at + Vector3(0, 0, 0.015), Vector3(0.39, 0.24, 0.02), PAPER if i < earned else Color("#7D6A55"))
		if i < earned:
			for line: int in 3:
				shapes.box(at + Vector3(-0.02, 0.06 - line * 0.045, 0.026), Vector3(0.26 - line * 0.05, 0.012, 0.004), INK)
			shapes.box(at + Vector3(0.13, -0.07, 0.026), Vector3(0.05, 0.05, 0.006), BRASS)


static func _clock(shapes: Shapes) -> void:
	shapes.box(Vector3(0, 0.15, 0), Vector3(0.52, 0.3, 0.42), WOOD_DARK)
	shapes.box(Vector3(0, 0.82, 0), Vector3(0.4, 1.1, 0.32), WOOD)
	shapes.box(Vector3(0, 0.82, 0.162), Vector3(0.24, 0.9, 0.01), INK)
	shapes.box(Vector3(0, 0.9, 0.17), Vector3(0.015, 0.6, 0.01), BRASS)
	shapes.rod(Vector3(0, 0.58, 0.172), 0.075, 0.015, BRASS, Basis(Vector3.RIGHT, PI / 2.0))
	shapes.box(Vector3(0, 1.62, 0), Vector3(0.52, 0.5, 0.42), WOOD_DARK)
	shapes.rod(Vector3(0, 1.62, 0.21), 0.21, 0.02, BRASS, Basis(Vector3.RIGHT, PI / 2.0))
	shapes.rod(Vector3(0, 1.62, 0.217), 0.19, 0.02, PAPER, Basis(Vector3.RIGHT, PI / 2.0))
	for hour: int in 12:
		var turn: float = hour * TAU / 12.0
		shapes.box(Vector3(sin(turn) * 0.165, 1.62 + cos(turn) * 0.165, 0.229), Vector3(0.012, 0.035 if hour % 3 == 0 else 0.02, 0.006), INK, Basis(Vector3.BACK, -turn))
	shapes.box(Vector3(0, 1.9, 0), Vector3(0.6, 0.06, 0.46), WOOD)
	shapes.box(Vector3(0, 1.96, 0), Vector3(0.3, 0.08, 0.3), WOOD_DARK)


static func _telescope(shapes: Shapes) -> void:
	for leg: int in 3:
		var around: float = leg * TAU / 3.0 + 0.5
		var foot := Vector3(cos(around) * 0.27, 0.0, sin(around) * 0.27)
		var top := Vector3(0, 1.0, 0)
		var along: Vector3 = top - foot
		shapes.rod((foot + top) * 0.5, 0.022, along.length(), WOOD_DARK, Basis(Quaternion(Vector3.UP, along.normalized())))
	shapes.ball(Vector3(0, 1.02, 0), Vector3.ONE * 0.12, INK)
	# It looks up over the back wall.
	var aim := Basis(Quaternion(Vector3.UP, Vector3(0.25, 0.9, -0.65).normalized()))
	var middle := Vector3(0, 1.12, 0)
	shapes.rod(middle, 0.065, 0.6, BRASS, aim)
	shapes.rod(middle + aim * Vector3(0, 0.36, 0), 0.085, 0.16, BRASS, aim)
	shapes.rod(middle + aim * Vector3(0, 0.442, 0), 0.07, 0.01, INK, aim)
	shapes.rod(middle - aim * Vector3(0, 0.36, 0), 0.04, 0.16, INK, aim)
	shapes.rod(middle + aim * Vector3(0, 0.12, 0), 0.072, 0.04, WOOD_DARK, aim)


static func _fireplace(root: Node3D, shapes: Shapes) -> void:
	for x: float in [-0.5, 0.5]:
		for course: int in 5:
			shapes.box(Vector3(x, 0.11 + course * 0.2, 0), Vector3(0.3, 0.185, 0.6), STONE if course % 2 == 0 else STONE_DARK)
	shapes.box(Vector3(0, 0.55, -0.25), Vector3(0.8, 1.1, 0.1), INK)
	shapes.box(Vector3(0, 0.02, 0.0), Vector3(1.3, 0.04, 0.62), STONE_DARK)
	shapes.box(Vector3(0, 1.02, 0), Vector3(1.3, 0.16, 0.6), STONE)
	shapes.box(Vector3(0, 1.15, 0.02), Vector3(1.36, 0.08, 0.66), WOOD_DARK)
	shapes.box(Vector3(0, 1.34, -0.2), Vector3(0.9, 0.32, 0.16), STONE)
	for log: int in 3:
		shapes.rod(Vector3(0, 0.1 + (0.09 if log == 2 else 0.0), [-0.06, 0.1, 0.02][log]), 0.05, 0.55, WOOD_DARK, Basis(Vector3.BACK, PI / 2.0 + [0.1, -0.08, 0.2][log]))
	for x: float in [-0.35, 0.4]:
		shapes.rod(Vector3(x, 1.24, 0.05), 0.04, 0.1, BRASS)
	# Lit from inside, in the color of every lamp in the house. It does not flicker.
	for flame: Array in [[-0.14, 0.26], [0.0, 0.38], [0.15, 0.22]]:
		glow(root, Vector3(flame[0], 0.14 + float(flame[1]) * 0.5, 0.02), Vector3(0.13, flame[1], 0.08), Color("#FFC777"))
	light(root, Vector3(0, 0.45, 0.45), 1.6, 3.0, Color("#FFB56B"))


static func _table(shapes: Shapes) -> void:
	for x: float in [-0.52, 0.52]:
		for z: float in [-0.52, 0.52]:
			shapes.box(Vector3(x, 0.37, z), Vector3(0.09, 0.74, 0.09), WOOD_DARK)
	shapes.box(Vector3(0, 0.78, 0), Vector3(1.3, 0.12, 1.3), WOOD)
	shapes.box(Vector3(0, 0.855, 0), Vector3(1.2, 0.05, 1.2), MARS)


static func _piano(shapes: Shapes) -> void:
	var black := Color("#241D1B")
	for foot: Vector3 in [Vector3(-0.5, 0.3, 0.3), Vector3(0.5, 0.3, 0.3), Vector3(-0.3, 0.3, -0.45)]:
		shapes.rod(foot, 0.04, 0.6, black)
	# The case, shorter on the treble side.
	shapes.box(Vector3(-0.28, 0.72, -0.1), Vector3(0.7, 0.24, 1.0), black)
	shapes.box(Vector3(0.32, 0.72, 0.08), Vector3(0.6, 0.24, 0.64), black)
	shapes.box(Vector3(-0.28, 0.845, -0.14), Vector3(0.58, 0.01, 0.8), BRASS)
	shapes.box(Vector3(0.3, 0.845, 0.04), Vector3(0.52, 0.01, 0.44), BRASS)
	# The lid stands open on its long side.
	var open := Basis(Vector3.BACK, 0.75)
	shapes.box(Vector3(-0.6, 0.85, -0.12) + open * Vector3(0.42, 0.0, 0), Vector3(0.84, 0.03, 0.92), black, open)
	shapes.rod(Vector3(0.12, 1.08, 0.1), 0.012, 0.46, BRASS)
	shapes.box(Vector3(0, 0.7, 0.45), Vector3(1.24, 0.1, 0.2), black)
	shapes.box(Vector3(0, 0.76, 0.46), Vector3(1.12, 0.03, 0.17), PAPER)
	for key: int in 24:
		if key % 7 not in [2, 6]:
			shapes.box(Vector3(-0.53 + key * 0.046, 0.78, 0.42), Vector3(0.022, 0.03, 0.1), INK)
	shapes.box(Vector3(0, 0.98, 0.3), Vector3(0.5, 0.24, 0.02), black, Basis(Vector3.RIGHT, -0.25))
	shapes.box(Vector3(0.0, 0.99, 0.315), Vector3(0.36, 0.2, 0.01), PAPER, Basis(Vector3.RIGHT, -0.25))


## A lit box in the lamp color.
static func glow(parent: Node3D, at: Vector3, size: Vector3, color: Color = LAMP) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.8
	mesh.material = material
	part.mesh = mesh
	part.position = at
	parent.add_child(part)


static func light(parent: Node3D, at: Vector3, energy: float, reach: float, color: Color = LAMP) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.light_color = color
	parent.add_child(lamp)


# --- The bought rooms ----------------------------------------------------------------

## The bare room, `cells` big: its floor's top at Y = 0, its back left corner at the origin, its
## open front toward +Z. The floor shows the grid that pieces stand on.
static func room(room_id: String, cells: Vector2i, cell_m: float, tall: float) -> Node3D:
	if OLD_FLOORS.has(room_id):
		return _old_floor(room_id, cells, cell_m, tall)
	var root := Node3D.new()
	root.name = "Room_" + room_id
	var shapes := Shapes.new()
	var w: float = cells.x * cell_m
	var d: float = cells.y * cell_m
	var tones: Array = {
		"sun_room": [Color("#D9C3A0"), Color("#CDB38C")], "cellar": [Color("#6F6A66"), Color("#625D5B")],
		"long_room": [Color("#8F6240"), Color("#845837")],
	}.get(room_id, [WOOD, WOOD_DARK])
	shapes.box(Vector3(w * 0.5, -0.1, d * 0.5), Vector3(w + 0.24, 0.16, d + 0.24), STONE_DARK if room_id == "cellar" else WOOD_DARK)
	for x: int in cells.x:
		for y: int in cells.y:
			shapes.box(Vector3((x + 0.5) * cell_m, -0.01, (y + 0.5) * cell_m), Vector3(cell_m - 0.02, 0.02, cell_m - 0.02), tones[(x + y) % 2])
	match room_id:
		"sun_room":
			_sun_room(root, shapes, w, d, tall)
		"cellar":
			_cellar(root, shapes, w, d, tall)
		"long_room":
			_long_room(root, shapes, w, d, tall)
	shapes.draw(root)
	# From where you look, so what stands there has a lit front.
	light(root, Vector3(w * 0.5, tall * 0.7, d + 2.5), 0.7, w + 4.0, Color("#FFEEDD"))
	return root


## Glass above a low sill, with the desert behind it.
static func _sun_room(root: Node3D, shapes: Shapes, w: float, d: float, tall: float) -> void:
	var white := Color("#F1EBDF")
	glow(root, Vector3(w * 0.5, tall * 0.47, -0.3), Vector3(w, tall * 0.9, 0.02), Color("#D9A87C"))
	shapes.ball(Vector3(w * 0.3, 0.3, -0.27), Vector3(w * 0.56, 1.5, 0.02), Color("#BD7A52"))
	shapes.ball(Vector3(w * 0.69, 0.3, -0.26), Vector3(w * 0.6, 1.1, 0.02), Color("#A8623F"))
	glow(root, Vector3(w * 0.7, tall * 0.76, -0.27), Vector3(0.2, 0.2, 0.02), PAPER)
	shapes.box(Vector3(w * 0.5, 0.22, -0.08), Vector3(w + 0.24, 0.44, 0.16), white)
	shapes.box(Vector3(w * 0.5, tall, -0.08), Vector3(w + 0.24, 0.12, 0.16), white)
	shapes.box(Vector3(w * 0.5, tall * 0.62, -0.08), Vector3(w, 0.05, 0.08), white)
	var panes: int = 5
	for post: int in panes + 1:
		shapes.box(Vector3(w * post / panes, tall * 0.5, -0.08), Vector3(0.08, tall, 0.12), white)
	for x: float in [-0.08, w + 0.08]:
		shapes.box(Vector3(x, 0.22, d * 0.5), Vector3(0.12, 0.44, d), white)
		for post: int in 3:
			shapes.box(Vector3(x, tall * 0.5, d * (post + 1) / 3.0 - 0.05), Vector3(0.08, tall, 0.08), white)
		shapes.box(Vector3(x, tall, d * 0.5), Vector3(0.08, 0.08, d), white)
	light(root, Vector3(w * 0.5, tall + 0.6, d * 0.6), 1.7, 9.0, Color("#FFF1D8"))


## Courses of stone, two heavy posts, and a lamp between them.
static func _cellar(root: Node3D, shapes: Shapes, w: float, d: float, tall: float) -> void:
	var course_m: float = tall / 7.0
	for course: int in 7:
		var x: float = -0.12 if course % 2 == 0 else -0.52
		var stone: int = 0
		while x < w + 0.12:
			var from: float = maxf(x, -0.12)
			var to: float = minf(x + 0.8, w + 0.12)
			var tone: float = 0.92 + 0.05 * float((stone * 7 + course * 5) % 4)
			shapes.box(Vector3((from + to) * 0.5, (course + 0.5) * course_m, -0.1), Vector3(to - from - 0.02, course_m - 0.02, 0.2), Color(STONE.r * tone, STONE.g * tone, STONE.b * tone))
			x += 0.8
			stone += 1
	shapes.box(Vector3(w * 0.5, tall * 0.5, -0.16), Vector3(w + 0.2, tall, 0.14), STONE_DARK)
	for x: float in [-0.12, w + 0.12]:
		shapes.box(Vector3(x, tall * 0.5, d * 0.5), Vector3(0.2, tall, d), STONE_DARK)
	shapes.box(Vector3(w * 0.5, tall - 0.1, 0.05), Vector3(w + 0.2, 0.2, 0.16), WOOD_DARK)
	for lamp: int in 3:
		var x: float = w * (lamp + 0.5) / 3.0
		shapes.box(Vector3(x, tall - 0.32, 0.08), Vector3(0.04, 0.2, 0.04), INK)
		glow(root, Vector3(x, tall - 0.48, 0.1), Vector3(0.14, 0.18, 0.14))
		light(root, Vector3(x, tall - 0.5, 0.75), 1.1, 5.0, Color("#FFCF94"))


## Wood panels below, a plain wall above for whatever hangs there, and a row of picture lights.
static func _long_room(root: Node3D, shapes: Shapes, w: float, d: float, tall: float) -> void:
	shapes.box(Vector3(w * 0.5, tall * 0.5, -0.09), Vector3(w + 0.24, tall, 0.14), Color("#DDCCAB"))
	shapes.box(Vector3(w * 0.5, 0.36, -0.01), Vector3(w, 0.72, 0.04), WOOD)
	shapes.box(Vector3(w * 0.5, 0.74, 0.0), Vector3(w, 0.06, 0.08), WOOD_DARK)
	shapes.box(Vector3(w * 0.5, 0.06, 0.0), Vector3(w, 0.12, 0.06), WOOD_DARK)
	shapes.box(Vector3(w * 0.5, tall - 0.06, 0.0), Vector3(w + 0.24, 0.12, 0.1), WOOD_DARK)
	var panels: int = 14
	for i: int in panels + 1:
		shapes.box(Vector3(w * i / panels, 0.42, 0.012), Vector3(0.05, 0.58, 0.03), WOOD_DARK)
	for x: float in [-0.08, w + 0.08]:
		shapes.box(Vector3(x, tall * 0.5, d * 0.5), Vector3(0.14, tall, d), WOOD_DARK)
	var lamps: int = 5
	for i: int in lamps:
		var x: float = w * (i + 0.5) / lamps
		shapes.box(Vector3(x, tall - 0.2, 0.1), Vector3(0.7, 0.05, 0.1), BRASS)
		glow(root, Vector3(x, tall - 0.24, 0.1), Vector3(0.64, 0.03, 0.07))
		light(root, Vector3(x, tall - 0.3, 1.1), 0.9, 4.0)


# --- The three old floors -------------------------------------------------------------

## The bare floor and its back wall, like room(). "Close" holds what shows only while
## you look into the house: its side walls, which would hide it from the dome, and a light.
static func _old_floor(floor_id: String, cells: Vector2i, cell_m: float, tall: float) -> Node3D:
	var root := Node3D.new()
	var shapes := Shapes.new()
	var w: float = cells.x * cell_m
	var d: float = cells.y * cell_m
	var tones: Array = { "ground": [Color("#8E6340"), Color("#825937")], "loft": [Color("#A5845D"), Color("#997852")],
		"storey": [Color("#6F5F66"), Color("#65565D")] }[floor_id]
	shapes.box(Vector3(w * 0.5, -0.07, d * 0.5), Vector3(w, 0.1, d), WOOD_DARK)
	for x: int in cells.x:
		for y: int in cells.y:
			shapes.box(Vector3((x + 0.5) * cell_m, -0.01, (y + 0.5) * cell_m), Vector3(cell_m - 0.02, 0.02, cell_m - 0.02), tones[(x + y) % 2])
	var wall: Color = { "ground": Color("#D8C4A0"), "loft": WOOD_PALE, "storey": Color("#A9A3B4") }[floor_id]
	shapes.box(Vector3(w * 0.5, tall * 0.5 - 0.06, -0.07), Vector3(w, tall - 0.12, 0.1), wall)
	match floor_id:
		"ground":  # Low panels under plaster.
			shapes.box(Vector3(w * 0.5, 0.28, -0.01), Vector3(w, 0.56, 0.04), WOOD)
			shapes.box(Vector3(w * 0.5, 0.58, 0.0), Vector3(w, 0.05, 0.07), WOOD_DARK)
			for post: int in cells.x + 1:
				shapes.box(Vector3(clampf(post * cell_m, 0.025, w - 0.025), 0.28, 0.012), Vector3(0.05, 0.54, 0.03), WOOD_DARK)
		"loft":  # Boards, and the roof's beams.
			for board: int in cells.x * 2 + 1:
				shapes.box(Vector3(clampf(board * cell_m * 0.5, 0.01, w - 0.01), tall * 0.5, -0.018), Vector3(0.02, tall - 0.16, 0.01), WOOD)
			for beam: int in 3:
				shapes.box(Vector3(w * (beam + 0.5) / 3.0, tall - 0.2, 0.0), Vector3(0.12, 0.24, 0.08), WOOD_DARK)
		"storey":  # Paint, with a pale rail.
			shapes.box(Vector3(w * 0.5, 0.42, -0.012), Vector3(w, 0.84, 0.02), Color("#7F7890"))
			shapes.box(Vector3(w * 0.5, 0.85, 0.0), Vector3(w, 0.05, 0.05), CREAM)
	shapes.box(Vector3(w * 0.5, 0.05, 0.0), Vector3(w, 0.1, 0.06), WOOD_DARK)
	shapes.box(Vector3(w * 0.5, tall - 0.14, 0.0), Vector3(w, 0.09, 0.08), WOOD_DARK)
	shapes.draw(root)
	var close := Node3D.new()
	close.name = "Close"
	var sides := Shapes.new()
	for x: float in [-0.06, w + 0.06]:
		sides.box(Vector3(x, tall * 0.5 - 0.06, d * 0.5 - 0.06), Vector3(0.12, tall - 0.12, d + 0.12), WOOD_DARK)
	sides.draw(close)
	light(close, Vector3(w * 0.5, tall * 0.7, d + 2.5), 0.7, w + 4.0, Color("#FFEEDD"))
	root.add_child(close)
	return root
