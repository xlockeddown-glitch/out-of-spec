class_name GroundPieces
extends FarmEdges
## The small real things along the edges of the farm's ground (slice 551): clods and pebbles on
## the shoulders of the roads, tufts where the lawn thins out, and earth blown against the corners of the pads,
## with a foot of shade round them. The form itself is light in ground.gdshader, as the land's points are 1 m apart.
## Drawn only: no bodies, nothing saved, and no other layout reads it. Every number is a [PLACEHOLDER].

const OWN_SALT: int = 551
## One group of clods for each such length of a road's side, and how many in a hundred are left out.
const CLOD_STEP_M: float = 1.7
const CLOD_GAPS: int = 42
## How far off the sand they lie, by the drawn path's own field.
const CLOD_NEAR_M: float = 0.10
const CLOD_FAR_M: float = 0.62
## One stone tried for each such length of a country trail.
const LANE_STEP_M: float = 1.5
## The lawn: one place tried per such square, and how much of the ground round it may be lawn.
const TUFT_STEP_M: float = 1.15
const TUFT_LEAST: float = 0.12
const TUFT_MOST: float = 0.75
const TUFT_REACH_M: float = 3.0
const LAWN_HALF_M: float = 44.0
## Earth at a pad's corners stands this much over the pad's own rim, so nobody's feet vanish in it.
const DRIFT_OVER_M: float = 0.022
const DRIFT_TALL_M: float = 0.16
## On the low side of a pad it stays ankle high instead of reaching the rim, as people walk through it.
const DRIFT_MOST_M: float = 0.10
const PAD_HALF_M: float = 2.0
## The corner of every pad as it is drawn: CuteProps.panel rounds a 4 m deck and a 4 m plaque alike.
const PAD_ROUND_M: float = 0.92
const CAL_RIM_M: float = 0.046
const SHADE_OUT_M: float = 0.60
const SHADE_LIFT_M: float = 0.05
## The rings the shade is made of, metres out from the rim.
const SHADE_RINGS: Array[float] = [-0.04, 0.14, SHADE_OUT_M]
const GRASS: Array[Color] = [Color("#5f9a4a"), Color("#77ad55"), Color("#8dba5c")]

static var _clod_mesh: ArrayMesh
static var _tuft_mesh: ArrayMesh
static var _heap_mesh: ArrayMesh

var clods: Array[Dictionary] = []
var tufts: Array[Dictionary] = []
var heaps: Array[Dictionary] = []
var _clods_drawn: MultiMesh
var _tufts_drawn: MultiMesh
var _heaps_drawn: MultiMesh
var _leaf: StandardMaterial3D
var _season: Color = Color(1, 1, 1, 0)
var _shade: MeshInstance3D
var _shaded: Array[Dictionary] = []
## The cells the pads' shade can reach, and those of them that were dug or built on when it was last cut.
var _shade_cells: Array[Vector2i] = []
var _shade_cut: Dictionary[Vector2i, bool] = {}


static func install(world: Node, ground: TerrainGround) -> void:
	var pieces := GroundPieces.new()
	pieces.name = "GroundPieces"
	pieces._ground = ground
	world.add_child(pieces)


static func _dice(world_seed: int, i: int, j: int, salt: int) -> float:
	return SurfaceScatter.cell_hash(world_seed, i, j, OWN_SALT * 100 + salt) / 4294967296.0


## The pads: `at` (the middle) and `rim` (the height of the rim's top edge).
static func pads() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in BiomeMarkers.spoke_ids():
		var at: Vector2 = BiomeData.marker(id)
		var top: float = -INF
		for x: int in range(-2, 3):
			for z: int in range(-2, 3):
				top = maxf(top, Terrain.height(at + Vector2(x, z), {}))
		out.append({"at": at, "rim": top + BiomeMarkers.SLAB_LIFT_M})
	return out


static func _taken(world_seed: int) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = FarmEdges.keep_clear(world_seed, false)
	out.merge(SurfaceScatter.lab_quarter_blocked())
	return out


