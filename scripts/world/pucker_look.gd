class_name PuckerLook
extends RiverLook
## Pucker Lake as drawn (slices 480 and 481): the bed, one still sheet of water, the
## lifeguard's beach, the swimmers and what each of the eight stages adds. Only drawn:
## the stage comes from PuckerLake, and what a stage looks like from data/pucker.json.
## Every number here is a [PLACEHOLDER].

const RUST := Color(0.55, 0.23, 0.10, 0.6)
const RAFT_DROP_S: float = 3.0
const SIDES: int = 64
const CHANGE_S: float = 4.0
## A change is played for a player this near the middle of the lake; farther off it is made at once.
const NEAR_M: float = 40.0
const START_SCALE: float = 0.02
const BED_LIFT_M: float = 0.02
## The bed's color runs out between these shares of the way from the middle to the shore.
const BED_FADE := Vector2(1.0, 1.12)
const CLICK_LAYER: int = 8

## The beach, on PAD_SOUTH. Everything looks south, where players come from.
const CHAIR_AT := Vector2(92.5, -81.3)
const HUT_AT := Vector2(90.4, -81.3)
const TOWEL_AT := Vector2(94.7, -81.0)
const SIGN_AT := Vector2(89.4, -79.3)
const CHAIR_SOLID := Vector3(1.7, 3.6, 2.0)
const CLICK_SIZE := Vector3(1.9, 3.9, 2.2)
## How far Odile turns in her chair to look at somebody.
const TURN_MOST: float = 0.35
const TURN_RATE: float = 4.0
## This near the way she is to face, radians, the turn is done.
const TURN_DONE: float = 0.005
## Her name and mood stand this much higher than on other people, clear of the chair's umbrella.
const TAG_LIFT_M: float = 1.0
## The stage's word over the hut, big enough for the farm's camera.
const WORD_UP_M: float = 2.3

## The North Drain, on PAD_WEST.
const HEADWALL_AT := Vector2(70.0, -94.9)
const PAN_AT := Vector2(71.3, -92.85)
const FAN_AT := Vector2(68.7, -92.5)
const DRUM_AT := Vector2(76.8, -91.2)

const NORTH_MOUTH := Vector2(92.0, -100.0)
const BLUE_M: float = 3.4
const BLUE := Color(0.16, 0.50, 0.95, 0.8)
const FLOATS_AT: Array[Vector2] = [Vector2(86.1, -87.3), Vector2(92.0, -87.3), Vector2(97.9, -87.3)]
const RAFT_AT := Vector2(95.6, -92.6)
const BUOYS_AT: Array[Vector2] = [
	Vector2(86.4, -94.2), Vector2(90.0, -93.2), Vector2(92.2, -89.3), Vector2(93.5, -96.2), Vector2(100.0, -94.6),
]
const REFUGE_AT := Vector2(83.2, -92.0)
const REFUGE_M: float = 1.2
const REFUGE_RING_M: float = 1.45
const REFUGE_FLOATS: int = 14
const DOCK_AT := Vector2(85.55, -88.7)
const DOCK_UP_M: float = -0.45
const UMBRELLAS_AT: Array[Vector2] = [Vector2(98.9, -84.2), Vector2(102.0, -86.5)]
const LILIES_AT: Array[Vector2] = [Vector2(97.5, -97.0), Vector2(85.8, -86.1)]
## Where clumps stand in the shallows, in degrees round the shore (0 is east, 90 is south).
const REEDS_DEG: Array[float] = [-50.0, -42.0, -34.0, -20.0, 14.0, 215.0]
const CATTAILS_DEG: Array[float] = [-140.0, -132.0, -124.0, 24.0]
const SHALLOWS: float = 0.95
const FLOWERS_DEG: Array[float] = [-65.0, -45.0, -28.0, -15.0, 15.0, 120.0, 135.0, 165.0, 200.0, 222.0, 240.0]
const FLUFF_PIECES: int = 16

## What floats sits this far below the water line.
const DIPS: Dictionary[String, float] = {"float_line": 0.05, "buoy": 0.12, "raft": 0.2}

const REED := Color("#6fa04a")
const CATTAIL := Color("#4f7a38")
const CATTAIL_HEAD := Color("#5c3a21")
const LILY := Color("#3f8f4c")
const BLOOM := Color("#f7d6e0")
const FLUFF := Color("#f6faf9")
const PILE := Color("#7a5a3c")
const FLOAT_RED := Color("#d8432e")
const FLOAT_WHITE := Color("#f4ead8")
const PETALS: Array[Color] = [Color("#f7c844"), Color("#f28ca6"), Color("#a9c9ff")]


static func add_to(parent: Node3D, is_soft: bool, stage: int = 0, features: Variant = null) -> void:
	_tile(parent, Rect2i(), "PuckerRings", _rings)
	_stones(parent)
	var view := View.new()
	view.name = "PuckerView"
	view.soft_look = is_soft
	parent.add_child(view)
	view.setup(parent, stage, features)


# --- Water, bed and shore -------------------------------------------------------------

## A stage's colors: the water's edge, its middle, and the bed.
static func colors_of(stage: int) -> Array[Color]:
	var row: Dictionary = PuckerCase.stage_row(stage)
	var shallow := Color(str(row.get("shallow", "#d94d1a")))
	var deep := Color(str(row.get("deep", "#9f1d0f")))
	shallow.a = float(row.get("alpha_shallow", 0.5))
	deep.a = float(row.get("alpha_deep", 0.68))
	return [shallow, deep, Color(str(row.get("bed_color", "#7a2c1c")))]


