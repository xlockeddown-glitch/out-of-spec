class_name RelayArchLandmarks
extends Node3D
## Layout rule 7 (docs/design/layout_density.md): the Lab Quarter's relay mast and
## the Badlands' arch hill each get a hover name, and the arch hill gets some
## Badlands clutter (fallen slabs, boulders, scrub). The mast itself is the
## SatelliteRelay in the farm scene (its model already has a concrete plinth, so
## none is added) and the arch is a HillDressing rock; this node adds hover boxes
## over both and the clutter round the hill.
## Hover only: nothing to click, no collision outside the hover layer, nothing
## saved or sent. Dig or stone under a piece hides it, as in the other dressings.
## Every number is a stand-in [PLACEHOLDER].

# [PLACEHOLDER] Hover names, plain short words.
const MAST_HINT: String = "Relay mast"
const ARCH_HINT: String = "Arch hill"

## The arch is the HillDressing rock of this kind (found in HillDressing.rocks()).
const ARCH_FALLBACK_CELL := Vector2i(63, 3)

## Voxel stand-ins for the old box slabs, faceted rocks and scrub balls, by CLUTTER row kind.
## The nth row of a kind takes the nth file of that kind (wrapping).
const CLUTTER_FILE: Dictionary[String, Array] = {
	"rock": ["boulder_b", "boulder_c", "env_ventifact_rock"],
	"slab": ["env_layered_outcrop", "zone_valles_layered_slab"],
	"scrub": ["mesa_scrub_bush"],
}

## Clutter round the arch hill: kind, offset from the arch (x, z) in metres, size
## (x, y, z) in metres and a turn in degrees. They stay off the wash south of the
## hill (z 8) and the roads, and clear of the rock's own margin [PLACEHOLDER].
const CLUTTER: Array[Dictionary] = [
	{"kind": "rock", "at": Vector2(-7.0, -0.5), "size": Vector3(2.4, 1.6, 2.0), "turn": 15.0},
	{"kind": "rock", "at": Vector2(7.0, -4.0), "size": Vector3(2.0, 1.3, 1.8), "turn": 70.0},
	{"kind": "rock", "at": Vector2(-8.0, 0.5), "size": Vector3(1.8, 1.2, 1.6), "turn": 40.0},
	{"kind": "slab", "at": Vector2(-2.0, -7.0), "size": Vector3(2.6, 0.5, 1.4), "turn": 20.0},
	{"kind": "slab", "at": Vector2(8.0, 0.5), "size": Vector3(2.2, 0.5, 1.2), "turn": -30.0},
	{"kind": "scrub", "at": Vector2(4.0, -6.5), "size": Vector3(1.1, 0.8, 1.1), "turn": 0.0},
	{"kind": "scrub", "at": Vector2(-5.0, -6.0), "size": Vector3(1.0, 0.7, 1.0), "turn": 0.0},
	{"kind": "scrub", "at": Vector2(6.0, -2.0), "size": Vector3(0.9, 0.7, 0.9), "turn": 0.0},
	{"kind": "scrub", "at": Vector2(-4.5, -3.5), "size": Vector3(1.0, 0.8, 1.0), "turn": 0.0},
]

var _landmarks: LandmarkDressing
var _mast: Node3D
var _arch: Node3D
var _stone: Dictionary[Vector2i, int] = {}


## The arch rock's cell: the first ARCH in HillDressing.rocks().
static func arch_cell() -> Vector2i:
	for cell: Vector2i in HillDressing.rocks():
		if HillDressing.rocks()[cell] == HillDressing.Rock.ARCH:
			return cell
	return ARCH_FALLBACK_CELL


## The mast's middle and the arch's middle, in metres.
static func mast_at() -> Vector2:
	return Terrain.RELAY


static func arch_at() -> Vector2:
	return Vector2(arch_cell())


## Half the arch's size along x and z, and its height, from HillDressing.
static func arch_half() -> Vector2:
	return HillDressing.rock_half_m(arch_cell())


static func arch_height_m() -> float:
	return HillDressing.ROCK_SIZE_M[HillDressing.Rock.ARCH].y


static func clutter_label(index: int) -> String:
	return "ArchClutter_%d" % index


## Half the clutter piece's footprint (a turned piece covers its widest reach).
static func clutter_half(index: int) -> Vector2:
	var size: Vector3 = CLUTTER[index]["size"]
	var reach: float = Vector2(size.x, size.z).length() * 0.5
	return Vector2.ONE * reach


static func clutter_at(index: int) -> Vector2:
	return arch_at() + (CLUTTER[index]["at"] as Vector2)


static func landmark_footprints() -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {
		"RelayMast": LandmarkDressing.footprint(mast_at(), Vector2.ONE * SatelliteRelay.TOWER_HALF_M),
		"ArchHill": LandmarkDressing.footprint(arch_at(), arch_half()),
	}
	for i: int in CLUTTER.size():
		out[clutter_label(i)] = LandmarkDressing.footprint(clutter_at(i), clutter_half(i))
	return out


