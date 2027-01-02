class_name LevelSpark
extends Node3D
## One level-up firework. A little rocket rises from over a figure's head and opens into the
## skill's own big thing, with its small ones moving round it. It follows the figure, always
## faces the camera, and frees itself. LevelUps says when and over whom; data/level_sparks.json
## says what each skill looks like. Nothing is saved or sent.
## Every size, time and count here and in the data is [PLACEHOLDER].

const TABLE: StringName = &"level_sparks"
## A level like any other, a tenth level, and the last one there is.
enum {PLAIN, TENTH, TOP}

## The middle of the burst is this far over the head, before `_size`.
const HIGH_M: float = 1.75
## Toward the camera, so that a roof or a rock near the figure never stands before it.
const NEARER_M: float = 10.0
## A burst is drawn for this many real pixels a metre, and made larger where there are fewer.
const SHARP_PX_PER_M: float = 76.0
const SIZES := Vector2(0.75, 2.8)
## No figure is taken to be taller than this. A banner on a rover is not its roof.
const TALLEST_M: float = 4.0
const STREAKS: int = 12
const STARS: int = 9
## Where the bursts of a tenth level and of the last one open, and when, as a share of the show.
const MORE: Array[Vector3] = [Vector3(-1.5, 0.75, 0.16), Vector3(1.5, 0.95, 0.3), Vector3(-1.9, -0.35, 0.46), Vector3(1.95, -0.25, 0.58)]
const HOP_M: float = 0.42
const HOP_S: float = 0.42
const BIG_SCALE: Array[float] = [1.0, 1.3, 1.5]
## With reduced effects the pictures stand still here in their moves and only come and go.
const STILL_AT: float = 0.55

var skill_id: String = ""
var tier: int = PLAIN
var calm: bool = false
var figure: Node3D
var camera: Camera3D
## Seconds since it began, and how long it runs in all.
var age_s: float = 0.0
var length_s: float = 0.0

var _rise_s: float = 0.0
var _top_m: float = 0.0
var _size: float = 1.0
var _flight: String = ""
var _move: String = ""
var _last := Vector3.ZERO
var _rocket := MeshInstance3D.new()
var _big := MeshInstance3D.new()
var _part: MeshInstance3D
var _crown: MeshInstance3D
var _small: MultiMesh
var _streaks: MultiMesh
var _stars: MultiMesh
var _luck: Array[Vector3] = []
## What hops, where it stood before, and where this put it last.
var _hopper: Node3D
var _hop_from := Vector3.ZERO
var _hop_last := Vector3.ZERO


static func record(skill: String) -> Dictionary:
	return DataManager.get_record(TABLE, StringName(skill), "sparks")


static func seconds(what: String) -> float:
	return float(DataManager.get_value(TABLE, "times/" + what, 1.0))


static func tier_of(from: int, level: int) -> int:
	if level >= GameState.max_skill_level():
		return TOP
	@warning_ignore("integer_division")
	return TENTH if level / 10 > from / 10 else PLAIN


static func colors_of(row: Dictionary) -> Array[Color]:
	var out: Array[Color] = []
	for code: String in row.get("colors", []):
		out.append(Color(code))
	return out


static func group_colors(skill: String) -> Array[Color]:
	return colors_of(DataManager.get_value(TABLE, "groups/" + GameState.skill_group(skill), {"colors": ["#ffffff", "#ffe066"]}))


## The skill's big thing and the part that moves, as meshes: [big, part or null].
static func big_meshes(skill: String) -> Array[ArrayMesh]:
	var row: Dictionary = record(skill)
	var colors: Array[Color] = colors_of(row)
	return [LevelSparkShapes.mesh(row["big"], colors), LevelSparkShapes.mesh(row["part"], colors) if row.has("part") else null]


## Every mesh the skill's firework is made of, built now so that the first one doesn't stutter.
static func warm(skill: String) -> void:
	big_meshes(skill)
	LevelSparkShapes.mesh(record(skill)["small"], colors_of(record(skill)))
	LevelSparkShapes.mesh("rocket", group_colors(skill))


static func make(skill: String, with_tier: int, over: Node3D, seen_by: Camera3D, draw_seed: int, short: bool = false, with_calm: bool = false) -> LevelSpark:
	var spark := LevelSpark.new()
	spark.name = "LevelSpark"
	spark.skill_id = skill
	spark.tier = with_tier
	spark.figure = over
	spark.camera = seen_by
	spark.calm = with_calm
	spark._rise_s = 0.0 if with_calm else seconds("rise_s")
	var show_s: float = seconds(["again_s" if short else "show_s", "tenth_s", "top_s"][with_tier])
	spark.length_s = spark._rise_s + show_s
	spark._build(draw_seed)
	return spark


