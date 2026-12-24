class_name PuckerLook
extends RiverLook
## Pucker Lake as drawn (slices 480 and 481): the bed, one still sheet of water, the
## lifeguard's beach, the swimmers and what each of the eight stages adds. Only drawn:
## the stage comes from PuckerLake, and what a stage looks like from data/pucker.json.
## Every number here is a [PLACEHOLDER].

const RAFT_DROP_S: float = 3.0
const SIDES: int = 64
const CHANGE_S: float = 4.0
## A change is played for a player this near the middle of the lake; farther off it is made at once.
const NEAR_M: float = 40.0
const START_SCALE: float = 0.02
const BED_LIFT_M: float = 0.02
## The bed's color runs out between these shares of the way from the middle to the shore.
const BED_FADE := Vector2(1.0, 1.04)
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
const WAVE_M: float = 6.0
const WAVE_S: float = 1.2
const WAVE_WAIT_S: float = 60.0
const TURN_RATE: float = 4.0
## This near the way she is to face, radians, the turn is done.
const TURN_DONE: float = 0.005
## Her name and mood stand this much higher than on other people, clear of the chair's umbrella.
const TAG_LIFT_M: float = 1.0
## The stage's word over the hut, big enough for the farm's camera.
const WORD_UP_M: float = 2.3

## The North Drain, on PAD_WEST. The headwall is drawn this much bigger than its model, with
## its door, its alcove and Fan 9 (slice 550). It reaches past the pad's west edge, where the
## land falls away: it sits a little into the pad, on a footing that goes down to the land.
const HEADWALL_AT := Vector2(69.8, -95.2)
const HEADWALL_SCALE: float = 1.4
const HEADWALL_SUNK_M: float = 0.05
const FOOTING_M: float = 0.45
## The masonry, the pipes and what is behind the doorway, from above, on the model.
const HEADWALL_SOLIDS: Array[Rect2] = [
	Rect2(-2.02, -0.25, 2.82, 0.735), Rect2(1.57, -0.25, 0.45, 0.735), Rect2(0.80, -0.135, 0.77, 0.535),
	# Each pipe, then the wider ring at its mouth.
	Rect2(-1.660, -0.610, 0.48, 0.360), Rect2(-1.72, -0.685, 0.60, 0.075),
	Rect2(-0.840, -0.690, 0.48, 0.440), Rect2(-0.90, -0.765, 0.60, 0.075),
	Rect2(-0.020, -0.630, 0.48, 0.380), Rect2(-0.08, -0.705, 0.60, 0.075),
]
## The iron door and its wheel from above, from the hinge.
const DOOR_SOLIDS: Array[Rect2] = [Rect2(-0.77, -0.035, 0.80, 0.06), Rect2(-0.75, -0.105, 0.39, 0.07)]
const PAN_AT := Vector2(71.3, -92.85)
## Four, Seven and Nine read left to right from the pad.
const PIPE_MARKERS: Dictionary[String, String] = {"4": "Pipe3", "7": "Pipe2", "9": "Pipe1"}
const DOOR_S: float = 1.2
## Fan 9 hangs in the doorway's alcove. These are places on the headwall's model.
const FAN_SCALE: float = 0.44
const FOOTING := Color("#9c8874")
const FAN_IN := Vector3(1.185, 0.35, 0.02)
const GATE_UP := Vector3(1.185, 1.30, -0.16)
const GATE_SHUT := Vector3(1.185, 0.125, -0.16)
const DRAIN_WATER_AT := Vector3(1.185, 0.17, 0.0825)
const DRUM_AT := Vector2(76.8, -91.2)

const NORTH_MOUTH := Vector2(92.0, -100.0)
const BLUE_M: float = 3.4
## The fan lies this high over the water, and only where the ground is this far under it.
const BLUE_UP_M: float = 0.011
const BLUE_CLEAR_M: float = 0.03
const BLUE := Color(0.10, 0.56, 0.96, 0.95)
const FLOATS_AT: Array[Vector2] = [Vector2(86.1, -87.3), Vector2(92.0, -87.3), Vector2(97.9, -87.3)]
const RAFT_AT := Vector2(95.6, -92.6)
const BUOYS_AT: Array[Vector2] = [
	Vector2(86.4, -94.2), Vector2(90.0, -93.2), Vector2(92.2, -89.3), Vector2(93.5, -96.2), Vector2(100.0, -94.6),
]
const REFUGE_AT := Vector2(83.2, -92.0)
## The Drip, the end of an old drain: the other home the fish can have, over deep water.
const DRIP_AT := Vector2(84.8, -95.2)
const DRIP_M: float = 0.9
## The two faces are 6 cm above and below the surface, clear of the shine and float ropes.
const POOL_DEPTH_M: float = 0.12
## Pickle Cove's wall of stones runs this far out from the pool, on the lake side.
const REFUGE_WALL_M: float = 1.85
const REFUGE_STONE := Color("#8d8479")
const REFUGE_STONE_DARK := Color("#6f675e")
const REFUGE_PIPE := Color("#59636a")
const ALGAE := Color("#5dff8a")
## The water's edge, its middle and the bed, halfway from red to turquoise.
const MILK: Array[Color] = [Color(0.95, 0.96, 0.93, 0.8), Color(0.89, 0.92, 0.89, 0.88), Color(0.85, 0.83, 0.77)]
const REFUGE_M: float = 1.2
const REFUGE_RING_M: float = 1.45
const REFUGE_FLOATS: int = 14
const DOCK_AT := Vector2(85.55, -88.7)
const RING_AT := Vector2(84.55, -84.9)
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
const HEART := Color("#fff1b8")
const FLUFF := Color("#f6faf9")
## Fluff hangs this near the top of the water.
const FLUFF_DOWN_M: float = -0.1
const PILE := Color("#7a5a3c")
const FLOAT_RED := Color("#d8432e")
const FLOAT_WHITE := Color("#f4ead8")

## The shore. The bank reaches over the water and up the land by these, thinnest in the
## northeast, widest in the southwest, and stands this high over the ground.
const PUCKER_SOFT: Shader = preload("res://scripts/world/pucker_soft.gdshader")
const BANK_IN_M := Vector2(0.12, 0.26)
const BANK_OUT_M := Vector2(0.75, 1.5)
const BANK_HIGH_M: float = 0.11
const BANK_TURNS: int = 224
## What stands out of the water keeps this far from the squares that stop a walker, meters.
const OPEN_M: float = 0.1
const CRUST_ROWS: int = 8
const MUD := Color("#8a4a35")
const LAND: Array[Color] = [Color("#96793f"), Color("#ab6950")]
## The size of a block in the standard look.
const CELL_M: float = 0.25
const SIDE_WAYS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const DOCK_CLEAR := Rect2(82.2, -89.6, 6.4, 1.8)
## Clusters of stones: degrees round the shore, meters out from it, how many, how far they spread
## and half the width of the biggest. The gaps between are left open.
const CLUSTERS: Array[Array] = [
	[-152.0, 1.0, 5, 0.9, 0.34], [-128.0, 1.7, 9, 1.35, 0.62], [-108.0, 0.7, 3, 0.6, 0.26], [-73.0, 1.5, 8, 1.3, 0.70],
	[-58.0, 0.5, 4, 0.7, 0.30], [-30.0, 1.4, 6, 1.0, 0.50], [22.0, 0.9, 5, 0.9, 0.36], [40.0, 0.6, 3, 0.5, 0.22],
	[146.0, 1.3, 7, 1.1, 0.42], [196.0, 1.6, 4, 0.8, 0.40],
]
const STONES: Array[Color] = [Color("#a89684"), Color("#8f7f78"), Color("#b9a58c"), Color("#7f7a80")]
const RUSTS: Array[Color] = [Color("#a8441a"), Color("#d9772b")]
const MOSSES: Array[Color] = [Color("#4c6f38"), Color("#7d9446")]
## The grooves west, north and east: their beds, trickles, gravel, and how wide each is.
const STEP_M: float = 0.45
const LINING_AT: Array[float] = [-1.35, -0.95, -0.55, -0.22, 0.22, 0.55, 0.95, 1.35]
const LINING_UP: Array[float] = [-0.05, 0.085, 0.05, 0.0, 0.0, 0.05, 0.085, -0.05]
const GROOVE_WIDE_M: Array[float] = [0.62, 0.56, 0.72]
const GROOVE_BEDS: Array[Color] = [Color("#9c4a26"), Color("#b9a288"), Color("#a06f45")]
const FAN_M: Array[float] = [1.15, 1.4, 1.25]
const TRICKLE_M: Array[float] = [0.17, 0.24, 0.2]
const TRICKLES: Array[Color] = [Color(0.93, 0.42, 0.08, 0.92), Color(0.55, 0.82, 0.93, 0.8), Color(0.86, 0.60, 0.20, 0.85)]
const GRAVEL: Array[int] = [34, 46, 40]
const GRAVEL_M: Array[Vector2] = [Vector2(0.11, 0.2), Vector2(0.06, 0.1), Vector2(0.07, 0.16)]
const GRAVEL_TONES: Array[Array] = [
	[Color("#c4561e"), Color("#e08a35"), Color("#8c3514")],
	[Color("#efe6d6"), Color("#d9d3c8"), Color("#c3ccd0")],
	[Color("#c98f4a"), Color("#8d7463"), Color("#e0c08a"), Color("#a5542a")],
]
const SHINE_TURNS: int = 192
const SHINE_CLEAR_M: float = 0.014
## Over the water and over the blue that spreads on it.
const SHINE_UP_M: float = 0.022
const SHINE_IN_M: Array[float] = [0.0, 0.12, 0.3, 0.6, 1.2, 2.4]
## One for each stage. A mix is the least hold at which rust stays, the same for moss, the foam, the clouds.
const BANK_TINTS: Array[Color] = [
	Color(1.0, 0.86, 0.78), Color(1.0, 0.86, 0.78), Color(1.0, 0.92, 0.84), Color(1.0, 0.95, 0.88),
	Color(1.0, 0.98, 0.92), Color(1.0, 1.0, 0.98), Color(0.98, 1.02, 0.96), Color(1.08, 1.08, 1.04),
]
const STONE_TINTS: Array[Color] = [
	Color(0.92, 0.74, 0.62), Color(0.92, 0.74, 0.62), Color(0.95, 0.82, 0.72), Color(0.98, 0.88, 0.78),
	Color(1.0, 0.92, 0.84), Color(1.0, 0.98, 0.95), Color(1.0, 1.0, 0.98), Color(1.12, 1.12, 1.14),
]
const SHORE_MIX: Array[Color] = [
	Color(0.16, 1.05, 0.45, 0.0), Color(0.16, 1.05, 0.45, 0.0), Color(0.34, 1.05, 0.55, 0.0), Color(0.44, 1.05, 0.6, 0.0),
	Color(0.56, 1.05, 0.7, 0.0), Color(0.74, 1.05, 0.8, 0.9), Color(0.9, 0.36, 0.8, 0.25), Color(1.05, 0.62, 1.0, 0.0),
]
const PETALS: Array[Color] = [Color("#f7c844"), Color("#f28ca6"), Color("#a9c9ff")]


