class_name MineProps
extends RefCounted
## Slice 557: the colony mine's rockfall and its shored arch, drawn round. Looks only: the solids that
## stop a player are ColonyMine's own.

const BARK := Color("#a17c5a")
const BARK_LIGHT := Color("#b08b67")
const BARK_DEEP := Color("#835f45")
const SAWN := Color("#ead6b2")
const SAWN_RING := Color("#bb9670")
const IRON := Color("#6f6a70")
const IRON_LIGHT := Color("#908a8e")
const RUST := Color("#8f5a42")
const GRIT := Color("#6a5147")
## Stained by the ore, but the rock of these walls.
const ROCKS: Array[Color] = [Color("#74564b"), Color("#7f604e"), Color("#604a43")]
const LOG_SIDES: int = 10

static var _heaps: Dictionary[String, ArrayMesh] = {}
static var _shapes: Dictionary[Vector2i, CaveRocks.Pile] = {}


# ------------------------------------------------------------------ logs

## A round log with the bark on, from `from` to `to`, its ends sawn. A `snapped` one ends in splinters.
static func timber(kit: RoundKit, from: Vector3, to: Vector3, radius: float, snapped: bool = false, rows_along: int = 5) -> void:
	var way: Vector3 = (to - from).normalized()
	var side: Vector3 = way.cross(Vector3.BACK if absf(way.z) < 0.7 else Vector3.RIGHT).normalized()
	var before: Transform3D = kit.frame
	kit.frame = before * Transform3D(Basis(side, way, side.cross(way)), from)
	var long: float = from.distance_to(to)
	var rows: Array[PackedVector3Array] = []
	for i: int in rows_along + 1:
		var row := PackedVector3Array()
		for j: int in LOG_SIDES:
			var turn: float = TAU * j / LOG_SIDES
			# Ridges in the bark, and a slow swell so that no log is a pipe. Never thicker than `radius`.
			var out: float = radius * (0.95 + 0.05 * sin(j * 2.4 + i * 0.5) - 0.035 * (1.0 + sin(i * 1.9 + turn)))
			row.append(Vector3(cos(turn) * out, long * i / rows_along, sin(turn) * out))
		rows.append(row)
	kit.skin(rows, [BARK, BARK_LIGHT, BARK, BARK, BARK_DEEP, BARK], true, RoundKit.MATTE, false, false, true)
	for i: int in rows_along / 3 + 1:  # Where the branches were.
		var turn: float = 1.1 + i * 2.2
		var y: float = long * (i + 0.6) / (rows_along / 3 + 1.3)
		var face := Vector3(cos(turn), 0, sin(turn))
		kit.ball(Vector3(radius * 0.24, radius * 0.75, radius * 0.6), BARK_DEEP, face * radius * 0.88 + Vector3.UP * y, Vector3(0, -rad_to_deg(turn), 0), 7)
		kit.ball(Vector3(radius * 0.14, radius * 0.34, radius * 0.26), SAWN_RING, face * radius * 0.96 + Vector3.UP * y, Vector3(0, -rad_to_deg(turn), 0), 6)
	_sawn(kit, radius, 0.0, -1.0)
	if snapped:
		_splinters(kit, radius, long)
	else:
		_sawn(kit, radius, long, 1.0)
	kit.frame = before


static func _sawn(kit: RoundKit, radius: float, y: float, out: float) -> void:
	var lip: float = minf(0.018, radius * 0.16) * out
	kit.lathe([Vector2(radius * 0.93, y - lip), Vector2(radius * 0.86, y + lip), Vector2(radius * 0.56, y + lip * 1.15),
		Vector2(radius * 0.42, y + lip * 1.15), Vector2(0, y + lip * 1.3)] as Array[Vector2], [BARK_DEEP, SAWN, SAWN_RING, SAWN],
		Vector3.ZERO, Vector3.ZERO, LOG_SIDES)


## Pale wood standing up out of the break, highest on one side.
static func _splinters(kit: RoundKit, radius: float, y: float) -> void:
	kit.lathe([Vector2(radius * 0.92, y - 0.01), Vector2(radius * 0.7, y + radius * 0.35), Vector2(0, y + radius * 0.5)] as Array[Vector2],
		[SAWN_RING, SAWN], Vector3.ZERO, Vector3.ZERO, LOG_SIDES)
	for i: int in 6:
		var turn: float = TAU * i / 6.0
		var high: float = radius * (1.1 + 0.8 * cos(turn - 0.6) + 0.3 * (i % 2))
		kit.can(radius * 0.36, radius * 0.07, high, SAWN if i % 2 == 0 else SAWN_RING, Vector3(cos(turn) * radius * 0.55, y - 0.01, sin(turn) * radius * 0.55),
			Vector3(sin(turn) * 9.0, 0, -cos(turn) * 9.0), 6)


