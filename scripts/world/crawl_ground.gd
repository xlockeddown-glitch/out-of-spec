class_name CrawlGround
extends RefCounted
## The cute look's crawlspaces (slice 469): the floor, the walls, the rubble and the ice points of a WalkArea as one
## mesh. Rock is a soft field whose light comes from a far rougher form than the ground has (as MoonGround), so it reads
## as real ground and still lies within RELIEF_M of the flat collider. Places people built get plates or boards with
## seams, and plated walls. Meshes hold no collision; WalkAreaScene still builds every body.

## Where people walk the ground stays from here up to 0, m.
const RELIEF_M: float = 0.036
## Points along a cell's side, and how far apart they are, m.
const SIDES: int = 6
const STEP: float = WalkArea.CELL_M / SIDES
## The walls the camera looks over (they stand in front of a floor) are this high, m.
const LOW_M: float = 0.8
## How far into its cell a wall rises to its full height, m.
const RISE_M: float = 0.72
## Nobody's middle comes nearer to a wall than this: loose stones lie inside it, m.
const EDGE_M: float = 0.3
## Where the rock's far side ends, under the floor, m.
const FOOT_M: float = -0.3
const PIT_M: float = 1.1
const CHASM := Color(0.05, 0.03, 0.03)
const SHELF := Color(0.85, 0.5, 0.35)
const ICE_TIP := Color(0.78, 0.92, 1.0)
## Crawls whose walls people built, and rooms that draw their own walls.
const PLATED: Array[String] = ["colony_ruin", "colony_ruin_upper", "vent_maze"]
const OWN_WALLS: Array[String] = ["the_maybe", "b_shift", "quiet_house", "burrow_end", "hairbreadth", "tower_top", "nearly",
	"elevator_lobby", "elevator_car", "elevator_f1", "elevator_f2", "elevator_f3", "elevator_f4", "elevator_f5", "elevator_top"]
const MOST_LAID: int = 6

const SEAM_M: float = 0.035
const SEAM_DEEP_M: float = 0.028
const AROUND: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]

static var _laid: Dictionary[String, Dictionary] = {}
static var _skins: Dictionary[String, ShaderMaterial] = {}
static var _pebble: ArrayMesh
## [side of AROUND][j * (SIDES + 1) + i]: how far a point of a cell is from that neighbour, m.
static var _far: Array[PackedFloat32Array] = []

var _area: WalkArea
var _wide: int
var _deep: int
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _tints := PackedColorArray()  # alpha 1: rock, 0: something people made
var _index := PackedInt32Array()
var _rng := RandomNumberGenerator.new()


## Adds the meshes to `root`. `grate` is the live material of the vent blast's cells.
static func lay(root: Node3D, area: WalkArea, grate: Material) -> void:
	if UmbraStone.post_of(area.id) > 0:
		return  # Open ground: UmbraStonePlace draws all of it.
	if area.id == CircusTank.ID:
		return  # One round ring under canvas: CircusTankRoom draws it.
	var key: String = _key(area)
	if not _laid.has(key):
		while _laid.size() >= MOST_LAID:
			_laid.erase(_laid.keys()[0])
		_laid[key] = CrawlGround.new()._build(area)
	var made: Dictionary = _laid[key]
	_show(root, "CrawlGround", made.ground, _skin(area))
	if made.has("walls"):
		_show(root, "CrawlWalls", made.walls, CrawlWalls.skin(CrawlWalls.is_vent(area)))
	if made.has("water"):
		_show(root, "CrawlWater", made.water, CrawlWater.mat())
	if made.has("cracks"):
		_show(root, "CrawlCracks", made.cracks, TunnelLook.glow_mat(area.theme.accent, 1.5))
	if made.has("grate"):
		_show(root, "CrawlGrate", made.grate, grate)
	if area.id == ElevatorRooms.LOBBY_ID:
		ElevatorLobby.lay(root)


## One rounded stone about 1 m wide, for TunnelRock's floors.
static func pebble() -> ArrayMesh:
	if _pebble == null:
		var maker := CrawlGround.new()
		maker._rng.seed = 469
		maker._stone(Vector3.ZERO, 1.0, Color.WHITE)
		_pebble = maker._take()
		var skin := StandardMaterial3D.new()
		skin.vertex_color_use_as_albedo = true
		skin.vertex_color_is_srgb = true
		skin.roughness = 0.95
		_pebble.surface_set_material(0, skin)
	return _pebble


