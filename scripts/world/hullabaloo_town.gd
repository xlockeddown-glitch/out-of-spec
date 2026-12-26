class_name HullabalooTown
extends Node3D
## Ta-Dah and the rim round it, as the walker sees it (HullabalooHub). Built from the models
## in MODELS, in flat paint for the ink to draw round: nothing see-through, no water and no dust where people walk.
## This node is turned to face the camera, so inside it x is right, -z is away and +z is near.
## Every shape and colour is a [PLACEHOLDER].

const TURN_DEG: float = 45.0
## The rim wall, and how far out one may walk. The ground is a disc that ends behind the far rim, so the
## sky shows there.
const WALL_M: float = 18.0
const WALL_HIGH_M: float = 1.15
const WALK_M: float = 31.0
const GROUND_M: float = 60.0
const GROUND_AT := Vector2(0.0, 28.0)
const ROAD_M := Vector2(7.8, 10.2)
## The ways through the wall, in degrees from the right, and half of how wide they are.
const GATES: Array[float] = [0.0, 115.0]
const GATE_HALF_DEG: float = 7.5
## The lamps along the road, in degrees from the right.
const LAMPS: Array[float] = [18.0, 58.0, 98.0, 145.0, 190.0, 222.0, 262.0, 302.0, 340.0]
const LAMP_M: float = 11.0

const GROUND := Color("#D98F80")
const GROUND_HIGH := Color("#E6AC94")
const PATH := Color("#F6DDB8")
const TEAL := Color("#22A79C")
const MAGENTA := Color("#E0307C")
const MUSTARD := Color("#F5B921")
const CREAM := Color("#FFE9C4")
const PLUM := Color("#8E4A8C")
const SAGE := Color("#8FB798")
const ORANGE := Color("#E8743B")
const RUST := Color("#B9502F")
const WOOD := Color("#A86A3E")
const INK := Color("#1A1226")
const GLOW := Color("#7FF0E0")
## The floor under the ground model: deeper than GROUND, so the paving and the paint stand out.
const FLOOR_ROSE := Color("#CB8272")

## The models, by name: the parts each must have. If one is missing or not whole, its piece of
## the town is built from simple shapes instead, so nothing leaves a hole.
static var model_path: String = "res://assets/voxels_cute/tadah_%s.glb"
const MODELS: Dictionary[String, Array] = {
	"homes": ["teal_tall", "mustard_tall", "magenta_dome", "teal_dome", "plum_twin"],
	"gantry": ["tower", "horn"],
	"stall": ["stall"],
	"signs": ["board_star", "board_rings", "board_waves", "board_town", "small_arch", "small_square", "small_plum"],
	"yard": ["parasol_magenta", "parasol_mustard", "crate_barrel", "crate_fruit", "crate_stack"],
	"heap": ["heap"],
	"wall": ["wall_window", "wall_patch", "wall_poster", "wall_post", "wall_rib", "lamp"],
	"ground": ["road", "way", "plaza", "steps", "craterlet", "pebbles", "tuft"],
	"rocks": ["crag_mesa", "crag_spire", "crag_twin", "far_mesa", "far_spire", "stone"],
	"house": ["house"],
}
## Which house stands where, in the order they are built.
const HOMES: Array[Array] = [
	[Vector2(-2.6, 13.6), TEAL, "teal_tall", -8.0], [Vector2(-10.0, 9.8), MAGENTA, "magenta_dome", 10.0], [Vector2(-14.0, 4.4), PLUM, "plum_twin", 14.0],
	[Vector2(10.4, 9.6), MAGENTA, "mustard_tall", -12.0], [Vector2(0.6, -14.6), TEAL, "teal_dome", 6.0],
]
## The ribs of the dome that is not there yet, in degrees from the right: only where they hide nobody.
const RIBS: Array[float] = [22.0, 48.0, 76.0, 100.0, 134.0, 160.0]
## Small signs on top of the back wall: degrees from the right, and the board each is painted on.
const WALL_SIGNS: Array[Array] = [[62.0, "small_square"], [88.0, "small_plum"], [171.0, "small_arch"]]
## The lamps a flag line runs to from the top of the tower. None hangs in front of the field house or of Pru,
## and none over the road that BIG LOUD walks.
const TOWER_LINES: Array[float] = [190.0, 222.0, 302.0, 340.0]
## The ribs with a flag line between them: from and to. One between the others would hang before a sign, or over
## the road BIG LOUD walks.
const RIB_LINES: Array[Array] = [[22.0, 48.0], [76.0, 100.0]]
## Where the stepping stones lead, from the edge of the road.
const STEPS_TO: Array[Vector2] = [Vector2(-2.6, 11.4), Vector2(-9.2, 8.0), Vector2(-12.2, 3.6), Vector2(9.6, 7.4), Vector2(0.5, -12.4), Vector2(4.4, 9.8), Vector2(-12.4, -3.4),
	Vector2(7.4, -8.8), Vector2(4.2, -11.4), Vector2(-3.2, -11.0)]

## How far the modelled pebbles and tufts reach from their middle.
const PEBBLES_M: float = 0.5
const TUFT_M: float = 0.4
## How far each place reaches; the others get 2 m.
const PLACE_M: Dictionary[String, float] = {"Bench": 2.9, "Junk": 3.5, "FieldHouse": 3.7, "Goat": 2.9}
## The shuttle's console and the notice board, where the hub sets them.
const CONSOLE_AT := Vector2(20.4, -3.4)
const NOTICES_AT := Vector2(13.6, 4.6)

var window := FieldHouse.new()
## What stands in many places: the name of its node, and where.
var crowds: Dictionary[String, Array] = {}

static var _paints: Dictionary[Color, StandardMaterial3D] = {}


static func build(parent: Node3D) -> HullabalooTown:
	var town := HullabalooTown.new()
	town.name = "Town"
	town.rotation_degrees.y = TURN_DEG
	parent.add_child(town)
	town._ground()
	town._wall()
	town._gantry(Vector2(0.0, 0.0))
	town._field_house(HullabalooHub.PLACES["FieldHouse"])
	for home: Array in HOMES:
		town._home(home[0], home[1], home[2], home[3])
	town._yard()
	town._bench(HullabalooHub.PLACES["Bench"])
	town._pen(HullabalooHub.PLACES["Goat"])
	town._junk(HullabalooHub.PLACES["Junk"])
	town._billboards()
	town._lamps()
	town._lamp_box()
	town._chimes()
	town._outside()
	Footnotes.build(town)
	HullabalooLand.build(town)
	town.window.furnish(town)
	return town


## Where (right, away) is, in the hub's own directions.
static func spot(at: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(at.x, up, -at.y).rotated(Vector3.UP, deg_to_rad(TURN_DEG))


## Project only outside the union, so either side of the opening stays level.
static func hold(flat: Vector2) -> Vector2:
	var middle := Footnotes.center_xz()
	var from_town := flat.length() - WALK_M
	var from_field := flat.distance_to(middle) - Footnotes.RADIUS_M
	if minf(from_town, from_field) <= 0.0:
		return flat
	if from_town <= from_field:
		return flat.limit_length(WALK_M)
	return middle + (flat - middle).limit_length(Footnotes.RADIUS_M)


static func paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 1.0
		material.metallic_specular = 0.0
		_paints[color] = material
	return _paints[color]


## The parts of one model, or nothing when it is not all there.
static func model(title: String) -> Dictionary:
	var needed: Array[String] = []
	needed.assign(MODELS[title])
	return TadahArt.parts(model_path % title, needed)


## One mesh drawn in many places at once.
func _many(found: Dictionary, part_name: String, places: Array[Transform3D]) -> void:
	if places.is_empty():
		return
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = found[part_name]["mesh"]
	crowd.instance_count = places.size()
	for i: int in places.size():
		crowd.set_instance_transform(i, places[i])
	var drawn := MultiMeshInstance3D.new()
	drawn.name = part_name.to_pascal_case()
	drawn.multimesh = crowd
	crowds[String(drawn.name)] = places
	add_child(drawn)


## Where a thing at `at` stands, turned and as large as asked.
static func _stand(at: Vector2, turn_deg: float = 0.0, size := Vector3.ONE, up: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn_deg)).scaled_local(size), Vector3(at.x, up, -at.y))


# --- Shapes ---------------------------------------------------------------------