# ------------------------------------------------------------------ the rockfall

## The heap a cave-in leaves, about a meter wide before it is scaled: grit, rocks in three sizes that
## lean on each other, a snapped prop and a rail the fall has bent.
static func rockfall(pile: Node3D) -> void:
	_heap(pile, "Grit", "grit", _grit)
	# Where each lies (x, height of its middle, z) and how wide it is.
	const BIG: Array[Vector4] = [Vector4(-0.17, 0.2, -0.12, 0.54), Vector4(0.25, 0.17, 0.04, 0.46), Vector4(0.03, 0.47, -0.08, 0.38)]
	for i: int in BIG.size():
		_heap(pile, "Boulder%d" % (i + 1), "boulder%d" % i, func(stones: CaveRocks.Pile) -> void:
			_lay(stones, _shape(i, CaveRocks.PLAIN), BIG[i], 0.0))
	_heap(pile, "Rocks", "rocks", func(stones: CaveRocks.Pile) -> void:
		const MIDDLE: Array[Vector4] = [Vector4(-0.36, 0.09, 0.2, 0.27), Vector4(0.06, 0.12, 0.3, 0.28), Vector4(0.42, 0.07, -0.24, 0.25),
			Vector4(-0.44, 0.08, -0.2, 0.23), Vector4(0.4, 0.07, 0.29, 0.21), Vector4(0.1, 0.09, -0.4, 0.26), Vector4(0.26, 0.4, 0.1, 0.2)]
		_scatter(stones, MIDDLE, CaveRocks.PLAIN))
	_heap(pile, "Stones", "stones", func(stones: CaveRocks.Pile) -> void:
		var small: Array[Vector4] = []
		for i: int in 13:
			var turn: float = TAU * (i + 0.7 * CaveRocks._pick(i, 81)) / 13.0
			var reach: float = 0.47 + 0.09 * CaveRocks._pick(i, 82)
			var wide: float = 0.08 + 0.06 * CaveRocks._pick(i, 83)
			small.append(Vector4(cos(turn) * reach, wide * 0.28, sin(turn) * reach * 0.88, wide))
		_scatter(stones, small, CaveRocks.SMALL))
	_snapped_prop(pile, "SnappedProp", Vector3(-0.5, 0.07, 0.36), Vector3(-0.2, 0.6, 0.16))
	_snapped_prop(pile, "PropEnd", Vector3(0.56, 0.07, 0.12), Vector3(0.22, 0.09, 0.44))
	RoundKit.node(pile, "BentRail", "mine_bent_rail", _bent_rail)


## Both are one mesh, 0.6 m long until it is laid from `from` to `to`.
static func _snapped_prop(pile: Node3D, node_name: String, from: Vector3, to: Vector3) -> void:
	var part: MeshInstance3D = RoundKit.node(pile, node_name, "mine_snapped_prop", func(kit: RoundKit) -> void:
		timber(kit, Vector3.ZERO, Vector3(0, 0.6, 0), 0.075, true, 3))
	var way: Vector3 = (to - from).normalized()
	var side: Vector3 = way.cross(Vector3.BACK).normalized()
	part.transform = Transform3D(Basis(side, way * (from.distance_to(to) / 0.6), side.cross(way)), from)


static func _heap(parent: Node3D, node_name: String, key: String, draw: Callable) -> void:
	if not _heaps.has(key):
		var stones := CaveRocks.Pile.new(GRIT)
		draw.call(stones)
		_heaps[key] = stones.mesh()
	var part := MeshInstance3D.new()
	part.name = node_name
	part.mesh = _heaps[key]
	parent.add_child(part)


## A low bank that runs out thin over the floor.
static func _grit(stones: CaveRocks.Pile) -> void:
	const AROUND: int = 24
	const RINGS: Array[Vector2] = [Vector2(0.02, 0.2), Vector2(0.24, 0.16), Vector2(0.42, 0.07), Vector2(0.55, 0.018), Vector2(0.6, -0.012)]
	const FACES_OUT: Array[float] = [0.0, 0.35, 0.65, 0.4, 0.2]
	for ring: int in RINGS.size():
		for i: int in AROUND:
			var turn: float = TAU * i / AROUND
			var reach: float = RINGS[ring].x * (0.94 + 0.06 * sin(turn * 3.0 + 1.0) + 0.04 * sin(turn * 5.0 + ring))
			stones.vertices.append(Vector3(cos(turn) * reach, RINGS[ring].y, sin(turn) * reach * 0.88))
			stones.normals.append(Vector3(cos(turn) * FACES_OUT[ring], 1.0, sin(turn) * FACES_OUT[ring]).normalized())
			stones.colors.append(GRIT.darkened(0.12 * CaveRocks._pick(i, ring)))
	for ring: int in RINGS.size() - 1:
		for i: int in AROUND:
			var a: int = ring * AROUND + i
			var b: int = ring * AROUND + (i + 1) % AROUND
			stones.indices.append_array([a, a + AROUND, b, b, a + AROUND, b + AROUND])