static func add_to(parent: Node3D, is_soft: bool, stage: int = 0, features: Variant = null, fan: Variant = null) -> void:
	var view := View.new()
	view.name = "PuckerView"
	view.soft_look = is_soft
	parent.add_child(view)
	view.setup(parent, stage, features, fan)


## The headwall faces south (yaw PI), reversing both horizontal axes.
static func _headwall_marker(marker: String) -> Vector2:
	var mark: Vector3 = PuckerProps.MARKERS["headwall"][marker][0]
	return HEADWALL_AT - Vector2(mark.x, mark.z) * HEADWALL_SCALE


static func headwall_pose() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * HEADWALL_SCALE), on_ground(HEADWALL_AT) - Vector3.UP * HEADWALL_SUNK_M)


## The door's joint and turn on the headwall's model, `open` from 0 to 1.
static func door_pose(open: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PuckerProps.DOOR_TURN * open), PuckerProps.PARTS["headwall"]["door"])


## Whether the iron door stands open while a farm shows `features` (PuckerCase.features).
static func door_is_open(features: Array) -> bool:
	return "fan" in features


## What is solid of the headwall from above, four corners each, with its door shut or open.
static func headwall_plan(open: bool) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for box: Rect2 in HEADWALL_SOLIDS:
		out.append(_plan_of(headwall_pose(), box))
	for box: Rect2 in DOOR_SOLIDS:
		out.append(_plan_of(headwall_pose() * door_pose(1.0 if open else 0.0), box))
	return out


static func pan_plan() -> PackedVector2Array:
	var size: Vector2 = PuckerProps.SIZES["settling_pan"]
	return _plan_of(Transform3D.IDENTITY, Rect2(PAN_AT - size * 0.5, size))


static func _plan_of(pose: Transform3D, box: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for corner: Vector2 in [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]:
		var at: Vector3 = pose * Vector3(corner.x, 0.0, corner.y)
		out.append(Vector2(at.x, at.z))
	return out


## Meters from `at` to a shape on the ground, 0 inside it.
static func plan_gap_m(plan: PackedVector2Array, at: Vector2) -> float:
	if Geometry2D.is_point_in_polygon(at, plan):
		return 0.0
	var gap: float = INF
	for i: int in plan.size():
		gap = minf(gap, at.distance_to(Geometry2D.get_closest_point_to_segment(at, plan[i], plan[(i + 1) % plan.size()])))
	return gap


## Meters from `at` to what is solid of the headwall, 0 inside it.
static func headwall_gap_m(at: Vector2, open: bool) -> float:
	var gap: float = INF
	for plan: PackedVector2Array in headwall_plan(open):
		gap = minf(gap, plan_gap_m(plan, at))
	return gap


static func pipe_at(id: String) -> Vector2:
	return _headwall_marker(PIPE_MARKERS[id])


static func doorway_at() -> Vector2:
	return _headwall_marker("Doorway")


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
	var known: Dictionary[Vector2i, Array] = {}
	for z: int in range(middle.y - reach.y, middle.y + reach.y):
		for x: int in range(middle.x - reach.x, middle.x + reach.x):
			var here := Vector2i(x, z)
			for three: Array in [[Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN], [Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]]:
				var spots := PackedVector3Array()
				var ways := PackedVector3Array()
				var most: float = 0.0
				for corner: Vector2i in three:
					if not known.has(here + corner):
						known[here + corner] = _bed_corner(here + corner)
					var found: Array = known[here + corner]
					spots.append(found[0])
					ways.append(found[1])
					most = maxf(most, _share(here + corner))
				if most < 0.98:
					_bed_piece(tool, spots, ways, [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)])
					continue
				# Cut in four without leaving its plane, so that the color ends close to the shore.
				var halves: Array[Vector3] = [Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5)]
				_bed_piece(tool, spots, ways, [Vector3(1, 0, 0), halves[0], halves[2]])
				_bed_piece(tool, spots, ways, [halves[0], Vector3(0, 1, 0), halves[1]])
				_bed_piece(tool, spots, ways, [halves[2], halves[1], Vector3(0, 0, 1)])
				_bed_piece(tool, spots, ways, [halves[0], halves[1], halves[2]])
	return _finish(tool, -1)


static func _bed_corner(at: Vector2i) -> Array[Vector3]:
	return [Vector3(at.x, _ground(at) + BED_LIFT_M, at.y),
		Vector3(_ground(at + Vector2i.LEFT) - _ground(at + Vector2i.RIGHT), 2.0, _ground(at + Vector2i.UP) - _ground(at + Vector2i.DOWN)).normalized()]


## A piece of one of the ground's triangles, its corners given as shares of the triangle's three.
static func _bed_piece(tool: SurfaceTool, spots: PackedVector3Array, ways: PackedVector3Array, corners: Array[Vector3]) -> void:
	for part: Vector3 in corners:
		var spot: Vector3 = spots[0] * part.x + spots[1] * part.y + spots[2] * part.z
		var shade: float = 1.0 - 0.06 * float(posmod(roundi(spot.x) * 7 + roundi(spot.z) * 13, 3))
		tool.set_color(Color(shade, shade, shade, 1.0 - smoothstep(BED_FADE.x, BED_FADE.y, _share(Vector2(spot.x, spot.z)))))
		tool.set_normal((ways[0] * part.x + ways[1] * part.y + ways[2] * part.z).normalized())
		tool.add_vertex(spot)


static func _share(at: Vector2) -> float:
	return ((at - PuckerLake.CENTER) / PuckerLake.RADII).length()


## A point of the ellipse `share` of the way out from the middle.
static func _rim(turn: int, share: float) -> Vector2:
	return PuckerLake.CENTER + Vector2.from_angle(TAU * turn / SIDES) * PuckerLake.RADII * share


## The point `out_m` past the shore.
static func _outside(turn: float, out_m: float) -> Vector2:
	var on: Vector2 = PuckerLake.CENTER + Vector2.from_angle(TAU * turn / SIDES) * PuckerLake.RADII
	return on + ((on - PuckerLake.CENTER) / (PuckerLake.RADII * PuckerLake.RADII)).normalized() * out_m


# --- The shore ----------------------------------------------------------------------------

