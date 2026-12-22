class_name TankRoom
extends RefCounted
## Room for a tarantula (Ryan, 2026-12-22): the inside of her enclosure is 3 times her diagonal leg
## span, along the floor for one that lives on or in the ground, upright for one that lives in trees.
## The tank decides: settle() makes the spider the size her tank has room for, in either look.

enum Habit { GROUND, BURROW, TREE }

const SPANS: float = 3.0
## A little more than the rule asks, for a leg that is not quite straight.
const SPARE: float = 1.02

## How each species lives. The real ones, and the two morphs of real ones, as those live in the wild.
const HABITS: Dictionary[String, Habit] = {
	"curlyhair": Habit.GROUND,  # Tliltocatl albopilosus
	"mexican_redknee": Habit.GROUND,  # Brachypelma hamorii
	"brazilian_black": Habit.GROUND,  # Grammostola pulchra
	"cobalt_sentinel": Habit.BURROW,  # Cyriopagopus lividus
	"tin_can_drifter": Habit.GROUND,  # a Curlyhair morph
	"frostline_ember_knee": Habit.GROUND,  # a Redknee morph
	# Not real, so this is the game's own choice. [PLACEHOLDER]
	"terracotta_knee": Habit.GROUND,
	"banded_regolith_runner": Habit.GROUND,
	"brass_glint_reticle": Habit.GROUND,
	"low_g_titan_carapace": Habit.GROUND,
	"basalt_thermal_vent": Habit.BURROW,
	"crystal_weaver": Habit.TREE,
	"orbital_silk_spinner": Habit.TREE,
	"rime_carapace_spinner": Habit.TREE,
}

## Inside each tank model, in its voxels: the floor's length, the headroom over it, its depth.
const INSIDE: Dictionary[String, Vector3] = {
	"terrarium.glb": Vector3(12.0, 8.0, 8.0),
	"sentinel_crib.glb": Vector3(10.0, 6.0, 8.0),
}
## How high the floor is in both, in voxels.
const FLOOR: float = 3.0
## Where a ground spider stands, in shares of the inside from its middle: clear of the hide and the dish.
const STANDS_AT := Vector2(0.17, 0.1)
## A tree spider's slab of cork: how far right of the middle, how tall and how wide, in shares of the
## inside, and how high on it she sits. [PLACEHOLDER]
const CORK_X: float = 0.1
const CORK_TALL: float = 0.8
const CORK_WIDE: float = 0.36
const PERCH: float = 0.5
const CORK_COLOR := Color(0.78, 0.6, 0.4)
## How near a corner one that sulks gets, in her leg spans.
const CORNER: float = 0.52


static func habit_of(species_id: String) -> Habit:
	return HABITS.get(species_id, Habit.GROUND)


## The tank's inside in metres: length, headroom, depth.
static func inside(tank: ModelSlot) -> Vector3:
	return INSIDE.get(tank.model_path.get_file(), INSIDE["terrarium.glb"]) * tank.scale.abs() * tank.model_scale


## The way the rule measures it for this species, in metres.
static func room(tank: ModelSlot, species_id: String) -> float:
	var size: Vector3 = inside(tank)
	return size.y if habit_of(species_id) == Habit.TREE else size.x


static func floor_y(tank: ModelSlot) -> float:
	return FLOOR * tank.scale.y * tank.model_scale


## The longest line from foot to foot across a spider that stands flat, in metres of its parent.
static func leg_span(spider: Node3D) -> float:
	var feet := PackedVector2Array()
	for part: Node in spider.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh.mesh == null:
			continue
		var out: Transform3D = mesh.transform
		var up: Node = mesh.get_parent()
		while up != spider:
			out = (up as Node3D).transform * out
			up = up.get_parent()
		for corner: Vector3 in spider.transform * out * mesh.mesh.get_faces():
			feet.append(Vector2(corner.x, corner.z))
	var longest: float = 0.0
	var around: PackedVector2Array = Geometry2D.convex_hull(feet)
	for a: Vector2 in around:
		for b: Vector2 in around:
			longest = maxf(longest, a.distance_to(b))
	return longest


## Makes `spider` the size this tank has room for.
static func settle(spider: Node3D, tank: ModelSlot, species_id: String) -> void:
	var span: float = leg_span(spider)
	if span > 0.0:
		spider.scale *= room(tank, species_id) / (SPANS * SPARE) / span


## Where she stands, or for a tree spider where she sits on the front of her cork.
static func home(tank: ModelSlot, species_id: String) -> Vector3:
	var size: Vector3 = inside(tank)
	if habit_of(species_id) == Habit.TREE:
		return tank.position + Vector3(size.x * CORK_X, floor_y(tank) + size.y * PERCH, 0.0)
	return on_the_floor(tank)


static func on_the_floor(tank: ModelSlot) -> Vector3:
	var size: Vector3 = inside(tank)
	return tank.position + Vector3(size.x * STANDS_AT.x, floor_y(tank), size.z * STANDS_AT.y)


## The back right corner, as far in as one of this leg span can sit.
static func corner(tank: ModelSlot, span: float) -> Vector3:
	var size: Vector3 = inside(tank)
	return tank.position + Vector3(size.x / 2.0 - span * CORNER, floor_y(tank), span * CORNER - size.z / 2.0)


## A slab of cork bark, upright behind her: three plain boards, not quite in line.
static func cork(tank: ModelSlot) -> Node3D:
	var size: Vector3 = inside(tank)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = CORK_COLOR
	bark.roughness = 1.0
	var slab := Node3D.new()
	slab.name = "Cork"
	slab.position = home(tank, "crystal_weaver") - Vector3(0.0, size.y * PERCH, 0.0)
	var wide: float = size.x * CORK_WIDE / 3.0
	for i: int in 3:
		var board := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(wide, size.y * CORK_TALL * [0.9, 1.0, 0.82][i], size.z * [0.08, 0.1, 0.07][i])
		board.mesh = box
		board.material_override = bark
		# Flush at the front, where she sits.
		board.position = Vector3(wide * (i - 1), box.size.y / 2.0, -box.size.z / 2.0)
		slab.add_child(board)
	return slab