## A worn stone, `at.w` wide with its middle at `at`, its edges rubbed round.
static func _rock(stones: CaveRocks.Pile, key: int, at: Vector4, body: Color, steps: Array[float]) -> void:
	var faces := PackedVector3Array()
	for i: int in 6:
		var normal := Vector3.ZERO
		normal[i / 2] = 1.0 if i % 2 == 0 else -1.0
		normal += Vector3(CaveRocks._pick(key, i) - 0.5, CaveRocks._pick(key, i + 10) - 0.5, CaveRocks._pick(key, i + 20) - 0.5) * 0.7
		faces.append(CaveRocks._face(normal, 0.45 + 0.07 * CaveRocks._pick(key, i + 30)))
	for i: int in 5:
		var turn: float = TAU * (i + 0.6 * CaveRocks._pick(key, i + 40)) / 5.0
		faces.append(CaveRocks._face(Vector3(cos(turn), 0.35 + 0.7 * CaveRocks._pick(key, i + 50), sin(turn)), 0.45 + 0.06 * CaveRocks._pick(key, i + 60)))
	var size := Vector3(1.08, 0.86, 1.0) * at.w
	for i: int in faces.size():
		faces[i] /= size
	stones.stone(Vector3(at.x, at.y, at.z), size, faces, body, steps)


## One of three stones a meter wide. Working a stone out is what takes the time, so every stone of the
## heap is one of these, turned and scaled.
static func _shape(which: int, steps: Array[float]) -> CaveRocks.Pile:
	var key := Vector2i(which, steps.size())
	if not _shapes.has(key):
		_shapes[key] = CaveRocks.Pile.new(GRIT)
		_rock(_shapes[key], 21 + which, Vector4(0, 0, 0, 1), ROCKS[which], steps)
	return _shapes[key]


static func _lay(stones: CaveRocks.Pile, shape: CaveRocks.Pile, at: Vector4, turn: float) -> void:
	var way := Basis(Vector3.UP, turn)
	var first: int = stones.vertices.size()
	stones.vertices.append_array(Transform3D(way.scaled(Vector3.ONE * at.w), Vector3(at.x, at.y, at.z)) * shape.vertices)
	stones.normals.append_array(Transform3D(way, Vector3.ZERO) * shape.normals)
	stones.colors.append_array(shape.colors)
	for corner: int in shape.indices:
		stones.indices.append(first + corner)


static func _scatter(stones: CaveRocks.Pile, spots: Array[Vector4], steps: Array[float]) -> void:
	for i: int in spots.size():
		_lay(stones, _shape((i + 1) % 3, steps), spots[i], 1.0 + i * 1.9)


## Its foot is under the rocks; the fall has bent the rest up into the air.
static func _bent_rail(kit: RoundKit) -> void:
	var path: Array[Vector3] = RoundKit.curve([Vector3(0.1, 0.24, 0.02), Vector3(0.34, 0.4, -0.16), Vector3(0.5, 0.55, -0.3), Vector3(0.53, 0.76, -0.36)] as Array[Vector3], 4)
	# Head, web and foot, so that it reads as a rail and not as a pipe.
	const SECTION: Array[Vector2] = [Vector2(-0.024, 0.05), Vector2(0.024, 0.05), Vector2(0.028, 0.024), Vector2(0.01, 0.012), Vector2(0.01, -0.026),
		Vector2(0.045, -0.036), Vector2(0.045, -0.05), Vector2(-0.045, -0.05), Vector2(-0.045, -0.036), Vector2(-0.01, -0.026), Vector2(-0.01, 0.012), Vector2(-0.028, 0.024)]
	var rows: Array[PackedVector3Array] = []
	for i: int in path.size():
		var way: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var aside: Vector3 = way.cross(Vector3.UP).normalized()
		var up: Vector3 = aside.cross(way)
		var row := PackedVector3Array()
		for p: Vector2 in SECTION:
			row.append(path[i] + aside * p.x + up * p.y)
		rows.append(row)
	for last: int in [0, rows.size() - 1] as Array[int]:  # Shut the ends.
		var shut := PackedVector3Array()
		shut.resize(SECTION.size())
		shut.fill(path[0] if last == 0 else path[-1])
		rows.insert(0 if last == 0 else rows.size(), shut)
	kit.skin(rows, [IRON_LIGHT, IRON_LIGHT, IRON, IRON, RUST, IRON, RUST, IRON, RUST, IRON, IRON, IRON_LIGHT], true, RoundKit.MATTE, false, false, true)


