extends RefCounted
## Slice 640: the ground and the rocks round the standing stones, measured on the meshes the live scenes draw.

const SCENES: GDScript = preload("res://tests/test_umbra_stone_scene.gd")
const CRAWLS: GDScript = preload("res://tests/test_crawl_water_look.gd")
## What a stone's place drew before the slice, and how much more it may.
const SURFACES: int = 109 + 5
const TRIS: int = 56076 + 15000
## The drawn ground is never farther than this over the ground one stands on, m.
const NEAR_M: float = 0.04
## The body's grid as it was before the slice: its lines on one side of the middle past the even half meters, m.
const BODY_FAR: Array[float] = [12.58, 13.2528, 14.0332, 14.9386, 15.9887, 17.2069, 18.6200, 20.2592, 22.1607, 24.3664, 26.9251, 29.8931, 33.3360, 37.3297, 41.9625, 47.3365]

var _scenes: RefCounted = SCENES.new()
var _crawls: RefCounted = CRAWLS.new()


func _shown(place: UmbraStonePlace, called: String) -> MeshInstance3D:
	return place.find_child(called, true, false) as MeshInstance3D


## The drawn height of the ground at a spot, from the triangle that lies there.
func _drawn(axis: PackedFloat32Array, verts: PackedVector3Array, at: Vector2) -> float:
	var n: int = axis.size()
	var i: int = clampi(axis.bsearch(at.x, false) - 1, 0, n - 2)
	var j: int = clampi(axis.bsearch(at.y, false) - 1, 0, n - 2)
	var a: int = j * n + i
	for tri: Array in [[a, a + 1, a + n + 1], [a, a + n + 1, a + n]]:
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(at.x, 50.0, at.y), Vector3.DOWN, verts[tri[0]], verts[tri[1]], verts[tri[2]])
		if hit != null:
			return (hit as Vector3).y
	return NAN


