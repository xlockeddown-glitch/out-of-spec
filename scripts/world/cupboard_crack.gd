class_name CupboardCrack
extends Node3D
## The outcrop by the Groundfall camp (slice 606): beds of rock that lean out of the ground, a crack on
## the camp's side and a hole on top with a rope. It shows how far the crack is open, and nothing else.
## Every place that needs the site reads it here. Sizes and tints are [PLACEHOLDER].

const CENTER := Vector2(-100, -9)
const HALF := Vector2(6, 5)
const MOUTH := CENTER + Vector2(4.45, 0)
const ROPE := CENTER + Vector2(-4.45, 0)
const FRONT := MOUTH + Vector2.RIGHT * 1.35
const BACK := ROPE + Vector2.LEFT * 1.35
## The kept ground. Tests move it away to see what the seeds put out without it.
static var _foot := Rect2(CENTER - HALF, HALF * 2)
static var _cells: Dictionary[Vector2i, bool] = {}


static func footprint() -> Rect2:
	return _foot


static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"CupboardCrack": footprint()}


static func covers(at: Vector2, radius: float) -> bool:
	return at.distance_to(at.clamp(_foot.position, _foot.end)) <= radius


static func cells() -> Dictionary[Vector2i, bool]:
	if _cells.is_empty():
		SurfaceScatter._mark_box(_cells, _foot.get_center(), _foot.size * 0.5 - Vector2.ONE * 0.001)
	return _cells


static func on_footprint(cell: Vector2i) -> bool:
	return cells().has(cell)


# --- The rock ----------------------------------------------------------------------

const ROCK: Array[Color] = [Color("#8f5648"), Color("#b87558"), Color("#a3624f"), Color("#cf8f69"), Color("#e2ab7e")]
const CRUST := Color("#f0dcb8")
const INK := Color("#2b1d2c")
const DRIFT := Color("#b4694c")
const MOSS := Color("#8fae5a")
const CORD := Color("#f1c477")
## The rock's half width and depth at the ground, m.
const REACH := Vector2(4.2, 3.25)
## How much of that each bed keeps, and how thick a bed is.
const BEDS: Array[float] = [1.0, 0.94, 0.85, 0.71, 0.5]
const BED_M: float = 0.68
## Each bed lies this much nearer the camp than the one below, so the crack's side is a cliff, m.
const LEAN_M: float = 0.26
const NOTCH_M: float = 1.5
const SIDES: int = 52
const STRIP_Y: float = 2.1
const STRIP_Z: float = 1.25

var _body := StaticBody3D.new()
var _drawn: MeshInstance3D
var _strip := SilkStrip.new()
var _settle: int = UmbraCamp.SETTLE_FRAMES
var width: float = 0.0


static func build() -> CupboardCrack:
	var rock := CupboardCrack.new()
	rock.name = "CupboardCrack"
	rock.position = ClaimPatch.ground(CENTER)
	rock._body.name = "Solid"
	rock._body.collision_layer = 0  # _physics_process() turns it on.
	rock.add_child(rock._body)
	rock._stones()
	rock._hang_strip()
	rock.refresh()
	return rock


func _ready() -> void:
	GameState.groundfall_changed.connect(refresh)
	GameState.side_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var gap: float = 1.35 if AiringCupboard.is_open(GameState) else (0.17 if VoteCase.stage_of(GameState) == "settled" else 0.05)
	_strip.visible = VoteCase.stage_of(GameState) == "settled"
	if width == gap:
		return
	if width > 0.1 and gap > width and is_inside_tree() and not GameSettings.reduced_effects():
		_puff()  # The crowbar has just been at it.
	width = gap
	if _drawn:
		_drawn.free()
	for child: Node in _body.get_children():
		child.free()
	var st: SurfaceTool = UmbraCamp._begin()
	var rings: Array[PackedVector3Array] = _rings()
	for i: int in rings.size() - 1:
		_band(st, rings[i], rings[i + 1], DRIFT if i == 0 else ROCK[(i - 1) / 4])
	var top: PackedVector3Array = rings[-1]
	var crown: Vector3 = _tilt(Vector3(BEDS.size() * LEAN_M, BEDS.size() * BED_M + 0.16, 0))
	for i: int in top.size():
		UmbraCamp._tri(st, crown, top[i], top[(i + 1) % top.size()], ROCK[-1])
	_rope(st)
	_drawn = UmbraCamp._finish(self, st, "Strata")
	var paint: StandardMaterial3D = _drawn.material_override.duplicate()
	paint.cull_mode = BaseMaterial3D.CULL_BACK
	_drawn.material_override = OccluderFade.convert_material(paint)
	_solids(rings)


# --- The rock's form ---------------------------------------------------------------