static func _show(root: Node3D, called: String, mesh: ArrayMesh, skin: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = called
	part.mesh = mesh
	part.material_override = skin
	root.add_child(part)


static func _key(area: WalkArea) -> String:
	return "%s:%d" % [area.id, hash([area.rows, area.look, area.theme, area.rooms, area.levels, area.high_cells, area.blast.get("cells", []), area.thin_air.keys()])]


static func _skin(area: WalkArea) -> ShaderMaterial:
	if _skins.has(area.id):
		return _skins[area.id]
	var made := ShaderMaterial.new()
	made.shader = load("res://assets/shaders/cute_rock.gdshader") as Shader
	made.set_shader_parameter("relief", GroundRelief.picture())
	made.set_shader_parameter("relief_deep", 0.42)
	made.set_shader_parameter("flatten", 0.0)
	made.set_shader_parameter("warp_m", 0.0)
	made.set_shader_parameter("lift_m", 0.0)
	made.set_shader_parameter("painted", 1.0)
	made.set_shader_parameter("soft", 0.0 if area.id == WhiteWalk.ID else 1.0)
	# Dark rock gets more of the painted light, so the ways between the walls read without a lamp.
	var floor_tint: Color = area.look.get("floor", area.theme.get("floor", WalkAreaScene.FLOOR_COLOR))
	made.set_shader_parameter("painted_gain", clampf(0.17 / maxf(0.02, floor_tint.srgb_to_linear().get_luminance()), 1.9 if area.id in PLATED else 1.0, 2.4))
	var veins: Dictionary = {"lava_crawl": Color("#ff8a3c"), "ice_crawl": Color("#dff6ff"), "polar_crawl": Color("#ffffff"), "aquifer_crawl": Color("#cfefff"),
			"singing_cave": Color("#ffc9f2"), "olympus_crawl": Color("#ffad73"), "valles_crawl": Color("#ffc08a")}
	made.set_shader_parameter("vein_color", veins.get(area.id, Color("#e0a860")))
	if area.look.get("icicles", false) or area.id == "aquifer_crawl":
		made.set_shader_parameter("roughness_value", 0.5)
	if _skins.size() >= 16:
		_skins.clear()
	_skins[area.id] = made
	return made


# --- What a cell is ---------------------------------------------------------------

## The colour a floor cell shows: thin air, a high shelf, its room, its level, or the area's floor.
static func cell_color(area: WalkArea, cell: Vector2i) -> Color:
	if area.thin_air.has(cell):
		return VentLook.THIN
	if cell in area.high_cells:
		return SHELF
	var level: int = area.level_of(cell)
	var base: Color = area.levels[level]["tint"] if level >= 0 else area.look.get("floor", area.theme.get("floor", WalkAreaScene.FLOOR_COLOR))
	if area.char_at(cell) == WalkArea.LEDGE:
		base = CHASM
	return area.room_at(cell).get("floor", base)


## True where people laid the floor.
static func is_laid_floor(area: WalkArea, cell: Vector2i) -> bool:
	return area.id in PLATED or area.id in OWN_WALLS or (area.id == "polar_crawl" and str(area.room_at(cell).get("id", "passage")) != "passage")


static func _wall(area: WalkArea, cell: Vector2i) -> bool:
	return area.char_at(cell) == WalkArea.WALL


## How high the rock of a wall cell stands, m; 0 for a cell with no wall to draw.
static func wall_top(area: WalkArea, cell: Vector2i) -> float:
	if not _wall(area, cell) or area.id in OWN_WALLS:
		return 0.0
	if area.id == AiringCupboard.ID: return AiringCupboardRoom.rock_top(area, cell)
	if area.id == LowerGallery.ID: return LowerGalleryRoom.rock_top(area, cell)
	if area.id == NumberNought.ID: return NumberNoughtRoom.rock_top(area, cell)
	if area.id == SingingCave.ID:
		return SingingCaveRoom.rock_top(cell)
	if area.id == MaybeYard.ID:
		return MaybeYardRoom.rock_top(area, cell)
	if area.id == DeepLockers.ID and (not area.is_solid(cell + Vector2i.LEFT) or not area.is_solid(cell + Vector2i.UP)):
		return 0.3 + 0.2 * posmod(cell.x + cell.y, 4)
	if area.id == WinterGarden.ID:
		return WinterGardenRoom.rock_top(area, cell)
	var beside: bool = false
	for side: Vector2i in AROUND:
		beside = beside or not _wall(area, cell + side)
	if not beside:
		return 0.0
	for side: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i(-1, -1)]:
		if not _wall(area, cell + side):
			return LOW_M
	return WalkArea.WALL_H_M


# --- The mesh ---------------------------------------------------------------------

func _build(area: WalkArea) -> Dictionary:
	_area = area
	_wide = area.width()
	_deep = area.height()
	_rng.seed = 4690 + area.id.length()
	var made: Dictionary = {}
	var grates: Array[Vector2i] = []
	for cell: Vector2i in area.blast.get("cells", []):
		grates.append(cell)
	var tops := PackedFloat32Array()
	tops.resize(_wide * _deep)
	var rock: Array[Vector2i] = []
	var water: Array[Vector2i] = []
	var cracks: Array[Vector2i] = []
	for y: int in _deep:
		for x: int in _wide:
			var cell := Vector2i(x, y)
			var kind: String = area.char_at(cell)
			if kind == WalkArea.WALL:
				tops[y * _wide + x] = wall_top(area, cell)
				if tops[y * _wide + x] > 0.0 and not area.id in PLATED and not (area.id == SingingCave.ID and cell in SingingCave.NOOKS):
					rock.append(cell)
				continue
			if cell in grates:
				continue
			if is_laid_floor(area, cell):
				_laid_floor(cell)
			else:
				rock.append(cell)
			if kind == WalkArea.RUBBLE:
				_heap(cell)
			if kind == "~" or CrawlWater.is_channel(area, cell):
				water.append(cell)
			elif kind != "F" and area.theme.has("cracks") and (x + y) % 3 == 0:
				cracks.append(cell)
	if area.id in PLATED:
		made.walls = CrawlWalls.build(area, tops)
	else:
		_rock_field(rock, tops)
	var rock_corners: int = _index.size()
	if area.id == LowerGallery.ID:
		PitStones.lay(area, _verts, _normals, _tints, _index)
	made.ground = _take()
	# How many of the ground's first indices are the rock itself, before any stones laid on it.
	(made.ground as ArrayMesh).set_meta(&"rock_corners", rock_corners)
	if not water.is_empty():
		for cell: Vector2i in water:
			CrawlWater.sheet(area, cell, area.cell_to_world(cell), _verts, _normals, _tints, _index)
		made.water = _take()
	if not cracks.is_empty():
		for cell: Vector2i in cracks:
			_crack(cell)
		made.cracks = _take()
	if not grates.is_empty():
		for cell: Vector2i in grates:
			_grate(cell)
		made.grate = _take()
	return made