func _build(draw_seed: int) -> void:
	top_level = true
	process_priority = 100  # after the figure and the camera have moved
	var row: Dictionary = record(skill_id)
	var colors: Array[Color] = colors_of(row)
	var group: Array[Color] = group_colors(skill_id)
	_move = row["move"]
	_flight = row["flight"]
	var rng := RandomNumberGenerator.new()
	rng.seed = draw_seed
	var meshes: Array[ArrayMesh] = big_meshes(skill_id)
	_show(_big, meshes[0], self)
	if meshes[1] != null:
		_part = MeshInstance3D.new()
		_show(_part, meshes[1], _big)
	_show(_rocket, LevelSparkShapes.mesh("rocket", group), self)
	var count: int = int(row["count"])
	for i: int in count:
		_luck.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
	var tints: Array[Color] = []
	for code: String in row.get("tints", ["#ffffff"]):
		tints.append(Color(code))
	_small = _many(LevelSparkShapes.mesh(row["small"], colors), count, tints)
	if not calm:
		_streaks = _many(LevelSparkShapes.mesh("streak", [Color.WHITE]), STREAKS * _bursts(), group)
		if tier > PLAIN:
			_stars = _many(LevelSparkShapes.mesh("little_star", [Color.WHITE]), STARS * _bursts(), [LevelSparkShapes.GOLD, LevelSparkShapes.WHITE, group[0]])
	if tier == TOP:
		_crown = MeshInstance3D.new()
		_show(_crown, LevelSparkShapes.mesh("crown", [LevelSparkShapes.GOLD, group[0]]), self)


func _bursts() -> int:
	return [1, 3, 5][tier]


static func _show(piece: MeshInstance3D, mesh: Mesh, under: Node) -> void:
	piece.mesh = mesh
	piece.material_override = LevelSparkShapes.material()
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	piece.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO)
	under.add_child(piece)


func _many(mesh: Mesh, count: int, tints: Array[Color]) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = count
	for i: int in count:
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))
		many.set_instance_color(i, tints[i % tints.size()])
	var view := MultiMeshInstance3D.new()
	view.multimesh = many
	view.material_override = LevelSparkShapes.material()
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	view.custom_aabb = AABB(Vector3.ONE * -6.0, Vector3.ONE * 12.0)
	add_child(view)
	return many


func _ready() -> void:
	_top_m = top_of(figure)
	_last = figure.global_position
	if tier > PLAIN and not calm:
		_hopper = _can_hop(figure)
		if _hopper != null:
			_hop_from = _hopper.position
			_hop_last = _hop_from
	_face()
	pose()


func _process(delta: float) -> void:
	age_s += delta
	if age_s >= length_s:
		queue_free()
		return
	_face()
	pose()


func _exit_tree() -> void:
	_land()


## How high the figure reaches over its own origin, from what is drawn of it: whichever body a
## player has, with a hat, or a rover. Names and other writing are not part of anyone.
static func top_of(body: Node3D) -> float:
	var top: float = 0.0
	var floor_y: float = body.global_position.y
	var left: Array[Node] = [body]
	while not left.is_empty():
		var node: Node = left.pop_back()
		if node is Node3D and not (node as Node3D).visible:
			continue
		if node is Node3D and node != body and (node as Node3D).top_level:
			continue
		left.append_array(node.get_children())
		var drawn: MeshInstance3D = node as MeshInstance3D
		if drawn == null or drawn.mesh == null:
			continue
		var box: AABB = drawn.global_transform * drawn.get_aabb()
		if box.end.y - floor_y <= TALLEST_M:
			top = maxf(top, box.end.y - floor_y)
	return top if top > 0.3 else 1.6


## The picture of this screen's own walker, if it stands free. A friend's is moved by what comes
## from their screen, and a moon walker's by its own hop, so those stay as they are.
static func _can_hop(body: Node3D) -> Node3D:
	var own: Walker = body as Walker
	if own == null or not own.is_on_floor() or own.model.speed_mps > 0.3 or not own.model.visible:
		return null
	return own.model


func _face() -> void:
	if is_instance_valid(figure) and figure.is_inside_tree():
		_last = figure.global_position
		if is_instance_valid(_hopper) and figure is Walker and (figure as Walker).model.speed_mps > 0.3:
			_land()
	if not is_instance_valid(camera):
		return
	var tall_px: float = get_tree().root.size.y if get_tree() != null else 1080.0
	var seen_m: float = camera.size
	var nearer: float = NEARER_M
	if camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		seen_m = 2.0 * camera.global_position.distance_to(_last) * tan(deg_to_rad(camera.fov * 0.5))
		nearer = minf(1.5, camera.global_position.distance_to(_last) * 0.2)
	_size = clampf(SHARP_PX_PER_M * seen_m / maxf(tall_px, 1.0), SIZES.x, SIZES.y)
	var turn: Basis = camera.global_basis.orthonormalized()
	global_transform = Transform3D(turn.scaled_local(Vector3.ONE * _size), _last + Vector3.UP * _top_m + turn.z * nearer)