## The outline of one bed at `angle`, 0 toward the camp: lobes all beds share, and some of its own.
static func _outline(bed: int, angle: float, grow: float) -> Vector2:
	var oval: float = pow(pow(absf(cos(angle)) / REACH.x, 2.3) + pow(absf(sin(angle)) / REACH.y, 2.3), -1.0 / 2.3)
	var lobes: float = 0.055 * sin(3.0 * angle + 0.7) + 0.045 * sin(5.0 * angle + 2.0) + 0.025 * sin(9.0 * angle)
	var own: float = 0.035 * sin(4.0 * angle + bed * 1.7) + 0.022 * sin(11.0 * angle + bed * 2.3)
	return Vector2.from_angle(angle) * oval * (1.0 + lobes + own) * BEDS[bed] * grow + Vector2(bed * LEAN_M, 0)


## The beds rise toward the camp.
static func _tilt(at: Vector3) -> Vector3:
	return Vector3(at.x, at.y * (1.0 + 0.045 * at.x), at.z)


## The rock from its foot to its top, one ring of points per level. Each ring starts on the crack's
## south lip, runs round the rock to the north lip, and ends with two points deep in the crack.
func _rings() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = [_ring(0, -0.35, 1.17)]
	for bed: int in BEDS.size():
		var low: float = bed * BED_M
		# Hollow at the foot, full in the middle, rounded off on top.
		out.append(_ring(bed, low + (0.1 if bed == 0 else 0.0), 0.965))
		out.append(_ring(bed, low + 0.2, 1.0))
		out.append(_ring(bed, low + BED_M - 0.17, 0.995))
		out.append(_ring(bed, low + BED_M, 0.94))
	return out