func _take() -> ArrayMesh:
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = _verts
	parts[Mesh.ARRAY_NORMAL] = _normals
	parts[Mesh.ARRAY_COLOR] = _tints
	parts[Mesh.ARRAY_INDEX] = _index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	_verts = PackedVector3Array()
	_normals = PackedVector3Array()
	_tints = PackedColorArray()
	_index = PackedInt32Array()
	return mesh


static func _measure() -> void:
	for side: Vector2i in AROUND:
		var far := PackedFloat32Array()
		for j: int in SIDES + 1:
			for i: int in SIDES + 1:
				var at := Vector2(i, j) * STEP
				var out := Vector2(at.x if side.x < 0 else WalkArea.CELL_M - at.x if side.x > 0 else 0.0, at.y if side.y < 0 else WalkArea.CELL_M - at.y if side.y > 0 else 0.0)
				far.append(out.length())
		_far.append(far)


## The rock of `cells`: walls that rise from the floor's edge, floor with a slight roll, and pits where the ledges are.
func _rock_field(cells: Array[Vector2i], tops: PackedFloat32Array) -> void:
	if _far.is_empty():
		_measure()
	var broad: FastNoiseLite = MoonGround._noise(71, 0.09)
	var lumps: FastNoiseLite = MoonGround._noise(72, 0.32)
	var swell: FastNoiseLite = MoonGround._noise(927, 0.23)
	swell.fractal_type = FastNoiseLite.FRACTAL_NONE
	var open: bool = _open_rock(_area)
	var soft: bool = _area.id != WhiteWalk.ID
	var shoulders := PackedInt32Array()
	var row: int = _wide * SIDES + 1
	var corner: Vector3 = _area.cell_to_world(Vector2i.ZERO) - Vector3(1, 0, 1) * WalkArea.CELL_M * 0.5
	var slot := PackedInt32Array()
	slot.resize(row * (_deep * SIDES + 1))
	slot.fill(-1)
	var seen := PackedFloat32Array()  # the rougher form the light falls on
	var spots := PackedInt32Array()
	var wall_tint: Color = SingingCaveRoom.ROCK if _area.id == SingingCave.ID else _area.look.get("wall", _area.theme.get("wall", WalkAreaScene.WALL_COLOR))
	if _area.id == "lava_crawl":
		wall_tint = wall_tint.lerp(Color(0.62, 0.50, 0.52), 0.35)  # ash on the rock: the floor is as dark as the haze
	var first: int = _verts.size()
	# What does not change from point to point is worked out once: for the room, for a line of points, or for a cell.
	var yard: bool = _area.id == MaybeYard.ID
	var drop: float = 0.65 if _area.id == DeepLockers.ID else PIT_M
	var rim: Color = _area.look.get("floor", _area.theme.get("floor", WalkAreaScene.FLOOR_COLOR))
	var across := _middles(_wide * SIDES + 1, corner.x)
	var along := _middles(_deep * SIDES + 1, corner.z)
	var nearest: Dictionary[int, PackedFloat32Array] = {}  # how far each point of a cell is from the sides in a set
	var turns: Dictionary[Vector2i, Vector2i] = {}  # the rock's outer corners
	for cell: Vector2i in cells:
		var kind: String = _area.char_at(cell)
		var walled: bool = kind == WalkArea.WALL
		var pit: bool = kind == WalkArea.LEDGE
		var own: Color = wall_tint if walled else cell_color(_area, cell)
		# What this cell is measured from: a wall from the floor, a pit from its rim, a floor from the walls.
		var sides: int = 0
		for side: int in 8:
			var other: String = _area.char_at(cell + AROUND[side])
			if (other != WalkArea.WALL) if walled else (other != WalkArea.LEDGE) if pit else (other == WalkArea.WALL):
				sides |= 1 << side
		if not nearest.has(sides):
			nearest[sides] = _nearest(sides)
		var near: PackedFloat32Array = nearest[sides]
		var turn: Vector2i = _outer_corner(sides) if walled and open else Vector2i.ZERO
		var face: Vector2i = _open_side(sides) if walled and open else Vector2i.ZERO
		if turn != Vector2i.ZERO:
			turns[cell] = turn
		var level: float = _level_top(tops, cell) if walled else 0.0
		# A bank that holds water has worn back here and there; a dry ledge breaks off where it is marked.
		var wet: bool = pit and CrawlWater.is_channel(_area, cell)
		for j: int in SIDES + 1:
			var line: int = cell.y * SIDES + j
			for i: int in SIDES + 1:
				var column: int = cell.x * SIDES + i
				var spot: int = line * row + column
				if slot[spot] >= 0:
					continue
				var at := Vector3(corner.x + column * STEP, 0.0, corner.z + line * STEP)
				var away: float = near[j * (SIDES + 1) + i]
				if turn != Vector2i.ZERO:
					away = _corner_away(turn, i, j)
				var big: float = broad.get_noise_2d(at.x, at.z)
				var small: float = lumps.get_noise_2d(at.x, at.z)
				var form: float = 0.5 * big + 0.3 * small
				at.y = clampf(form / 14.0 - RELIEF_M * 0.5, -RELIEF_M, 0.0)
				var light: float = form
				var tint: Color
				var belly: float = 0.0
				if walled:
					var up: float = smoothstep(0.0, RISE_M, away - 0.16 * clampf(0.5 + small, 0.0, 1.0))
					var high: float = (level if level > 0.0 else _top_at(tops, across[column], along[line])) * (1.0 + 0.3 * small + 0.25 * big)
					if open:
						# A broad shoulder rolls up to the old crown at the cell's middle.
						belly = swell.get_noise_2d(at.x, at.z)
						var t: float = clampf(away / (WalkArea.CELL_M * 0.5), 0.0, 1.0)
						up = smoothstep(0.0, 1.0, t + (0.16 + 0.65 * belly) * t * (1.0 - t))
					at.y = lerpf(at.y, high, up)
					if not open:
						at.y -= 2.0 * pow(maxf(0.0, away - 1.3), 2.0)
					elif away > 1.25:
						# The rock's far side comes down to below the floor, however high it stands: no gap under it.
						at.y = lerpf(at.y, FOOT_M * (1.0 + small), pow(clampf((away - 1.25) / 0.75, 0.0, 1.0), 1.6))
					light = lerpf(form, at.y, up)
					if soft:
						if at.y > 0.0:
							shoulders.append(spot)
						var crown: float = smoothstep(0.42, 1.0, up)
						tint = own.lightened(crown * (0.17 + 0.09 * big)).darkened(0.32 * (1.0 - up))
					else:
						tint = own.lightened(clampf(0.18 * up + 0.35 * small, 0.0, 0.36)).darkened(0.35 * (1.0 - smoothstep(0.0, 0.5, up)))
				elif pit:
					var down: float = smoothstep(0.0, 0.42, away + 0.1 * small - (CrawlWater.worn(at.x, at.z) if wet else 0.0))
					at.y = lerpf(at.y, -drop * (1.0 + 0.3 * small), down)
					light = at.y
					tint = rim.darkened(0.45).lerp(own, smoothstep(0.0, 0.5, down))
				else:
					# Two colours meet on a ragged line.
					var lean := Vector2i(floori((at.x - corner.x + small * 0.7) / WalkArea.CELL_M), floori((at.z - corner.z + big * 0.9) / WalkArea.CELL_M))
					tint = own
					if lean != cell and _area.char_at(lean) not in [WalkArea.WALL, WalkArea.LEDGE] and not is_laid_floor(_area, lean):
						tint = cell_color(_area, lean)
					tint = tint.lightened(clampf(0.22 * form, 0.0, 0.12)).darkened(clampf(-0.3 * form, 0.0, 0.14) + 0.30 * (1.0 - smoothstep(0.0, 0.55, away)))
				if yard and walled and away > 1.99:
					at = _rounded(at, cell)
				elif turn != Vector2i.ZERO:
					at = _turned(at, cell, turn, away * (1.0 - _broken(away, belly)))
				elif face != Vector2i.ZERO:
					at += Vector3(face.x, 0.0, face.y) * away * _broken(away, belly)
				slot[spot] = _verts.size()
				spots.append(spot)
				_verts.append(at)
				_tints.append(tint)
				seen.append(light)
	if not shoulders.is_empty():
		_roll(shoulders, slot, row)
	for k: int in spots.size():
		var spot: int = spots[k]
		var column: int = spot % row
		var west: int = slot[spot - 1] if column > 0 else -1
		var east: int = slot[spot + 1] if column < row - 1 else -1
		var north: int = slot[spot - row] if spot >= row else -1
		var south: int = slot[spot + row] if spot + row < slot.size() else -1
		# One normal per shared point, measured after the outer corners turn.
		var here: int = first + k
		if soft and _verts[here].y > 0.0:
			var level: Vector3 = _verts[east if east >= 0 else here] - _verts[west if west >= 0 else here]
			var down: Vector3 = _verts[south if south >= 0 else here] - _verts[north if north >= 0 else here]
			var normal: Vector3 = down.cross(level)
			if normal.y > 0.00001:
				_normals.append(normal.normalized())
				continue
		# The floor takes its light from the rougher form.
		var w: float = seen[west - first] if west >= 0 else seen[k]
		var e: float = seen[east - first] if east >= 0 else seen[k]
		var n: float = seen[north - first] if north >= 0 else seen[k]
		var s: float = seen[south - first] if south >= 0 else seen[k]
		_normals.append(Vector3(w - e, STEP * 2.0, n - s).normalized())
	var laid: int = _index.size()
	_index.resize(laid + cells.size() * SIDES * SIDES * 6)
	for cell: Vector2i in cells:
		for j: int in SIDES:
			var spot: int = (cell.y * SIDES + j) * row + cell.x * SIDES
			var b: int = slot[spot]
			var d: int = slot[spot + row]
			for i: int in SIDES:
				var a: int = b
				var c: int = d
				b = slot[spot + i + 1]
				d = slot[spot + row + i + 1]
				# Both halves share the corner pair b-c, or a-d, by turns.
				var even: bool = (i + j) % 2 == 0
				_index[laid] = a
				_index[laid + 1] = b
				_index[laid + 2] = c if even else d
				_index[laid + 3] = b if even else a
				_index[laid + 4] = d
				_index[laid + 5] = c
				laid += 6
	if _area.id == SingingCave.ID:
		# Round stones close the rock over the nooks, which are cut square.
		for nook: Vector2i in SingingCave.NOOKS:
			for k: int in 7:
				var turn: float = TAU * k / 6.0
				var out := Vector3(cos(turn), 0.0, sin(turn)) * (0.62 if k < 6 else 0.0)
				_stone(_area.cell_to_world(nook) + out + Vector3.UP * (tops[nook.y * _wide + nook.x] - 0.12), _rng.randf_range(0.42, 0.6), wall_tint.lightened(0.18))
	for cell: Vector2i in turns:
		_corner_stones(cell, turns[cell], slot, row, wall_tint)
	for cell: Vector2i in cells:
		if not _wall(_area, cell):
			if _area.char_at(cell) == WalkArea.FLOOR:
				_loose_stones(cell, wall_tint)
			elif CrawlWater.is_channel(_area, cell):
				_bank(cell)
		elif bool(_area.look.get("icicles", false)) and (cell.x * 7 + cell.y * 13) % 3 == 0:
			var foot: Vector3 = _area.cell_to_world(cell) + Vector3.UP * tops[cell.y * _wide + cell.x] * 0.8
			for k: int in 3:
				var tall: float = (0.55 + float((cell.x + cell.y) % 3) * 0.2) * (1.0 if k == 0 else 0.6)
				_point(foot + Vector3(0.24 * (k - 1), 0.0, 0.16 * (k % 2)), tall, Vector3(0.28 * (k - 1), 1.0, 0.1).normalized())