## Gathers corners, normals and colors for one mesh.
class Form extends RefCounted:
	var spots := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var order := PackedInt32Array()


	## A rounded skin over rows of points, `wide` to a row, each row beside the last.
	func skin(at: PackedVector3Array, tints: PackedColorArray, wide: int, closed: bool = false) -> void:
		var first: int = spots.size()
		@warning_ignore("integer_division")
		var rows: int = at.size() / wide
		for row: int in rows:
			var before: int = posmod(row - 1, rows) if closed else maxi(row - 1, 0)
			var after: int = posmod(row + 1, rows) if closed else mini(row + 1, rows - 1)
			for i: int in wide:
				var along: Vector3 = at[after * wide + i] - at[before * wide + i]
				var over: Vector3 = at[row * wide + mini(i + 1, wide - 1)] - at[row * wide + maxi(i - 1, 0)]
				var up: Vector3 = along.cross(over).normalized()
				normals.append(Vector3.UP if up.is_zero_approx() else up if up.y >= 0.0 else -up)
		spots.append_array(at)
		colors.append_array(tints)
		for row: int in rows if closed else rows - 1:
			var here: int = first + row * wide
			var next: int = first + posmod(row + 1, rows) * wide
			for i: int in wide - 1:
				_face(here + i, next + i, next + i + 1)
				_face(here + i, next + i + 1, here + i + 1)


	## One triangle, turned so that it is seen from above.
	func _face(a: int, b: int, c: int) -> void:
		var up: float = (spots[b] - spots[a]).cross(spots[c] - spots[a]).y
		order.append_array(PackedInt32Array([a, b, c] if up <= 0.0 else [a, c, b]))


	## The part of a flattened, slightly squared pebble between two heights, as shares of its own.
	## `tint` gets how high on the pebble a corner is, 0 to 1.
	func pebble(place: Transform3D, around: int, lows: PackedFloat32Array, square: float, tint: Callable) -> void:
		var first: int = spots.size()
		var bend: Basis = place.basis.inverse().transposed()
		for low: float in lows:
			var out: float = pow(maxf(0.0, 1.0 - low * low), square * 0.5)
			for i: int in around:
				var way := Vector2.from_angle(TAU * i / around)
				var bump: float = 1.0 + 0.10 * sin(way.angle() * 2.0 + place.origin.x * 9.0) + 0.06 * sin(way.angle() * 3.0 + place.origin.z * 7.0)
				var at := Vector3(way.x * out * bump, low, way.y * out * bump)
				spots.append(place * at)
				normals.append((bend * Vector3(way.x * out, low, way.y * out)).normalized())
				colors.append(tint.call(low, way.angle()))
		for row: int in lows.size() - 1:
			for i: int in around:
				var next: int = (i + 1) % around
				var a: int = first + row * around + i
				var b: int = first + row * around + next
				order.append_array(PackedInt32Array([a, b, b + around, a, b + around, a + around]))


	## A block without its underside.
	func block(low: Vector3, high: Vector3, tint: Color) -> void:
		top(low, high, high.y, tint)
		for way: Vector2i in SIDE_WAYS:
			side(low, high, way, tint)


	func top(low: Vector3, high: Vector3, y: float, tint: Color) -> void:
		_flat([Vector3(low.x, y, low.z), Vector3(high.x, y, low.z), Vector3(high.x, y, high.z), Vector3(low.x, y, high.z)], Vector3.UP, tint)


	func side(low: Vector3, high: Vector3, way: Vector2i, tint: Color) -> void:
		var out := Vector3(way.x, 0.0, way.y)
		var middle: Vector3 = (low + high) * 0.5
		var half: Vector3 = (high - low) * 0.5
		var across := Vector3(-out.z * half.x, 0.0, out.x * half.z)
		var face: Vector3 = middle + Vector3(out.x * half.x, 0.0, out.z * half.z)
		var up := Vector3.UP * half.y
		_flat([face - across + up, face + across + up, face + across - up, face - across - up], out, tint)


	func _flat(at: Array[Vector3], out: Vector3, tint: Color) -> void:
		var first: int = spots.size()
		for point: Vector3 in at:
			spots.append(point)
			normals.append(out)
			colors.append(tint)
		var turned: bool = (at[1] - at[0]).cross(at[2] - at[0]).dot(out) > 0.0
		for i: int in [0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]:
			order.append(first + i)


	## Another mesh's surface, moved to `place` and given one color.
	func add(arrays: Array, place: Transform3D, tint: Color) -> void:
		var first: int = spots.size()
		var bend: Basis = place.basis.inverse().transposed()
		spots.append_array(place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		for way: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			normals.append((bend * way).normalized())
			colors.append(tint)
		if arrays[Mesh.ARRAY_INDEX] == null:
			order.append_array(PackedInt32Array(range(first, spots.size())))
			return
		for corner: int in arrays[Mesh.ARRAY_INDEX]:
			order.append(first + corner)


	func mesh() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = spots
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = order
		if uv.size() == spots.size():
			arrays[Mesh.ARRAY_TEX_UV] = uv
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return out


## A mesh that is the same on every farm, made the first time only.
static var _piece_mat: StandardMaterial3D = null
static var _crust_grid: Array = []
static var _bank_room: PackedFloat32Array = []
static var _block_tops: Dictionary[Vector2i, float] = {}


static func _kept(called: String, is_soft: bool, make: Callable) -> ArrayMesh:
	var key: String = "%s %s" % [called, is_soft]
	if not _tiles.has(key):
		_tiles[key] = (make.call(is_soft) as Form).mesh()
	return _tiles[key]


## How far round the ellipse `at` is, as the angle that _on_shore takes.
static func _round_at(at: Vector2) -> float:
	return ((at - PuckerLake.CENTER) / PuckerLake.RADII).angle()


## The point `out_m` past the shore, or inside it when negative.
static func _on_shore(round_rad: float, out_m: float) -> Vector2:
	return _outside(round_rad / TAU * SIDES, out_m)


## 0 in the northeast to 1 in the southwest, where the shore is widest.
static func _southwest(round_rad: float) -> float:
	return 0.5 + 0.5 * cos(round_rad - PI * 0.75)


## Whether `at` lies less than `near_m` from the deep water, where nobody can walk.
static func is_closed(at: Vector2, near_m: float) -> bool:
	for block: Rect2 in PuckerLake.blocks():
		if block.grow(near_m).has_point(at):
			return true
	return false


## How far from `from` along `way` the ground may stand out of the water, `most` at the farthest.
static func _open_m(from: Vector2, way: Vector2, most: float) -> float:
	var open: float = 0.0
	while open < most and not is_closed(from + way * (open + 0.05), OPEN_M):
		open += 0.05
	return minf(open, most)


## The most the bank may reach over the water, so that it never covers the deep part.
static func _bank_room_m(round_rad: float) -> float:
	if _bank_room.is_empty():
		for turn: int in BANK_TURNS:
			var on: Vector2 = _on_shore(TAU * turn / BANK_TURNS, 0.0)
			_bank_room.append(_open_m(on, on - _on_shore(TAU * turn / BANK_TURNS, 1.0), BANK_IN_M.y * 1.75))
	var at: float = fposmod(round_rad, TAU) / TAU * BANK_TURNS
	return minf(_bank_room[floori(at) % BANK_TURNS], _bank_room[ceili(at) % BANK_TURNS])


## How far the bank reaches over the water, meters.
static func bank_in(round_rad: float) -> float:
	var uneven: float = 1.0 + 0.34 * sin(round_rad * 5.0 + 1.3) + 0.24 * sin(round_rad * 11.0 + 0.4) + 0.14 * sin(round_rad * 19.0)
	return minf(lerpf(BANK_IN_M.x, BANK_IN_M.y, _southwest(round_rad)) * uneven, _bank_room_m(round_rad))


## How far it reaches up the land.
static func bank_out(round_rad: float) -> float:
	var uneven: float = 1.0 + 0.18 * sin(round_rad * 4.0 + 2.0) + 0.14 * sin(round_rad * 9.0 + 1.0) + 0.08 * sin(round_rad * 17.0)
	return lerpf(BANK_OUT_M.x, BANK_OUT_M.y, _southwest(round_rad)) * uneven


static func bank_rise(round_rad: float) -> float:
	return BANK_HIGH_M * (0.80 + 0.12 * sin(round_rad * 7.0 + 0.6) + 0.08 * sin(round_rad * 16.0))


## The ground that stays bare of bank and stones: the pads, the dock and the umbrellas' mats.
static func kept_clear_m(at: Vector2) -> float:
	var gap: float = INF
	for box: Rect2 in [PuckerLake.PAD_SOUTH, PuckerLake.PAD_WEST, DOCK_CLEAR]:
		gap = minf(gap, PuckerLake._outside_m(at, box))
	for spot: Vector2 in UMBRELLAS_AT:
		gap = minf(gap, at.distance_to(spot) - 1.25)
	for home: Vector2 in [REFUGE_AT, DRIP_AT]:
		gap = minf(gap, at.distance_to(home) - REFUGE_RING_M - 0.2)
	return gap


## How much of the bank is there: 0 on what stays clear and where a groove comes through.
static func bank_share(at: Vector2) -> float:
	return minf(smoothstep(0.02, 0.6, kept_clear_m(at)), smoothstep(0.5, 0.95, PuckerLake.groove_gap_m(at)))


## The bank's top `out_m` from the shore. Its inner end dips under the water, its outer end into the land.
static func _bank_y(round_rad: float, at: Vector2, out_m: float) -> float:
	var ground: float = _ground(at)
	var over: float = bank_in(round_rad)
	var rise: float = bank_rise(round_rad)
	var full: float
	if out_m <= 0.25:
		# A lip as round as a finger, then a slope under the water.
		var lip: float = clampf((out_m + over) / 0.26, 0.0, 1.0)
		full = maxf(PuckerLake.WATER_LEVEL_M, ground) + rise * (0.25 + 0.75 * sin(lip * PI * 0.5))
		if out_m < -over:
			full = PuckerLake.WATER_LEVEL_M - 0.06 - 0.9 * (-over - out_m)
	else:
		var land: float = clampf((out_m - 0.25) / maxf(bank_out(round_rad) - 0.25, 0.1), 0.0, 1.0)
		full = ground + lerpf(rise, -0.05, land * land * (3.0 - 2.0 * land)) + 0.015 * sin(out_m * 9.0 + round_rad * 13.0) * (1.0 - land)
	return lerpf(minf(ground, PuckerLake.WATER_LEVEL_M) - 0.14, minf(full, maxf(ground, PuckerLake.WATER_LEVEL_M) + BANK_HIGH_M), bank_share(at))


## Where the bank's rows lie, from the bed out to the land.
static func _bank_rows(round_rad: float) -> PackedFloat32Array:
	var over: float = bank_in(round_rad)
	var out: float = bank_out(round_rad)
	return PackedFloat32Array([-over - 0.35, -over - 0.03, -over, -over + 0.09, -over + 0.26, 0.25,
		lerpf(0.25, out, 0.25), lerpf(0.25, out, 0.5), lerpf(0.25, out, 0.75), out])


static func _speckle() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = PLANT_SEED
	noise.frequency = 0.9
	noise.fractal_octaves = 2
	return noise


## The rounded lip all the way round, the three grooves' linings and the fans at their mouths.
static func _banks(is_soft: bool) -> Form:
	var form := Form.new()
	if not is_soft:
		_bank_blocks(form)
		return form
	var at := PackedVector3Array()
	var tints := PackedColorArray()
	var noise: FastNoiseLite = _speckle()
	for turn: int in BANK_TURNS:
		var way: float = TAU * turn / BANK_TURNS
		var rows: PackedFloat32Array = _bank_rows(way)
		for i: int in rows.size():
			var spot: Vector2 = _on_shore(way, rows[i])
			at.append(Vector3(spot.x, _bank_y(way, spot, rows[i]), spot.y))
			var dry: float = smoothstep(-0.1, 0.9, rows[i] + 0.35 * noise.get_noise_2dv(spot * 1.5))
			tints.append(MUD.lerp(LAND[1], dry).darkened(0.09 * (0.5 + noise.get_noise_2dv(spot * 3.0))) if i > 1 else MUD.darkened(0.25))
	form.skin(at, tints, _bank_rows(0.0).size(), true)
	for groove: int in PuckerLake.GROOVES.size():
		_lining(form, groove)
	return form


## A groove's middle from the mouth up, a point each STEP_M, its corners rounded.
static func groove_line(groove: int) -> PackedVector2Array:
	var line: Array = PuckerLake.GROOVES[groove]
	var raw := PackedVector2Array()
	for i: int in line.size() - 1:
		var many: int = ceili((line[i] as Vector2).distance_to(line[i + 1]) / STEP_M)
		for step: int in many:
			raw.append((line[i] as Vector2).lerp(line[i + 1], float(step) / many))
	raw.append(line[-1])
	var out := PackedVector2Array()
	for i: int in raw.size():
		var reach: int = mini(3, mini(i, raw.size() - 1 - i))
		var sum := Vector2.ZERO
		for near: int in range(i - reach, i + reach + 1):
			sum += raw[near]
		out.append(sum / (reach * 2 + 1))
	return out


## The height of the groove's floor at each point of its line: no dips on the way down.
static func groove_floor(line: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for at: Vector2 in line:
		var ground: float = _over(at, 0.26)
		out.append(ground if out.is_empty() else clampf(out[-1], ground, ground + 0.06))
	return out


## The highest ground close round `at`, so that nothing laid on it is poked through.
static func _over(at: Vector2, near_m: float) -> float:
	var top: float = _ground(at)
	for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		top = maxf(top, _ground(at + way * near_m))
	return top


static func _beside(line: PackedVector2Array, i: int) -> Vector2:
	return (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal()


static func _lining(form: Form, groove: int) -> void:
	var line: PackedVector2Array = groove_line(groove)
	var levels: PackedFloat32Array = groove_floor(line)
	var noise: FastNoiseLite = _speckle()
	var bed: Color = GROOVE_BEDS[groove]
	var at := PackedVector3Array()
	var tints := PackedColorArray()
	for i: int in line.size():
		var ends: float = smoothstep(0.0, 3.0, float(line.size() - 1 - i))
		var wide: float = GROOVE_WIDE_M[groove] * (1.0 + 0.16 * sin(i * 0.9 + groove) + 0.1 * sin(i * 2.1)) * lerpf(0.5, 1.0, ends)
		for across: int in LINING_AT.size():
			var spot: Vector2 = line[i] + _beside(line, i) * LINING_AT[across] * wide
			var up: float = LINING_UP[across] * (1.0 + 0.5 * noise.get_noise_2dv(spot * 2.0)) * ends - 0.05 * (1.0 - ends)
			var ground: float = _ground(spot)
			var y: float = ground + up
			if absf(LINING_AT[across]) < 0.3:
				y = maxf(levels[i], _over(spot, 0.16)) + lerpf(-0.12, 0.012, ends)
			elif absf(LINING_AT[across]) < 1.0:
				y = maxf(y, levels[i] + lerpf(-0.12, 0.045, ends))
			at.append(Vector3(spot.x, y, spot.y))
			var grain: float = noise.get_noise_2dv(spot * 3.0)
			var color: Color = bed.darkened(0.2 if absf(LINING_AT[across]) < 0.4 else 0.0).lightened(0.18 * maxf(0.0, grain)).darkened(0.16 * maxf(0.0, -grain))
			# Its rims run out into the land's own color.
			var land: float = maxf(smoothstep(0.55, 1.25, absf(LINING_AT[across]) + 0.35 * grain), 1.0 - ends)
			tints.append(color.lerp(LAND[1], land))
	form.skin(at, tints, LINING_AT.size())
	# The fan: what the trickle drops where it meets the still water.
	at.clear()
	tints.clear()
	var mouth: Vector2 = line[0]
	var inward: float = (PuckerLake.CENTER - mouth).angle()
	for turn: int in 21:
		var off: float = lerpf(-1.9, 1.9, turn / 20.0)
		var reach: float = FAN_M[groove] * (0.84 + 0.12 * sin(off * 4.0 + groove * 2.0) + 0.07 * sin(off * 9.0)) * (1.0 - 0.16 * absf(off))
		# It is under the water before the deep part begins.
		var wet: float = _open_m(mouth, Vector2.from_angle(inward + off), reach * 0.75) / reach
		for share: float in [0.0, wet * 0.28, wet * 0.56, wet * 0.78, wet, lerpf(wet, 1.0, 0.5), 1.0]:
			var spot: Vector2 = mouth + Vector2.from_angle(inward + off) * reach * share
			var grain: float = noise.get_noise_2dv(spot * 3.0)
			var top: float = maxf(PuckerLake.WATER_LEVEL_M, _ground(spot)) + 0.055 + 0.03 * grain
			at.append(Vector3(spot.x, lerpf(top, _ground(spot) - 0.05, smoothstep(wet * 0.56, wet, share)), spot.y))
			tints.append(bed.lightened(0.18 * maxf(0.0, grain)).darkened(0.16 * maxf(0.0, -grain) + 0.1 * smoothstep(0.5, 0.7, share)))
	form.skin(at, tints, 7)


# --- Stones ---

## Where each stone lies: x and z on the ground, half its width, and the cluster it is of.
static func stone_places() -> PackedVector4Array:
	var out := PackedVector4Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = PLANT_SEED
	for cluster: int in CLUSTERS.size():
		var row: Array = CLUSTERS[cluster]
		var middle: Vector2 = _on_shore(deg_to_rad(row[0]), row[1])
		var along: Vector2 = _on_shore(deg_to_rad(row[0] + 1.0), row[1]) - middle
		for i: int in int(row[2]):
			var half: float = float(row[4]) * (1.0 if i == 0 else rng.randf_range(0.5, 0.72) if i < 3 else rng.randf_range(0.24, 0.42))
			for attempt: int in 20:
				var off: Vector2 = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (0.0 if i == 0 and attempt == 0 else 1.0)
				var at: Vector2 = middle + along.normalized() * off.x * float(row[3]) + along.normalized().orthogonal() * off.y * float(row[3]) * 0.55
				if stone_fits(at, half, out):
					out.append(Vector4(at.x, at.y, half, cluster))
					break
	return out


static func stone_fits(at: Vector2, half: float, others: PackedVector4Array) -> bool:
	if kept_clear_m(at) < half + 0.15 or PuckerLake.groove_gap_m(at) < half + 0.75 or PuckerLake.shore_m(at) < -0.35:
		return false
	for deg: float in FLOWERS_DEG:
		if at.distance_to(_flowers_at(FLOWERS_DEG.find(deg))) < half + 0.5:
			return false
	for other: Vector4 in others:
		if at.distance_to(Vector2(other.x, other.y)) < (half + other.z) * 0.86:
			return false
	return true


static func _flowers_at(i: int) -> Vector2:
	return _outside(FLOWERS_DEG[i] / 360.0 * SIDES, 1.9 + 0.25 * (i % 3))


## A stone's own shape, sunk to about its middle.
static func _stone_place(stone: Vector4, i: int) -> Transform3D:
	var tall: float = 0.62 + 0.16 * sin(i * 2.4)
	var long: float = 1.0 - 0.18 * absf(sin(i * 1.7))
	return Transform3D(Basis(Vector3.UP, i * 2.39).scaled_local(Vector3(stone.z, stone.z * tall, stone.z * long)),
		Vector3(stone.x, _ground(Vector2(stone.x, stone.y)) + stone.z * 0.06, stone.y))


## Clusters on the shore, and the gravel that tells the three grooves apart.
static func _stones(is_soft: bool) -> Form:
	var form := Form.new()
	var stones: PackedVector4Array = stone_places()
	for i: int in stones.size():
		var color: Color = STONES[i % STONES.size()]
		var place: Transform3D = _stone_place(stones[i], i)
		if is_soft:
			var around: int = 11 if stones[i].z > 0.2 else 8
			form.pebble(place, around, PackedFloat32Array([-0.35, 0.05, 0.4, 0.72, 0.92, 1.0]), 0.8,
				func(low: float, _way: float) -> Color: return color.darkened(0.42 * (1.0 - smoothstep(-0.1, 0.45, low))).lightened(0.1 * smoothstep(0.5, 1.0, low)))
		else:
			_stone_blocks(form, place.origin, stones[i].z, place.basis.y.length(), color)
	var rng := RandomNumberGenerator.new()
	rng.seed = PLANT_SEED + 3
	for groove: int in PuckerLake.GROOVES.size():
		var line: PackedVector2Array = groove_line(groove)
		for i: int in GRAVEL[groove]:
			var at_step: int = rng.randi_range(1, line.size() - 4)
			var side: float = (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.42, 0.86) * GROOVE_WIDE_M[groove]
			var at: Vector2 = line[at_step] + _beside(line, at_step) * side
			var half: float = rng.randf_range(GRAVEL_M[groove].x, GRAVEL_M[groove].y) * (1.0 if i % 4 > 0 else 1.5)
			var turn: float = rng.randf() * TAU
			var tones: Array = GRAVEL_TONES[groove]
			var color: Color = tones[i % tones.size()]
			if PuckerLake._outside_m(at, PuckerLake.PAD_WEST) < half + 0.05:
				continue
			# West: thin crooked plates of crust. North: round washed pebbles. East: some of each.
			var plate: bool = groove == 0 or (groove == 2 and i % 3 == 0)
			var spot := Vector3(at.x, _ground(at) + 0.05, at.y)
			if is_soft:
				var lay := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3) if plate else 0.0, turn, 0.0))
				form.pebble(Transform3D(lay.scaled_local(Vector3(half, half * (0.34 if plate else 0.72), half * (0.7 if plate else 0.9))), spot), 5 if plate else 7,
					PackedFloat32Array([-0.2, 0.75, 1.0]) if plate else PackedFloat32Array([-0.3, 0.3, 0.8, 1.0]), 0.5 if plate else 1.0,
					func(low: float, _way: float) -> Color: return color.darkened(0.3 * (1.0 - smoothstep(-0.2, 0.5, low))))
			else:
				var size := Vector3(half, half * (0.3 if plate else 0.8), half * (0.7 if plate else 1.0))
				form.block(spot - Vector3(size.x, 0.1, size.z), spot + size, color)
	return form