static func _free(at: Vector2, reach: float, taken: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var cells: Dictionary[Vector2i, bool] = {}
	SurfaceScatter._mark_circle(cells, at, reach)
	for cell: Vector2i in cells:
		if taken.has(cell) or BiomeMarkers.is_blocked_cell(cell) or WestRiver.is_near(cell) or PuckerLake.clear_cell(cell):
			return []
	if maxf(absf(at.x), absf(at.y)) > Terrain.HALF_M - 1.5 or Terrain.is_deep(at, true) or PuckerLake.reserved(at, 1.0):
		return []
	return cells.keys()


## Clods and pebbles along both sides of every drawn road, never on the sand itself.
static func layout_clods(world_seed: int, taken: Dictionary[Vector2i, bool]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var walked: float = 0.0
	var next: float = 0.0
	var index: int = 0
	for stroke: Array in DrawnPaths.strokes():
		var a: Vector2 = stroke[0]
		var b: Vector2 = stroke[1]
		var long: float = a.distance_to(b)
		while next < walked + long:
			var t: float = clampf((next - walked) / maxf(long, 0.001), 0.0, 1.0)
			next += CLOD_STEP_M
			index += 1
			for side: int in [-1, 1]:
				if _dice(world_seed, index, side, 1) * 100.0 < CLOD_GAPS:
					continue
				var off: float = lerpf(0.22, 0.52, _dice(world_seed, index, side, 2)) + lerpf(stroke[2], stroke[3], t)
				var way: Vector2 = (b - a).normalized()
				var at: Vector2 = a.lerp(b, t) + way * (_dice(world_seed, index, side, 3) - 0.5) + way.orthogonal() * side * off
				var inset: float = DrawnPaths.inset_at(at)
				if inset > -CLOD_NEAR_M or inset < -CLOD_FAR_M or DrawnPaths.FootPaths.trail_inset(at) > -CLOD_NEAR_M:
					continue
				var cells: Array[Vector2i] = _free(at, 0.3, taken)
				if not cells.is_empty():
					out.append({"at": at, "turn": TAU * _dice(world_seed, index, side, 4), "scale": lerpf(0.65, 1.25, _dice(world_seed, index, side, 5)), "cells": cells})
		walked += long
	out.append_array(trail_stones(world_seed, taken))
	return out


## Use a separate sequence so editing a walk cannot move the roadside stones.
static func trail_stones(world_seed: int, taken: Dictionary[Vector2i, bool]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var index: int = 0
	for line: Array in DrawnPaths.FootPaths.lines().values():
		for i: int in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var way: Vector2 = a.direction_to(b)
			for step: int in range(2, floori(a.distance_to(b)), 5):
				index += 1
				var side: int = 1 if _dice(world_seed, index, 0, 6) < 0.5 else -1
				var at: Vector2 = a + way * (step + _dice(world_seed, index, 0, 7)) + way.orthogonal() * side
				if DrawnPaths.on_drawn_path(at, 0.33):
					continue
				var cells: Array[Vector2i] = _free(at, 0.33, taken)
				if not cells.is_empty():
					out.append({"at": at, "turn": TAU * _dice(world_seed, index, side, 8), "scale": 0.7, "cells": cells})
	out.append_array(lane_stones(world_seed, taken))
	return out


## Stones kicked to the sides of the country trails of slice 1254, with dice of their own. None on a faint one.
static func lane_stones(world_seed: int, taken: Dictionary[Vector2i, bool]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var index: int = 0
	for id: String in DrawnPaths.FootPaths.trails():
		if DrawnPaths.FootPaths.is_faint(id):
			continue
		var line: Array = DrawnPaths.FootPaths.trails()[id]
		for i: int in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var way: Vector2 = a.direction_to(b)
			for step: int in roundi(a.distance_to(b) / LANE_STEP_M):
				index += 1
				if _dice(world_seed, index, 0, 31) < 0.3:
					continue
				var side: int = 1 if _dice(world_seed, index, 0, 32) < 0.5 else -1
				var off: float = DrawnPaths.FootPaths.LANE_HALF_M + lerpf(0.22, 0.6, _dice(world_seed, index, 0, 33))
				var at: Vector2 = a + way * (step + _dice(world_seed, index, 0, 34)) * LANE_STEP_M + way.orthogonal() * side * off
				if DrawnPaths.on_drawn_path(at, 0.33) or DrawnPaths.FootPaths.trail_inset(at) > -0.2:
					continue
				var cells: Array[Vector2i] = _free(at, 0.33, taken)
				if not cells.is_empty():
					out.append({"at": at, "turn": TAU * _dice(world_seed, index, side, 35),
						"scale": lerpf(0.55, 1.15, _dice(world_seed, index, side, 36)), "cells": cells})
	return out


## How much of the ground round `at` is the farm's lawn, 0 to 1. `seen` keeps the points looked at,
## TUFT_REACH_M apart, between calls: asking every one afresh took most of the build's time.
static func lawn_at(at: Vector2, seen: Dictionary[Vector2i, bool]) -> float:
	var near := Vector2i((at / TUFT_REACH_M).round())
	var count: int = 0
	for x: int in [-1, 0, 1]:
		for z: int in [-1, 0, 1]:
			var point: Vector2i = near + Vector2i(x, z)
			if not seen.has(point):
				seen[point] = BiomeData.biome_at(Vector2(point) * TUFT_REACH_M) == &"farm"
			count += int(seen[point])
	return count / 9.0


## Single tufts where the lawn thins out into the soil round it.
static func layout_tufts(world_seed: int, taken: Dictionary[Vector2i, bool]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary[Vector2i, bool] = {}
	var steps: int = roundi(LAWN_HALF_M / TUFT_STEP_M)
	for i: int in range(-steps, steps + 1):
		for j: int in range(-steps, steps + 1):
			if _dice(world_seed, i, j, 11) > 0.62:
				continue
			var at: Vector2 = Vector2(i, j) * TUFT_STEP_M + (Vector2(_dice(world_seed, i, j, 12), _dice(world_seed, i, j, 13)) - Vector2.ONE * 0.5) * TUFT_STEP_M
			var lawn: float = lawn_at(at, seen)
			if lawn < TUFT_LEAST or lawn > TUFT_MOST or DrawnPaths.on_drawn_path(at, 0.45) or DrawnPaths.FootPaths.trail_inset(at) > -0.35:
				continue
			var cells: Array[Vector2i] = _free(at, 0.25, taken)
			if not cells.is_empty():
				out.append({"at": at, "turn": TAU * _dice(world_seed, i, j, 14), "scale": lerpf(0.6, 1.2, _dice(world_seed, i, j, 15)) * lerpf(0.75, 1.0, lawn),
					"tint": GRASS[int(_dice(world_seed, i, j, 16) * 2.999)], "cells": cells})
	return out


## Earth blown against each pad's corners. The sides stay open, as people and wheels come over them.
static func layout_heaps(world_seed: int, all: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in all.size():
		for corner: int in 4:
			var way := Vector2.from_angle(PI * 0.5 * corner + PI * 0.25)
			for n: int in 2:
				if _dice(world_seed, i * 10 + corner, n, 21) < 0.3:
					continue
				var turn: float = lerpf(0.10, 0.42, _dice(world_seed, i * 10 + corner, n, 22)) * (1.0 if n == 0 else -1.0)
				var look: Vector2 = way.rotated(turn)
				var at: Vector2 = all[i]["at"] + look * (rim_m(look) + 0.20)
				if DrawnPaths.on_drawn_path(at, 0.5) or at.distance_to(all[i]["at"] + Vector2.RIGHT * BiomeMarkers.SIGN_OFFSET_M) < 1.1:
					continue
				out.append({"at": at, "turn": atan2(look.x, look.y) + 0.8 * turn, "scale": lerpf(0.75, 1.15, _dice(world_seed, i * 10 + corner, n, 23)),
					"rim": all[i]["rim"]})
	return out


## The outline of a mesh from above.
static func _outline(mesh: ArrayMesh) -> PackedVector2Array:
	var points := PackedVector2Array()
	for vertex: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		points.append(Vector2(vertex.x, vertex.z))
	return Geometry2D.convex_hull(points)


static func _square(cell: Vector2i) -> PackedVector2Array:
	var box := Rect2(cell * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M)
	return PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])


## Every cell a piece with this outline lies on, so each of them can take it away.
static func cells_under(outline: PackedVector2Array, pose: Transform3D) -> Array[Vector2i]:
	var turn: Basis = pose.basis
	var there: PackedVector2Array = Transform2D(Vector2(turn.x.x, turn.x.z), Vector2(turn.z.x, turn.z.z), Vector2(pose.origin.x, pose.origin.z)) * outline
	var low: Vector2 = there[0]
	var high: Vector2 = there[0]
	for point: Vector2 in there:
		low = low.min(point)
		high = high.max(point)
	var first: Vector2i = Terrain.cell_at(low)
	var last: Vector2i = Terrain.cell_at(high)
	var out: Array[Vector2i] = []
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			if first == last or not Geometry2D.intersect_polygons(there, _square(cell)).is_empty():
				out.append(cell)
	return out


## How far a pad's rim is from its middle, toward `way`: a square with round corners.
static func rim_m(way: Vector2) -> float:
	var low: float = 0.0
	var high: float = PAD_HALF_M * 1.5
	for i: int in 14:
		var mid: float = (low + high) * 0.5
		var q: Vector2 = (way * mid).abs() - Vector2.ONE * (PAD_HALF_M - PAD_ROUND_M)
		if q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) < PAD_ROUND_M:
			low = mid
		else:
			high = mid
	return low


## The pads the farm has: the biome markers', and the two at the field and the tunnel.
func _pads() -> Array[Dictionary]:
	var out: Array[Dictionary] = pads()
	for label: String in ["FieldCalPad", "TunnelPad"]:
		var pad := get_node_or_null("../" + label) as Node3D
		if pad != null:
			out.append({"at": Vector2(pad.position.x, pad.position.z), "rim": pad.position.y + CAL_RIM_M})
	return out


func build(world_seed: int) -> void:
	for child: Node in get_children():
		child.free()
	_seed = world_seed
	_by_cell.clear()
	var taken: Dictionary[Vector2i, bool] = _taken(world_seed)
	var all: Array[Dictionary] = _pads()
	clods = layout_clods(world_seed, taken)
	tufts = layout_tufts(world_seed, taken)
	heaps = layout_heaps(world_seed, all)
	var first: int = 0
	var outlines: Array[PackedVector2Array] = [_outline(clod_mesh()), _outline(tuft_mesh()), _outline(heap_mesh())]
	for list: Array[Dictionary] in [clods, tufts, heaps]:
		var outline: PackedVector2Array = outlines.pop_front()
		for i: int in list.size():
			var piece: Dictionary = list[i]
			var at: Vector2 = piece["at"]
			var y: float = RoadSurface.ground_m(at, {}, {})
			var size: Vector3 = Vector3.ONE * float(piece["scale"])
			if piece.has("rim"):
				size.y = clampf(float(piece["rim"]) + DRIFT_OVER_M - y, 0.03, DRIFT_MOST_M) / DRIFT_TALL_M
			piece["pose"] = Transform3D(_lie(at) * Basis(Vector3.UP, piece["turn"]).scaled_local(size), Vector3(at.x, y, at.y))
			piece["colour"] = piece["tint"].srgb_to_linear() * PALEST if piece.has("tint") else _colour(at, 1.04)
			piece["cells"] = cells_under(outline, piece["pose"])
			for cell: Vector2i in piece["cells"]:
				_by_cell.get_or_add(cell, PackedInt32Array()).append(first + i)
		first += list.size()
	_clods_drawn = _draw("Clods", clod_mesh(), clods.size())
	_tufts_drawn = _draw("Tufts", tuft_mesh(), tufts.size())
	_heaps_drawn = _draw("Heaps", heap_mesh(), heaps.size())
	_leaf = StandardMaterial3D.new()
	_leaf.vertex_color_use_as_albedo = true
	_leaf.roughness = 1.0
	_leaf.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	(get_node("Tufts") as MultiMeshInstance3D).material_override = _leaf
	_shade = MeshInstance3D.new()
	_shade.name = "PadShade"
	_shade.material_override = StoryTracks.pressed_material()
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)
	_shaded = all
	_shade_cells.clear()
	for pad: Dictionary in all:
		var reach: Vector2 = Vector2.ONE * (PAD_HALF_M + SHADE_OUT_M)
		var low: Vector2i = Terrain.cell_at(pad["at"] - reach)
		var high: Vector2i = Terrain.cell_at(pad["at"] + reach)
		for x: int in range(low.x, high.x + 1):
			for z: int in range(low.y, high.y + 1):
				_shade_cells.append(Vector2i(x, z))
	_refresh()


func _refresh() -> void:
	super()
	# The shade is cut anew only when one of its own cells was dug, paved, built on or cleared.
	var covered: Dictionary[Vector2i, bool] = StoryTracks._covered()
	for cell: Vector2i in _kept_story:
		covered[cell] = true
	var cut: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in _shade_cells:
		if covered.has(cell):
			cut[cell] = true
	if _shade.mesh == null or cut != _shade_cut:
		_shade_cut = cut
		_shade.mesh = shade_mesh(_shaded, cut)


func _process(delta: float) -> void:
	super(delta)
	# Grass takes the season's tint with the lawn.
	var shader: ShaderMaterial = _ground.material as ShaderMaterial if _ground != null else null
	if shader != null and _leaf != null:
		var now: Variant = shader.get_shader_parameter("season_tint")
		if now is Color and now != _season:
			_season = now
			_leaf.albedo_color = Color.WHITE.lerp(Color(_season.r, _season.g, _season.b), _season.a * 0.25)


func _pack() -> void:
	_pack_into(_clods_drawn, clods, _hidden)
	_pack_into(_tufts_drawn, tufts, _hidden, clods.size())
	_pack_into(_heaps_drawn, heaps, _hidden, clods.size() + tufts.size())


## The shade at the foot of every pad, as one mesh: a ring on the ground, strongest at the rim.
## It ends at the edge of every cell in `cut`: what lies there is no longer the ground at the pad's foot.
static func shade_mesh(all: Array[Dictionary], cut: Dictionary[Vector2i, bool] = {}) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heights: Dictionary[Vector2i, float] = {}
	var sides: int = 40
	var first: int = 0
	var ways: Array[Vector2] = []
	var rims: Array[float] = []
	for i: int in sides:
		ways.append(Vector2.from_angle(TAU * i / sides))
		rims.append(rim_m(ways[i]))
	# Triangles that reach a cut cell: their corners and what those carry.
	var torn: Array[Array] = []
	for pad: Dictionary in all:
		var ring: Array[Vector3] = []
		for i: int in sides:
			var way: Vector2 = ways[i]
			var rim: float = rims[i]
			for out_m: float in SHADE_RINGS:
				var at: Vector2 = pad["at"] + way * (rim + out_m)
				surface.set_uv(Vector2(out_m, 1.0))
				surface.set_uv2(Vector2.ZERO)
				surface.set_normal(Vector3.UP)
				# Under the pad's top, so it never lies on the pad.
				ring.append(Vector3(at.x, minf(RoadSurface.ground_m(at, {}, heights) + SHADE_LIFT_M, float(pad["rim"]) - 0.005 if out_m < 0.0 else INF), at.y))
				surface.add_vertex(ring[-1])
		for i: int in sides:
			var j: int = (i + 1) % sides
			for k: int in 2:
				for three: Array in [[i * 3 + k, j * 3 + k, i * 3 + k + 1], [j * 3 + k, j * 3 + k + 1, i * 3 + k + 1]]:
					var over: Array[Vector2i] = _cut_under(ring[three[0]], ring[three[1]], ring[three[2]], cut)
					if not over.is_empty():
						torn.append([three.map(func(corner: int) -> Vector3: return ring[corner]), three.map(func(corner: int) -> float: return SHADE_RINGS[corner % 3]), over])
						continue
					for corner: int in three:
						surface.add_index(first + corner)
		first += sides * 3
	for piece: Array in torn:
		first = _add_rest(surface, first, piece[0], piece[1], piece[2])
	return surface.commit()


## The cells of `cut` that a triangle may reach.
static func _cut_under(a: Vector3, b: Vector3, c: Vector3, cut: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if cut.is_empty():
		return out
	var low: Vector3 = a.min(b).min(c)
	var high: Vector3 = a.max(b).max(c)
	var first: Vector2i = Terrain.cell_at(Vector2(low.x, low.z))
	var last: Vector2i = Terrain.cell_at(Vector2(high.x, high.z))
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			if cut.has(Vector2i(x, z)):
				out.append(Vector2i(x, z))
	return out


## What is left of one triangle outside the cells `over`.
static func _add_rest(surface: SurfaceTool, first: int, corners: Array, outs: Array, over: Array[Vector2i]) -> int:
	var flat := PackedVector2Array()
	for corner: Vector3 in corners:
		flat.append(Vector2(corner.x, corner.z))
	var left: Array[PackedVector2Array] = [flat]
	for cell: Vector2i in over:
		var next: Array[PackedVector2Array] = []
		for shape: PackedVector2Array in left:
			next.append_array(Geometry2D.clip_polygons(shape, _square(cell)))
		left = next
	var whole: float = (flat[1] - flat[0]).cross(flat[2] - flat[0])
	for shape: PackedVector2Array in left:
		var order: PackedInt32Array = Geometry2D.triangulate_polygon(shape)
		for at: Vector2 in shape:
			var b: float = (at - flat[0]).cross(flat[2] - flat[0]) / whole
			var c: float = (flat[1] - flat[0]).cross(at - flat[0]) / whole
			surface.set_uv(Vector2(outs[0] * (1.0 - b - c) + outs[1] * b + outs[2] * c, 1.0))
			surface.set_uv2(Vector2.ZERO)
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(at.x, corners[0].y * (1.0 - b - c) + corners[1].y * b + corners[2].y * c, at.y))
		for index: int in order:
			surface.add_index(first + index)
		first += shape.size()
	return first


## A few clods and pebbles of the road's own dirt, half sunk.
static func clod_mesh() -> ArrayMesh:
	if _clod_mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Vector3] = [Vector3(1.0, -0.3, 0.72), Vector3(0.86, 0.55, 1.15)]
		var pale: Array[Vector3] = [Vector3(1.0, -0.3, 0.95), Vector3(0.84, 0.6, 1.5)]
		var next: int = _dome(surface, 0, Vector3.ZERO, Vector2(0.17, 0.13), 0.10, 5, rings, Vector2(1.0, 1.35), 0.14)
		next = _dome(surface, next, Vector3(0.24, 0.0, 0.10), Vector2(0.09, 0.075), 0.07, 4, pale, Vector2(1.0, 1.75), 0.1)
		next = _dome(surface, next, Vector3(-0.21, 0.0, 0.14), Vector2(0.065, 0.075), 0.05, 4, rings, Vector2(1.0, 1.4), 0.1)
		_dome(surface, next, Vector3(0.07, 0.0, -0.21), Vector2(0.055, 0.05), 0.045, 4, pale, Vector2(1.0, 1.75), 0.1)
		surface.generate_normals()
		_clod_mesh = surface.commit()
	return _clod_mesh


## A tuft of grass like the lawn's own: three small cushions, dark at the foot.
static func tuft_mesh() -> ArrayMesh:
	if _tuft_mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Vector3] = [Vector3(1.0, -0.05, 0.66), Vector3(0.80, 0.68, 1.08)]
		var next: int = _dome(surface, 0, Vector3.ZERO, Vector2(0.17, 0.15), 0.15, 7, rings, Vector2(1.0, 1.24), 0.24)
		next = _dome(surface, next, Vector3(0.17, 0.0, 0.08), Vector2(0.11, 0.12), 0.10, 6, rings, Vector2(1.0, 1.18), 0.24)
		_dome(surface, next, Vector3(-0.09, 0.0, 0.17), Vector2(0.10, 0.085), 0.075, 6, rings, Vector2(1.0, 1.10), 0.24)
		surface.generate_normals()
		_tuft_mesh = surface.commit()
	return _tuft_mesh


## A low drift with a long soft side, DRIFT_TALL_M high.
static func heap_mesh() -> ArrayMesh:
	if _heap_mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Thin at the edge, so it runs out into the ground, and lumpy, so it is no neat oval.
		var rings: Array[Vector3] = [Vector3(1.0, -0.12, 0.97), Vector3(0.66, 0.36, 0.99), Vector3(0.34, 0.84, 1.03)]
		var low: Array[Vector3] = [Vector3(1.0, -0.12, 0.97), Vector3(0.55, 0.62, 1.0)]
		var next: int = _dome(surface, 0, Vector3.ZERO, Vector2(0.95, 0.56), DRIFT_TALL_M, 11, rings, Vector2(1.0, 1.05), 0.26)
		next = _dome(surface, next, Vector3(0.74, 0.0, 0.10), Vector2(0.52, 0.38), DRIFT_TALL_M * 0.62, 7, low, Vector2(1.0, 1.04), 0.22)
		_dome(surface, next, Vector3(-0.70, 0.0, 0.16), Vector2(0.44, 0.34), DRIFT_TALL_M * 0.5, 7, low, Vector2(1.0, 1.04), 0.22)
		surface.generate_normals()
		_heap_mesh = surface.commit()
	return _heap_mesh