func _ready() -> void:
	name = "RelayArchLandmarks"
	build(GameState.dug)
	cover(GameState.stone_pieces)
	GameState.terrain_changed.connect(func() -> void: settle(GameState.dug))
	GameState.stone_changed.connect(func() -> void: cover(GameState.stone_pieces))


## Builds the pieces, hidden where `dug` has dug under them, and covered by the
## stone last given to cover(). Builds again if called twice. The mast and arch
## hover pieces own no visuals (the relay and the rock are other nodes), so they stay
## put under this node; only the clutter hides on dig or stone.
func build(dug: Dictionary[Vector2i, int] = {}) -> void:
	for old: Node in [_landmarks, _mast, _arch]:
		if old != null:
			LandmarkDressing.release_hover(old)
			remove_child(old)
			old.queue_free()
	_landmarks = LandmarkDressing.new()
	_landmarks.name = "Landmarks"
	add_child(_landmarks)
	var feet: Dictionary[String, Rect2] = landmark_footprints()
	_mast = _hover_piece("RelayMast", mast_at())
	_build_mast(_mast)
	_arch = _hover_piece("ArchHill", arch_at())
	_build_arch(_arch)
	for i: int in CLUTTER.size():
		_build_clutter(_landmarks.place(clutter_label(i), feet[clutter_label(i)]), i)
	_seat_arch(dug)
	_landmarks.settle(dug)
	_landmarks.cover(_stone)


func settle(dug: Dictionary[Vector2i, int]) -> void:
	_seat_arch(dug)
	_landmarks.settle(dug)


func cover(pieces: Dictionary[Vector2i, int]) -> void:
	_stone = pieces
	_landmarks.cover(pieces)


func _hover_piece(label: String, at: Vector2) -> Node3D:
	var empty: Dictionary[Vector2i, int] = {}
	var piece := Node3D.new()
	piece.name = label
	piece.position = Vector3(at.x, Terrain.height(at, empty, true), at.y)
	add_child(piece)
	return piece


## A narrow box on the tower and a box round the dish, one hover name.
static func _build_mast(mast: Node3D) -> void:
	var half: float = SatelliteRelay.TOWER_HALF_M
	LandmarkDressing.add_hint(mast, MAST_HINT, AABB(
		Vector3(-half, 0.0, -half), Vector3(half * 2.0, SatelliteRelay.TOP_M, half * 2.0)))
	var dish := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * SatelliteRelay.DISH_HALF_M * 2.0
	dish.shape = box
	dish.position = SatelliteRelay.DISH_AT
	mast.get_node("HoverHint").add_child(dish)


static func _build_arch(arch: Node3D) -> void:
	var half: Vector2 = arch_half()
	LandmarkDressing.add_hint(arch, ARCH_HINT, AABB(
		Vector3(-half.x, 0.0, -half.y), Vector3(half.x * 2.0, arch_height_m(), half.y * 2.0)))


## The box stands on the rock's real base: HillDressing sits the rock on the lowest
## ground under it, less its sink, as `dug` leaves the ground.
func _seat_arch(dug: Dictionary[Vector2i, int]) -> void:
	var shape := _arch.get_node("HoverHint").get_child(0) as CollisionShape3D
	var base: float = HillDressing.lowest_under(arch_at(), arch_half(), dug) - HillDressing.SINK_M - _arch.position.y
	shape.position.y = base + arch_height_m() * 0.5


static func _build_clutter(piece: Node3D, index: int) -> void:
	var row: Dictionary = CLUTTER[index]
	var size: Vector3 = row["size"]
	var kind: String = row["kind"]
	if not CLUTTER_FILE.has(kind):
		return
	var nth: int = 0
	for i: int in index:
		if CLUTTER[i]["kind"] == kind:
			nth += 1
	var files: Array = CLUTTER_FILE[kind]
	var model: Node3D = LandmarkDressing.model(piece, files[nth % files.size()], 1.0)
	if model == null:
		return
	var bounds: AABB = _model_bounds(model)
	var fit: float = 1.0
	if bounds.size.x > 0.001 and bounds.size.z > 0.001:
		fit = minf(size.x / bounds.size.x, size.z / bounds.size.z)
	model.scale = Vector3.ONE * fit
	model.rotation_degrees.y = float(row["turn"])


## Local bounds of a freshly instanced model (scale still 1).
static func _model_bounds(root: Node3D) -> AABB:
	var merged := AABB()
	var first := true
	var pending: Array[Dictionary] = [{"node": root, "xf": Transform3D.IDENTITY}]
	while not pending.is_empty():
		var item: Dictionary = pending.pop_back()
		var node: Node = item["node"]
		var xf: Transform3D = item["xf"]
		var spatial := node as Node3D
		if spatial != null:
			xf = xf * spatial.transform
		var drawn := node as MeshInstance3D
		if drawn != null and drawn.mesh != null:
			var box: AABB = xf * drawn.mesh.get_aabb()
			merged = box if first else merged.merge(box)
			first = false
		for child: Node in node.get_children():
			pending.append({"node": child, "xf": xf})
	return merged