## The still sheet at the water line: a smooth ellipse in the cute look, squares in the standard one.
static func _sheet_of(is_soft: bool, shallow: Color, deep: Color) -> ArrayMesh:
	return _smooth(shallow, deep) if is_soft else _squares(shallow, deep)


## Four corners in order round the square.
static func _quad(tool: SurfaceTool, at: PackedVector2Array, y: PackedFloat32Array, colors: PackedColorArray) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		tool.set_normal(Vector3.UP)
		tool.set_color(colors[i])
		tool.add_vertex(Vector3(at[i].x, y[i], at[i].y))


static func _finish(tool: SurfaceTool, priority: int = 0) -> ArrayMesh:
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 1.0
	look.render_priority = priority
	return _with_material(tool.commit(), look)


static func _level() -> PackedFloat32Array:
	var level := PackedFloat32Array()
	level.resize(4)
	level.fill(PuckerLake.WATER_LEVEL_M)
	return level


static func _squares(shallow: Color, deep: Color) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size: float = VoxelWater.COLUMN_M
	var first: Vector2 = PuckerLake.CENTER - PuckerLake.RADII
	for z: int in int(PuckerLake.RADII.y * 2.0 / size):
		for x: int in int(PuckerLake.RADII.x * 2.0 / size):
			var low: Vector2 = first + Vector2(x, z) * size
			var middle: Vector2 = low + Vector2.ONE * size * 0.5
			var nearest: Vector2 = PuckerLake.CENTER.clamp(low, low + Vector2.ONE * size)
			if PuckerLake.depth_m(nearest) <= 0.0:
				continue
			var shore: bool = false
			for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				shore = shore or PuckerLake.depth_m(middle + way * size) <= 0.0
			var step: int = clampi(int(PuckerLake.depth_m(middle) / PuckerLake.DEPTH_M * VoxelWater.TINT_STEPS), 0, VoxelWater.TINT_STEPS)
			var color: Color = shallow.lerp(deep, float(step) / VoxelWater.TINT_STEPS)
			var corners := PackedVector2Array([low, low + Vector2(size, 0), low + Vector2(size, size), low + Vector2(0, size)])
			if shore:
				color = color.lightened(VoxelWater.FOAM_LIGHTER)
				for i: int in corners.size():
					var local: Vector2 = (corners[i] - PuckerLake.CENTER) / PuckerLake.RADII
					corners[i] = PuckerLake.CENTER + local.limit_length() * PuckerLake.RADII
			_quad(tool, corners, _level(), PackedColorArray([color, color, color, color]))
	return _finish(tool)


static func _smooth(shallow: Color, deep: Color) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shares: Array[float] = [0.0, 0.3, 0.55, 0.75, 0.88, 0.96, 1.0]
	for ring: int in shares.size() - 1:
		for turn: int in SIDES:
			var at := PackedVector2Array([_rim(turn, shares[ring]), _rim(turn, shares[ring + 1]),
				_rim(turn + 1, shares[ring + 1]), _rim(turn + 1, shares[ring])])
			var colors := PackedColorArray()
			for point: Vector2 in at:
				var share: float = _share(point)
				var color: Color = shallow.lerp(deep, clampf(1.0 - share * share, 0.0, 1.0))
				colors.append(color.lightened(VoxelWater.FOAM_LIGHTER) if share > 0.98 else color)
			_quad(tool, at, _level(), colors)
	return _finish(tool)


## The bed's own color, on the ground's own triangles so neither shows through the other.
static func _bed() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reach := Vector2i((PuckerLake.RADII * BED_FADE.y).ceil())
	var middle := Vector2i(PuckerLake.CENTER)
	for z: int in range(middle.y - reach.y, middle.y + reach.y):
		for x: int in range(middle.x - reach.x, middle.x + reach.x):
			var here := Vector2(x, z)
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var at: Vector2 = here + corner
				var shade: float = 1.0 - 0.06 * float(posmod(int(at.x) * 7 + int(at.y) * 13, 3))
				tool.set_color(Color(shade, shade, shade, 1.0 - smoothstep(BED_FADE.x, BED_FADE.y, _share(at))))
				tool.set_normal(Vector3(_ground(at - Vector2.RIGHT) - _ground(at + Vector2.RIGHT), 2.0,
					_ground(at - Vector2.DOWN) - _ground(at + Vector2.DOWN)).normalized())
				tool.add_vertex(Vector3(at.x, _ground(at) + BED_LIFT_M, at.y))
	return _finish(tool, -1)


static func _share(at: Vector2) -> float:
	return ((at - PuckerLake.CENTER) / PuckerLake.RADII).length()


## A point of the ellipse `share` of the way out from the middle.
static func _rim(turn: int, share: float) -> Vector2:
	return PuckerLake.CENTER + Vector2.from_angle(TAU * turn / SIDES) * PuckerLake.RADII * share


## The point `out_m` past the shore.
static func _outside(turn: float, out_m: float) -> Vector2:
	var on: Vector2 = PuckerLake.CENTER + Vector2.from_angle(TAU * turn / SIDES) * PuckerLake.RADII
	return on + ((on - PuckerLake.CENTER) / (PuckerLake.RADII * PuckerLake.RADII)).normalized() * out_m