func _ring(bed: int, y: float, grow: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var capped: bool = bed == BEDS.size() - 1
	var half: float = 0.02 if capped else width * 0.5 * (1.0 - 0.21 * bed)
	var seam: float = 0.13 * sin(y * 2.6)
	var front: float = _outline(bed, 0.0, grow).x
	var rim: float = (half + 0.2) / front
	out.append(Vector3(front, y, seam + half))
	for i: int in SIDES + 1:
		var at: Vector2 = _outline(bed, lerpf(rim, TAU - rim, i / float(SIDES)), grow)
		var near: float = maxf(0.0, 1.0 - absf(at.y) / 1.6) if at.x > 0.0 else 0.0
		out.append(Vector3(at.x, y, at.y + seam * near))
	out.append(Vector3(front, y, seam - half))
	var deep: float = front - (0.05 if capped else NOTCH_M)
	out.append(Vector3(deep, y, seam - half * 0.6))
	out.append(Vector3(deep, y, seam + half * 0.6))
	for i: int in out.size():
		out[i] = _tilt(out[i])
	return out


## The skin between two rings: dark in the crack, a pale crust on its lips, the bed's color elsewhere.
func _band(st: SurfaceTool, low: PackedVector3Array, high: PackedVector3Array, tint: Color) -> void:
	var count: int = low.size()
	for i: int in count:
		var next: int = (i + 1) % count
		var paint: Color = tint
		if tint != ROCK[-1]:
			if i >= count - 3:
				paint = INK
			elif i == 0 or i == count - 4:
				paint = CRUST if tint != DRIFT else tint
		UmbraCamp._tri(st, low[i], low[next], high[next], paint)
		UmbraCamp._tri(st, low[i], high[next], high[i], paint)


## Out of the hole on top and down the far side, bed by bed.
func _rope(st: SurfaceTool) -> void:
	var hole: Vector3 = _tilt(Vector3(0.5, BEDS.size() * BED_M + 0.03, 0))
	UmbraCamp._tube(st, hole, hole + Vector3.UP * 0.12, Vector2(0.62, 0.5), INK, 14)
	var cord: Array[Vector3] = [hole + Vector3.UP * 0.14, hole + Vector3(-0.7, 0.24, 0)]
	for bed: int in range(BEDS.size() - 1, -1, -1):
		var edge: Vector2 = _outline(bed, PI, 1.0)
		cord.append(_tilt(Vector3(edge.x - 0.06, bed * BED_M + BED_M - 0.06, edge.y)))
	cord.append(Vector3(cord[-1].x - 0.05, 0.3, 0.05))
	for i: int in cord.size() - 1:
		UmbraCamp._tube(st, cord[i], cord[i + 1], Vector2.ONE * 0.055, CORD)
	for at: Vector3 in [cord[-1], cord[3], cord[5]]:
		UmbraCamp._tube(st, at, at + Vector3.UP * 0.17, Vector2.ONE * 0.11, CORD)


## Ferro's strip of silk (slice 607), on a peg in the third bed, one step to the side of the mouth.
func _hang_strip() -> void:
	var angle: float = 0.0
	while _outline(2, angle, 1.0).y < STRIP_Z:
		angle += 0.01
	_strip.position = Vector3(_outline(2, angle, 1.0).x + SilkStrip.PEG_M - 0.06, STRIP_Y, STRIP_Z)
	add_child(_strip)


## A short puff of dust at the mouth.
func _puff() -> void:
	var dust := CPUParticles3D.new()
	dust.name = "Puff"
	var grain := SphereMesh.new()
	grain.radius = 0.11
	grain.height = 0.22
	grain.radial_segments = 6
	grain.rings = 3
	grain.material = TunnelLook.flat_mat(CRUST)
	dust.mesh = grain
	dust.amount = 18
	dust.lifetime = 0.9
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.direction = Vector3(1, 0.5, 0)
	dust.spread = 40.0
	dust.initial_velocity_min = 0.8
	dust.initial_velocity_max = 2.0
	dust.gravity = Vector3.DOWN * 1.6
	dust.scale_amount_min = 0.4
	dust.position = Vector3(MOUTH.x - CENTER.x, 0.7, 0)
	add_child(dust)
	dust.finished.connect(dust.queue_free)
	dust.emitting = true


## Fallen stones, most of them below the cliff, and moss where the warm air comes out.
func _stones() -> void:
	var poses: Array[Transform3D] = []
	var tints: Array[Color] = []
	for i: int in 34:
		var angle: float = i * 2.4 if i % 3 else (1.0 if i % 2 else -1.0) * (0.42 + 0.035 * i)
		var moss: bool = i % 3 == 0 and i < 24
		var size: float = 0.24 + 0.09 * ((i * 7) % 5)
		var at: Vector2 = _outline(0, angle, 1.03 + 0.024 * ((i * 5) % 6))
		var turn: Basis = Basis(Vector3.UP, i * 1.9) * Basis.from_scale(Vector3(size * 1.3, size * (0.55 if moss else 0.85), size))
		poses.append(Transform3D(turn, ClaimPatch.ground(CENTER + at) - position + Vector3.UP * size * 0.08))
		tints.append(MOSS.lightened(0.05 * (i % 4)) if moss else ROCK[i % 4])
	add_child(pebbles("Stones", poses, tints))


## Many of CrawlGround's rounded stones in one draw.
static func pebbles(called: String, poses: Array[Transform3D], tints: Array[Color]) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = CrawlGround.pebble()
	many.instance_count = poses.size()
	for i: int in poses.size():
		many.set_instance_transform(i, poses[i])
		many.set_instance_color(i, tints[i])
	var out := MultiMeshInstance3D.new()
	out.name = called
	out.multimesh = many
	return out


## Each bed in wedges, from its middle to its drawn outline, and a plug behind the crack.
func _solids(rings: Array[PackedVector3Array]) -> void:
	for bed: int in BEDS.size():
		var heart := Vector3(bed * LEAN_M, 0, 0)
		var step: int = 2 if bed < 3 else 6  # Close to the outline as high as a walker is.
		for wedge: int in (SIDES + 2) / step:
			var points := PackedVector3Array([_tilt(heart + Vector3.UP * bed * BED_M), _tilt(heart + Vector3.UP * (bed + 1) * BED_M)])
			for level: int in range(bed * 4 + 1, bed * 4 + 5):
				for i: int in range(wedge * step, (wedge + 1) * step + 1):
					points.append(rings[level][mini(i, SIDES + 2)])
					if level == 1:
						points.append(points[-1] + Vector3.DOWN * 0.45)
			var hull := ConvexPolygonShape3D.new()
			hull.points = points
			_solid(hull, Vector3.ZERO)
	var plug := BoxShape3D.new()
	plug.size = Vector3(2.6, 3.0, 1.0)
	_solid(plug, Vector3(1.45, 1.4, 0))


func _solid(shape: Shape3D, at: Vector3) -> void:
	var part := CollisionShape3D.new()
	part.shape = shape
	part.position = at
	_body.add_child(part)


## The rock turns solid once no rover or player is inside it, so an old save can't trap anyone.
## Whoever stays inside keeps it soft on this screen only, and can walk out at any time.
func _physics_process(_delta: float) -> void:
	_settle -= 1
	if _settle > 0:
		return
	# The farm walker is on layer zero, invisible to a shape query.
	for pose: Array in CoopWalkers.out.values():
		var at: Vector3 = CoopWalkers.spot(pose) - global_position
		if absf(at.x) < REACH.x + 0.8 and absf(at.z) < REACH.y + 0.9:
			return
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.exclude = [_body.get_rid()]
	for shape: CollisionShape3D in _body.get_children():
		ask.shape = shape.shape
		ask.transform = shape.global_transform
		for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(ask):
			if not hit.collider is StaticBody3D:
				return
	_body.collision_layer = 1
	set_physics_process(false)