func test_the_drawn_ground_is_where_the_feet_are() -> String:
	return await _scenes._at_ground(func(_scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		var verts: PackedVector3Array = _shown(place, "Ground").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var axis: PackedFloat32Array = UmbraGround.lines()
		if verts.size() != axis.size() * axis.size():
			return "the ground is no grid of %d" % axis.size()
		var highest: float = 0.0
		# At the grid's own points height() is exact, so all that lies over it is drift.
		for at: Vector3 in verts:
			if absf(at.x) < 9.0 and absf(at.z) < 7.0:
				highest = maxf(highest, at.y - UmbraStonePlace.height(Vector2(at.x, at.z), post))
		for x: int in range(-36, 37):
			for z: int in range(-28, 29):
				var at := Vector2(x, z) * 0.25 * 0.999
				var over: float = _drawn(axis, verts, at) - UmbraStonePlace.height(at, post)
				if not absf(over) <= NEAR_M:
					return "the ground is drawn %.3f m over height() at %s" % [over, at]
		if highest < 0.015:
			return "there is no drift anywhere"
		# Things stand on bare ground: nothing sinks in and nothing hangs.
		var spots: Array[Vector2] = [Vector2.ZERO]
		for cell: Vector2i in [UmbraStone.ROVER, UmbraStone.SHELF, UmbraStone.CARD]:
			var spot: Vector3 = _scene.area.cell_to_world(cell)
			spots.append(Vector2(spot.x, spot.z))
		for lamp: int in 40:
			spots.append(Vector2.from_angle(TAU * lamp / 40.0) * UmbraStonePlace.RING_M)
		for at: Vector2 in spots:
			var over: float = _drawn(axis, verts, at) - UmbraStonePlace.height(at, post)
			if not absf(over) <= 0.02:
				return "something stands at %s, where the ground is drawn %.3f m off" % [at, over]
		# The body under the feet is bare height() at each of its points.
		var body := place.find_child("GroundBody", true, false) as StaticBody3D
		var faces: PackedVector3Array = ((body.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces()
		for k: int in range(0, faces.size(), 7):
			if absf(faces[k].y - UmbraStonePlace.height(Vector2(faces[k].x, faces[k].z), post)) > 0.002:
				return "the body at %s is not at height()" % faces[k]
		return "")


func test_the_body_has_the_grid_it_always_had() -> String:
	return await _scenes._at_ground(func(_scene: WalkAreaScene, place: UmbraStonePlace, _post: int) -> String:
		var body := place.find_child("GroundBody", true, false) as StaticBody3D
		var faces: PackedVector3Array = ((body.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces()
		var wanted: Array[float] = []
		for k: int in 25:
			wanted.append(k * 0.5)
		wanted.append_array(BODY_FAR)
		# 81 lines each way, so 80 x 80 squares of two faces.
		if faces.size() != 80 * 80 * 6:
			return "the body has %d points" % faces.size()
		for axis: int in [0, 2]:
			var met: Dictionary[int, bool] = {}
			for at: Vector3 in faces:
				var near: int = 0
				while near < 40 and absf(at[axis]) > wanted[near] + 0.01:
					near += 1
				if absf(absf(at[axis]) - wanted[near]) > 0.01:
					return "the body has a line at %.3f m" % at[axis]
				met[near if at[axis] >= 0.0 else -near] = true
			if met.size() != 81:
				return "the body has %d lines, not 81" % met.size()
		return "")


## How far a spot is from the middle of the lane the rover's wheels take, m.
func _off_lane(at: Vector2) -> float:
	return absf(at.x - 6.0 - 0.02 * (at.y - 4.0) * (at.y - 4.0)) if at.y > 2.0 else INF


func test_the_wheels_lane_is_flat_and_free() -> String:
	return await _scenes._at_ground(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		var parts: Array = _shown(place, "Ground").mesh.surface_get_arrays(0)
		var met: int = 0
		for at: Vector3 in parts[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			var spot := Vector2(at.x, at.z)
			if at.z < 11.0 and _off_lane(spot) < 0.9:
				met += 1
				if absf(at.y - UmbraStonePlace.height(spot, post)) > 0.001:
					return "a drift lies %.3f m high in the lane at %s" % [at.y - UmbraStonePlace.height(spot, post), spot]
		if met < 40:
			return "only %d points of the lane were met" % met
		for called: String in ["Rocks", "Pebbles"]:
			for at: Vector3 in _shown(place, called).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				if _off_lane(Vector2(at.x, at.z)) < 0.72:
					return "%s lie in the lane at %s" % [called, at]
		# Whatever the dice say: no rock of any size may be laid there.
		var form := UmbraGround.new(post, scene.area)
		form.rocks.clear()
		for k: int in 9:
			var y: float = 7.6 + 0.5 * k
			var lane := Vector2(6.0 + 0.02 * (y - 4.0) * (y - 4.0), y)
			for wide: float in [0.07, 0.3]:
				for side: float in [-0.7, 0.0, 0.7]:
					if form._fits(lane + Vector2(side, 0), wide):
						return "a rock %.2f m wide may lie in the lane at %s" % [wide, lane]
		# On the walked floor the small stones ask another question, and the drifts ask it too.
		for k: int in 10:
			var y: float = 2.5 + 0.5 * k
			for side: float in [-0.7, 0.0, 0.7]:
				var spot := Vector2(6.0 + 0.02 * (y - 4.0) * (y - 4.0) + side, y)
				if form.kept_flat(spot) <= 0.0:
					return "a small stone may lie in the lane at %s" % spot
		return "")


## The separate stones of a mesh: for each, its highest point.
func _peaks(verts: PackedVector3Array, index: PackedInt32Array) -> PackedVector3Array:
	var ids: Dictionary[Vector3i, int] = {}
	var own := PackedInt32Array()
	var up := PackedInt32Array()
	for at: Vector3 in verts:
		var key := Vector3i((at * 2000.0).round())
		if not ids.has(key):
			ids[key] = up.size()
			up.append(up.size())
		own.append(ids[key])
	var root := func(k: int) -> int:
		while up[k] != k:
			up[k] = up[up[k]]
			k = up[k]
		return k
	for i: int in range(0, index.size(), 3):
		for k: int in [1, 2]:
			up[root.call(own[index[i]])] = root.call(own[index[i + k]])
	var best: Dictionary[int, Vector3] = {}
	for k: int in verts.size():
		var one: int = root.call(own[k])
		if not best.has(one) or verts[k].y > best[one].y:
			best[one] = verts[k]
	return PackedVector3Array(best.values())


func test_no_rock_is_buried_in_the_drawn_dust() -> String:
	return await _scenes._at_ground(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		var form := UmbraGround.new(post, scene.area)
		var axis: PackedFloat32Array = UmbraGround.lines()
		var ground: PackedVector3Array = _shown(place, "Ground").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var peaks := PackedVector3Array()
		for called: String in ["Rocks", "Pebbles"]:
			var parts: Array = _crawls._parts(_shown(place, called).mesh)
			peaks.append_array(_peaks(parts[Mesh.ARRAY_VERTEX], parts[Mesh.ARRAY_INDEX]))
		if peaks.size() < form.rocks.size():
			return "%d stones for %d rocks" % [peaks.size(), form.rocks.size()]
		# Each splinter counts by itself: three to a bunch, and all of them out of the dust.
		var bunches: int = form.rocks.filter(func(rock: UmbraGround.Rock) -> bool: return rock.kind == UmbraGround.SHARDS).size()
		if peaks.size() != form.rocks.size() + 2 * bunches:
			return "%d stones for %d rocks, %d of them bunches" % [peaks.size(), form.rocks.size(), bunches]
		for peak: Vector3 in peaks:
			if peak.y - _drawn(axis, ground, Vector2(peak.x, peak.z)) < 0.015:
				return "the stone at %s is buried" % peak
		# Each peak belongs to the rock whose middle is nearest, for its size.
		var top: Dictionary[int, Vector3] = {}
		for peak: Vector3 in peaks:
			var whose: int = -1
			var least: float = INF
			for k: int in form.rocks.size():
				var off: float = form.rocks[k].at.distance_to(Vector2(peak.x, peak.z)) / form.rocks[k].wide
				if off < least:
					least = off
					whose = k
			if not top.has(whose) or peak.y > top[whose].y:
				top[whose] = peak
		for k: int in form.rocks.size():
			var rock: UmbraGround.Rock = form.rocks[k]
			if not top.has(k):
				return "no stone was drawn for the rock at %s" % rock.at
			# The highest dust round it: how far it stands over height(), taken at the peak's own spot.
			var dust: float = -INF
			for turn: int in 9:
				var at: Vector2 = rock.at + (Vector2.from_angle(TAU * turn / 8.0) * rock.wide if turn < 8 else Vector2.ZERO)
				dust = maxf(dust, _drawn(axis, ground, at) - UmbraStonePlace.height(at, post))
			var clear: float = minf(top[k].y - UmbraStonePlace.height(rock.at, post) - dust, top[k].y - _drawn(axis, ground, Vector2(top[k].x, top[k].z)))
			if clear < rock.tall * 0.6 or clear < 0.012:
				return "a rock %.3f m tall looks only %.3f m out of the dust at %s" % [rock.tall, clear, rock.at]
		return "")


## The middle and the spread of some numbers.
func _spread(numbers: PackedFloat32Array) -> float:
	var sum: float = 0.0
	for one: float in numbers:
		sum += one
	var middle: float = sum / maxf(numbers.size(), 1.0)
	var off: float = 0.0
	for one: float in numbers:
		off += (one - middle) * (one - middle)
	return sqrt(off / maxf(numbers.size(), 1.0))


func test_the_light_on_the_ground_varies_everywhere() -> String:
	return await _scenes._at_ground(func(_scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		var parts: Array = _shown(place, "Ground").mesh.surface_get_arrays(0)
		var to_sun := Vector3(0.7, 0.6, 0.4).normalized()
		# Six parts of the walkable ground: none is a flat sheet.
		for part: int in 6:
			var from := Vector2(-9.0 + 6.0 * (part % 3), -7.0 + 7.0 * (part / 3))
			var light := PackedFloat32Array()
			var tints := PackedFloat32Array()
			var stones := PackedFloat32Array()
			for k: int in (parts[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				var at: Vector3 = parts[Mesh.ARRAY_VERTEX][k]
				if Rect2(from, Vector2(6, 7)).has_point(Vector2(at.x, at.z)):
					# Without the light that the slope under the feet has anyway.
					var spot := Vector2(at.x, at.z)
					var bare := Vector3(UmbraStonePlace.height(spot - Vector2(0.36, 0), post) - UmbraStonePlace.height(spot + Vector2(0.36, 0), post), 0.72,
						UmbraStonePlace.height(spot - Vector2(0, 0.36), post) - UmbraStonePlace.height(spot + Vector2(0, 0.36), post)).normalized()
					light.append((parts[Mesh.ARRAY_NORMAL][k] as Vector3).dot(to_sun) - bare.dot(to_sun))
					tints.append((parts[Mesh.ARRAY_COLOR][k] as Color).get_luminance())
					stones.append((parts[Mesh.ARRAY_TEX_UV][k] as Vector2).x)
			if _spread(light) < 0.02:
				return "the slopes at %s vary the light by only %.4f" % [from, _spread(light)]
			if _spread(tints) < 0.015:
				return "the tints at %s vary by only %.4f" % [from, _spread(tints)]
			if _spread(stones) < 0.08:
				return "the gravel at %s is all one: %.3f" % [from, _spread(stones)]
		return "")


## How wide a mesh is near its top round a spot: the points in the upper quarter of `up` over `from`, m across.
func _crown(verts: PackedVector3Array, at: Vector2, wide: float, from: float, up: float) -> float:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point: Vector3 in verts:
		var spot := Vector2(point.x, point.z)
		if spot.distance_to(at) <= wide and point.y > from + up * 0.75:
			low = low.min(spot)
			high = high.max(spot)
	return (high - low).length()


## The highest point of a mesh within `wide` of a spot.
func _top(verts: PackedVector3Array, at: Vector2, wide: float) -> float:
	var top: float = -INF
	for point: Vector3 in verts:
		if Vector2(point.x, point.z).distance_to(at) <= wide:
			top = maxf(top, point.y)
	return top


func test_each_kind_of_rock_is_there_and_out_of_the_way() -> String:
	return await _scenes._at_ground(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		var form := UmbraGround.new(post, scene.area)
		var met: Dictionary[int, int] = {}
		var slim: Dictionary[int, float] = {}
		var crown: Dictionary[int, float] = {}
		var tall: Dictionary[int, int] = {}
		var axis: PackedFloat32Array = UmbraGround.lines()
		var ground: PackedVector3Array = _shown(place, "Ground").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var verts := PackedVector3Array()
		for called: String in ["Rocks", "Pebbles"]:
			verts.append_array(_shown(place, called).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		for rock: UmbraGround.Rock in form.rocks:
			var up: float = _top(verts, rock.at, rock.wide * 1.3) - UmbraStonePlace.height(rock.at, post)
			if up < rock.tall * 0.8 - 0.01:
				return "no rock looks out of the ground at %s" % rock.at
			met[rock.kind] = met.get(rock.kind, 0) + 1
			if rock.tall > UmbraGround.LOW_M:
				tall[rock.kind] = tall.get(rock.kind, 0) + 1
				crown[rock.kind] = crown.get(rock.kind, 0.0) + _crown(verts, rock.at, rock.wide * 1.3, UmbraStonePlace.height(rock.at, post), up) / rock.wide
				slim[rock.kind] = slim.get(rock.kind, 0.0) + up / rock.wide
				if UmbraGround._off_track(rock.at) < rock.wide:
					return "a rock lies in the wheels' way at %s" % rock.at
		for kind: int in [UmbraGround.BOULDER, UmbraGround.SLAB, UmbraGround.SHARDS]:
			if met.get(kind, 0) < 5:
				return "only %d rocks of kind %d" % [met.get(kind, 0), kind]
		if met.get(UmbraGround.PEBBLE, 0) < 60:
			return "only %d pebbles" % met.get(UmbraGround.PEBBLE, 0)
		for kind: int in tall:
			slim[kind] /= tall[kind]
			crown[kind] /= tall[kind]
		# A slab lies and is broad on top, a splinter stands and ends in a point.
		if slim[UmbraGround.SLAB] * 1.8 > slim[UmbraGround.SHARDS]:
			return "slabs and splinters are as tall as each other"
		if crown[UmbraGround.SHARDS] * 1.3 > crown[UmbraGround.SLAB]:
			return "splinters are as broad on top as slabs"
		for point: Vector3 in verts:
			var at := Vector2(point.x, point.z)
			if absf(at.x) < UmbraStonePlace.FLOOR_HALF.x and absf(at.y) < UmbraStonePlace.FLOOR_HALF.y \
					and point.y - UmbraStonePlace.height(at, post) > UmbraGround.LOW_M + 0.03:
				return "a rock %.2f m high stands on the walked ground at %s" % [point.y - UmbraStonePlace.height(at, post), at]
			if absf(at.x) < 9.0 and absf(at.y) < 7.0 and point.y - _drawn(axis, ground, at) > 0.1:
				return "a rock stands %.3f m out of the ground one sees at %s" % [point.y - _drawn(axis, ground, at), at]
		return "")


## One rock laid by hand, and its stones as they are drawn: the rows of each from its foot or its top on.
func _laid(form: UmbraGround, kind: int, at: Vector2, wide: float, tall: float, copies: int) -> Array[Array]:
	form.rocks.clear()
	for k: int in copies:
		var rock := UmbraGround.Rock.new()
		rock.kind = kind
		rock.at = at
		rock.wide = wide
		rock.tall = tall
		form.rocks.append(rock)
	var out: Array[Array] = []
	var keep := func(rows: Array[PackedVector3Array], _tints: Array[PackedColorArray]) -> void: out.append(rows)
	form.shape(keep, keep)
	return out


## The dice of the three posts are kind. These are places where they could lay a rock with other numbers: on the steepest
## of the rise, each turned many ways.
func test_a_rock_on_a_slope_is_neither_buried_nor_in_the_air() -> String:
	return await _scenes._at_ground(func(scene: WalkAreaScene, _place: UmbraStonePlace, post: int) -> String:
		var form := UmbraGround.new(post, scene.area)
		var spots: Array[Array] = [[UmbraGround.SHARDS, Vector2(-12, -10), 0.7, 0.59], [UmbraGround.SHARDS, Vector2(-11.1, -11.21), 0.7, 0.59],
			[UmbraGround.SLAB, Vector2(-10.2, -10.8), 0.95, 0.4], [UmbraGround.BOULDER, Vector2(-13.72, -4.94), 0.9, 0.6]]
		for spot: Array in spots:
			if not UmbraGround.new(post, scene.area)._off_floor(spot[1]) > 1.0:
				return "%s is no place on the rise" % spot[1]
			var stones: Array[Array] = _laid(form, spot[0], spot[1], spot[2], spot[3], 40)
			if stones.size() != (120 if spot[0] == UmbraGround.SHARDS else 40):
				return "%d stones at %s" % [stones.size(), spot[1]]
			for rows: Array in stones:
				var peak := Vector3.DOWN * 99.0
				var foot: float = INF
				for row: PackedVector3Array in rows:
					for at: Vector3 in row:
						peak = at if at.y > peak.y else peak
						foot = minf(foot, at.y)
				# The last splinter is 0.45 of the first one's height.
				if peak.y - form.drawn(Vector2(peak.x, peak.z)) < 0.1:
					return "a stone at %s looks %.2f m out of the slope" % [spot[1], peak.y - form.drawn(Vector2(peak.x, peak.z))]
				for row: PackedVector3Array in rows:
					for at: Vector3 in row:
						if at.y < foot + 0.001 and at.y - form.drawn(Vector2(at.x, at.z)) > -0.04:
							return "the foot of the stone at %s is only %.3f m in the ground" % [spot[1], form.drawn(Vector2(at.x, at.z)) - at.y]
		# A low slab does not go where the ground climbs over its other side.
		for at: Vector2 in [Vector2(-6.3, 6.0), Vector2(-6.5, 0.7)]:
			if not form._slopes(at, 0.41):
				return "a slab may lie half buried at %s" % at
		return "")


## Whoever asks first makes the ground, and past its last line it goes on as its edge.
func test_the_ground_answers_before_it_is_drawn_and_past_its_edge() -> String:
	return await _scenes._at_ground(func(scene: WalkAreaScene, _place: UmbraStonePlace, post: int) -> String:
		var drawn: float = UmbraGround.new(post, scene.area).drawn(Vector2(2.3, -5.1))
		var form := UmbraGround.new(post, scene.area)
		var verts: PackedVector3Array = form.ground().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var axis: PackedFloat32Array = UmbraGround.lines()
		if absf(drawn - _drawn(axis, verts, Vector2(2.3, -5.1))) > 0.001:
			return "asked first, the ground says %.3f m" % drawn
		var edge: float = axis[axis.size() - 1]
		for at: Vector2 in [Vector2(edge, 3.3), Vector2(3.3, edge), Vector2(-edge, 3.3), Vector2(3.3, -edge)]:
			var past: float = form.drawn(at + at.sign() * Vector2(9.0 if absf(at.x) == edge else 0.0, 9.0 if absf(at.y) == edge else 0.0))
			if absf(past - form.drawn(at)) > 0.001:
				return "9 m past the edge at %s the ground lies at %.2f m, not %.2f" % [at, past, form.drawn(at)]
		return "")


func test_it_is_the_same_every_time() -> String:
	return await _scenes._at_ground(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		var again: Array = UmbraGround.new(post, scene.area).ground().surface_get_arrays(0)
		var shown: Array = _shown(place, "Ground").mesh.surface_get_arrays(0)
		for which: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
			if again[which] != shown[which]:
				return "a second visit shows another ground"
		# The rocks laid once more, from nothing.
		place._form = UmbraGround.new(post, scene.area)
		var had: int = place.get_child_count()
		place._build_rocks()
		if place.get_child_count() != had + 2:
			return "the rocks are not two meshes"
		for which: int in 2:
			var called: String = ["Rocks", "Pebbles"][which]
			var first: Array = _shown(place, called).mesh.surface_get_arrays(0)
			var second: Array = (place.get_child(had + which) as MeshInstance3D).mesh.surface_get_arrays(0)
			if (first[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				return "%s have no points" % called
			for part: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
				if first[part] != second[part]:
					return "a second visit shows other %s" % called
		return "")


func test_the_meshes_are_whole_and_within_the_budget() -> String:
	return await _scenes._at_ground(func(scene: WalkAreaScene, place: UmbraStonePlace, _post: int) -> String:
		for called: String in ["Ground", "Rocks", "Pebbles"]:
			var why: String = _crawls._broken(_shown(place, called).mesh)
			if why != "":
				return "%s: %s" % [called, why]
			# Nothing lies on its back: what looks down is only the underside of a leaning rock.
			var normals: PackedVector3Array = _shown(place, called).mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
			var down: int = 0
			for normal: Vector3 in normals:
				down += 1 if normal.y < -0.1 else 0
			if down > normals.size() / 10:
				return "%s: %d of %d points look down" % [called, down, normals.size()]
		var surfaces: int = 0
		var tris: int = 0
		for shown: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			# The eleven at the flag are the camp's own figures; the budget is for the place.
			if shown.mesh != null and not (place is UmbraFlagPlace and place.people.any(func(one: NpcFigure) -> bool: return one.is_ancestor_of(shown))):
				surfaces += shown.mesh.get_surface_count()
				tris += shown.mesh.get_faces().size() / 3
		if surfaces > SURFACES or tris > TRIS:
			return "%d surfaces and %d triangles" % [surfaces, tris]
		return "")