static func _rings() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors := PackedColorArray([RUST, RUST, RUST, RUST])
	for out_m: float in [0.3, 1.0]:
		for turn: int in SIDES:
			var at := PackedVector2Array([_outside(turn, out_m), _outside(turn, out_m + 0.25),
				_outside(turn + 1, out_m + 0.25), _outside(turn + 1, out_m)])
			var y := PackedFloat32Array()
			for point: Vector2 in at:
				y.append(_ground(point) + 0.025)
			_quad(tool, at, y, colors)
	return _finish(tool)


static func _stones(parent: Node3D) -> void:
	var mesh: Mesh = mesh_of("river_pebbles")
	if mesh == null:
		return
	var places: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = PLANT_SEED
	for turn: int in SIDES:
		var at: Vector2 = _outside(turn, PuckerLake.LIP_AT_M + rng.randf_range(-0.4, 0.4))
		var size: float = rng.randf_range(0.7, 1.1) * VOXEL_M
		var facing: float = rng.randf() * TAU
		# The north side only, and open where the groove comes through.
		if at.y > PuckerLake.CENTER.y - PuckerLake.RADII.y * 0.6 or PuckerLake.groove_gap_m(at) < 1.6:
			continue
		places.append(Transform3D(Basis(Vector3.UP, facing).scaled(Vector3.ONE * size), Vector3(at.x, _ground(at), at.y)))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i: int in places.size():
		multi.set_instance_transform(i, places[i])
	var drawing := MultiMeshInstance3D.new()
	drawing.name = "PuckerStones"
	drawing.multimesh = multi
	parent.add_child(drawing)


# --- Pieces -----------------------------------------------------------------------------

static func on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _ground(at), at.y)


static func on_water(at: Vector2, up_m: float = 0.0) -> Vector3:
	return Vector3(at.x, PuckerLake.WATER_LEVEL_M + up_m, at.y)


## An upright rod with its foot at the origin.
static func _rod(is_soft: bool, wide: float, high: float) -> Mesh:
	if not is_soft:
		return TunnelLook.box(Vector3(wide, high, wide))
	var rod := CapsuleMesh.new()
	rod.radius = wide * 0.5
	rod.height = high
	rod.radial_segments = 8
	rod.rings = 2
	return rod


## A round thing in the cute look, a block in the standard one.
static func _lump(is_soft: bool) -> Mesh:
	if not is_soft:
		return TunnelLook.box(Vector3.ONE)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 7
	return ball


static func _at(place: Vector3, size: Vector3 = Vector3.ONE, turn: float = 0.0, lean: float = 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(lean, turn, 0.0)).scaled_local(size), place)


## One mesh of many pieces, one surface a color. `pieces` holds [mesh, place, color].
static func _joined(pieces: Array[Array]) -> MeshInstance3D:
	var tools: Dictionary[Color, SurfaceTool] = {}
	for piece: Array in pieces:
		if not tools.has(piece[2]):
			tools[piece[2]] = SurfaceTool.new()
			tools[piece[2]].begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[piece[2]].append_from(piece[0], 0, piece[1])
	var mesh := ArrayMesh.new()
	for color: Color in tools:
		tools[color].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, TunnelLook.flat_mat(color))
	var out := MeshInstance3D.new()
	out.mesh = mesh
	return out


## Reeds, or cattails with their brown heads, round the origin.
static func _reeds(is_soft: bool, rng: RandomNumberGenerator, heads: bool) -> MeshInstance3D:
	var pieces: Array[Array] = []
	for i: int in 11:
		var off: Vector2 = Vector2.from_angle(rng.randf() * TAU) * 0.55 * sqrt(rng.randf())
		var high: float = rng.randf_range(0.9, 1.4) + (0.3 if heads else 0.0)
		var lean: float = 0.0 if heads else rng.randf_range(-0.14, 0.14)
		var place: Transform3D = _at(Vector3(off.x, high * 0.5 - 0.06, off.y), Vector3.ONE, rng.randf() * TAU, lean)
		pieces.append([_rod(is_soft, 0.08, high), place, CATTAIL if heads else REED])
		if heads and i % 2 == 0:
			pieces.append([_rod(is_soft, 0.17, 0.4), _at(Vector3(off.x, high - 0.2, off.y)), CATTAIL_HEAD])
	return _joined(pieces)


static func _flowers(is_soft: bool, rng: RandomNumberGenerator, petals: Color) -> MeshInstance3D:
	var pieces: Array[Array] = []
	for i: int in 7:
		var off: Vector2 = Vector2.from_angle(rng.randf() * TAU) * 0.5 * sqrt(rng.randf())
		var high: float = rng.randf_range(0.22, 0.4)
		pieces.append([_rod(is_soft, 0.05, high), _at(Vector3(off.x, high * 0.5 - 0.03, off.y)), REED])
		pieces.append([_lump(is_soft), _at(Vector3(off.x, high, off.y), Vector3(0.24, 0.13, 0.24)), petals])
	return _joined(pieces)


