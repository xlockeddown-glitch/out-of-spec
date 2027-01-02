class_name TankRoom
extends RefCounted
## Room for a tarantula (Ryan, 2026-12-22): the inside of her enclosure is 3 times her diagonal leg
## span, along the floor for one that lives on or in the ground, upright for one that lives in trees.
## The tank decides: settle() makes the spider the size her tank has room for.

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
	"pinktoe": Habit.TREE,  # Avicularia avicularia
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

## The homes, by how she lives: tools/voxgen/homes1246.py draws each in voxels that are stretched like
## this, so its round parts are round at this scale. By habit: ground, burrow, tree.
const SHAPES: Dictionary[Habit, String] = { Habit.GROUND: "ground", Habit.BURROW: "burrow", Habit.TREE: "tree" }
const STRETCH: Dictionary[Habit, Vector3] = {
	Habit.GROUND: Vector3(1.27, 1.04, 1.16),
	Habit.BURROW: Vector3(1.26, 1.1, 1.24),
	Habit.TREE: Vector3(1.1, 1.78, 1.1),
}
const HOME: String = "res://assets/voxels/home_%s_%s.glb"
## Inside a home, in its voxels: the floor's length, the headroom over it, its depth. Deep soil leaves a
## burrower less headroom.
const INSIDE := Vector3(12.0, 8.0, 8.0)
const INSIDE_DEEP := Vector3(12.0, 5.0, 8.0)
## How high the floor is, in voxels.
const FLOOR: float = 3.0
const FLOOR_DEEP: float = 6.0
## How wide a home is outside, in voxels.
const OUTSIDE: float = 13.66
## The dug burrow, in voxels: the middle of her bedroom's floor, and the middle of its mouth up on the
## surface. She goes between them by BURROW_WAY.
const BURROW_BED := Vector3(3.35, 1.5, 1.5)
const BURROW_MOUTH := Vector3(-1.35, 6.0, 1.5)
const BURROW_WAY: Array[Vector3] = [Vector3(0.9, 2.2, 1.5), Vector3(-1.2, 3.0, 1.5)]
## The surface right of the mouth, in voxels: where it begins.
const BURROW_BESIDE: float = 0.4
## The little light on the front of every home, from its middle, in metres of a stretched voxel.
const LIGHT_IN := Vector3(2.3, 0.94, 1.05)
## Where a ground spider stands, in shares of the inside from its middle: clear of the hide and the dish.
const STANDS_AT := Vector2(0.17, 0.1)
## A tree spider's slab of bark: how far right of the middle she sits on it, in shares of the inside, and
## how high. [PLACEHOLDER]
const CORK_X: float = 0.1
const PERCH: float = 0.5
## How near a corner one that sulks gets, in her leg spans.
const CORNER: float = 0.52


static func habit_of(species_id: String) -> Habit:
	return HABITS.get(species_id, Habit.GROUND)


## The air this species comes from: cold, dry or damp. Worked out from the care numbers it has in the
## data, with the two limits in data/spider_care.json.
static func climate_of(species_id: String) -> String:
	var record: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, species_id)
	if float(record.get("ideal_temp_c", INF)) <= SpiderCare.num("cold_to_c"):
		return "frost"
	return "desert" if float(record.get("ideal_humidity_pct", INF)) <= SpiderCare.num("dry_to_pct") else "jungle"


## Makes `tank` this species' own home: the shape for how it lives, the inside for its air. `deep` false
## gives a burrower the ground shape, where a second spider has room (PairingTank).
static func furnish(tank: ModelSlot, species_id: String, deep: bool = true) -> void:
	var habit: Habit = habit_of(species_id)
	if habit == Habit.BURROW and not deep:
		habit = Habit.GROUND
	var path: String = HOME % [SHAPES[habit], climate_of(species_id)]
	tank.scale = STRETCH[habit]
	if tank.model_path != path or not tank.has_model():
		tank.swap_model(path)
	DomePropArt.finish(tank)


static func is_deep(tank: ModelSlot) -> bool:
	return tank.model_path.get_file().begins_with("home_burrow")


static func is_tree(tank: ModelSlot) -> bool:
	return tank.model_path.get_file().begins_with("home_tree")


## Which of SHAPES this home has.
static func shape_of(tank: ModelSlot) -> String:
	return "burrow" if is_deep(tank) else "tree" if is_tree(tank) else "ground"


## Part of the cut soil of a home with a dug burrow, or of what stands on it. She is seen through the
## glass in there, so none of this is ever in front of her.
static func in_her_soil(shape: Node) -> bool:
	if not String(shape.name) in ["substrate", "hide", "plants", "decor"]:
		return false
	var above: Node = shape.get_parent()
	while above != null and not above is ModelSlot:
		above = above.get_parent()
	return above != null and is_deep(above as ModelSlot)


## The tank's inside in metres: length, headroom, depth.
static func inside(tank: ModelSlot) -> Vector3:
	return (INSIDE_DEEP if is_deep(tank) else INSIDE) * tank.scale.abs() * tank.model_scale


## A place given in the tank's own voxels, in the tank's parent.
static func spot(tank: ModelSlot, voxels: Vector3) -> Vector3:
	return tank.position + voxels * tank.scale.abs() * tank.model_scale


## Where the little light on its front shines, in the tank's parent.
static func light_at(tank: ModelSlot) -> Vector3:
	return spot(tank, Vector3(-INSIDE.x / 2.0, 0.0, INSIDE.z / 2.0)) + LIGHT_IN * tank.model_scale


## The way the rule measures it for this species, in metres.
static func room(tank: ModelSlot, species_id: String) -> float:
	var size: Vector3 = inside(tank)
	return size.y if habit_of(species_id) == Habit.TREE else size.x


static func floor_y(tank: ModelSlot) -> float:
	return (FLOOR_DEEP if is_deep(tank) else FLOOR) * tank.scale.y * tank.model_scale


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


## The right corner at the back, as far in as one of this leg span can sit. In a tree home the bark is
## there, so it is the one at the front.
static func corner(tank: ModelSlot, span: float) -> Vector3:
	var size: Vector3 = inside(tank)
	var side: float = 1.0 if is_tree(tank) else -1.0
	return tank.position + Vector3(size.x / 2.0 - span * CORNER, floor_y(tank), side * (size.z / 2.0 - span * CORNER))