## Ease the high and low sides of each step toward one another. Keep the floor, the foot
## below it and the cell centers that carry the room's fittings fixed.
func _roll(shoulders: PackedInt32Array, slot: PackedInt32Array, row: int) -> void:
	var rise := PackedFloat32Array()
	rise.resize(_verts.size())
	var half: int = SIDES / 2
	var last: int = slot.size() - row
	for spot: int in shoulders:
		var column: int = spot % row
		var line: int = spot / row
		var mid_column: bool = column % SIDES == half
		var mid_line: bool = line % SIDES == half
		if mid_column and mid_line:
			continue
		var here: int = slot[spot]
		var tall: float = _verts[here].y
		var next: int = slot[spot + 1] if column < row - 1 and not (mid_line and (column + 1) % SIDES == half) else -1
		if next >= 0 and _verts[next].y > 0.0:
			var share: float = clampf((_verts[next].y - tall) * 0.16, -0.09, 0.09)
			rise[here] += share
			rise[next] -= share
		next = slot[spot + row] if spot < last and not (mid_column and (line + 1) % SIDES == half) else -1
		if next >= 0 and _verts[next].y > 0.0:
			var share: float = clampf((_verts[next].y - tall) * 0.16, -0.09, 0.09)
			rise[here] += share
			rise[next] -= share
	for spot: int in shoulders:
		var here: int = slot[spot]
		_verts[here].y += rise[here]
		_tints[here] = _tints[here].darkened(clampf(rise[here] * 1.35, 0.0, 0.22))