## Lily pads lying on the water round the origin, two of them in bloom.
static func _lilies(is_soft: bool, rng: RandomNumberGenerator) -> MeshInstance3D:
	var pieces: Array[Array] = []
	for i: int in 7:
		var off: Vector2 = Vector2.from_angle(TAU * i / 6.0) * (0.72 if i < 6 else 0.0)
		var size: float = rng.randf_range(0.5, 0.68)
		pieces.append([_lump(is_soft), _at(Vector3(off.x, 0.02, off.y), Vector3(size, 0.05, size)), LILY])
		if i % 3 == 0:
			pieces.append([_lump(is_soft), _at(Vector3(off.x, 0.1, off.y), Vector3(0.24, 0.18, 0.24)), BLOOM])
	return _joined(pieces)


## A wire basket of orange-coated limestone at the Rust Trickle's mouth.
static func _basket(is_soft: bool) -> MeshInstance3D:
	var wire := Color("#59636a")
	var pieces: Array[Array] = []
	for x: float in [-0.28, 0.28]:
		for z: float in [-0.28, 0.28]:
			pieces.append([_rod(is_soft, 0.04, 0.42), _at(Vector3(x, 0.21, z)), wire])
	for y: float in [0.06, 0.24, 0.40]:
		for s: float in [-0.28, 0.28]:
			pieces.append([TunnelLook.box(Vector3.ONE), _at(Vector3(0, y, s), Vector3(0.60, 0.03, 0.03)), wire])
			pieces.append([TunnelLook.box(Vector3.ONE), _at(Vector3(s, y, 0), Vector3(0.03, 0.03, 0.60)), wire])
	for i: int in 6:
		var a: float = TAU * i / 6.0
		var r: float = 0.14 if i < 5 else 0.0
		var stone_c: Color = Color("#d96b27") if i % 2 == 0 else Color("#c0673a")
		pieces.append([_lump(is_soft), _at(Vector3(cos(a) * r, 0.16 + 0.05 * (i % 2), sin(a) * r), Vector3(0.22, 0.16, 0.20)), stone_c])
	return _joined(pieces)


## The blue water that comes in at the north mouth, spreading south from the origin.
static func _blue_fan(is_soft: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size: float = VoxelWater.COLUMN_M
	var y := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	if is_soft:
		for ring: int in 6:
			for turn: int in 16:
				var at := PackedVector2Array()
				for step: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					at.append(Vector2.from_angle(PI * (turn + step.y) / 16.0) * BLUE_M * (ring + step.x) / 6.0)
				_quad(tool, at, y, _blues(at))
	else:
		var wide: int = ceili(BLUE_M / size)
		for z: int in wide:
			for x: int in range(-wide, wide):
				var low: Vector2 = Vector2(x, z) * size
				var color: Color = _blues(PackedVector2Array([low + Vector2.ONE * size * 0.5]))[0]
				if color.a > 0.02:
					_quad(tool, PackedVector2Array([low, low + Vector2(size, 0), low + Vector2(size, size), low + Vector2(0, size)]), y,
						PackedColorArray([color, color, color, color]))
	return _finish(tool, 1)


## Nothing is drawn past the shore, however wide the fan opens.
static func _blues(at: PackedVector2Array) -> PackedColorArray:
	var out := PackedColorArray()
	for point: Vector2 in at:
		var share: float = clampf(1.0 - point.length() / BLUE_M, 0.0, 1.0)
		var wet: float = smoothstep(1.0, 0.95, _share(NORTH_MOUTH + point + Vector2(0.0, 0.4)))
		out.append(Color(BLUE, BLUE.a * share * wet))
	return out


## The largest a label's letters may be on a board of `room` meters.
static func _write(label: Label3D, words: String, room: Vector2) -> void:
	label.text = words
	var size: Vector2 = ThemeDB.fallback_font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size)
	label.pixel_size = minf(room.x * 0.92 / maxf(size.x, 1.0), room.y * 0.95 / maxf(size.y, 1.0))


static func _painted(words: String, room: Vector2) -> Label3D:
	var label := Label3D.new()
	label.font_size = 64
	label.outline_size = 0
	label.modulate = Color("#33201a")
	label.double_sided = false
	_write(label, words, room)
	return label