func _add(mesh: Mesh, at: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint(color)
	part.position = at
	parent.add_child(part)
	return part


func _box(at: Vector3, size: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, at, color, parent)


func _can(at: Vector3, low_m: float, top_m: float, high: float, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = low_m
	mesh.top_radius = top_m
	mesh.height = high
	mesh.radial_segments = 96 if low_m > 20.0 else 28
	mesh.rings = 1
	return _add(mesh, at, color, parent)


func _ball(at: Vector3, size: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 24
	mesh.rings = 12
	var part: MeshInstance3D = _add(mesh, at, color, parent)
	part.scale = size
	return part


## A flat shape facing the camera's side: a fan round its middle.
func _flat(points: PackedVector2Array, at: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	fan.set_normal(Vector3.BACK)
	for i: int in points.size():
		for point: Vector2 in [Vector2.ZERO, points[(i + 1) % points.size()], points[i]]:
			fan.add_vertex(Vector3(point.x, point.y, 0.0))
	return _add(fan.commit(), at, color, parent)


static func _star(points: int, out_m: float, in_m: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in points * 2:
		out.append(Vector2.from_angle(PI * i / points + PI * 0.5) * (in_m if i % 2 else out_m))
	return out


static func _oval(size: Vector2, from: float = 0.0, to: float = TAU) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 33:
		out.append(Vector2.from_angle(lerpf(from, to, i / 32.0)) * size)
	return out


## A band lying on the ground, from `from_m` to `to_m` out.
func _band(from_m: float, to_m: float, up: float, color: Color) -> void:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	strip.set_normal(Vector3.UP)
	for i: int in 72:
		var a := Vector2.from_angle(TAU * i / 72.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 72.0)
		for point: Vector2 in [a * from_m, a * to_m, b * to_m, a * from_m, b * to_m, b * from_m]:
			strip.add_vertex(Vector3(point.x, 0.0, point.y))
	_add(strip.commit(), Vector3(0.0, up, 0.0), color).name = "Road"


## What stops a walker: a drum, or a box when `size` has an x of its own.
func _stop(at: Vector2, radius: float, high: float) -> void:
	var drum := CylinderShape3D.new()
	drum.radius = radius
	drum.height = high
	_body(drum, Vector3(at.x, high * 0.5, -at.y))


func _body(shape: Shape3D, at: Vector3, turn: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	body.rotation.y = turn
	var hull := CollisionShape3D.new()
	hull.shape = shape
	body.add_child(hull)
	add_child(body)


func _group(title: String, at: Vector2, turn_deg: float = 0.0) -> Node3D:
	var node := Node3D.new()
	node.name = title
	node.position = Vector3(at.x, 0.0, -at.y)
	node.rotation_degrees.y = turn_deg
	add_child(node, true)
	return node


## Words painted on something that faces the camera's side.
func _words(text: String, at: Vector3, font_px: int, color: Color, parent: Node3D, wide_m: float = 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_px
	label.pixel_size = 0.01
	label.modulate = color
	label.outline_size = 0
	label.position = at
	label.line_spacing = -6.0
	if wide_m > 0.0:
		label.width = wide_m / label.pixel_size
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


## Craters: where, and how wide.
const PITS: Array[Vector3] = [Vector3(22.5, 13.0, 2.2), Vector3(-23.5, 9.0, 2.8), Vector3(-19.5, -13.5, 2.0), Vector3(4.5, -25.0, 2.6),
	Vector3(17.5, -19.0, 1.6), Vector3(6.0, 25.0, 1.7), Vector3(-34.0, -9.0, 4.0), Vector3(-12.0, -36.0, 4.5),
	Vector3(43.0, 6.0, 4.0), Vector3(-42.0, 8.0, 3.4), Vector3(3.8, -5.0, 0.8), Vector3(-4.6, 4.2, 0.6), Vector3(4.8, -14.2, 1.1)]


# --- The place --------------------------------------------------------------------

func _ground() -> void:
	var disc: MeshInstance3D = _can(Vector3(GROUND_AT.x, -0.5, GROUND_AT.y), GROUND_M, GROUND_M, 1.0, GROUND)
	disc.name = "Ground"
	var slab := BoxShape3D.new()
	slab.size = Vector3(130.0, 1.0, 130.0)
	_body(slab, Vector3(0.0, -0.5, 0.0))
	var paving: Dictionary = model("ground")
	if not paving.is_empty():
		_can(Vector3(0.0, -0.002, 0.0), WALL_M, WALL_M, 0.02, FLOOR_ROSE).name = "TownFloor"
		_paving(paving)
		return
	_can(Vector3(0.0, 0.01, 0.0), WALL_M, WALL_M, 0.02, GROUND_HIGH).name = "TownFloor"
	_band(ROAD_M.x, ROAD_M.y, 0.05, PATH)
	# The ways out: from the road through each gate, and on to the pad.
	for i: int in GATES.size():
		var out: float = 24.0 if i == 0 else 23.0
		var way := Vector2.from_angle(deg_to_rad(GATES[i]))
		var middle: Vector2 = way * (ROAD_M.y - 0.5 + out) * 0.5
		var strip: MeshInstance3D = _box(Vector3(middle.x, 0.03, -middle.y), Vector3(out - ROAD_M.y + 0.5, 0.04, 2.4), PATH)
		strip.rotation.y = deg_to_rad(GATES[i])
	# Craters: a low lip and a darker floor.
	for pit: Vector3 in PITS:
		var lip := TorusMesh.new()
		lip.inner_radius = pit.z * 0.86
		lip.outer_radius = pit.z * 1.12
		lip.rings = 36
		_add(lip, Vector3(pit.x, 0.02, -pit.y), GROUND_HIGH).scale.y = 0.6
		_can(Vector3(pit.x, 0.02, -pit.y), pit.z * 0.9, pit.z * 0.9, 0.05, GROUND.darkened(0.16))


## The modelled floor: slabs with raised edges, stepping stones, small craters, pebbles and tufts. Nothing
## that lies where people walk is higher than 5 cm. The loose pieces keep off what stands in the way: one that
## would lie there is left out, and the rest stay where they are.
func _paving(found: Dictionary) -> void:
	var kept: Array[Vector3] = _keep_off()
	TadahArt.hang(found, "road", self)
	TadahArt.hang(found, "plaza", self)
	var ways: Array[Transform3D] = []
	for gate: float in GATES:
		ways.append(_stand(Vector2.ZERO, gate))
	_many(found, "way", ways)
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var steps: Array[Transform3D] = []
	for goal: Vector2 in STEPS_TO:
		var from: Vector2 = goal.normalized() * (ROAD_M.y + 0.55)
		var count: int = maxi(1, roundi(from.distance_to(goal) / 0.95) + 1)
		for i: int in count:
			steps.append(_stand(from.lerp(goal, i / maxf(1.0, count - 1.0)), rng.randf_range(0.0, 360.0), Vector3(rng.randf_range(0.85, 1.1), 1.0, 1.0)))
	_many(found, "steps", steps)
	var pits: Array[Transform3D] = []
	for pit: Vector3 in PITS:
		var inside: bool = Vector2(pit.x, pit.y).length() < WALL_M
		if _is_clear(Vector2(pit.x, pit.y), pit.z * 1.1, kept):
			pits.append(_stand(Vector2(pit.x, pit.y), pit.x * 40.0, Vector3(pit.z * 1.1, 1.0 if inside else pit.z * 1.6, pit.z * 1.1)))
	for i: int in 26:  # small ones, by themselves and in twos
		var at: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(19.6, 33.0)
		if _is_free(at):
			var wide: float = rng.randf_range(0.35, 0.9)
			if _is_clear(at, wide, kept):
				pits.append(_stand(at, i * 50.0, Vector3(wide, 1.0, wide)))
	_many(found, "craterlet", pits)
	kept.append(Vector3(Footnotes.LANDING.x, Footnotes.LANDING.y, 2.0))
	var pebbles: Array[Transform3D] = []
	var tufts: Array[Transform3D] = []
	for i: int in 64:
		var turn: float = rng.randf_range(0.0, TAU)
		var near: float = rng.randf_range(5.0, 7.3) if i % 4 == 0 else rng.randf_range(10.8, 16.4)
		var at: Vector2 = Vector2.from_angle(turn) * (near if i % 3 else rng.randf_range(19.5, 30.0))
		var size: float = rng.randf_range(0.7, 1.0)
		if _is_clear(at, size * PEBBLES_M, kept):
			pebbles.append(_stand(at, rad_to_deg(turn) * 3.0, Vector3.ONE * size))
	for i: int in 58:
		# At the foot of the wall, or out on the rim.
		var at: Vector2 = Vector2.from_angle(TAU * i / 58.0) * (rng.randf_range(16.7, 17.2) if i % 2 else rng.randf_range(19.4, 30.0))
		if _is_free(at):
			var tuft: float = rng.randf_range(0.0, 360.0)
			var size: float = rng.randf_range(0.7, 1.25)
			if _is_clear(at, size * TUFT_M, kept):
				tufts.append(_stand(at, tuft, Vector3.ONE * size))
	_many(found, "pebbles", pebbles)
	_many(found, "tuft", tufts)


func _wall() -> void:
	var found: Dictionary = model("wall")
	var kinds: Array[String] = ["wall_window", "wall_patch", "wall_poster"]
	var places: Dictionary[String, Array] = {}
	var step: float = 360.0 / 60.0
	for i: int in 60:
		var deg: float = step * i
		if GATES.any(func(gate: float) -> bool: return absf(angle_difference(deg_to_rad(deg), deg_to_rad(gate))) < deg_to_rad(GATE_HALF_DEG)):
			continue
		var out := Vector2.from_angle(deg_to_rad(deg))
		var at := Vector3(out.x, 0.0, -out.y) * WALL_M
		if found.is_empty():
			var block: MeshInstance3D = _box(at + Vector3.UP * WALL_HIGH_M * 0.5, Vector3(0.7, WALL_HIGH_M, 1.92), CREAM if i % 2 else SAGE)
			block.rotation.y = deg_to_rad(deg)
			var cap: MeshInstance3D = _box(at + Vector3.UP * (WALL_HIGH_M + 0.08), Vector3(0.95, 0.16, 1.96), TEAL)
			cap.rotation.y = deg_to_rad(deg)
		else:
			places.get_or_add(kinds[i % 3], []).append(_stand(out * WALL_M, deg))
			if i % 5 == 0:
				places.get_or_add("wall_post", []).append(_stand(out * WALL_M, deg))
		var hull := BoxShape3D.new()
		hull.size = Vector3(0.8, 3.0, 1.95)
		_body(hull, at + Vector3.UP * 1.5, deg_to_rad(deg))
		if i % 5 == 0 and found.is_empty():
			var foot: MeshInstance3D = _box(at + Vector3.UP * 0.7, Vector3(1.5, 1.4, 0.8), MUSTARD)
			foot.rotation.y = deg_to_rad(deg)
	# The dome is finished in the brochure. Here it has ribs, and only where they hide nobody.
	for deg: float in RIBS:
		if not found.is_empty():
			places.get_or_add("wall_rib", []).append(_stand(Vector2.ZERO, deg))
			continue
		var out := Vector2.from_angle(deg_to_rad(deg))
		var last := Vector3(out.x * WALL_M, 1.0, -out.y * WALL_M)
		for i: int in range(1, 6):
			var up: float = deg_to_rad(5.0 + i * 5.5)
			var next := Vector3(out.x * cos(up), 0.0, -out.y * cos(up)) * WALL_M + Vector3.UP * (1.0 + sin(up) * 9.6)
			var bar: MeshInstance3D = _box((last + next) * 0.5, Vector3(0.42, 0.5, last.distance_to(next) + 0.12), TEAL if i == 3 else CREAM)
			bar.basis = Basis.looking_at(next - last, Vector3.UP)
			last = next
		_ball(last, Vector3.ONE * 0.8, ORANGE)
	for part_name: String in places:
		var where: Array[Transform3D] = []
		where.assign(places[part_name])
		_many(found, part_name, where)


## A tower for something loud. So far it has a horn.
func _gantry(at: Vector2) -> void:
	var tower: Node3D = _group("Gantry", at)
	_stop(at, 1.7, 4.0)
	var horn := Node3D.new()
	horn.name = "Horn"
	horn.position = Vector3(-0.5, 6.0, 0.0)
	horn.rotation_degrees = Vector3(0.0, -28.0, -76.0)  # its own up line points to the front right
	tower.add_child(horn)
	var found: Dictionary = model("gantry")
	if not found.is_empty():
		TadahArt.hang(found, "tower", tower)
		TadahArt.hang(found, "horn", horn)
		return
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var leg: MeshInstance3D = _box(Vector3(x * 0.95, 2.4, z * 0.95), Vector3(0.28, 4.9, 0.28), CREAM, tower)
			leg.rotation = Vector3(-z * 0.08, 0.0, x * 0.08)
	for up: float in [1.5, 3.2]:
		var wide: float = 2.3 - up * 0.17
		_box(Vector3(0.0, up, wide * 0.5), Vector3(wide, 0.2, 0.2), MAGENTA, tower)
		_box(Vector3(wide * 0.5, up, 0.0), Vector3(0.2, 0.2, wide), MAGENTA, tower)
		_box(Vector3(0.0, up, -wide * 0.5), Vector3(wide, 0.2, 0.2), MAGENTA, tower)
		_box(Vector3(-wide * 0.5, up, 0.0), Vector3(0.2, 0.2, wide), MAGENTA, tower)
	_box(Vector3(0.0, 4.95, 0.0), Vector3(2.5, 0.26, 2.5), TEAL, tower)
	_can(Vector3(0.0, -0.2, 0.0), 0.3, 0.46, 1.5, MUSTARD, horn)
	_can(Vector3(0.0, 1.0, 0.0), 0.46, 1.0, 0.95, MUSTARD, horn)
	_can(Vector3(0.0, 1.75, 0.0), 1.0, 1.7, 0.6, MUSTARD, horn)
	_can(Vector3(0.0, 2.1, 0.0), 1.82, 1.82, 0.14, ORANGE, horn)
	_can(Vector3(0.0, 2.16, 0.0), 1.45, 1.45, 0.1, PLUM, horn)
	_ball(Vector3(0.0, -1.1, 0.0), Vector3.ONE * 0.8, RUST, horn)
	_box(Vector3(-0.4, 5.4, 0.0), Vector3(0.4, 0.9, 0.4), PLUM, tower)


func _field_house(at: Vector2) -> void:
	var house: Node3D = _group("FieldHouse", at)
	_can(Vector3(0.0, 1.2, 0.0), 3.1, 3.0, 2.4, CREAM, house)
	_can(Vector3(0.0, 0.25, 0.0), 3.3, 3.3, 0.5, SAGE, house)
	_can(Vector3(0.0, 2.45, 0.0), 3.35, 3.35, 0.3, TEAL, house)
	_ball(Vector3(0.0, 2.55, 0.0), Vector3(6.0, 3.2, 6.0), CREAM, house)
	_can(Vector3(0.0, 4.3, 0.0), 0.7, 0.45, 0.7, MAGENTA, house)
	_ball(Vector3(0.0, 4.95, 0.0), Vector3.ONE * 0.8, MUSTARD, house)
	for deg: float in [-62.0, 58.0]:
		var out := Vector2.from_angle(deg_to_rad(deg - 90.0)) * 3.02
		var port: MeshInstance3D = _can(Vector3(out.x, 1.5, -out.y), 0.55, 0.55, 0.2, PLUM, house)
		port.rotation_degrees = Vector3(90.0, deg, 0.0)
		port.rotation_order = EULER_ORDER_YXZ
	window.build(self, house)
	var ramp: MeshInstance3D = _box(Vector3(0.0, 0.1, 3.9), Vector3(2.0, 0.16, 1.5), MUSTARD, house)
	ramp.rotation_degrees.x = 7.0
	var found: Dictionary = model("house")
	if not found.is_empty():
		TadahArt.hang(found, "house", house)  # it goes round what is there
	_stop(at, 3.35, 4.0)


func _home(at: Vector2, awning: Color, shape: String, turn_deg: float) -> void:
	var home: Node3D = _group("Home", at)
	_stop(at, 1.75, 3.0)
	var found: Dictionary = model("homes")
	if not found.is_empty():
		TadahArt.hang(found, shape, home).rotation_degrees.y = turn_deg
		return
	_can(Vector3(0.0, 0.5, 0.0), 1.65, 1.65, 1.0, CREAM, home)
	_ball(Vector3(0.0, 1.0, 0.0), Vector3(3.3, 2.7, 3.3), CREAM, home)
	_ball(Vector3(0.0, 1.95, 0.0), Vector3(2.2, 1.1, 2.2), SAGE, home)
	_box(Vector3(0.0, 0.75, 1.55), Vector3(1.0, 1.5, 0.4), TEAL, home)
	_ball(Vector3(0.3, 0.75, 1.78), Vector3.ONE * 0.14, MUSTARD, home)
	_awning(home, Vector3(0.0, 1.75, 1.85), 1.6, 0.8, awning)


## Stripes on a slant.
func _awning(parent: Node3D, at: Vector3, wide: float, deep: float, color: Color) -> void:
	var cloth := Node3D.new()
	cloth.position = at
	cloth.rotation_degrees.x = 24.0
	parent.add_child(cloth)
	var stripes: int = roundi(wide / 0.32)
	for i: int in stripes:
		_box(Vector3((i + 0.5) * wide / stripes - wide * 0.5, 0.0, 0.0), Vector3(wide / stripes, 0.12, deep), CREAM if i % 2 else color, cloth)


## The fruit stall that will be the Prove-It Bench.
func _bench(at: Vector2) -> void:
	var stall: Node3D = _group("Stall", at)
	var hull := BoxShape3D.new()
	hull.size = Vector3(3.4, 2.4, 1.4)
	_body(hull, Vector3(at.x, 1.2, -at.y))
	var found: Dictionary = model("stall")
	if not found.is_empty():
		TadahArt.hang(found, "stall", stall)
		return
	_box(Vector3(0.0, 0.5, 0.0), Vector3(3.2, 1.0, 1.1), WOOD, stall)
	_box(Vector3(0.0, 1.05, 0.0), Vector3(3.4, 0.14, 1.3), CREAM, stall)
	for x: float in [-1.55, 1.55]:
		_box(Vector3(x, 1.35, -0.5), Vector3(0.16, 2.7, 0.16), CREAM, stall)
	_awning(stall, Vector3(0.0, 2.65, 0.05), 3.8, 1.7, TEAL)
	var fruit: Array[Color] = [ORANGE, MAGENTA, MUSTARD]
	for i: int in 3:
		var x: float = -1.05 + i * 1.05
		_box(Vector3(x, 1.24, 0.12), Vector3(0.86, 0.26, 0.72), WOOD.darkened(0.2), stall)
		for j: int in 5:
			_ball(Vector3(x - 0.24 + 0.24 * (j % 3), 1.44 + (0.16 if j > 2 else 0.0), 0.0 + (0.24 if j % 2 else 0.02)), Vector3.ONE * 0.32, fruit[i], stall)
	_box(Vector3(2.3, 0.4, 0.3), Vector3(0.9, 0.8, 0.9), ORANGE, stall)
	_ball(Vector3(2.3, 0.95, 0.3), Vector3.ONE * 0.5, MAGENTA, stall)


## Asterisk's pen. The goat stands in it and thinks.
func _pen(at: Vector2) -> void:
	var pen: Node3D = _group("GoatPen", at)
	_can(Vector3(0.0, 0.04, 0.0), 2.4, 2.4, 0.08, MUSTARD.lerp(CREAM, 0.4), pen)
	for i: int in 14:
		var out := Vector2.from_angle(TAU * i / 14.0) * 2.55
		var next := Vector2.from_angle(TAU * (i + 1) / 14.0) * 2.55
		_box(Vector3(out.x, 0.45, out.y), Vector3(0.2, 0.9, 0.2), CREAM, pen)
		for up: float in [0.4, 0.72]:
			var rail: MeshInstance3D = _box(Vector3((out.x + next.x) * 0.5, up, (out.y + next.y) * 0.5), Vector3(0.08, 0.12, out.distance_to(next)), WOOD, pen)
			rail.rotation.y = atan2(next.x - out.x, next.y - out.y)
	_stop(at, 2.7, 3.0)
	var goat: Node3D = Asterisk.build()
	var modelled: bool = goat != null
	if not modelled:
		goat = Node3D.new()
	goat.name = "Goat"
	goat.rotation_degrees.y = -35.0
	pen.add_child(goat)
	if modelled:
		goat.position.y = 0.08  # the pen's floor
		return
	var coat := Color("#FFF6E4")
	_box(Vector3(0.0, 0.92, 0.0), Vector3(1.5, 0.8, 0.8), coat, goat)
	for x: float in [-0.52, 0.52]:
		for z: float in [-0.24, 0.24]:
			_box(Vector3(x, 0.34, z), Vector3(0.22, 0.6, 0.22), coat, goat)
			_box(Vector3(x, 0.12, z), Vector3(0.24, 0.16, 0.24), INK.lightened(0.2), goat)
	_box(Vector3(0.82, 1.32, 0.0), Vector3(0.36, 0.7, 0.42), coat, goat)
	_box(Vector3(0.82, 1.16, 0.0), Vector3(0.44, 0.16, 0.5), MAGENTA, goat)
	_box(Vector3(1.0, 1.7, 0.0), Vector3(0.72, 0.5, 0.52), coat, goat)
	_box(Vector3(1.4, 1.62, 0.0), Vector3(0.2, 0.3, 0.4), Color("#E8B498"), goat)
	_box(Vector3(1.14, 1.3, 0.0), Vector3(0.18, 0.34, 0.16), coat, goat)
	for z: float in [-1.0, 1.0]:
		_box(Vector3(1.1, 1.78, z * 0.27), Vector3(0.14, 0.14, 0.04), INK, goat)
		_box(Vector3(0.78, 1.72, z * 0.42), Vector3(0.2, 0.14, 0.4), Color("#E8B498"), goat)
		var horn: MeshInstance3D = _box(Vector3(0.72, 2.08, z * 0.16), Vector3(0.16, 0.5, 0.14), WOOD, goat)
		horn.rotation_degrees.z = 28.0
	_box(Vector3(-0.82, 1.22, 0.0), Vector3(0.24, 0.3, 0.2), coat, goat)


## Everything the brochure took back, in a crater of its own.
func _junk(at: Vector2) -> void:
	var heap: Node3D = _group("ReturnsMountain", at)
	_stop(at, 2.7, 3.0)
	var found: Dictionary = model("heap")
	if not found.is_empty():
		TadahArt.hang(found, "heap", heap)
		return
	var lip := TorusMesh.new()
	lip.inner_radius = 2.8
	lip.outer_radius = 3.5
	lip.rings = 36
	_add(lip, Vector3.ZERO, GROUND, heap)
	_can(Vector3(0.0, 0.6, 0.0), 2.6, 1.2, 1.2, RUST, heap)
	var rng := RandomNumberGenerator.new()
	rng.seed = 427
	var paints: Array[Color] = [MAGENTA, TEAL, MUSTARD, CREAM, PLUM, ORANGE]
	for i: int in 22:
		var share: float = i / 21.0
		var out: Vector2 = Vector2.from_angle(i * 2.4) * lerpf(2.5, 0.2, share)
		var board: MeshInstance3D = _box(Vector3(out.x, lerpf(0.35, 2.5, share), out.y),
				Vector3(rng.randf_range(0.9, 1.9), rng.randf_range(0.5, 1.0), 0.16), paints[i % paints.size()], heap)
		board.rotation = Vector3(rng.randf_range(-1.1, 0.2), rng.randf_range(-0.9, 0.9), rng.randf_range(-0.6, 0.6))
	var star: MeshInstance3D = _flat(_star(8, 0.8, 0.42), Vector3(0.2, 2.9, 0.7), CREAM, heap)
	star.rotation_degrees = Vector3(-18.0, 0.0, 14.0)
	_box(Vector3(0.2, 2.6, 0.5), Vector3(0.14, 1.6, 0.14), WOOD, heap)
	for i: int in 7:
		_ball(Vector3(-1.8 + i * 0.62, 0.35, 2.5 - absf(i - 3.0) * 0.22), Vector3.ONE * 0.34, MUSTARD, heap)


## What fills the corners: parasols to sit under, crates that came with the fruit, and flags between the lamps.
func _yard() -> void:
	var found: Dictionary = model("yard")
	for seat: Array in [[Vector2(5.0, -13.0), MAGENTA], [Vector2(-2.6, -12.6), MUSTARD], [Vector2(-14.6, 0.9), MAGENTA]]:
		var set_out: Node3D = _group("Parasol", seat[0])
		_stop(seat[0], 0.7, 2.0)
		if not found.is_empty():
			var shade: MeshInstance3D = TadahArt.hang(found, "parasol_magenta" if seat[1] == MAGENTA else "parasol_mustard", set_out)
			shade.rotation_degrees.y = fmod(seat[0].x * 9.0, 30.0)
			shade.scale.y = 0.82  # low enough to see Fizz's feet behind it
			continue
		_can(Vector3(0.0, 0.62, 0.0), 0.7, 0.7, 0.12, CREAM, set_out)
		_can(Vector3(0.0, 1.1, 0.0), 0.08, 0.08, 2.2, WOOD, set_out)
		_can(Vector3(0.0, 2.2, 0.0), 1.35, 0.08, 0.62, seat[1], set_out)
		_can(Vector3(0.0, 2.27, 0.0), 0.82, 0.08, 0.56, CREAM, set_out)
		for side: float in [-1.0, 1.0]:
			_can(Vector3(side * 1.05, 0.24, 0.3), 0.3, 0.3, 0.48, TEAL, set_out)
	var crates: Array[String] = ["crate_stack", "crate_fruit", "crate_barrel"]
	var turn: int = 0
	for crate: Array in [[Vector2(12.6, -1.0), ORANGE, 1.0], [Vector2(-10.6, -4.6), ORANGE, 0.8], [Vector2(-10.0, -5.3), TEAL, 0.7], [Vector2(1.0, 11.6), PLUM, 0.8],
			[Vector2(12.0, -8.4), MUSTARD, 0.7], [Vector2(-13.6, -6.6), MAGENTA, 0.8], [Vector2(7.4, 9.4), ORANGE, 0.7]]:
		var box: Node3D = _group("Crate", crate[0], fmod(crate[0].x * 37.0, 40.0) - 20.0)
		var wide: float = crate[2]
		_stop(crate[0], wide * 0.6, 1.4)
		if not found.is_empty():
			TadahArt.hang(found, crates[turn % 3], box).scale = Vector3.ONE * wide * 1.12
			turn += 1
			continue
		_box(Vector3(0.0, wide * 0.4, 0.0), Vector3(wide, wide * 0.8, wide), crate[1], box)
		_box(Vector3(0.0, wide * 0.8, 0.0), Vector3(wide * 1.1, wide * 0.14, wide * 1.1), CREAM, box)
	if not model("wall").is_empty():
		_flag_lines()
		return
	# Flags, from lamp to lamp round the front of the road, and none across it at head height.
	var flags: Array[Color] = [MAGENTA, MUSTARD, TEAL, CREAM]
	for i: int in range(1, LAMPS.size()):
		var a: Vector2 = Vector2.from_angle(deg_to_rad(LAMPS[i - 1])) * LAMP_M
		var b: Vector2 = Vector2.from_angle(deg_to_rad(LAMPS[i])) * LAMP_M
		var many: int = 9
		for j: int in many:
			var share: float = (j + 0.5) / many
			var at: Vector2 = a.lerp(b, share)
			var flag := _flat(PackedVector2Array([Vector2(-0.22, 0.12), Vector2(0.0, -0.36), Vector2(0.22, 0.12)]),
				Vector3(at.x, 2.45 - 1.5 * share * (1.0 - share), -at.y), flags[j % 4], self)
			window.banner(flag, flags[j % 4])


## The long lines: from lamp to lamp, from the tower down to the lamps, and high up from rib to rib. All the
## flags of one color are one mesh, which the edition paints.
func _flag_lines() -> void:
	var inks: Array[Color] = [MAGENTA, MUSTARD, TEAL, CREAM]
	var cloth: Array[SurfaceTool] = []
	for i: int in inks.size() + 1:
		cloth.append(SurfaceTool.new())
		cloth[i].begin(Mesh.PRIMITIVE_TRIANGLES)
		cloth[i].set_normal(Vector3.BACK)
	for i: int in range(1, LAMPS.size()):
		_flag_line(cloth, _lamp_top(LAMPS[i - 1]), _lamp_top(LAMPS[i]), 0.25, 9, 0.5)
	for deg: float in TOWER_LINES:
		var side := Vector2.from_angle(deg_to_rad(deg)) * 1.25
		_flag_line(cloth, Vector3(side.x, 5.0, -side.y), _lamp_top(deg), 0.35, 11, 0.6)
	for pair: Array in RIB_LINES:
		_flag_line(cloth, _rib_tip(pair[0]), _rib_tip(pair[1]), 0.3, 9, 0.65)
	for i: int in inks.size():
		var flags: MeshInstance3D = _add(cloth[i].commit(), Vector3.ZERO, inks[i])
		flags.name = "Flags%d" % i
		window.banner(flags, inks[i])
	_add(cloth[inks.size()].commit(), Vector3.ZERO, PLUM.darkened(0.35)).name = "FlagCords"


static func _lamp_top(deg: float) -> Vector3:
	return spot_in(Vector2.from_angle(deg_to_rad(deg)) * LAMP_M, 2.45)


static func _rib_tip(deg: float) -> Vector3:
	return spot_in(Vector2.from_angle(deg_to_rad(deg)) * 14.75, 6.75)


## Where (right, away) is, in the town's own directions.
static func spot_in(at: Vector2, up: float) -> Vector3:
	return Vector3(at.x, up, -at.y)


## One cord that sags, and the flags on it, each turned to the camera.
func _flag_line(cloth: Array[SurfaceTool], from: Vector3, to: Vector3, sag: float, many: int, tall: float) -> void:
	var hang := func(share: float) -> Vector3: return from.lerp(to, share) + Vector3.DOWN * sag * 4.0 * share * (1.0 - share)
	var cord: SurfaceTool = cloth[cloth.size() - 1]
	for j: int in many:
		var a: Vector3 = hang.call(j / float(many))
		var b: Vector3 = hang.call((j + 1.0) / many)
		var thick: Vector3 = Vector3(-(b - a).y, (b - a).x, 0.0).normalized() * 0.03
		if (b - a).x < 0.0:
			thick = -thick
		if thick.is_zero_approx():
			thick = Vector3.RIGHT * 0.03
		_face(cord, [a - thick, a + thick, b + thick])
		_face(cord, [a - thick, b + thick, b - thick])
		var top: Vector3 = hang.call((j + 0.5) / many) + Vector3.BACK * 0.02
		var wide: float = tall * 0.42
		_face(cloth[j % (cloth.size() - 1)], [top + Vector3(-wide, 0.05, 0.0), top + Vector3(wide, 0.05, 0.0), top + Vector3(0.0, -tall, 0.0)])


## One triangle that faces the camera, whichever way its corners run.
static func _face(into: SurfaceTool, corners: Array[Vector3]) -> void:
	var over: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0])
	if over.z > 0.0 or (is_zero_approx(over.z) and over.y > 0.0):
		corners.reverse()  # front faces run clockwise
	for corner: Vector3 in corners:
		into.add_vertex(corner)


# --- Billboards ---------------------------------------------------------------------

func _billboards() -> void:
	var said: Array = DataManager.get_value(Hullabaloo.TABLE, "billboards", [])
	var at: Array[Vector2] = [Vector2(9.0, 18.6), Vector2(-17.6, 11.0), Vector2(-24.5, -4.0), Vector2(23.5, 9.5)]
	var paints: Array[Color] = [MAGENTA, TEAL, MUSTARD, MAGENTA]
	var found: Dictionary = model("signs")
	for i: int in mini(said.size(), at.size()):
		_billboard(at[i], str(said[i].get("text", "")), str(said[i].get("art", "")), paints[i], found)
	# The town's name, over the gate.
	var sign_at: Node3D = _group("TownSign", Vector2(18.0, 2.9))
	if not found.is_empty():
		TadahArt.hang(found, "board_town", sign_at)
		_words(Hullabaloo.line("town_sign"), Vector3(0.0, 3.5, 0.18), 104, MAGENTA.darkened(0.35), sign_at)
		_wall_signs(found)
		return
	for x: float in [-1.7, 1.7]:
		_box(Vector3(x, 1.7, 0.0), Vector3(0.24, 3.4, 0.24), CREAM, sign_at)
	_box(Vector3(0.0, 3.5, 0.0), Vector3(4.4, 1.4, 0.24), MAGENTA, sign_at)
	_box(Vector3(0.0, 3.5, 0.08), Vector3(4.0, 1.05, 0.14), CREAM, sign_at)
	_words(Hullabaloo.line("town_sign"), Vector3(0.0, 3.5, 0.17), 112, MAGENTA.darkened(0.35), sign_at)
	_bulbs(sign_at, Vector3(0.0, 3.5, 0.14), Vector2(4.4, 1.4), 9)


## Small claims, on top of the back wall. Each says what it leaves out.
func _wall_signs(found: Dictionary) -> void:
	var said: Array = DataManager.get_value(Hullabaloo.TABLE, "signs", [])
	for i: int in mini(said.size(), WALL_SIGNS.size()):
		var post: Node3D = _group("WallSign", Vector2.from_angle(deg_to_rad(WALL_SIGNS[i][0])) * WALL_M)
		post.position.y = WALL_HIGH_M + 1.4
		TadahArt.hang(found, WALL_SIGNS[i][1], post)
		_words(str(said[i]), Vector3(0.0, 0.0, 0.08), 26, INK, post, 2.5)


## A picture as wide as a truck on two posts: flat, so the ink draws only its edges.
func _billboard(at: Vector2, text: String, art: String, color: Color, found: Dictionary) -> void:
	var board: Node3D = _group("Billboard", at)
	var size := Vector2(5.6, 3.0)
	var middle := Vector3(0.0, 3.1, 0.0)
	if found.has("board_" + art):
		TadahArt.hang(found, "board_" + art, board)
		_words(text, middle + Vector3(1.02, 0.0, 0.16), 37, INK if color == MUSTARD else CREAM, board, 3.0)
		return
	for x: float in [-1.9, 1.9]:
		_box(Vector3(x, 1.5, -0.1), Vector3(0.24, 3.0, 0.24), CREAM, board)
	_box(middle, Vector3(size.x, size.y, 0.2), CREAM, board)
	var plane := QuadMesh.new()
	plane.size = size - Vector2.ONE * 0.4
	_add(plane, middle + Vector3(0.0, 0.0, 0.11), color, board)
	var ink: Color = INK if color == MUSTARD else CREAM
	var face := middle + Vector3(-1.55, 0.15, 0.13)
	match art:
		"star":
			_flat(_star(8, 0.98, 0.5), face, CREAM, board)
			_flat(_star(8, 0.55, 0.28), face + Vector3(0.0, 0.0, 0.02), MUSTARD, board)
		"rings":
			_flat(_oval(Vector2(1.05, 0.34)), face, CREAM, board)
			_flat(_oval(Vector2(0.86, 0.22)), face + Vector3(0.0, 0.0, 0.01), color, board)
			_flat(_oval(Vector2(0.6, 0.6)), face + Vector3(0.0, 0.0, 0.02), MUSTARD, board)
			_flat(_oval(Vector2(1.05, 0.34), PI, TAU), face + Vector3(0.0, 0.0, 0.03), CREAM, board)
			_flat(_oval(Vector2(0.86, 0.2), PI, TAU), face + Vector3(0.0, 0.0, 0.04), MUSTARD, board)
		"waves":
			for row: int in 3:
				for i: int in 3:
					_flat(_oval(Vector2(0.34, 0.34), 0.0, PI), face + Vector3(-0.66 + i * 0.66, 0.4 - row * 0.5, 0.01 * row), TEAL if row % 2 == 0 else PLUM, board)
	_words(text, middle + Vector3(1.02, 0.0, 0.14), 37, ink, board, 3.0)
	_bulbs(board, middle + Vector3(0.0, 0.0, 0.1), size, 8)


func _bulbs(parent: Node3D, middle: Vector3, size: Vector2, across: int) -> void:
	for i: int in across:
		var x: float = lerpf(-0.5, 0.5, i / float(across - 1)) * size.x
		for y: float in [-0.5, 0.5]:
			_ball(middle + Vector3(x, y * size.y, 0.06), Vector3.ONE * 0.24, MUSTARD, parent)



# Hung along the front wall, clear of the flags. No face on a round passes behind them.
# One bright warm colour, so a row of them reads as one thing from across the town.
const Lamps := preload("res://scripts/world/lamp_strings.gd")
## From post to post along the wall, in the order they go up. The first is by the crate.
const LAMP_SPANS: Array[Vector2] = [Vector2(210, 240), Vector2(240, 270), Vector2(270, 300), Vector2(300, 330), Vector2(180, 210)]
const LAMP_COUNT: int = 10
const LAMP_WARM := Color("#FFB000")
const LAMP_BRIGHT := Color("#FFE14B")
const TAG_AT := Vector2(-15.6, -15.2)
const TAG_WIDE_M: float = 3.8
static var _lamp_paint: StandardMaterial3D
var strands: Array[MeshInstance3D] = []
var menders: Label3D
var lamp_tag: Node3D

func _lamp_box() -> void:
	var crate := _group("LampCrate", Lamps.AT)
	var size := Vector3(1.3, 0.78, 0.95)
	ClaimPatch.solid(crate, size)
	_box(Vector3.UP * 0.36, size - Vector3(0.08, 0.12, 0.08), WOOD, crate)
	for y: float in [0.11, 0.7]:
		_box(Vector3.UP * y, Vector3(size.x, 0.15, size.z), TEAL, crate)
	for x: float in [-0.53, 0.53]:
		_box(Vector3(x, 0.4, 0.44), Vector3(0.11, 0.72, 0.08), MUSTARD, crate)
	_box(Vector3(0, 0.41, 0.45), Vector3(0.89, 0.28, 0.04), CREAM, crate)
	_words("LAMPS", Vector3(0, 0.41, 0.48), 20, INK, crate)
	var kit := MoonKit.new(GROUND)
	var prev := Vector3.ZERO
	for i: int in 19:
		var t := TAU * i / 9.0
		var p := Vector3(0.48 * sin(t), 0.89 + 0.105 * cos(t * 3.5), 0.34 * sin(2 * t + t / 4))
		if i > 0:
			kit.rod(prev, p, 0.038, INK, 3)
		if i % 4 == 0:
			_bulb(kit, p, i)
		prev = p
	_add(kit.finish(), Vector3.ZERO, INK, crate).material_override = null
	for span: Vector2 in LAMP_SPANS:
		_strand(span.x, span.y)
	lamp_tag = _group("LampTag", TAG_AT)
	ClaimPatch.solid(lamp_tag, Vector3(TAG_WIDE_M, 2.3, 0.3))
	for x: float in [-1.45, 1.45]:
		_box(Vector3(x, 0.55, 0), Vector3(0.14, 1.1, 0.14), WOOD, lamp_tag)
	_box(Vector3(0, 1.55, 0.02), Vector3(TAG_WIDE_M, 1.5, 0.1), MUSTARD, lamp_tag)
	var plate := _box(Vector3(0, 1.55, 0.06), Vector3(TAG_WIDE_M - 0.18, 1.32, 0.1), CREAM, lamp_tag)
	menders = _words("", Vector3.BACK * 0.07, 40, INK, plate)
	GameState.loadouts_changed.connect(_hang)
	GameState.lamps_changed.connect(_hang)
	GameState.farm_loaded.connect(_hang)
	_hang()

func _bulb(kit: MoonKit, p: Vector3, i: int) -> void:
	var colour: Color = [MAGENTA, MUSTARD, GLOW, CREAM, ORANGE][i % 5]
	kit.frustum(p + Vector3.DOWN * 0.1, 0.066, 0.055, 0.12, INK, 5)
	kit.lathe(p, PackedVector2Array([Vector2(0, -0.39), Vector2(0.13, -0.31),
		Vector2(0.14, -0.19), Vector2(0.06, -0.09)]), colour, [], 5)

## Painted after the ink, which would swallow lamps this small: they carry a thin rim of their own.
static func lamp_paint() -> StandardMaterial3D:
	if _lamp_paint == null:
		_lamp_paint = StandardMaterial3D.new()
		_lamp_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lamp_paint.vertex_color_use_as_albedo = true
		_lamp_paint.vertex_color_is_srgb = true
		_lamp_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_lamp_paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	return _lamp_paint


## The place on a string: along the curve of the wall, hanging between its two posts.
static func lamp_place(from_deg: float, to_deg: float, share: float) -> Vector3:
	return spot_in(Vector2.from_angle(deg_to_rad(lerpf(from_deg, to_deg, share))) * (WALL_M + 0.9), 2.6 - 2.0 * share * (1.0 - share))


## One string is one mesh with one surface.
func _strand(from_deg: float, to_deg: float) -> void:
	var kit := MoonKit.new(GROUND)
	var rims := MoonKit.new(GROUND)
	var bulb := PackedVector2Array([Vector2(0, -0.9), Vector2(0.3, -0.74), Vector2(0.36, -0.44), Vector2(0.12, -0.08)])
	var rim := PackedVector2Array([Vector2(0, -0.96), Vector2(0.335, -0.77), Vector2(0.405, -0.43), Vector2(0.15, -0.03)])
	var last := lamp_place(from_deg, to_deg, 0.0)
	for i: int in LAMP_COUNT:
		var p := lamp_place(from_deg, to_deg, (i + 0.5) / LAMP_COUNT)
		kit.rod(last, p, 0.035, INK, 3)
		last = p
		kit.lathe(p, PackedVector2Array([Vector2(0.13, -0.14), Vector2(0.1, 0.06), Vector2(0, 0.06)]), INK, [], 5, 0.0, 0.0)
		kit.lathe(p, bulb, LAMP_WARM, [LAMP_WARM, LAMP_BRIGHT, LAMP_WARM], 7, 0.0, 0.0)
		rims.lathe(p, rim, RUST, [], 7, 0.0, 0.0)
	kit.rod(last, lamp_place(from_deg, to_deg, 1.0), 0.035, INK, 3)
	var front: Array = kit.finish().surface_get_arrays(0)
	var back: Array = rims.finish().surface_get_arrays(0)
	# The rim is turned inside out, so only its far side shows, round the edge of the bulb.
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var first: int = front[Mesh.ARRAY_VERTEX].size()
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
		arrays[kind] = front[kind] + back[kind]
	var order: PackedInt32Array = front[Mesh.ARRAY_INDEX]
	var inside_out: PackedInt32Array = back[Mesh.ARRAY_INDEX]
	inside_out.reverse()
	for index: int in inside_out:
		order.append(first + index)
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, lamp_paint())
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	strands.append(part)

const Chimes := preload("res://scripts/world/play_it_back.gd")
const ENAMEL := [MAGENTA, ORANGE, MUSTARD, GLOW, Color("#B7A3FF")]
var band: Array[MeshInstance3D] = []
var musicians: Label3D

# The whole band grows on the same two posts, leaving the road open.
func _chimes() -> void:
	var stand := _group("Chimes", Chimes.AT)
	ClaimPatch.solid(stand, Vector3(2.36, 2, 0.9))
	RoundKit.node(stand, "Stand", "chime_stand", func(k: RoundKit) -> void:
		for x: float in [-0.99, 0.99]:
			k.lathe([Vector2(0.22, 0), Vector2(0.22, 0.16), Vector2(0.08, 0.25), Vector2(0.16, 0.58),
				Vector2(0.09, 0.76), Vector2(0.1, 1.96), Vector2(0.17, 2.06), Vector2(0.09, 2.2), Vector2(0.09, 3)],
				[PLUM, MUSTARD, TEAL, PLUM, TEAL, MUSTARD, ORANGE, TEAL], Vector3(x, 0, -0.18), Vector3.ZERO, 9)
		for y: float in [0.62, 1.75]:
			k.rod(Vector3(-1, y, -0.15), Vector3(1, y, -0.15), 0.09, WOOD)
		for i: int in 5:
			var x := (i - 2) * 0.36
			k.can(0.153, 0.153, 1.36 - i * 0.14, ENAMEL[i], Vector3(x, 0.56 + i * 0.14, 0), Vector3.ZERO, 9)
			k.ball(Vector3.ONE * 0.09, INK, Vector3(x, 1.73, 0.14), Vector3.ZERO, 6)
		k.lathe([Vector2(0, 0), Vector2(0.23, 0.04), Vector2(0.27, 0.24), Vector2(0.28, 0.31), Vector2(0.44, 0.35),
			Vector2(0.42, 0.4), Vector2(0.22, 0.34), Vector2(0.18, 0.19), Vector2(0, 0.19)],
			[PLUM, PLUM, MAGENTA, PLUM, PLUM, MUSTARD, INK, INK], Vector3(0, 0.05, 0.32), Vector3.ZERO, 12)
		for i: int in 3:
			k.can(0.068, 0.068, 0.03, ENAMEL[i], Vector3((i - 1) * 0.13, 0.25, 0.33), Vector3.ZERO, 7, 0)
		k.ball(Vector3(3.12, 0.91, 0.29), PLUM, Vector3(0, 3, -0.23), Vector3(-35, 0, 0), 16))
	var sign := _words("PLAY IT BACK", Vector3(0, 3.09, -0.09), 36, CREAM, stand)
	sign.name = "PlaySign"
	sign.rotation_degrees.x = -35
	for i: int in 5:
		var key := "Band%d" % i
		band.append(RoundKit.node(stand, key, "chimes_" + key, _addition.bind(i)))
	musicians = _words("", Vector3(0, 4.99, -0.17), 32, INK, band[4])
	musicians.rotation_degrees.x = -35
	OccluderFade.convert_tree(stand)
	GameState.chimes_changed.connect(_chime_band)
	GameState.loadouts_changed.connect(_chime_band)
	_chime_band()

func _addition(k: RoundKit, stage: int) -> void:
	match stage:
		0:
			k.rod(Vector3(-1, 2.45, -0.15), Vector3(1, 2.45, -0.15), 0.03, INK)
			for i: int in 5:
				k.ball(Vector3(0.34, 0.39, 0.34), ENAMEL[4 - i], Vector3((i - 2) * 0.42, 2.29, -0.12), Vector3.ZERO, 8)
		1:
			k.lathe([Vector2(0.35, 0), Vector2(0.36, 0.09), Vector2(0.33, 0.45), Vector2(0.36, 0.54), Vector2(0, 0.54)],
				[MUSTARD, MAGENTA, MUSTARD, CREAM], Vector3(-0.87, 0.04, 0.18), Vector3(15, 0, 0), 12)
			for side: int in [-1, 1]:
				k.rod(Vector3(-0.87 + side * 0.25, 0.54, 0.58), Vector3(-0.87 - side * 0.2, 0.68, 0.16), 0.032, WOOD)
		2:
			k.lathe([Vector2(0.09, 0), Vector2(0.11, 0.34), Vector2(0.22, 0.52), Vector2(0.38, 0.64), Vector2(0.37, 0.7),
				Vector2(0.13, 0.51), Vector2(0, 0.46)], [ORANGE, MUSTARD, MUSTARD, CREAM, ORANGE, INK],
				Vector3(0.66, 0.12, 0), Vector3(43, 0, -19), 12)
		3:
			for i: int in 3:
				var at := Vector3((i - 1) * 0.63, 3.62, -0.51)
				k.ball(Vector3(0.59, 0.66, 0.53), ENAMEL[i + 2], at, Vector3.ZERO, 9)
				for side: int in [-1, 1]:
					k.ball(Vector3.ONE * 0.09, INK, at + Vector3(side * 0.11, 0.13, 0.21), Vector3.ZERO, 6)
				k.can(0.09, 0, 0.18, ORANGE, at + Vector3(0, 0.04, 0.24), Vector3(70, 0, 0), 6, 0)
		4:
			for side: int in [-1, 1]:
				k.rod(Vector3(side, 3, -0.27), Vector3(side, 4.8, -0.37), 0.06, TEAL)
			k.ball(Vector3(3.3, 1.4, 0.32), CREAM, Vector3(0, 4.86, -0.36), Vector3(-35, 0, 0), 16)
			k.lathe([Vector2(1.57, 0), Vector2(1.55, 0.13), Vector2(0.26, 0.59), Vector2(0, 0.68)],
				[MUSTARD, MAGENTA, PLUM], Vector3(0, 6.75, -0.95), Vector3.ZERO, 14)
			k.rod(Vector3(0, 4.8, -0.6), Vector3(0, 6.9, -0.95), 0.07, TEAL)

func _chime_band() -> void:
	for i: int in band.size():
		band[i].visible = GameState.chimes.get("total", 0) >= Chimes.STEPS[i]
	_leaders(GameState.chimes, musicians, band[4].visible, 2.7)

func _hang() -> void:
	var book := GameState.lamp_strings
	for i: int in strands.size():
		strands[i].visible = book.get("total", 0) >= Lamps.STEPS[i]
	_leaders(book, menders, strands.back().visible, TAG_WIDE_M - 0.4)
	lamp_tag.visible = not menders.text.is_empty()
	lamp_tag.process_mode = Node.PROCESS_MODE_INHERIT if lamp_tag.visible else Node.PROCESS_MODE_DISABLED

func _leaders(book: Dictionary, label: Label3D, show_names: bool, width: float) -> void:
	var names: Array[String] = []
	if show_names:
		var ids: Array = book.players.keys()
		ids.sort_custom(func(a: String, b: String) -> bool:
			return book.players[a].count > book.players[b].count if book.players[a].count != book.players[b].count else a < b)
		for id: String in ids.slice(0, 3):
			names.append(CoopUI.player_name(id))
	label.text = "\n".join(names)
	# Wide enough for the longest name a player may have.
	var font: Font = label.font if label.font else ThemeDB.fallback_font
	var wide := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size).x * 0.01
	label.pixel_size = 0.01 * minf(1.0, width / maxf(wide, 0.01))


func _lamps() -> void:
	var found: Dictionary = model("wall")
	if not found.is_empty():
		var places: Array[Transform3D] = []
		for deg: float in LAMPS:
			places.append(_stand(Vector2.from_angle(deg_to_rad(deg)) * LAMP_M, 180.0 if cos(deg_to_rad(deg)) > 0.0 else 0.0))
		_many(found, "lamp", places)
		return
	for deg: float in LAMPS:
		var at: Vector2 = Vector2.from_angle(deg_to_rad(deg)) * LAMP_M
		var post: Node3D = _group("Lamp", at)
		_can(Vector3(0.0, 1.25, 0.0), 0.12, 0.08, 2.5, CREAM, post)
		_ball(Vector3(0.0, 2.65, 0.0), Vector3.ONE * 0.5, GLOW, post)


# --- Outside the wall ---------------------------------------------------------------------

## The rim: orange rock, and signs that say it is free.
func _outside() -> void:
	for key: String in ["FreeA", "FreeB", "FreeC"]:
		var post: Node3D = _group("FreeSign", HullabalooHub.PLACES[key])
		_box(Vector3(0.0, 0.7, 0.0), Vector3(0.18, 1.4, 0.18), WOOD, post)
		var plate: MeshInstance3D = _box(Vector3(0.0, 1.5, 0.05), Vector3(2.3, 0.9, 0.14), CREAM, post)
		plate.rotation_degrees.z = 3.0
		var words: Label3D = _words(str(Hullabaloo.place(key).get("sign", "")), Vector3(0.0, 1.5, 0.14), 30, INK, post)
		words.rotation_degrees.z = 3.0
	var found: Dictionary = model("rocks")
	var places: Dictionary[String, Array] = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 4270
	var paints: Array[Color] = [ORANGE, RUST, ORANGE.lerp(MUSTARD, 0.35)]
	# Crags one walks between (they stop), then loose stones, then the ragged far edge.
	for crag: Vector3 in [Vector3(-27.0, 3.0, 1.7), Vector3(-20.5, 19.0, 1.9), Vector3(13.8, 24.5, 1.7), Vector3(-13.5, -21.5, 1.8), Vector3(14.0, -25.5, 1.9),
			Vector3(25.5, -12.5, 1.5), Vector3(-26.5, -12.0, 1.8), Vector3(-2.0, -21.5, 1.3), Vector3(-10.5, 24.5, 1.4), Vector3(22.0, 17.5, 1.6)]:
		if found.is_empty():
			_rock(Vector2(crag.x, crag.y), crag.z, paints, rng)
		else:
			_pick(places, ["crag_mesa", "crag_spire", "crag_twin"], Vector2(crag.x, crag.y), crag.z, rng)
		_stop(Vector2(crag.x, crag.y), crag.z * 0.95, 3.0)
	for i: int in 46:
		var at: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(20.0, 31.0)
		if _is_free(at) and not found.is_empty():
			_pick(places, ["stone"], at, rng.randf_range(0.5, 1.1), rng)
		elif _is_free(at):
			_ball(Vector3(at.x, 0.06, -at.y), Vector3(1.0, 0.7, 0.9) * rng.randf_range(0.3, 0.7), paints[i % 3])
	for i: int in 22:
		var x: float = -36.0 + i * 3.4
		var back: float = sqrt(GROUND_M * GROUND_M - x * x) - GROUND_AT.y - 1.2
		if absf(x + 5.0) > 4.0:  # where Mars stands
			if found.is_empty():
				_rock(Vector2(x, back), rng.randf_range(0.7, 1.7), paints, rng)
			else:
				_pick(places, ["far_mesa", "far_spire"], Vector2(x, back), rng.randf_range(0.7, 1.7), rng)
	for i: int in 26:
		var at: Vector2 = Vector2.from_angle(rng.randf_range(PI * 0.98, TAU * 1.02)) * rng.randf_range(35.5, 50.0)
		if found.is_empty():
			_rock(at, rng.randf_range(0.8, 2.4), paints, rng)
		else:
			_pick(places, ["far_mesa", "far_spire"], at, rng.randf_range(0.8, 2.4), rng)
	for part_name: String in places:
		var where: Array[Transform3D] = []
		where.assign(places[part_name])
		# Pick every rock first. Its shape depends on how many came before it.
		if part_name.begins_with("far_"):
			where = where.filter(func(rock: Transform3D) -> bool:
				var at := Vector2(rock.origin.x, -rock.origin.z)
				return at.distance_to(Footnotes.MIDDLE) > Footnotes.RADIUS_M + 1.9 * rock.basis.x.length())
		_many(found, part_name, where)
	_mars()


## Sets down the next of `kinds` in turn.
static func _pick(places: Dictionary[String, Array], kinds: Array[String], at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	var before: int = 0
	for kind: String in kinds:
		before += (places.get(kind, []) as Array).size()
	places.get_or_add(kinds[before % kinds.size()], []).append(_stand(at, rng.randf_range(0.0, 360.0), Vector3.ONE * size))


static func _is_free(at: Vector2) -> bool:
	for key: String in HullabalooHub.PLACES:
		if at.distance_to(HullabalooHub.PLACES[key]) < 2.0:
			return false
	for gate: float in GATES:
		if absf(angle_difference(at.angle(), deg_to_rad(gate))) < deg_to_rad(12.0):
			return false
	return true


## What no pebble, small crater or tuft may touch, as circles: right, away and radius. The pad, every place and
## house, the people and what they read, the shelf, the finds of the day, and the road as far as BIG LOUD walks.
static func _keep_off() -> Array[Vector3]:
	var kept: Array[Vector3] = []
	var add := func(at: Vector2, radius: float) -> void: kept.append(Vector3(at.x, at.y, radius))
	add.call(HullabalooHub.PAD_AT, MoonLook.CUTE_PAD_RADIUS_M + 0.3)
	for key: String in HullabalooHub.PLACES:
		add.call(HullabalooHub.PLACES[key], PLACE_M.get(key, 2.0))
	for home: Array in HOMES:
		add.call(home[0], 1.9)
	for at: Vector2 in [HullabalooHub.FIZZ_AT, HullabalooHub.OTTO_AT, HullabalooHub.PRU_AT, HullabalooHub.ARRIVE_FLAT, HullabalooHub.BUNTING_AT,
			HullabalooHub.READ_AT["FieldHouse"], HullabalooHub.READ_AT["Bench"], BigLoud.near_mark(), BigLoud.far_mark()]:
		add.call(at, 0.9)
	add.call(Lamps.AT, 0.86)
	add.call(Chimes.AT, 1.35)
	add.call(CONSOLE_AT, 1.3)
	add.call(NOTICES_AT, 1.3)
	add.call(ReturnsMountain.SHELF_AT, 1.4)
	for stand: Vector3 in ReturnsMountain.STANDS:
		add.call(HullabalooHub.PLACES["Junk"] + Vector2(stand.x, -stand.z), 0.8)
	for i: int in 13:
		add.call(BigLoud.spot_at(lerpf(BigLoud.FROM_DEG, BigLoud.TO_DEG, i / 12.0)), 2.2)
	return kept


static func _is_clear(at: Vector2, wide_m: float, kept: Array[Vector3]) -> bool:
	return not kept.any(func(ring: Vector3) -> bool: return at.distance_to(Vector2(ring.x, ring.y)) < ring.z + wide_m)


## Three lumps that agree to be one rock.
func _rock(at: Vector2, size: float, paints: Array[Color], rng: RandomNumberGenerator) -> void:
	var rock: Node3D = _group("Rock", at, rng.randf_range(0.0, 360.0))
	_ball(Vector3(0.0, size * 0.35, 0.0), Vector3(2.0, 1.9, 1.7) * size, paints[0], rock)
	_ball(Vector3(size * 0.75, size * 0.15, size * 0.3), Vector3(1.3, 1.1, 1.2) * size, paints[1], rock)
	_ball(Vector3(-size * 0.6, size * 0.12, -size * 0.4), Vector3(1.2, 1.0, 1.4) * size, paints[2], rock)


## Low behind the far rim. It is not theirs, but the view is.
func _mars() -> void:
	var at := Vector3(-5.0, -5.0, -43.0)
	var mars: MeshInstance3D = _ball(at, Vector3.ONE * 11.0, Color("#D86438"))
	mars.name = "Mars"
	mars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(mars.mesh as SphereMesh).radial_segments = 64
	(mars.mesh as SphereMesh).rings = 32
	# The camera never turns and Mars casts no shadow. Keep the original front and silhouette.
	var arrays := mars.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var front := PackedInt32Array()
	var toward := Vector3.BACK.rotated(Vector3.RIGHT, deg_to_rad(-35.264))
	for i: int in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		var normal := (c - a).cross(b - a)
		if normal.normalized().dot(toward) >= -0.01:
			front.append(indices[i])
			front.append(indices[i + 1])
			front.append(indices[i + 2])
	arrays[Mesh.ARRAY_INDEX] = front
	var visible_side := ArrayMesh.new()
	visible_side.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mars.mesh = visible_side
	# The four ovals share one coat of paint.
	var face := Node3D.new()
	face.position = at
	face.rotation_degrees.x = -35.264
	add_child(face)
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	fan.set_normal(Vector3.BACK)
	for mark: Array in [[Vector2(-1.6, 0.6), Vector2(2.6, 0.5), RUST], [Vector2(1.8, -0.4), Vector2(2.0, 0.42), RUST], [Vector2(0.4, 2.2), Vector2(1.5, 0.3), RUST],
			[Vector2(0.0, 4.55), Vector2(2.4, 0.62), CREAM]]:
		fan.set_color(mark[2])
		var oval := _oval(mark[1])
		for i: int in oval.size() - 1:
			for point: Vector2 in [Vector2.ZERO, oval[i + 1], oval[i]]:
				var p: Vector2 = mark[0] + point
				fan.add_vertex(Vector3(p.x, p.y, 6))
	var part := _add(fan.commit(), Vector3.ZERO, Color.WHITE, face)
	var ink := paint(Color.WHITE).duplicate() as StandardMaterial3D
	ink.vertex_color_use_as_albedo = true
	ink.vertex_color_is_srgb = true
	part.material_override = ink
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