## `at` drawn in to a cell's width from the nearest floor: seen from outside, the rock's corners are round.
func _rounded(at: Vector3, cell: Vector2i) -> Vector3:
	var least := Vector3.ONE * INF
	for side: Vector2i in AROUND:
		if not _wall(_area, cell + side):
			var off: Vector3 = at - _area.cell_to_world(cell + side)
			var out := Vector3(signf(off.x) * maxf(0.0, absf(off.x) - WalkArea.CELL_M * 0.5), 0.0, signf(off.z) * maxf(0.0, absf(off.z) - WalkArea.CELL_M * 0.5))
			if out.length() < least.length():
				least = out
	if not least.is_finite() or least.length() <= WalkArea.CELL_M:
		return at
	return at - least.limit_length(least.length() - WalkArea.CELL_M)


## Whether the rock's far side comes down in a broken slope with round corners. Only a crawl's does: the ledges, beams and
## arches of the other rooms rest on the full rock behind them, and the Maybe yard has corners of its own.
static func _open_rock(area: WalkArea) -> bool:
	return area.id.ends_with("_crawl")


## How far each point of a cell is from the nearest of the `sides` in the set, a bit for each of AROUND; 2 m at most.
static func _nearest(sides: int) -> PackedFloat32Array:
	var least := PackedFloat32Array()
	least.resize((SIDES + 1) * (SIDES + 1))
	least.fill(2.0)
	for side: int in 8:
		if sides & 1 << side:
			for k: int in least.size():
				least[k] = minf(least[k], _far[side][k])
	return least


## Where each line of points lies, counted in cells from the middle of the first one.
static func _middles(count: int, from: float) -> PackedFloat64Array:
	var middles := PackedFloat64Array()
	for k: int in count:
		middles.append((Vector3(from + k * STEP, 0.0, 0.0) - Vector3(from, 0.0, 0.0)).x / WalkArea.CELL_M - 0.5)
	return middles