# ------------------------------------------------------------------ the shored arch

## Two logs, a cap log and two lagging poles, held by iron. The way through stays as wide and as high as
## the square timbers left it.
static func shored_arch(arch: Node3D, span: float, height: float) -> void:
	var key: String = "mine_arch_%.2f_%.2f_" % [span, height]
	var cap_y: float = height + 0.108
	for side: int in [-1, 1] as Array[int]:
		var x: float = span * 0.5 * side
		var mark: String = "L" if side < 0 else "R"
		RoundKit.node(arch, "Shoe" + mark, "mine_shoe", func(kit: RoundKit) -> void:
			kit.lathe([Vector2(0, 0), Vector2(0.185, 0), Vector2(0.21, 0.02), Vector2(0.21, 0.06), Vector2(0.185, 0.085), Vector2(0.155, 0.1), Vector2(0.155, 0.19), Vector2(0.125, 0.205)] as Array[Vector2],
				[IRON, IRON, RUST, IRON_LIGHT, IRON, IRON, IRON_LIGHT], Vector3.ZERO, Vector3.ZERO, 14)
			for i: int in 4:
				kit.ball(Vector3(0.045, 0.035, 0.045), IRON_LIGHT, Vector3(cos(PI * (i * 0.5 + 0.25)) * 0.182, 0.088, sin(PI * (i * 0.5 + 0.25)) * 0.182), Vector3.ZERO, 6),
			Vector3(x, 0, 0))
		RoundKit.node(arch, "Post" + mark, key + "post", func(kit: RoundKit) -> void:
			timber(kit, Vector3(0, 0.04, 0), Vector3(0, height, 0), 0.13, false, 5),
			Vector3(x, 0, 0), Vector3(0, 70 * side, 0))
		# A strap runs up from the post and over the cap log.
		RoundKit.node(arch, "Strap" + mark, "mine_strap", func(kit: RoundKit) -> void:
			for y: float in [-0.16, -0.78] as Array[float]:
				kit.lathe([Vector2(0.12, y - 0.05), Vector2(0.142, y - 0.045), Vector2(0.15, y - 0.03), Vector2(0.15, y + 0.03), Vector2(0.142, y + 0.045), Vector2(0.12, y + 0.05)] as Array[Vector2],
					[IRON, RUST, IRON_LIGHT, IRON, IRON], Vector3.ZERO, Vector3.ZERO, 12)
			kit.lathe([Vector2(0.14, -0.045), Vector2(0.163, -0.04), Vector2(0.17, -0.025), Vector2(0.17, 0.025), Vector2(0.163, 0.04), Vector2(0.14, 0.045)] as Array[Vector2],
				[IRON, RUST, IRON_LIGHT, RUST, IRON], Vector3(0, 0.108, 0), Vector3(0, 0, 90), 12)
			for face: float in [-1.0, 1.0]:
				kit.box(Vector3(0.09, 0.3, 0.03), IRON, Vector3(0, -0.03, face * 0.15), Vector3.ZERO, 0.012, 0.012)
				kit.ball(Vector3(0.05, 0.05, 0.03), IRON_LIGHT, Vector3(0, -0.14, face * 0.168), Vector3.ZERO, 6),
			Vector3(x, height, 0))
		RoundKit.node(arch, "Brace" + mark, "mine_brace", func(kit: RoundKit) -> void:
			timber(kit, Vector3(-0.05, -0.58, 0), Vector3(-0.54, -0.035, 0), 0.09, false, 3),
			Vector3(x, height, 0), Vector3(0, 0 if side > 0 else 180, 0))
	RoundKit.node(arch, "Cap", key + "cap", func(kit: RoundKit) -> void:
		timber(kit, Vector3(-span * 0.5 - 0.26, cap_y, 0), Vector3(span * 0.5 + 0.26, cap_y, 0), 0.15, false, 6))
	for side: float in [-1.0, 1.0]:  # Two thin poles on top: the cap log again, drawn thinner.
		var pole: MeshInstance3D = RoundKit.node(arch, "Lagging%s" % ("Back" if side > 0.0 else "Front"), key + "cap", Callable())
		pole.transform = Transform3D(Basis.from_euler(Vector3(0, 0.0 if side > 0.0 else PI, 0)) * Basis.from_scale(Vector3(0.93, 0.47, 0.47)),
			Vector3(0, cap_y * 0.53 + 0.13, 0.14 * side))