static func _stone_blocks(form: Form, at: Vector3, half: float, tall: float, color: Color) -> void:
	var low := Vector3(half, 0.2, half * 0.85)
	form.block(at - low, at + Vector3(low.x, tall * 0.62, low.z), color.darkened(0.12))
	if half > 0.16:
		form.block(at + Vector3(-half * 0.7, tall * 0.4, -half * 0.55), at + Vector3(half * 0.55, tall, half * 0.6), color)


# --- What grows on the shore: rust first, moss at the end ---

## Rust in rings with a thickness of its own. A corner's alpha says how long the rust there holds on.
static func _rust(is_soft: bool) -> Form:
	return _crust(is_soft, func(out_m: float, land_m: float, spot: Vector2, noise: FastNoiseLite) -> float:
		var rings: float = maxf(1.0 - absf(out_m - 0.12) / 0.26, 1.0 - absf(out_m - land_m * 0.68) / 0.24)
		return clampf(rings * 0.75 + 0.55 * noise.get_noise_2dv(spot), 0.0, 1.0), RUSTS, true)


static func _moss(is_soft: bool) -> Form:
	return _crust(is_soft, func(out_m: float, _land_m: float, spot: Vector2, noise: FastNoiseLite) -> float:
		return clampf((0.42 + 1.3 * noise.get_noise_2dv(spot * 0.8 + Vector2(31.0, 7.0))) * smoothstep(-0.1, 0.25, out_m), 0.0, 1.0), MOSSES, false)


## A second skin on the bank and the stones, `hold` deciding where. It sinks into the bank where it is thin.
static func _crust(is_soft: bool, hold: Callable, colors: Array[Color], at_the_foot: bool) -> Form:
	var form := Form.new()
	var noise: FastNoiseLite = _speckle()
	if is_soft:
		var at := PackedVector3Array()
		var tints := PackedColorArray()
		if _crust_grid.is_empty():
			_crust_grid = _crust_places()
		for turn: int in BANK_TURNS:
			var land: float = bank_out(TAU * turn / BANK_TURNS)
			for i: int in CRUST_ROWS:
				var here: Vector4 = _crust_grid[0][turn * CRUST_ROWS + i]
				var limits: Vector2 = _crust_grid[1][turn * CRUST_ROWS + i]
				var spot := Vector2(here.x, here.y)
				var much: float = hold.call(here.z, land, spot, noise) * here.w
				at.append(Vector3(spot.x, minf(limits.x - 0.012 + 0.07 * much, limits.y), spot.y))
				tints.append(Color(colors[0].lerp(colors[1], clampf(0.5 + noise.get_noise_2dv(spot * 3.0), 0.0, 1.0)), much))
		form.skin(at, tints, CRUST_ROWS, true)
	else:
		var tops: Dictionary[Vector2i, float] = _bank_tops()
		for cell: Vector2i in tops:
			var spot: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * CELL_M
			var way: float = _round_at(spot)
			var much: float = hold.call(PuckerLake.shore_m(spot), bank_out(way), spot, noise)
			if much > 0.15:
				var low := Vector3(cell.x * CELL_M, tops[cell] - 0.02, cell.y * CELL_M)
				form.block(low, low + Vector3(CELL_M, 0.04, CELL_M), Color(colors[0].lerp(colors[1], snappedf(clampf(0.5 + 1.4 * noise.get_noise_2dv(spot * 2.0), 0.0, 1.0), 0.25)), much))
	var stones: PackedVector4Array = stone_places()
	for i: int in stones.size():
		var place: Transform3D = _stone_place(stones[i], i)
		var much: float = clampf(0.62 + 0.38 * sin(i * 3.1), 0.0, 1.0)
		var color: Color = colors[i % 2]
		if is_soft:
			place.basis = place.basis.scaled_local(Vector3.ONE * 1.07)
			var tint: Callable = (func(low: float, way: float) -> Color: return Color(color, much * (1.0 - smoothstep(-0.05, 0.5, low + 0.22 * sin(way * 3.0 + i) + 0.14 * sin(way * 7.0 + i * 2.0))))) if at_the_foot \
				else (func(low: float, way: float) -> Color: return Color(color, much * smoothstep(0.35, 0.85, low + 0.14 * sin(way * 3.0 + i) + 0.1 * sin(way * 7.0 + i * 2.0))))
			form.pebble(place, 11 if stones[i].z > 0.2 else 8, PackedFloat32Array([-0.2, 0.05, 0.25, 0.45, 0.68] if at_the_foot else [0.45, 0.72, 0.92, 1.0]), 0.8, tint)
		else:
			var half: float = stones[i].z
			var tall: float = place.basis.y.length()
			if at_the_foot:
				form.block(place.origin - Vector3(half + 0.03, 0.1, half * 0.85 + 0.03), place.origin + Vector3(half + 0.03, tall * 0.25, half * 0.85 + 0.03), Color(color, much))
			elif half > 0.16:
				form.block(place.origin + Vector3(-half * 0.72, tall * 0.9, -half * 0.57), place.origin + Vector3(half * 0.57, tall + 0.04, half * 0.62), Color(color, much))
	return form