## The way from an outer corner of the rock to the one floor cell it touches; zero for every other wall cell. `sides` has
## a bit for each of AROUND with floor on it.
static func _outer_corner(sides: int) -> Vector2i:
	var found: int = [16, 32, 64, 128].find(sides)
	return AROUND[4 + found] if found >= 0 else Vector2i.ZERO


## How far point i, j of a corner's cell is from the floor once the corner is round, m. The square's rim is at one
## distance all round, so the whole slope turns the corner and nothing is cut off at a limit.
static func _corner_away(turn: Vector2i, i: int, j: int) -> float:
	return maxf(i if turn.x < 0 else SIDES - i, j if turn.y < 0 else SIDES - j) * STEP


## The one side on which a wall has floor beside it; zero for a wall with more than one, or none.
static func _open_side(sides: int) -> Vector2i:
	var found: int = [1, 2, 4, 8].find(sides & 15)
	return AROUND[found] if found >= 0 else Vector2i.ZERO


## The far side curves in below the crown. Keep successive rows in order.
static func _broken(away: float, belly: float) -> float:
	return smoothstep(1.0, 2.0, away) * (0.085 + 0.07 * belly)


## `at` moved in toward the floor's corner until it is `away` from it.
func _turned(at: Vector3, cell: Vector2i, turn: Vector2i, away: float) -> Vector3:
	var hub: Vector3 = _area.cell_to_world(cell) + Vector3(turn.x, 0.0, turn.y) * WalkArea.CELL_M * 0.5
	var out := Vector3(at.x - hub.x, 0.0, at.z - hub.z)
	if out.length() < 0.001:
		return at
	out = out.normalized() * away
	return Vector3(hub.x + out.x, at.y, hub.z + out.z)


## Seat each stone on the fourth arc of the finished slope.
func _corner_stones(cell: Vector2i, turn: Vector2i, slot: PackedInt32Array, row: int, tint: Color) -> void:
	var hub: Vector2i = cell * SIDES + (turn + Vector2i.ONE) * (SIDES / 2)
	for k: int in 3:
		var side: int = roundi(_rng.randf_range(1.0, 2.0))
		var offset := Vector2i(side if k == 0 else 4, side if k == 2 else 4)
		var grid: Vector2i = hub - turn * offset
		var at: Vector3 = _verts[slot[grid.y * row + grid.x]]
		var size: float = _rng.randf_range(0.26, 0.5)
		at.y -= size * _rng.randf_range(0.54, 0.72)
		_plump(at, size, tint.lightened(_rng.randf_range(0.08, 0.24)), true)


## The height of the rock in a cell and round it where that is all the same, so there is nothing to blend; or 0.
func _level_top(tops: PackedFloat32Array, cell: Vector2i) -> float:
	var level: float = tops[cell.y * _wide + cell.x]
	for line: int in range(maxi(cell.y - 1, 0), mini(cell.y + 2, _deep)):
		for column: int in range(maxi(cell.x - 1, 0), mini(cell.x + 2, _wide)):
			var top: float = tops[line * _wide + column]
			if top > 0.0 and top != level:
				return 0.0
	return level


## The height the walls round a place stand to, eased from one cell to the next. x and y count in cells from the middle
## of the first one.
func _top_at(tops: PackedFloat32Array, x: float, y: float) -> float:
	var sum: float = 0.0
	var weight: float = 0.0
	var west: int = floori(x)
	var north: int = floori(y)
	for line: int in range(maxi(north, 0), mini(north + 2, _deep)):
		var near: float = 1.0 - absf(y - line)
		for column: int in range(maxi(west, 0), mini(west + 2, _wide)):
			var top: float = tops[line * _wide + column]
			if top > 0.0:
				var share: float = maxf(0.001, (1.0 - absf(x - column)) * near)
				sum += top * share
				weight += share
	return sum / weight if weight > 0.0 else LOW_M


## A few stones at the foot of the walls, where nobody's feet come.
func _loose_stones(cell: Vector2i, tint: Color) -> void:
	# Keep the old wall's pebble rolls along the lip of the new alcove.
	var alcove: Vector2i = Fishing.AREA_SPOT_CELLS[OlympusCrawl.ID][1] if _area.id == OlympusCrawl.ID else Vector2i(-2, -2)
	if cell == alcove:
		return
	for side: int in 4:
		var neighbour: Vector2i = cell + AROUND[side]
		if (neighbour != alcove and not _wall(_area, neighbour)) or _rng.randf() < 0.45:
			continue
		var out := Vector3(AROUND[side].x, 0.0, AROUND[side].y)
		for _k: int in _rng.randi_range(1, 3):
			var size: float = _rng.randf_range(0.05, 0.13)
			var at: Vector3 = _area.cell_to_world(cell) + out * (1.0 - _rng.randf_range(0.0, 0.10)) + Vector3(out.z, 0.0, out.x) * _rng.randf_range(-0.85, 0.85)
			var color: Color = tint.lightened(_rng.randf_range(0.05, 0.25))
			if _area.id == WhiteWalk.ID:
				_stone(at - Vector3.UP * 0.03, size, color)
			else:
				_plump(at - Vector3.UP * 0.03, size, color, false)