## Runs the lake's drawing: which stage shows, and the change from one to the next.
class View extends Node3D:
	var soft_look: bool = false
	var current_stage: int = -1
	var odile: NpcFigure = null
	var odile_click: Clickable = null
	var commodore: PuckerCommodore = null
	var dace: Array[PuckerFish] = []

	var _water: MeshInstance3D = null
	## The water as it was when the change began, fading out over the new.
	var _old_water: MeshInstance3D = null
	var _bed_mat: StandardMaterial3D = null
	var _hut: PuckerProps = null
	var _headwall: PuckerProps = null
	var _board_label: Label3D = null
	var _volume_label: Label3D = null
	var _word: Label3D = null
	var _radio_on: MeshInstance3D = null
	var _stage_root: Node3D = null
	var _features: Dictionary[String, Node3D] = {}
	## What is still coming up: [node, its full scale].
	var _growing: Array[Array] = []
	var _from: Array[Color] = []
	var _to: Array[Color] = []
	var _lamp_from: float = 0.0
	var _lamp_to: float = 0.0
	## How much of the change is done, 0 to 1.
	var _blend: float = 1.0
	var _swim_s: float = 0.0
	var _look_left_s: float = 0.0
	## The way Odile is to face, as of her last look round.
	var _facing: float = PI
	var _raft_s: float = -1.0
	var _raft_from := Vector3.ZERO
	var _raft_to := Vector3.ZERO


	func setup(parent: Node3D, stage: int, features: Variant = null) -> void:
		var bed: ArrayMesh = PuckerLook._bed()
		_bed_mat = bed.surface_get_material(0) as StandardMaterial3D
		RiverLook._drawn(parent, bed, "PuckerBed")
		_water = MeshInstance3D.new()
		_water.name = "PuckerWater" if soft_look else "PuckerSquares"
		_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(_water)
		_old_water = MeshInstance3D.new()
		_old_water.name = "PuckerWaterBefore"
		_old_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_old_water.visible = false
		parent.add_child(_old_water)
		_build_beach(parent)
		_build_swimmers(parent)
		_stage_root = Node3D.new()
		_stage_root.name = "PuckerStageProps"
		parent.add_child(_stage_root)
		set_stage(stage, false, features)


	# --- What is always there ---

	func _build_beach(parent: Node3D) -> void:
		var beach := Node3D.new()
		beach.name = "PuckerBeach"
		parent.add_child(beach)
		var chair: PuckerProps = _stand(beach, "chair", CHAIR_AT, PI, CHAIR_SOLID)
		chair.name = "LifeguardChair"
		_hut = _stand(beach, "hut", HUT_AT, PI)
		_hut.name = "LifeguardHut"
		_board_label = PuckerLook._painted("", PuckerProps.BOARDS["Board"])
		_hut.get_node("Board").add_child(_board_label)
		_volume_label = PuckerLook._painted("", PuckerProps.BOARDS["Board"])
		_volume_label.position.y = -PuckerProps.BOARDS["Board"].y * 0.23
		_hut.get_node("Board").add_child(_volume_label)
		_radio_on = TunnelLook.part(TunnelLook.sphere(0.05), Vector3.ZERO, TunnelLook.glow_mat(Color("#7dff8a"), 1.2))
		_radio_on.name = "RadioOn"
		_hut.get_node("Radio").add_child(_radio_on)
		_word = TunnelLook.label("", ClaimPatch.ground(HUT_AT) + Vector3.UP * WORD_UP_M)
		_word.name = "StageWord"
		beach.add_child(_word)
		_stand(beach, "towel_rack", TOWEL_AT, PI).name = "TowelRack"
		var board: PuckerProps = _stand(beach, "sign", SIGN_AT, PI)
		board.name = "BeachSign"
		board.get_node("Words").add_child(PuckerLook._painted(PuckerCase.line("sign_words").replace(". ", ".\n"), PuckerProps.BOARDS["Words"]))
		_headwall = _stand(beach, "headwall", HEADWALL_AT, PI)
		_headwall.name = "NorthDrainHeadwall"

		odile = NpcFigure.make(PuckerCase.NPC)
		odile.name = "Odile"
		odile.position = chair.transform * (chair.get_node("Seat") as Node3D).position
		odile.rotation.y = PI
		beach.add_child(odile)
		odile.act("sit", true)
		for child: Node in odile.get_children():
			if child is NameTag or child == odile._icon:
				(child as Node3D).position.y += TAG_LIFT_M
		# A little bigger than the chair's own solid, or that would take every click on her.
		odile_click = Clickable.new()
		odile_click.name = "OdileClick"
		odile_click.collision_layer = CLICK_LAYER
		odile_click.collision_mask = 0
		odile_click.verb = NpcTalk.verb(PuckerCase.NPC)
		var box := BoxShape3D.new()
		box.size = CLICK_SIZE
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position.y = CLICK_SIZE.y * 0.5
		odile_click.add_child(shape)
		odile_click.position = chair.position
		odile_click.clicked.connect(func() -> void: ConversationUI.open_for(self, PuckerCase.NPC))
		beach.add_child(odile_click)


	func _build_swimmers(parent: Node3D) -> void:
		commodore = PuckerCommodore.make()
		commodore.name = "Commodore"
		parent.add_child(commodore)
		for i: int in 2:
			var fish: PuckerFish = PuckerFish.make("pucker_dace")
			fish.name = "PuckerDace%d" % i
			parent.add_child(fish)
			dace.append(fish)
		_swim(0.0)


	## A solid thing on the ground.
	func _stand(parent: Node3D, id: String, at: Vector2, yaw: float, solid := Vector3.ZERO) -> PuckerProps:
		var prop: PuckerProps = PuckerProps.make(id)
		prop.position = PuckerLook.on_ground(at)
		prop.rotation.y = yaw
		var size: Vector2 = PuckerProps.SIZES[id]
		ClaimPatch.solid(prop, solid if solid != Vector3.ZERO else Vector3(size.x, 2.0, size.y))
		parent.add_child(prop)
		return prop


	# --- Stages ---

	func set_stage(stage: int, animate: bool, features: Variant = null) -> void:
		stage = clampi(stage, 0, 7)
		var row: Dictionary = PuckerCase.stage_row(stage)
		var shown: Array = features if features is Array else row.get("features", [])
		if stage == current_stage:
			var before_grow: int = _growing.size()
			_show_features(shown)
			for i: int in range(before_grow, _growing.size()):
				var entry: Array = _growing[i]
				if is_instance_valid(entry[0]):
					(entry[0] as Node3D).scale = entry[1]
			_growing.resize(before_grow)
			if not animate:
				_finish_change()
			return
		var play: bool = animate and current_stage >= 0 and is_inside_tree() and not GameSettings.reduced_effects()
		if current_stage >= 0:
			_from = _colors_now()
			_lamp_from = lerpf(_lamp_from, _lamp_to, _eased())
		_to = PuckerLook.colors_of(stage)
		_lamp_to = 1.0 if "lantern" in shown else 0.0
		current_stage = stage
		var word: String = str(row.get("board", ""))
		# From stage 4 the board holds two lines: the word above, the lake's volume below.
		var board: Vector2 = PuckerProps.BOARDS["Board"]
		var two: bool = stage >= 4
		PuckerLook._write(_board_label, word, Vector2(board.x, board.y * 0.5) if two else board)
		_board_label.position.y = board.y * 0.23 if two else 0.0
		PuckerLook._write(_volume_label, PuckerCase.volume_label() if two else "", Vector2(board.x, board.y * 0.5))
		_word.text = word
		ZoomLabel.dress(_word, _to[0])
		_radio_on.visible = "radio" in shown
		# What an earlier change was still raising is there now.
		for entry: Array in _growing:
			if is_instance_valid(entry[0]):
				(entry[0] as Node3D).scale = entry[1]
		_growing.clear()
		var had_moss: bool = _headwall.mossy
		_headwall.mossy = "moss" in shown
		if _headwall.mossy and not had_moss:
			_grow(_headwall.parts["moss"])
		_show_features(shown)
		if play:
			_old_water.mesh = PuckerLook._sheet_of(soft_look, _from[0], _from[1])
		_water.mesh = PuckerLook._sheet_of(soft_look, _to[0], _to[1])
		_blend = 0.0
		if play:
			_show_change()
		else:
			_finish_change()


	func _eased() -> float:
		return smoothstep(0.0, 1.0, _blend)


	func _colors_now() -> Array[Color]:
		var out: Array[Color] = []
		for i: int in _to.size():
			out.append(_from[i].lerp(_to[i], _eased()) if not _from.is_empty() else _to[i])
		return out


	func _finish_change() -> void:
		_blend = 1.0
		_show_change()


	func _show_change() -> void:
		var much: float = _eased()
		_bed_mat.albedo_color = _colors_now()[2]
		_hut.lit = lerpf(_lamp_from, _lamp_to, much)
		(_water.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = much
		_old_water.visible = _blend < 1.0
		if _old_water.visible:
			(_old_water.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = 1.0 - much
		else:
			_old_water.mesh = null
		for entry: Array in _growing:
			if is_instance_valid(entry[0]):
				(entry[0] as Node3D).scale = (entry[1] as Vector3) * lerpf(START_SCALE, 1.0, much)
		if _blend >= 1.0:
			_growing.clear()


	## `node` comes up from nothing where it stands, with the change that is starting.
	func _grow(node: Node3D) -> void:
		_growing.append([node, node.scale])


	func _show_features(shown: Array) -> void:
		for key: String in _features.keys():
			if key not in shown:
				_features[key].free()
				_features.erase(key)
		for key: String in shown:
			if _features.has(key) or not has_method("_add_" + key):
				continue
			var holder := Node3D.new()
			holder.name = "Feature_" + key
			_stage_root.add_child(holder)
			_features[key] = holder
			call("_add_" + key, holder)


	## A thing that grows in where it stands; its solid is full size from the start.
	func _raise(holder: Node3D, id: String, at: Vector3, yaw: float, solid := Vector3.ZERO) -> PuckerProps:
		var spot := Node3D.new()
		spot.name = id.to_pascal_case() + "Spot"
		spot.position = at
		spot.rotation.y = yaw
		holder.add_child(spot, true)
		var prop: PuckerProps = PuckerProps.make(id)
		spot.add_child(prop)
		if solid != Vector3.ZERO:
			ClaimPatch.solid(spot, solid)
		_grow(prop)
		return prop


	func _raise_mesh(holder: Node3D, mesh: MeshInstance3D, at: Vector3) -> void:
		mesh.position = at
		holder.add_child(mesh, true)
		_grow(mesh)


	func _floating(holder: Node3D, id: String, at: Vector2, yaw: float = 0.0) -> PuckerProps:
		return _raise(holder, id, PuckerLook.on_water(at, -DIPS[id]), yaw)


	## The same plants on every farm and every PC.
	func _rng(salt: int) -> RandomNumberGenerator:
		var rng := RandomNumberGenerator.new()
		rng.seed = RiverLook.PLANT_SEED + salt
		return rng


	func _in_shallows(deg: float) -> Vector3:
		return PuckerLook.on_ground(PuckerLake.CENTER + Vector2.from_angle(deg_to_rad(deg)) * PuckerLake.RADII * SHALLOWS)


	func _add_float_line(holder: Node3D) -> void:
		for at: Vector2 in FLOATS_AT:
			_floating(holder, "float_line", at)


	func _add_blue_fan(holder: Node3D) -> void:
		var fan := MeshInstance3D.new()
		fan.name = "BlueFan"
		fan.mesh = PuckerLook._blue_fan(soft_look)
		fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_raise_mesh(holder, fan, PuckerLook.on_water(NORTH_MOUTH, 0.01))


	func _add_settling_pan(holder: Node3D) -> void:
		_raise(holder, "settling_pan", PuckerLook.on_ground(PAN_AT), PI, Vector3(2.6, 1.0, 1.6))


	func _add_reeds(holder: Node3D) -> void:
		for i: int in REEDS_DEG.size():
			_raise_mesh(holder, PuckerLook._reeds(soft_look, _rng(i), false), _in_shallows(REEDS_DEG[i]))


	func _add_basket(holder: Node3D) -> void:
		var basket: MeshInstance3D = PuckerLook._basket(soft_look)
		basket.name = "LimestoneBasket"
		_raise_mesh(holder, basket, PuckerLook.on_ground(DRUM_AT))


	func _add_drum(holder: Node3D) -> void:
		_raise(holder, "drum", PuckerLook.on_ground(DRUM_AT), PI, Vector3(2.4, 1.9, 1.9)).running = true


	func _add_raft(holder: Node3D) -> void:
		_floating(holder, "raft", RAFT_AT, PI)


	func _add_buoys(holder: Node3D) -> void:
		for i: int in BUOYS_AT.size():
			var buoy: PuckerProps = _floating(holder, "buoy", BUOYS_AT[i], PI)
			for side: String in ["Number", "NumberBack"]:
				buoy.get_node(side).add_child(PuckerLook._painted(str(i + 1), PuckerProps.BOARDS[side]))


	func _add_cattails(holder: Node3D) -> void:
		for i: int in CATTAILS_DEG.size():
			_raise_mesh(holder, PuckerLook._reeds(soft_look, _rng(20 + i), true), _in_shallows(CATTAILS_DEG[i]))


	func _add_fluff(holder: Node3D) -> void:
		var rng: RandomNumberGenerator = _rng(40)
		for i: int in FLUFF_PIECES:
			var way: Vector2 = Vector2.from_angle(TAU * (i + rng.randf_range(-0.3, 0.3)) / FLUFF_PIECES)
			var at: Vector2 = PuckerLake.CENTER + way * PuckerLake.RADII * rng.randf_range(0.45, 0.88)
			var pieces: Array[Array] = []
			for part: int in 3:
				var off: Vector2 = Vector2.from_angle(TAU * part / 3.0) * 0.3
				var size: float = rng.randf_range(0.6, 0.9)
				pieces.append([PuckerLook._lump(soft_look), PuckerLook._at(Vector3(off.x, 0.08, off.y), Vector3(size, 0.35, size)), FLUFF])
			_raise_mesh(holder, PuckerLook._joined(pieces), PuckerLook.on_ground(at))


	## The pool kept sour for the fish that need it: still red, inside its own closed string of floats.
	func _add_refuge(holder: Node3D) -> void:
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(0.86, 0.16, 0.08, 0.85)
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.emission_enabled = true
		glow.emission = Color(0.9, 0.16, 0.06)
		glow.emission_energy_multiplier = 0.9
		glow.render_priority = 1
		var pool := MeshInstance3D.new()
		pool.name = "RefugePool"
		pool.mesh = TunnelLook.cylinder(REFUGE_M, 0.02) if soft_look else TunnelLook.box(Vector3(REFUGE_M * 1.8, 0.02, REFUGE_M * 1.8))
		pool.material_override = glow
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_raise_mesh(holder, pool, PuckerLook.on_water(REFUGE_AT, 0.015))
		var pieces: Array[Array] = []
		for i: int in REFUGE_FLOATS:
			var off: Vector2 = Vector2.from_angle(TAU * i / REFUGE_FLOATS) * REFUGE_RING_M
			var next: Vector2 = Vector2.from_angle(TAU * (i + 1) / REFUGE_FLOATS) * REFUGE_RING_M
			pieces.append([PuckerLook._lump(soft_look), PuckerLook._at(Vector3(off.x, 0.0, off.y), Vector3(0.3, 0.26, 0.3)), FLOAT_RED if i % 2 == 0 else FLOAT_WHITE])
			var middle: Vector2 = (off + next) * 0.5
			pieces.append([TunnelLook.box(Vector3.ONE), PuckerLook._at(Vector3(middle.x, 0.0, middle.y), Vector3(0.05, 0.05, off.distance_to(next)),
				atan2(next.x - off.x, next.y - off.y)), FLOAT_WHITE])
		var ring: MeshInstance3D = PuckerLook._joined(pieces)
		ring.name = "RefugeFloats"
		_raise_mesh(holder, ring, PuckerLook.on_water(REFUGE_AT, 0.02))


	func _add_lilies(holder: Node3D) -> void:
		for i: int in LILIES_AT.size():
			_raise_mesh(holder, PuckerLook._lilies(soft_look, _rng(60 + i)), PuckerLook.on_water(LILIES_AT[i]))


	func _add_fan(holder: Node3D) -> void:
		_raise(holder, "fan", PuckerLook.on_ground(FAN_AT), PI, Vector3(1.8, 1.8, 0.9)).running = true


	func _add_flowers(holder: Node3D) -> void:
		for i: int in FLOWERS_DEG.size():
			var at: Vector2 = PuckerLook._outside(FLOWERS_DEG[i] / 360.0 * SIDES, 1.9 + 0.25 * (i % 3))
			_raise_mesh(holder, PuckerLook._flowers(soft_look, _rng(80 + i), PETALS[i % PETALS.size()]), PuckerLook.on_ground(at))


	## From the shore out over deep water, on piles that reach the bed.
	func _add_dock(holder: Node3D) -> void:
		_raise(holder, "dock", PuckerLook.on_water(DOCK_AT, DOCK_UP_M), -PI * 0.5, Vector3(1.7, 1.2, 6.1))
		var pieces: Array[Array] = []
		for x: float in [-0.5, 2.4]:
			for z: float in [-0.65, 0.65]:
				var foot: float = RiverLook._ground(DOCK_AT + Vector2(x, z)) - 0.1
				var top: float = PuckerLake.WATER_LEVEL_M + DOCK_UP_M + 0.6
				pieces.append([PuckerLook._rod(soft_look, 0.16, top - foot), PuckerLook._at(Vector3(x, (top + foot) * 0.5 - PuckerLake.WATER_LEVEL_M, z)), PILE])
		var piles: MeshInstance3D = PuckerLook._joined(pieces)
		piles.name = "DockPiles"
		_raise_mesh(holder, piles, PuckerLook.on_water(DOCK_AT))


	func _add_umbrellas(holder: Node3D) -> void:
		for i: int in UMBRELLAS_AT.size():
			_raise(holder, "umbrella", PuckerLook.on_ground(UMBRELLAS_AT[i]), PI, Vector3(0.3, 2.0, 0.3)).colors = i


	# --- Every frame ---

	func _process(delta: float) -> void:
		if _blend < 1.0:
			_blend = minf(1.0, _blend + delta / CHANGE_S) if not GameSettings.reduced_effects() else 1.0
			_show_change()
		if _raft_s >= 0.0:
			_tick_raft(delta)
		if not GameSettings.reduced_effects():
			_swim(delta)
		_turn_odile(delta)


	func sound_square(target: Vector2) -> void:
		var holder: Node3D = _features.get("raft")
		if holder == null or GameSettings.reduced_effects() or not is_inside_tree():
			return
		var spot: Node3D = holder.get_node_or_null("RaftSpot") as Node3D
		if spot == null:
			return
		_raft_from = spot.position
		_raft_to = PuckerLook.on_water(target, -DIPS["raft"])
		_raft_s = 0.0
		var prop: PuckerProps = spot.get_child(0) as PuckerProps if spot.get_child_count() > 0 else null
		if prop != null:
			prop.running = true


	func _tick_raft(delta: float) -> void:
		var holder: Node3D = _features.get("raft")
		var spot: Node3D = holder.get_node_or_null("RaftSpot") as Node3D if holder != null else null
		if spot == null:
			_raft_s = -1.0
			return
		var home: Vector3 = PuckerLook.on_water(RAFT_AT, -DIPS["raft"])
		var prop: PuckerProps = spot.get_child(0) as PuckerProps if spot.get_child_count() > 0 else null
		_raft_s += delta
		if GameSettings.reduced_effects() or _raft_s >= RAFT_DROP_S:
			spot.position = home
			if prop != null:
				prop.running = false
			_raft_s = -1.0
			return
		var half: float = RAFT_DROP_S * 0.5
		if _raft_s <= half:
			spot.position = _raft_from.lerp(_raft_to, smoothstep(0.0, 1.0, _raft_s / half))
		else:
			spot.position = _raft_to.lerp(home, smoothstep(0.0, 1.0, (_raft_s - half) / half))


	## The Commodore keeps to the south shore, inside the floats' line; the dace go round out in the bowl.
	func _swim(delta: float) -> void:
		_swim_s = fmod(_swim_s + delta, 3600.0)
		_round(commodore, Vector2(92.0, -85.6), Vector2(2.6, 0.45), TAU / 45.0, 0.12)
		_round(dace[0], Vector2(88.5, -96.3), Vector2(2.0, 0.8), TAU / 24.0, 0.14)
		_round(dace[1], Vector2(98.6, -90.2), Vector2(1.2, 1.6), -TAU / 20.0, 0.14)


	func _round(who: Node3D, middle: Vector2, reach: Vector2, pace: float, down_m: float) -> void:
		var turn: float = _swim_s * pace
		who.position = PuckerLook.on_water(middle + Vector2.from_angle(turn) * reach, -down_m)
		var way: Vector2 = Vector2(-sin(turn), cos(turn)) * reach * signf(pace)
		who.rotation.y = atan2(-way.x, -way.y)


	## She stays in her chair, so she turns only a little.
	func _turn_odile(delta: float) -> void:
		_look_left_s -= delta
		if _look_left_s <= 0.0:
			_look_left_s = ClaimPatch.LOOK_EVERY_S
			_facing = PI
			var near: Variant = ClaimPatch.nearest_player(PuckerCase.ODILE_AT)
			if near is Vector3:
				var to: Vector3 = (near as Vector3) - odile.position
				_facing += clampf(angle_difference(PI, atan2(-to.x, -to.z)), -TURN_MOST, TURN_MOST)
		var left: float = absf(angle_difference(odile.rotation.y, _facing))
		if left < 0.0001:
			return
		if left < TURN_DONE or GameSettings.reduced_effects():
			odile.rotation.y = _facing
		else:
			odile.rotation.y = lerp_angle(odile.rotation.y, _facing, 1.0 - exp(-TURN_RATE * delta))