## Where the second skin's corners lie, the same for rust and moss: [x, z, meters out from the shore
## and the bank's share] of each, and [the bank's top, the highest a corner may be].
static func _crust_places() -> Array:
	var places := PackedVector4Array()
	var limits := PackedVector2Array()
	for turn: int in BANK_TURNS:
		var way: float = TAU * turn / BANK_TURNS
		for i: int in CRUST_ROWS:
			var out: float = lerpf(-bank_in(way) + 0.03, bank_out(way), float(i) / (CRUST_ROWS - 1))
			var spot: Vector2 = _on_shore(way, out)
			places.append(Vector4(spot.x, spot.y, out, bank_share(spot)))
			limits.append(Vector2(_bank_y(way, spot, out), maxf(_ground(spot), PuckerLake.WATER_LEVEL_M) + BANK_HIGH_M + 0.02))
	return [places, limits]


# --- The standard look's own shore: square blocks in steps ---

## The top of each block of the bank, by its square.
static func _bank_tops() -> Dictionary[Vector2i, float]:
	if not _block_tops.is_empty():
		return _block_tops.duplicate()
	var out: Dictionary[Vector2i, float] = {}
	var reach: Vector2 = PuckerLake.RADII + Vector2.ONE * (BANK_OUT_M.y * 1.5)
	var low := Vector2i(((PuckerLake.CENTER - reach) / CELL_M).floor())
	var high := Vector2i(((PuckerLake.CENTER + reach) / CELL_M).ceil())
	for z: int in range(low.y, high.y):
		for x: int in range(low.x, high.x):
			var at: Vector2 = (Vector2(x, z) + Vector2.ONE * 0.5) * CELL_M
			var share: float = _share(at)
			if share < 0.85 or share > 1.35:
				continue
			var shore: float = PuckerLake.shore_m(at)
			var way: float = _round_at(at)
			if shore < -bank_in(way) or shore > bank_out(way) or is_closed(at, CELL_M * 0.5):
				continue
			var flat: bool = bank_share(at) < 0.45
			# By the dock the bank goes on as one flat step, low enough to walk over.
			if flat and (PuckerLake._outside_m(at, DOCK_CLEAR) > 0.5 or minf(at.distance_to(REFUGE_AT), at.distance_to(DRIP_AT)) < REFUGE_RING_M + 0.2):
				continue
			var land: float = clampf(shore / bank_out(way), 0.0, 1.0)
			var rise: float = 0.02 if flat else 0.11 if land < 0.35 else 0.08 if land < 0.7 else 0.05
			out[Vector2i(x, z)] = maxf(_ground(at), PuckerLake.WATER_LEVEL_M) + rise
	_block_tops = out
	return out.duplicate()


static func _bank_blocks(form: Form) -> void:
	var tops: Dictionary[Vector2i, float] = _bank_tops()
	var tints: Dictionary[Vector2i, Color] = {}
	for cell: Vector2i in tops:
		var out: float = PuckerLake.shore_m((Vector2(cell) + Vector2.ONE * 0.5) * CELL_M)
		tints[cell] = MUD.lerp(LAND[0], clampf(snappedf(out + 0.2, 0.3), 0.0, 1.0)).darkened(0.05 * posmod(cell.x * 7 + cell.y * 5, 3))
	for groove: int in PuckerLake.GROOVES.size():
		var line: PackedVector2Array = groove_line(groove)
		for i: int in line.size():
			for across: int in range(-4, 5):
				var cell := Vector2i(((line[i] + _beside(line, i) * across * CELL_M * 0.9) / CELL_M).floor())
				var at: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * CELL_M
				var gap: float = PuckerLake.groove_gap_m(at)
				if tops.has(cell) or gap > GROOVE_WIDE_M[groove] * (0.9 + 0.2 * (posmod(cell.x * 3 + cell.y, 3) - 1)):
					continue
				tops[cell] = _over(at, CELL_M * 0.5) + (0.015 if gap < 0.26 else 0.05)
				tints[cell] = GROOVE_BEDS[groove].darkened(0.05 * posmod(cell.x + cell.y, 3))
		var fan: int = ceili(FAN_M[groove] / CELL_M)
		var middle := Vector2i((line[0] / CELL_M).floor())
		for z: int in range(-fan, fan + 1):
			for x: int in range(-fan, fan + 1):
				var cell: Vector2i = middle + Vector2i(x, z)
				var at: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * CELL_M
				var gap: float = at.distance_to(line[0])
				if tops.has(cell) or gap > FAN_M[groove]:
					continue
				tops[cell] = maxf(PuckerLake.WATER_LEVEL_M, _ground(at)) + (0.04 if gap < FAN_M[groove] * 0.6 and not is_closed(at, CELL_M * 0.5) else -0.06)
				tints[cell] = GROOVE_BEDS[groove].darkened(0.05 * posmod(cell.x + cell.y, 3))
	for cell: Vector2i in tops:
		var low := Vector3(cell.x * CELL_M, tops[cell] - 0.3, cell.y * CELL_M)
		var high := Vector3(low.x + CELL_M, tops[cell], low.z + CELL_M)
		form.top(low, high, high.y, tints[cell])
		for way: Vector2i in SIDE_WAYS:
			if tops.get(cell + way, -INF) < tops[cell] - 0.004:
				form.side(low, high, way, tints[cell].darkened(0.12))


# --- The shine and the trickles ---

## Half the width of a trickle at a point of its line.
static func _trickle_half(groove: int, i: int) -> float:
	return TRICKLE_M[groove] * (1.0 + 0.22 * sin(i * 1.1 + groove) + 0.12 * sin(i * 2.7))


## The trickle's middle, from out on its fan up to the head of the groove.
static func trickle_line(groove: int) -> PackedVector3Array:
	var line: PackedVector2Array = groove_line(groove)
	var levels: PackedFloat32Array = groove_floor(line)
	var out := PackedVector3Array()
	var inward: Vector2 = (PuckerLake.CENTER - line[0]).normalized()
	for share: float in [0.72, 0.5, 0.25]:
		var at: Vector2 = line[0] + inward * FAN_M[groove] * share
		out.append(Vector3(at.x, PuckerLake.WATER_LEVEL_M + 0.09 - 0.07 * smoothstep(0.35, 0.72, share), at.y))
		if is_closed(at, OPEN_M + CELL_M):
			out[-1].y = PuckerLake.WATER_LEVEL_M + SHINE_UP_M + 0.004
	for i: int in line.size() - 1:
		out.append(Vector3(line[i].x, maxf(levels[i], PuckerLake.WATER_LEVEL_M + (0.05 if i < 2 else 0.0)) + 0.035, line[i].y))
	return out


static func _trickles(form: Form, is_soft: bool) -> void:
	for groove: int in PuckerLake.GROOVES.size():
		var line: PackedVector3Array = trickle_line(groove)
		var flat := PackedVector2Array()
		for at: Vector3 in line:
			flat.append(Vector2(at.x, at.z))
		if not is_soft:
			_trickle_blocks(form, groove, line)
			continue
		var skin := PackedVector3Array()
		var tints := PackedColorArray()
		for i: int in line.size():
			var half: float = _trickle_half(groove, i) * (1.0 + 0.6 * maxf(0.0, 3.0 - i) / 3.0)
			var ends: float = minf(smoothstep(0.0, 3.0, i), smoothstep(0.0, 4.0, line.size() - 1 - i))
			for across: int in [-1, 0, 1]:
				var at: Vector2 = flat[i] + _beside(flat, i) * half * across
				skin.append(Vector3(at.x, maxf(line[i].y, _over(at, 0.12) + 0.03), at.y))
				tints.append(Color(TRICKLES[groove], ends).srgb_to_linear())
				form.uv.append(Vector2(across, i * STEP_M))
				form.uv2.append(Vector2(1.0, 0.0))
		form.skin(skin, tints, 3)


static func _trickle_blocks(form: Form, groove: int, line: PackedVector3Array) -> void:
	var done: Dictionary[Vector2i, bool] = {}
	for step: int in line.size() * 3 - 2:
		@warning_ignore("integer_division")
		var i: int = step / 3
		var on: Vector3 = line[i].lerp(line[mini(i + 1, line.size() - 1)], (step % 3) / 3.0)
		var cell := Vector2i((Vector2(on.x, on.z) / CELL_M).floor())
		if done.has(cell):
			continue
		done[cell] = true
		var low := Vector3(cell.x * CELL_M, on.y, cell.y * CELL_M)
		var middle: float = _over((Vector2(cell) + Vector2.ONE * 0.5) * CELL_M, CELL_M * 0.5)
		var y: float = maxf(on.y, middle + 0.035)
		if is_closed((Vector2(cell) + Vector2.ONE * 0.5) * CELL_M, CELL_M * 0.5):
			y = PuckerLake.WATER_LEVEL_M + SHINE_UP_M + 0.004
		form.top(low, low + Vector3(CELL_M, 0.0, CELL_M), y, TRICKLES[groove].lightened(0.12 if posmod(step, 7) < 2 else 0.0))


## Where the shine's own edge lies, meters out from the shore: under the bank's lip, and up the sand where there is none.
static func shine_edge(round_rad: float) -> float:
	var bare: float = 1.0 - bank_share(_on_shore(round_rad, 0.0))
	var wash: float = 0.17 + 0.09 * sin(round_rad * 14.0) + 0.06 * sin(round_rad * 31.0 + 1.0)
	return lerpf(-bank_in(round_rad), wash, bare)


## One thin sheet over the water. UV.x is the meters in from its edge; UV2.x is 1 on the trickles.
static func _shine(is_soft: bool) -> Form:
	var form := Form.new()
	if is_soft:
		var at := PackedVector3Array()
		var tints := PackedColorArray()
		for turn: int in SHINE_TURNS:
			var way: float = TAU * turn / SHINE_TURNS
			var edge: float = shine_edge(way)
			for i: int in SHINE_IN_M.size() + 2:
				var spot: Vector2
				var inside: float
				if i < SHINE_IN_M.size():
					inside = SHINE_IN_M[i]
					spot = _on_shore(way, edge - inside)
				else:
					var share: float = 0.4 if i == SHINE_IN_M.size() else 0.0
					spot = PuckerLake.CENTER + Vector2.from_angle(way) * PuckerLake.RADII * share
					inside = 4.8 if share > 0.0 else 8.0
				var y: float = PuckerLake.WATER_LEVEL_M + SHINE_UP_M
				# On the level pad the bed lies over the water, and two level faces this close flicker.
				if _share(spot) > 0.9:
					y = maxf(y, _ground(spot) + BED_LIFT_M + SHINE_CLEAR_M)
				at.append(Vector3(spot.x, y, spot.y))
				tints.append(Color.WHITE)
				form.uv.append(Vector2(inside, way))
				form.uv2.append(Vector2.ZERO)
		form.skin(at, tints, SHINE_IN_M.size() + 2, true)
	_trickles(form, is_soft)
	return form