## Puts every piece where it is at `age_s`.
func pose() -> void:
	var show_s: float = length_s - _rise_s
	var u: float = clampf((age_s - _rise_s) / show_s, 0.0, 1.0)
	_pose_rocket()
	_pose_hop()
	var middle := Vector3(0, HIGH_M + (0.45 if tier == TOP else 0.15 * tier), 0)
	var grand: float = BIG_SCALE[tier]
	# A longer show runs the same moves for longer; they are not slowed down.
	_big.visible = u > 0.0
	var big_at: Transform3D = LevelSparkMoves.big(_move, STILL_AT if calm else u)
	if calm:
		big_at = Transform3D(Basis.from_scale(Vector3.ONE * maxf(LevelSparkMoves.show(u), 0.0001)), Vector3.ZERO)
	_big.transform = Transform3D(Basis.from_scale(Vector3.ONE * grand), middle) * big_at
	if _part != null:
		_part.transform = LevelSparkMoves.part(_move, 0.97 if calm else u)
	var wide := Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + 0.16 * tier)), middle)
	for i: int in _small.instance_count:
		var at: Transform3D = small_at(i, u)
		_small.set_instance_transform(i, wide * at if u > 0.0 else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), middle))
	if _streaks != null:
		_pose_bursts(u, middle, show_s)
	if _crown != null:
		var drop: float = clampf((u - 0.22) / 0.16, 0.0, 1.0)
		_crown.transform = Transform3D(Basis(Vector3.BACK, 0.1 * sin(u * 20.0)).scaled_local(Vector3.ONE * maxf(0.9 * LevelSparkMoves.show(clampf((u - 0.2) / 0.8, 0.0, 1.0)), 0.0001)), middle + Vector3(big_at.origin.x, big_at.origin.y + 0.68, 0) * grand + Vector3(0, 0.3 + 1.0 * (1.0 - drop * drop), 0.3))


## Where one of the small things is, in the firework's own space.
func small_at(i: int, u: float) -> Transform3D:
	var at: Transform3D = LevelSparkMoves.small(_flight, i, _small.instance_count, STILL_AT if calm else u, _luck[i])
	if calm:
		at.basis = at.basis * maxf(LevelSparkMoves.show(u), 0.0001)
	return at


func _pose_rocket() -> void:
	var v: float = age_s / _rise_s if _rise_s > 0.0 else 1.0
	_rocket.visible = v < 1.0
	if _rocket.visible:
		var up: float = 1.0 - pow(1.0 - v, 2.0)
		_rocket.transform = Transform3D(Basis(Vector3.BACK, 0.25 * sin(v * 9.0)).scaled_local(Vector3.ONE * minf(1.0, v * 6.0 + 0.05) * (1.0 + 0.25 * tier)), Vector3(0.1 * sin(v * 9.0), 0.1 + up * (HIGH_M - 0.2), 0))


func _pose_bursts(u: float, middle: Vector3, show_s: float) -> void:
	for b: int in _bursts():
		var opens: Vector3 = Vector3.ZERO if b == 0 else MORE[b - 1]
		var v: float = clampf((u - opens.z) * show_s / 0.6, 0.0, 1.0)
		var fall: float = clampf((u - opens.z) * show_s / 1.15, 0.0, 1.0)
		var at: Vector3 = middle + Vector3(opens.x, opens.y, -0.5)
		var reach: float = 1.0 if b == 0 else 0.6
		var far: float = 1.0 - pow(1.0 - v, 3.0)
		for i: int in STREAKS:
			var way: float = TAU * (i + 0.5 * (b % 2)) / STREAKS
			var size: float = reach * sin(clampf(v, 0.0, 1.0) * PI) * (1.0 if i % 2 == 0 else 0.7)
			var out := Vector3(sin(way), cos(way), 0)
			_streaks.set_instance_transform(b * STREAKS + i, Transform3D(Basis(Vector3.BACK, -way).scaled_local(Vector3.ONE * maxf(size, 0.0001)), at + out * reach * (0.35 + 1.5 * far)))
		for i: int in STARS if _stars != null else 0:
			var way: float = TAU * (i + 0.3 * b) / STARS
			var size: float = reach * 1.15 * LevelSparkMoves.show(fall, 0.2, 0.3)
			var spot: Vector3 = Vector3(sin(way), cos(way), 0) * reach * (0.5 + 1.6 * (1.0 - pow(1.0 - fall, 2.0))) + Vector3(0, -1.1 * fall * fall, 0)
			_stars.set_instance_transform(b * STARS + i, Transform3D(Basis(Vector3.BACK, fall * 5.0 * (1.0 if i % 2 == 0 else -1.0)).scaled_local(Vector3.ONE * maxf(size, 0.0001)), at + spot + Vector3(0, 0, 0.1)))


## Two small hops for joy. Only the picture of the figure moves, and it always comes back.
func _pose_hop() -> void:
	if _hopper == null:
		return
	if not is_instance_valid(_hopper) or not _hopper.position.is_equal_approx(_hop_last):
		_hopper = null  # someone else moves it now, so it is theirs
		return
	var v: float = (age_s - _rise_s) / HOP_S
	if v >= (3.0 if tier == TOP else 2.0):
		_land()
	elif v > 0.0:
		_hopper.position = _hop_from + Vector3.UP * HOP_M * sin(fmod(v, 1.0) * PI)
		_hop_last = _hopper.position


func _land() -> void:
	if is_instance_valid(_hopper) and _hopper.position.is_equal_approx(_hop_last):
		_hopper.position = _hop_from
	_hopper = null