## A buried waist and a plump shoulder, leaning toward one end. Keep the same
## two rolls and two rings of six as MoonGround so the banks and cracks stay put.
func _plump(at: Vector3, size: float, tint: Color, close_base: bool) -> void:
	var first: int = _verts.size()
	var turn: float = _rng.randf_range(0.0, TAU)
	var wide: float = _rng.randf_range(0.9, 1.09)
	var lean := Vector3(cos(turn), 0, sin(turn)) * 0.16
	for ring: int in 2:
		for i: int in 6:
			var angle: float = turn + TAU * i / 6.0
			var out := Vector3(cos(angle) * wide, 0, sin(angle) / wide)
			var reach: float = _rng.randf_range(0.94, 1.04)
			var p: Vector3 = out * reach * (1.0 if ring == 0 else 0.78)
			p += lean * (0.5 if ring == 1 else -0.5)
			p.y = -0.14 if ring == 0 else 0.6 + 0.09 * cos(angle - turn)
			_verts.append(at + p * size)
			_normals.append((out.normalized() + Vector3.UP * (0.64 if ring == 1 else -0.14)).normalized())
			_tints.append(tint if ring == 1 else tint.darkened(0.36))
	_verts.append(at + (lean + Vector3.UP * 0.96) * size)
	_normals.append(Vector3.UP)
	_tints.append(tint.lightened(0.12))
	for i: int in 6:
		var a: int = first + i
		var b: int = first + (i + 1) % 6
		_index.append_array([a, b, a + 6, b, b + 6, a + 6, a + 6, b + 6, first + 12])
	if close_base:
		# A little of the underside can show on a steep bank.
		for i: int in range(1, 5):
			_index.append_array([first, first + i + 1, first + i])


## Worn stones along a channel's rim, on the water's side of it: they show where the floor ends.
func _bank(cell: Vector2i) -> void:
	for side: int in 4:
		if CrawlWater.is_channel(_area, cell + AROUND[side]):
			continue
		var out := Vector3(AROUND[side].x, 0.0, AROUND[side].y)
		var along: float = -0.98
		while along < 0.9:
			# A few broad ones, small ones between them, and gaps where the bank is bare.
			var size: float = _rng.randf_range(0.20, 0.31) if _rng.randf() < 0.35 else _rng.randf_range(0.07, 0.15)
			along += size * 0.9
			# The last one may not run on into the floor next door. A stone can stretch to 1.485 times its size.
			var at: Vector3 = _area.cell_to_world(cell) + Vector3(out.z, 0.0, out.x) * minf(along, 1.0 + EDGE_M - size * 1.485)
			var back: float = CrawlWater.worn(at.x + out.x, at.z + out.z) * 0.8 + size * _rng.randf_range(0.35, 0.8)
			_stone(at + out * (1.0 - back) - Vector3.UP * (size * 0.38 + 0.02), size, CrawlWater.BANK.darkened(_rng.randf_range(0.0, 0.34)))
			along += size * 0.7 + (_rng.randf_range(0.15, 0.45) if _rng.randf() < 0.3 else 0.0)


func _stone(at: Vector3, size: float, tint: Color) -> void:
	MoonGround._stone(_verts, _normals, _tints, _index, at, size, tint, _rng)


## A fallen roof: big stones below, smaller ones on them.
func _heap(cell: Vector2i) -> void:
	var middle: Vector3 = _area.cell_to_world(cell)
	var tint: Color = WalkAreaScene.RUBBLE_COLOR
	for k: int in 15:
		var ring: int = 0 if k < 8 else 1 if k < 13 else 2
		var turn: float = TAU * k / [8.0, 5.0, 2.0][ring] + _rng.randf_range(-0.2, 0.2)
		var out: float = [0.62, 0.36, 0.12][ring]
		_stone(middle + Vector3(cos(turn) * out, [-0.05, 0.36, 0.72][ring], sin(turn) * out), _rng.randf_range(0.36, 0.5) * [1.0, 0.95, 0.8][ring],
				tint.lightened(_rng.randf_range(0.0, 0.12) + 0.08 * ring))


## A six-sided point of ice.
func _point(at: Vector3, tall: float, up: Vector3) -> void:
	var side: Vector3 = up.cross(Vector3.FORWARD).normalized()
	var front: Vector3 = side.cross(up)
	var wide: float = tall * 0.17
	for i: int in 6:
		var a: Vector3 = side * cos(TAU * i / 6.0) + front * sin(TAU * i / 6.0)
		var b: Vector3 = side * cos(TAU * (i + 1) / 6.0) + front * sin(TAU * (i + 1) / 6.0)
		_face([at + a * wide, at + b * wide, at + up * tall * 0.7 + b * wide, at + up * tall * 0.7 + a * wide], (a + b).normalized(), Color(ICE_TIP.darkened(0.12), 0.0))
		_face([at + a * wide + up * tall * 0.7, at + b * wide + up * tall * 0.7, at + up * tall], (a + b + up).normalized(), Color(ICE_TIP, 0.0))


# --- What people built ------------------------------------------------------------

## A flat face of three or four points, seen from the side `way` points to.
func _face(points: Array[Vector3], way: Vector3, tint: Color) -> void:
	var first: int = _verts.size()
	for at: Vector3 in points:
		_verts.append(at)
		_normals.append(way)
		_tints.append(tint)
	var turned: bool = (points[2] - points[0]).cross(points[1] - points[0]).dot(way) < 0.0
	for k: int in range(1, points.size() - 1):
		_index.append_array([first, first + k + 1, first + k] if turned else [first, first + k, first + k + 1])