## What the shore is at a stage: the bank's tint, the stones' tint, and [the least hold at which rust
## stays, the same for moss, how strong the foam is, how cloudy the water].
static func shore_of(stage: int) -> Array[Color]:
	return [BANK_TINTS[stage], STONE_TINTS[stage], SHORE_MIX[stage]]


# --- Pieces -----------------------------------------------------------------------------

static func on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _ground(at), at.y)


static func on_water(at: Vector2, up_m: float = 0.0) -> Vector3:
	return Vector3(at.x, PuckerLake.WATER_LEVEL_M + up_m, at.y)


## Bound every terrain triangle that can lie under a mat by its highest vertex.
static func _high_ground(at: Vector2, reach_m: float) -> float:
	var low := Vector2i((at - Vector2.ONE * reach_m).floor())
	var high := Vector2i((at + Vector2.ONE * reach_m).ceil())
	var top: float = -INF
	for z: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			top = maxf(top, Terrain.natural(Vector2i(x, z)))
	return top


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


## One mesh of many pieces, drawn at once: each piece's color is in its corners. `pieces` holds [mesh, place, color].
static func _joined(pieces: Array[Array]) -> MeshInstance3D:
	if _piece_mat == null:
		_piece_mat = StandardMaterial3D.new()
		_piece_mat.vertex_color_use_as_albedo = true
		_piece_mat.vertex_color_is_srgb = true
		_piece_mat.roughness = TunnelLook.MATTE_ROUGHNESS
	var form := Form.new()
	var known: Dictionary[Mesh, Array] = {}
	for piece: Array in pieces:
		if not known.has(piece[0]):
			known[piece[0]] = (piece[0] as Mesh).surface_get_arrays(0)
		form.add(known[piece[0]], piece[1], piece[2])
	var out := MeshInstance3D.new()
	out.mesh = form.mesh()
	(out.mesh as ArrayMesh).surface_set_material(0, _piece_mat)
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


## A lump for the smallest things, with few faces.
static func _bead(is_soft: bool) -> Mesh:
	var out: Mesh = _lump(is_soft)
	if out is SphereMesh:
		(out as SphereMesh).radial_segments = 6
		(out as SphereMesh).rings = 1
	return out


static func _flowers(pieces: Array[Array], at: Vector3, is_soft: bool, rng: RandomNumberGenerator, petals: Color) -> void:
	var bead: Mesh = _bead(is_soft)
	for i: int in 7:
		var off: Vector2 = Vector2.from_angle(rng.randf() * TAU) * 0.5 * sqrt(rng.randf())
		var high: float = rng.randf_range(0.22, 0.4)
		pieces.append([_rod(is_soft, 0.05, high), _at(at + Vector3(off.x, high * 0.5 - 0.03, off.y)), REED])
		for petal: int in 5 if is_soft else 4:
			var way: Vector2 = Vector2.from_angle(TAU * petal / (5.0 if is_soft else 4.0) + (i if is_soft else 0)) * 0.085
			pieces.append([bead, _at(at + Vector3(off.x + way.x, high + 0.01, off.y + way.y), Vector3(0.13, 0.05, 0.1), -way.angle()), petals])
		pieces.append([bead, _at(at + Vector3(off.x, high + 0.03, off.y), Vector3(0.1, 0.08, 0.1)), HEART])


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
	var cache: Dictionary[Vector2i, float] = {}
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size: float = VoxelWater.COLUMN_M
	var y := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	if is_soft:
		for ring: int in 12:
			for turn: int in 32:
				var at := PackedVector2Array()
				for step: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					at.append(Vector2.from_angle(PI * (turn + step.y) / 32.0) * BLUE_M * (ring + step.x) / 12.0)
				if _blue_clear(at, cache):
					_quad(tool, at, y, _blues(at))
	else:
		var wide: int = ceili(BLUE_M / size)
		for z: int in wide:
			for x: int in range(-wide, wide):
				var low: Vector2 = Vector2(x, z) * size
				var color: Color = _blues(PackedVector2Array([low + Vector2.ONE * size * 0.5]))[0]
				var at := PackedVector2Array([low, low + Vector2(size, 0), low + Vector2(size, size), low + Vector2(0, size)])
				if color.a > 0.02 and _blue_clear(at, cache):
					_quad(tool, at, y, PackedColorArray([color, color, color, color]))
	return _finish(tool, 1)


## Whether a square of the fan stays well clear of the ground under every corner and its middle.
static func _blue_clear(at: PackedVector2Array, cache: Dictionary[Vector2i, float]) -> bool:
	var middle: Vector2 = (at[0] + at[1] + at[2] + at[3]) * 0.25
	for point: Vector2 in [at[0], at[1], at[2], at[3], middle]:
		var spot: Vector2 = NORTH_MOUTH + point
		var ground: float = maxf(_ground(spot), RoadSurface.ground_m(spot, {}, cache))
		if PuckerLake.WATER_LEVEL_M + BLUE_UP_M - ground < BLUE_CLEAR_M:
			return false
	return true