## A slab seen from the side `way`: its face, and the slope from its edge down into the seam round it. `a` is a corner,
## `along` and `across` its sides.
func _slab(a: Vector3, along: Vector3, across: Vector3, way: Vector3, tint: Color, seam: Color, wide: float = SEAM_M, deep: float = SEAM_DEEP_M) -> void:
	var u: Vector3 = along.normalized() * wide
	var v: Vector3 = across.normalized() * wide
	var low: Array[Vector3] = [a - way * deep, a + along - way * deep, a + along + across - way * deep, a + across - way * deep]
	var top: Array[Vector3] = [a + u + v, a + along - u + v, a + along + across - u - v, a + across + u - v]
	_face(top, way, tint)
	var out: Array[Vector3] = [-across.normalized(), along.normalized(), across.normalized(), -along.normalized()]
	for k: int in 4:
		var next: int = (k + 1) % 4
		_face([low[k], low[next], top[next], top[k]], (out[k] + way).normalized(), seam)


## Plates with rivets, or boards where the room is wood.
func _laid_floor(cell: Vector2i) -> void:
	var corner: Vector3 = _area.cell_to_world(cell) - Vector3(1, 0, 1) * WalkArea.CELL_M * 0.5
	var tint: Color = cell_color(_area, cell)
	var pick: float = SingingCaveRoom._wobble(cell)
	var boards: bool = tint.r > tint.b * 1.3 and tint.r > tint.g * 1.1 and _area.id != "vent_maze"
	var parts: Array[Rect2] = []
	if boards:
		for k: int in 4:
			var cut: float = 0.5 + 0.25 * ((k * 3 + cell.x + cell.y) % 4)
			parts.append(Rect2(0.0, k * 0.5, cut, 0.5))
			parts.append(Rect2(cut, k * 0.5, 2.0 - cut, 0.5))
	elif pick < 0.3:
		parts = [Rect2(0, 0, 2, 1), Rect2(0, 1, 1, 1), Rect2(1, 1, 1, 1)]
	elif pick < 0.7:
		parts = [Rect2(0, 0, 1, 1), Rect2(1, 0, 1, 1), Rect2(0, 1, 1, 1), Rect2(1, 1, 1, 1)]
	else:
		parts = [Rect2(0, 0, 1, 2), Rect2(1, 0, 1, 1), Rect2(1, 1, 1, 1)]
	for part: Rect2 in parts:
		# A kept house has even boards and thin seams, so marks painted on them read.
		var kept: bool = _area.id in OWN_WALLS
		var tone: float = lerpf(0.45, _rng.randf(), 0.4 if kept else 1.0)
		var own: Color = tint.lightened(0.09 * tone) if tone > 0.45 else tint.darkened(0.16 * (0.45 - tone) / 0.45)
		own.a = 0.0
		var seam := Color(tint.darkened(0.2 if kept else 0.5), 0.0)
		var at: Vector3 = corner + Vector3(part.position.x, 0.0, part.position.y)
		_slab(at, Vector3(part.size.x, 0, 0), Vector3(0, 0, part.size.y), Vector3.UP, own, seam, SEAM_M * (0.6 if boards else 1.0))
		if boards:
			continue
		for k: int in 4:
			var rivet: Vector3 = at + Vector3(0.13 if k % 2 == 0 else part.size.x - 0.13, 0.002, 0.13 if k < 2 else part.size.y - 0.13)
			_face([rivet + Vector3(-0.03, 0, 0), rivet + Vector3(0, 0, -0.03), rivet + Vector3(0.03, 0, 0), rivet + Vector3(0, 0, 0.03)], Vector3.UP, Color(tint.darkened(0.38), 0.0))


## The bars of a vent, over the dark.
func _grate(cell: Vector2i) -> void:
	var corner: Vector3 = _area.cell_to_world(cell) - Vector3(1, 0, 1) * WalkArea.CELL_M * 0.5
	for k: int in 8:
		_slab(corner + Vector3(0.0, 0.0, 0.25 * k), Vector3(2, 0, 0), Vector3(0, 0, 0.25), Vector3.UP, Color.WHITE, Color.WHITE, 0.05, 0.034)


# --- Water and cracks -------------------------------------------------------------

## A crack that wanders over its cell and thins out at both ends.
func _crack(cell: Vector2i) -> void:
	var middle: Vector3 = _area.cell_to_world(cell) + Vector3.UP * 0.012
	var way := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(32.0) + _rng.randf_range(-0.5, 0.5))
	var side := Vector3(way.z, 0.0, -way.x)
	var last: Vector3 = middle - way * 0.85
	for k: int in range(1, 7):
		var next: Vector3 = middle + way * (-0.85 + 1.7 * k / 6.0) + side * _rng.randf_range(-0.13, 0.13)
		var from: float = 0.05 * sin(PI * (k - 1) / 6.0) + 0.006
		var to: float = 0.05 * sin(PI * k / 6.0) + 0.006
		_face([last - side * from, last + side * from, next + side * to, next - side * to], Vector3.UP, Color.WHITE)
		if k == 3:
			_face([next - way * 0.04, next + way * 0.04, next + side * 0.42 + way * 0.2], Vector3.UP, Color.WHITE)
		last = next