## Nothing is drawn past the shore, however wide the fan opens.
static func _blues(at: PackedVector2Array) -> PackedColorArray:
	var out := PackedColorArray()
	for point: Vector2 in at:
		# It runs out in fingers.
		var reach: float = BLUE_M * (0.84 + 0.10 * sin(point.angle() * 7.0 + 0.8) + 0.06 * sin(point.angle() * 12.0))
		var share: float = smoothstep(0.0, 0.55, 1.0 - point.length() / reach) * (0.55 + 0.45 * (1.0 - point.length() / BLUE_M))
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
	var _bank_mat: StandardMaterial3D = null
	var _stone_mat: StandardMaterial3D = null
	var _rust: MeshInstance3D = null
	var _moss: MeshInstance3D = null
	var _shine_mat: ShaderMaterial = null
	var _shore_from: Array[Color] = []
	var _shore_to: Array[Color] = []
	var _hut: PuckerProps = null
	var _headwall: PuckerProps = null
	var _door_solid: Node3D
	## Where the headwall's door is going, and whether Fan 9 is blowing.
	var _door_to: float = 0.0
	var _fan_runs: bool = true
	var _board_label: Label3D = null
	var _volume_label: Label3D = null
	var _word: Label3D = null
	var _radio_on: MeshInstance3D = null
	var _stage_root: Node3D = null
	var _features: Dictionary[String, Node3D] = {}
	## What is still coming up: [node, its full scale].
	var _growing: Array[Array] = []
	var _from: Array[Color] = []
	## What the shine starts from: it skips the white.
	var _shine_from: Array[Color] = []
	var _to: Array[Color] = []
	var _lamp_from: float = 0.0
	var _lamp_to: float = 0.0
	## How much of the change is done, 0 to 1.
	var _blend: float = 1.0
	## A change from amber to turquoise goes by way of white: 0 not this one, 1 on the way there, 2 from there.
	var _white: int = 0
	var _swim_s: float = 0.0
	var _look_left_s: float = 0.0
	## The way Odile is to face, as of her last look round.
	var _facing: float = PI
	var _visitor: bool = true
	var _wave_s: float = 0.0
	var _wave_wait_s: float = 0.0
	var _seated: Dictionary[Node3D, Transform3D] = {}
	var _raft_s: float = -1.0
	var _raft_from := Vector3.ZERO
	var _raft_to := Vector3.ZERO


	func setup(parent: Node3D, stage: int, features: Variant = null, fan: Variant = null) -> void:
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
		_build_shore(parent)
		_build_beach(parent)
		_build_swimmers(parent)
		_stage_root = Node3D.new()
		_stage_root.name = "PuckerStageProps"
		parent.add_child(_stage_root)
		set_stage(stage, false, features, fan)


	# --- What is always there ---

	func _build_shore(parent: Node3D) -> void:
		_bank_mat = _solid_mat()
		_shore_piece(parent, "PuckerBank", PuckerLook._banks, _bank_mat)
		_stone_mat = _solid_mat()
		_shore_piece(parent, "PuckerStones", PuckerLook._stones, _stone_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_rust = _shore_piece(parent, "PuckerRust", PuckerLook._rust, _patchy_mat())
		_moss = _shore_piece(parent, "PuckerMoss", PuckerLook._moss, _patchy_mat())
		var shine: MeshInstance3D
		if soft_look:
			_shine_mat = ShaderMaterial.new()
			_shine_mat.shader = PUCKER_SOFT
			shine = _shore_piece(parent, "PuckerShine", PuckerLook._shine, _shine_mat)
		else:
			var wet: StandardMaterial3D = _solid_mat()
			wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			shine = _shore_piece(parent, "PuckerTrickles", PuckerLook._shine, wet)
		# Over the water, whichever of the two the camera is nearer to.
		shine.sorting_offset = 1.0


	func _shore_piece(parent: Node3D, called: String, make: Callable, look: Material) -> MeshInstance3D:
		var piece := MeshInstance3D.new()
		piece.name = called
		piece.mesh = PuckerLook._kept(called, soft_look, make)
		piece.material_override = look
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(piece)
		return piece


	func _solid_mat() -> StandardMaterial3D:
		var look := StandardMaterial3D.new()
		look.vertex_color_use_as_albedo = true
		look.vertex_color_is_srgb = true
		look.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		look.roughness = 1.0
		return look


	## Shows only where the corners' alpha is over the threshold, so a covering breaks up into patches.
	func _patchy_mat() -> StandardMaterial3D:
		var look: StandardMaterial3D = _solid_mat()
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		return look


	func _shore_now() -> Array[Color]:
		var out: Array[Color] = []
		for i: int in _shore_to.size():
			out.append(_shore_from[i].lerp(_shore_to[i], _eased()) if not _shore_from.is_empty() else _shore_to[i])
		return out


	func _show_shore() -> void:
		var shore: Array[Color] = _shore_now()
		_bank_mat.albedo_color = shore[0]
		_stone_mat.albedo_color = shore[1]
		var mix: Color = shore[2]
		for patchy: Array in [[_rust, mix.r], [_moss, mix.g]]:
			var piece: MeshInstance3D = patchy[0]
			piece.visible = float(patchy[1]) < 1.0
			(piece.material_override as StandardMaterial3D).alpha_scissor_threshold = clampf(patchy[1], 0.0, 1.0)
		if _shine_mat == null:
			return
		# The shine goes straight from one stage to the next; only the sheets go through white.
		var water: Array[Color] = _shine_now()
		_shine_mat.set_shader_parameter("shallow", water[0])
		_shine_mat.set_shader_parameter("deep", water[1])
		_shine_mat.set_shader_parameter("foam", mix.b)
		_shine_mat.set_shader_parameter("cloudy", mix.a)


	func _still_shine() -> void:
		if _shine_mat != null:
			_shine_mat.set_shader_parameter("moving", 0.0 if GameSettings.reduced_effects() else 1.0)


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
		_build_headwall(beach)
		# A number on each pipe. The door has none: it would give the answer away.
		for id: String in PIPE_MARKERS:
			var mouth: Node3D = _headwall.get_node(PIPE_MARKERS[id])
			var plate: MeshInstance3D = _slab(Vector3(0.22, 0.18, 0.03), mouth.position + Vector3(0.0, 0.375, 0.04), Color("#f3e4c0"))
			plate.name = "DrainPlate" + id
			_headwall.add_child(plate)
			var number: Label3D = PuckerLook._painted(SP811.integer(int(id)), Vector2(0.20, 0.16))
			number.position.z = -0.018
			number.rotation.y = PI
			plate.add_child(number)

		odile = NpcFigure.make(PuckerCase.NPC)
		odile.name = "Odile"
		odile.position = chair.transform * (chair.get_node("Seat") as Node3D).position
		odile.rotation.y = PI
		beach.add_child(odile)
		odile.act(FigurePoses.SIT, true)
		# WHISTLE and WAVE use the upper body. Keep her hips, knees and feet on the chair.
		_seated[odile._body] = odile._body.transform
		for leg: Node3D in odile._legs:
			_seated[leg] = leg.transform
			for shin: Node3D in leg.find_children("Shin*", "Node3D", false, false):
				_seated[shin] = shin.transform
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


	func _build_headwall(parent: Node3D) -> void:
		var pose: Transform3D = PuckerLook.headwall_pose()
		_headwall = PuckerProps.make("headwall")
		_headwall.name = "NorthDrainHeadwall"
		_headwall.transform = pose
		parent.add_child(_headwall)
		var clay := StoryClay.new()
		var rng: RandomNumberGenerator = _rng(550)
		for side: float in [-0.13, 0.37]:
			for i: int in 7:
				var stone := Vector3(0.61, FOOTING_M / HEADWALL_SCALE + 0.03, 0.50)
				clay.block(Vector3(-1.74 + i * 0.58, 0.03 - stone.y * 0.5, side), stone, FOOTING.darkened(rng.randf() * 0.14))
		var footing := MeshInstance3D.new()
		footing.name = "Footing"
		footing.mesh = clay.mesh()
		_headwall.add_child(footing)
		# The solids stay at scale 1. The door's follows its leaf.
		var solids := Node3D.new()
		solids.name = "NorthDrainSolids"
		solids.transform = pose.orthonormalized()
		parent.add_child(solids)
		for box: Rect2 in HEADWALL_SOLIDS:
			_headwall_solid(solids, box)
		_door_solid = Node3D.new()
		solids.add_child(_door_solid)
		for box: Rect2 in DOOR_SOLIDS:
			_headwall_solid(_door_solid, box)
		_swing(0.0)


	func _headwall_solid(parent: Node3D, box: Rect2) -> void:
		var size: Vector2 = box.size * HEADWALL_SCALE
		var middle: Vector2 = box.get_center() * HEADWALL_SCALE
		ClaimPatch.solid(parent, Vector3(size.x, 2.0 * HEADWALL_SCALE, size.y), Vector3(middle.x, 0.0, middle.y))


	func _swing(open: float) -> void:
		_headwall.open = open
		var leaf: Transform3D = PuckerLook.door_pose(_headwall.open)
		_door_solid.transform = Transform3D(leaf.basis, leaf.origin * HEADWALL_SCALE)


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

	## `fan` is PuckerCase.fan_on; left out, the stage alone says.
	func set_stage(stage: int, animate: bool, features: Variant = null, fan: Variant = null) -> void:
		stage = clampi(stage, 0, 7)
		if stage != current_stage:
			end_wave()
			_visitor = true
		_fan_runs = fan if fan is bool else stage < 6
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
			_show_north_drain(shown, animate and is_inside_tree() and not GameSettings.reduced_effects())
			if not animate:
				_finish_change()
			return
		var play: bool = animate and current_stage >= 0 and is_inside_tree() and not GameSettings.reduced_effects()
		if current_stage >= 0:
			_from = _colors_now()
			_shine_from = _shine_now()
			_shore_from = _shore_now()
			_lamp_from = lerpf(_lamp_from, _lamp_to, _eased())
		_to = PuckerLook.colors_of(stage)
		_shore_to = PuckerLook.shore_of(stage)
		_lamp_to = 1.0 if "lantern" in shown else 0.0
		_white = 1 if play and current_stage == 4 and stage == 5 else 0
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
		_show_north_drain(shown, play)
		if play:
			_old_water.mesh = PuckerLook._sheet_of(soft_look, _from[0], _from[1])
		var next: Array[Color] = MILK if _white > 0 else _to
		_water.mesh = PuckerLook._sheet_of(soft_look, next[0], next[1])
		_blend = 0.0
		if play:
			_show_change()
		else:
			_finish_change()


	func _eased() -> float:
		return smoothstep(0.0, 1.0, _blend)


	func _shine_now() -> Array[Color]:
		var out: Array[Color] = []
		for i: int in _to.size():
			out.append(_to[i] if _shine_from.is_empty() else _shine_from[i].lerp(_to[i], _eased()))
		return out


	func _colors_now() -> Array[Color]:
		var out: Array[Color] = []
		var much: float = _eased()
		for i: int in _to.size():
			if _from.is_empty():
				out.append(_to[i])
			elif _white == 0:
				out.append(_from[i].lerp(_to[i], much))
			else:
				out.append(_from[i].lerp(MILK[i], much * 2.0) if much < 0.5 else MILK[i].lerp(_to[i], much * 2.0 - 1.0))
		return out


	func _finish_change() -> void:
		_blend = 1.0
		_show_change()


	func _show_change() -> void:
		var much: float = _eased()
		_bed_mat.albedo_color = _colors_now()[2]
		_show_shore()
		_hut.lit = lerpf(_lamp_from, _lamp_to, much)
		# How far the newer sheet has come over the older one.
		var over: float = much
		if _white > 0:
			if _white == 1 and much >= 0.5:
				_white = 2
				_old_water.mesh = _water.mesh
				_water.mesh = PuckerLook._sheet_of(soft_look, _to[0], _to[1])
			over = much * 2.0 - float(_white - 1)
		(_water.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = over
		_old_water.visible = _blend < 1.0
		if _old_water.visible:
			(_old_water.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = 1.0 - over
		else:
			_old_water.mesh = null
		for entry: Array in _growing:
			if is_instance_valid(entry[0]):
				(entry[0] as Node3D).scale = (entry[2] as Vector3).lerp(entry[1], much)
		if _blend >= 1.0:
			_growing.clear()


	## `node` comes up from nothing where it stands, with the change that is starting.
	func _grow(node: Node3D, start := Vector3.ONE * START_SCALE) -> void:
		_growing.append([node, node.scale, node.scale * start])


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
		_raise_mesh(holder, fan, PuckerLook.on_water(NORTH_MOUTH, BLUE_UP_M))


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
			for part: int in 4:
				var off: Vector2 = Vector2.from_angle(TAU * part / 3.0 + i) * (0.42 if part < 3 else 0.0)
				var size: float = rng.randf_range(0.5, 0.95)
				pieces.append([PuckerLook._lump(soft_look), PuckerLook._at(Vector3(off.x, 0.0, off.y), Vector3(size, 0.3, size * 0.8), i), FLUFF])
			_raise_mesh(holder, PuckerLook._joined(pieces), PuckerLook.on_water(at, FLUFF_DOWN_M))


	## Pickle Cove, kept sour for the fish that need it: still red, inside its own closed string of
	## floats, with a low wall of stones on the lake side and a gap in it for the dace.
	func _add_refuge(holder: Node3D) -> void:
		var shape: Mesh = TunnelLook.cylinder(REFUGE_M, POOL_DEPTH_M) if soft_look else TunnelLook.box(Vector3(REFUGE_M * 1.8, POOL_DEPTH_M, REFUGE_M * 1.8))
		_red_pool(holder, REFUGE_AT, shape, Color(0.86, 0.16, 0.08, 0.85), 0.9)
		var pieces: Array[Array] = []
		for i: int in REFUGE_FLOATS:
			var off: Vector2 = Vector2.from_angle(TAU * i / REFUGE_FLOATS) * REFUGE_RING_M
			var next: Vector2 = Vector2.from_angle(TAU * (i + 1) / REFUGE_FLOATS) * REFUGE_RING_M
			pieces.append([PuckerLook._lump(soft_look), PuckerLook._at(Vector3(off.x, 0.0, off.y), Vector3(0.3, 0.26, 0.3)), FLOAT_RED if i % 2 == 0 else FLOAT_WHITE])
			var middle: Vector2 = (off + next) * 0.5
			pieces.append([TunnelLook.box(Vector3.ONE), PuckerLook._at(Vector3(middle.x, 0.0, middle.y), Vector3(0.05, 0.08, off.distance_to(next)),
				atan2(next.x - off.x, next.y - off.y)), FLOAT_WHITE])
		var ring: MeshInstance3D = PuckerLook._joined(pieces)
		ring.name = "RefugeFloats"
		_raise_mesh(holder, ring, PuckerLook.on_water(REFUGE_AT))
		var stones: Array[Array] = []
		for side: float in [-1.0, 1.0]:
			for i: int in 6:
				var way: float = side * deg_to_rad(16.0 + 12.0 * i)
				var place := Vector3(cos(way) * REFUGE_WALL_M, 0.04, sin(way) * REFUGE_WALL_M)
				stones.append([PuckerLook._lump(soft_look), PuckerLook._at(place, Vector3(0.36, 0.3 if i % 2 == 0 else 0.38, 0.36), -way),
					REFUGE_STONE if i % 3 == 0 else REFUGE_STONE_DARK])
		_pipe(stones, REFUGE_AT, REFUGE_M)
		var wall: MeshInstance3D = PuckerLook._joined(stones)
		wall.name = "RefugeWall"
		_raise_mesh(holder, wall, PuckerLook.on_water(REFUGE_AT))


	## The Drip: a round red pool, dim under half a stone roof on short pillars, with algae that glows.
	## The roof covers only the north half: the camera looks from the south and still sees the pool.
	func _add_refuge_drip(holder: Node3D) -> void:
		_red_pool(holder, DRIP_AT, TunnelLook.cylinder(DRIP_M, POOL_DEPTH_M), Color(0.55, 0.09, 0.05, 0.9), 0.3)
		var stones: Array[Array] = []
		for x: float in [-0.8, 0.8]:
			for z: float in [-0.15, -0.65]:
				stones.append([PuckerLook._rod(soft_look, 0.22, 1.35), PuckerLook._at(Vector3(x, 0.175, z)), REFUGE_STONE_DARK])
		var roof: Vector3 = Vector3(2.32, 0.34, 1.1) if soft_look else Vector3(2.1, 0.14, 0.94)
		stones.append([PuckerLook._lump(soft_look), PuckerLook._at(Vector3(0.0, 0.88, -0.32), roof), REFUGE_STONE])
		_pipe(stones, DRIP_AT, DRIP_M)
		var built: MeshInstance3D = PuckerLook._joined(stones)
		built.name = "DripRoof"
		_raise_mesh(holder, built, PuckerLook.on_water(DRIP_AT))
		var algae: Array[Array] = []
		# On the pillars at the water line, and hanging from the roof's near edge.
		for place: Vector3 in [Vector3(-0.8, 0.15, -0.15), Vector3(0.8, 0.15, -0.15)]:
			algae.append([PuckerLook._lump(soft_look), PuckerLook._at(place, Vector3(0.3, 0.1, 0.3)), ALGAE])
		for place: Vector3 in [Vector3(-0.55, 0.76, 0.02), Vector3(0.15, 0.76, 0.08), Vector3(0.7, 0.76, 0.0)]:
			algae.append([PuckerLook._lump(soft_look), PuckerLook._at(place, Vector3(0.2, 0.14, 0.14)), ALGAE])
		for deg: float in [20.0, 60.0, 115.0]:
			var off: Vector2 = Vector2.from_angle(deg_to_rad(deg)) * (DRIP_M + 0.12)
			algae.append([PuckerLook._lump(soft_look), PuckerLook._at(Vector3(off.x, 0.13, off.y), Vector3(0.26, 0.1, 0.2), -deg_to_rad(deg)), ALGAE])
		var green: MeshInstance3D = PuckerLook._joined(algae)
		green.name = "DripAlgae"
		green.material_override = TunnelLook.glow_mat(ALGAE, 1.2)
		_raise_mesh(holder, green, PuckerLook.on_water(DRIP_AT))


	## A refuge's water: over the shine and still red.
	func _red_pool(holder: Node3D, at: Vector2, shape: Mesh, color: Color, energy: float) -> void:
		var glow := StandardMaterial3D.new()
		glow.albedo_color = color
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.emission_enabled = true
		glow.emission = Color(color, 1.0)
		glow.emission_energy_multiplier = energy
		glow.render_priority = 1
		var pool := MeshInstance3D.new()
		pool.name = "RefugePool"
		pool.mesh = shape
		pool.material_override = glow
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_raise_mesh(holder, pool, PuckerLook.on_water(at))


	## A thin pipe from the Rust Trickle's mouth to a pool's edge, added to the pieces round `home`.
	func _pipe(pieces: Array[Array], home: Vector2, wide: float) -> void:
		var from: Vector2 = (PuckerLake.GROOVES[0][0] as Vector2) + Vector2(0.15, 0.0) - home
		var to: Vector2 = from.normalized() * wide
		var middle: Vector2 = (from + to) * 0.5
		var way: float = atan2(to.x - from.x, to.y - from.y)
		pieces.append([PuckerLook._rod(soft_look, 0.08, from.distance_to(to)),
			PuckerLook._at(Vector3(middle.x, 0.2, middle.y), Vector3.ONE, way, PI * 0.5), REFUGE_PIPE])
		for end: Vector2 in [from, to]:
			pieces.append([PuckerLook._rod(soft_look, 0.08, 0.45), PuckerLook._at(Vector3(end.x, 0.0, end.y)), REFUGE_PIPE])


	func _add_lilies(holder: Node3D) -> void:
		for i: int in LILIES_AT.size():
			_raise_mesh(holder, PuckerLook._lilies(soft_look, _rng(60 + i)), PuckerLook.on_water(LILIES_AT[i]))


	## Fan 9 behind its door, with its shelf, lamp, tag, water gate and the water behind it.
	func _add_fan(holder: Node3D) -> void:
		var pose: Transform3D = PuckerLook.headwall_pose()
		var fan: PuckerProps = _raise(holder, "fan", pose * FAN_IN, PI)
		# The spot is scaled, not the prop: the prop grows to full size inside it.
		(fan.get_parent() as Node3D).scale = Vector3.ONE * FAN_SCALE * HEADWALL_SCALE
		var tag: Node3D = fan.get_node("Tag")
		var room: Vector2 = PuckerProps.BOARDS["Tag"]
		var top: Label3D = PuckerLook._painted(PuckerCase.line("tag_top"), Vector2(room.x, room.y * 0.6))
		top.name = "TagTop"
		top.position.y = room.y * 0.18
		tag.add_child(top)
		var rest: Label3D = PuckerLook._painted(PuckerCase.line("tag_rest"), Vector2(room.x, room.y * 0.36))
		rest.name = "TagRest"
		rest.position.y = -room.y * 0.3
		tag.add_child(rest)
		var strike: MeshInstance3D = _slab(Vector3(0.26, 0.022, 0.008), Vector3(0.0, room.y * 0.18, 0.012), Color("#1d1412"))
		strike.name = "TagStrike"
		tag.add_child(strike)

		var alcove := Node3D.new()
		alcove.name = "DrainAlcove"
		alcove.transform = pose
		holder.add_child(alcove)
		var shelf: MeshInstance3D = _slab(Vector3(0.80, 0.03, 0.30), Vector3(FAN_IN.x, FAN_IN.y - 0.001, FAN_IN.z), Color("#3e6f6b"))
		shelf.name = "FanShelf"
		alcove.add_child(shelf)
		var block: Mesh = TunnelLook.box(Vector3.ONE)
		var gate: MeshInstance3D = PuckerLook._joined([
			[block, PuckerLook._at(Vector3.ZERO, Vector3(0.74, 0.22, 0.04)), Color("#8a6a48")],
			[block, PuckerLook._at(Vector3(0.0, 0.08, -0.03), Vector3(0.22, 0.024, 0.02)), Color("#33201a")],
		])
		gate.name = "DrainGate"
		alcove.add_child(gate)
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(0.80, 0.435)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color("#14222b")
		dark.roughness = 0.08
		var water: MeshInstance3D = TunnelLook.part(sheet, DRAIN_WATER_AT, dark)
		water.name = "DrainWater"
		alcove.add_child(water)
		var bulb: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(0.035), Vector3(1.45, 1.30, 0.15), TunnelLook.glow_mat(PuckerProps.LAMP, 1.6))
		bulb.name = "DrainBulb"
		alcove.add_child(bulb)
		var lamp := OmniLight3D.new()
		lamp.name = "DrainLamp"
		lamp.light_color = PuckerProps.LAMP
		lamp.light_energy = 0.9
		lamp.omni_range = 1.3 * HEADWALL_SCALE
		lamp.position = Vector3(1.185, 1.26, -0.11)  # Before the blades, so their faces are lit.
		alcove.add_child(lamp)


	func _slab(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
		var finish := StandardMaterial3D.new()
		finish.albedo_color = color
		finish.roughness = 0.6
		return TunnelLook.part(TunnelLook.box(size), at, finish)


	## The door, the blades and the gate. Not `moving`, they are at their end at once.
	func _show_north_drain(shown: Array, moving: bool) -> void:
		_door_to = 1.0 if PuckerLook.door_is_open(shown) else 0.0
		if not moving:
			_swing(_door_to)
		var holder: Node3D = _features.get("fan")
		if holder == null:
			return
		var fan: PuckerProps = holder.get_node("FanSpot").get_child(0) as PuckerProps
		var shut: bool = not _fan_runs and current_stage >= 6
		if shut or (not _fan_runs and not moving):
			fan.halt()
		else:
			fan.running = _fan_runs
		(holder.get_node("DrainAlcove/DrainGate") as Node3D).position = GATE_SHUT if shut else GATE_UP
		(holder.get_node("DrainAlcove/DrainWater") as Node3D).visible = shut
		(fan.get_node("Tag/TagStrike") as Node3D).visible = shut


	func _add_flowers(holder: Node3D) -> void:
		# One draw for all eleven patches. Grow up from the ground, keeping each root in place.
		var pieces: Array[Array] = []
		for i: int in FLOWERS_DEG.size():
			var at := PuckerLook.on_ground(PuckerLook._flowers_at(i))
			PuckerLook._flowers(pieces, at, soft_look, _rng(80 + i), PETALS[i % PETALS.size()])
		var flowers := PuckerLook._joined(pieces)
		holder.add_child(flowers)
		_grow(flowers, Vector3(1.0, START_SCALE, 1.0))


	## From the shore out over deep water, on piles that reach the bed.
	func _add_dock(holder: Node3D) -> void:
		_raise(holder, "dock", PuckerLook.on_water(DOCK_AT, DOCK_UP_M), -PI * 0.5, Vector3(1.7, 1.2, 6.1))
		# Carried down with the dock. The lower rim rests in the sand.
		var ring := _raise(holder, "float_ring", PuckerLook.on_ground(RING_AT) - Vector3.UP * 0.045, 0.0)
		ring.rotation = Vector3(-0.11, 0.0, -0.08)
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
			# The mat and the towel are level, so they lie over the highest ground under them.
			var at := Vector3(UMBRELLAS_AT[i].x, PuckerLook._high_ground(UMBRELLAS_AT[i], PuckerProps.SIZES["umbrella"].x * 0.5) + 0.02, UMBRELLAS_AT[i].y)
			_raise(holder, "umbrella", at, PI, Vector3(0.3, 2.0, 0.3)).colors = i


	# --- Every frame ---

	func _process(delta: float) -> void:
		_still_shine()
		if _blend < 1.0:
			_blend = minf(1.0, _blend + delta / CHANGE_S) if not GameSettings.reduced_effects() else 1.0
			_show_change()
		if _headwall.open != _door_to:
			_swing(_door_to if GameSettings.reduced_effects() else move_toward(_headwall.open, _door_to, delta / DOOR_S))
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


	func moor_raft() -> void:
		if _raft_s >= 0.0:
			_tick_raft(RAFT_DROP_S)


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


	func seated_gesture(pose: String) -> void:
		odile.set_process(false)
		odile.act(pose, true)
		_hold_seat()


	func _hold_seat() -> void:
		for joint: Node3D in _seated:
			joint.transform = _seated[joint]


	func end_wave() -> void:
		if _wave_s > 0.0:
			_wave_s = 0.0
			odile.act(FigurePoses.SIT, true)
			odile.set_process(true)


	## She stays in her chair, so she turns only a little.
	func _turn_odile(delta: float) -> void:
		_wave_wait_s = maxf(0.0, _wave_wait_s - delta)
		if _wave_s > 0.0:
			if delta >= _wave_s:
				end_wave()
			else:
				_wave_s -= delta
				odile.advance(delta)
				_hold_seat()
		_look_left_s -= delta
		if _look_left_s <= 0.0:
			_look_left_s = ClaimPatch.LOOK_EVERY_S
			_facing = PI
			var near: Variant = ClaimPatch.nearest_player(PuckerCase.ODILE_AT)
			var here: bool = near is Vector3 and Vector2(near.x, near.z).distance_to(CHAIR_AT) < WAVE_M
			if current_stage == 7 and here and not _visitor and _wave_wait_s <= 0.0 and not has_node("OpeningDay"):
				_wave_s = WAVE_S
				_wave_wait_s = WAVE_WAIT_S
				seated_gesture(FigurePoses.WAVE)
			_visitor = here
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
