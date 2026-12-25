extends RefCounted
## Slice 640: the ground and the rocks round the standing stones, measured on the meshes the live scenes draw.

const SCENES: GDScript = preload("res://tests/test_umbra_stone_scene.gd")
const CRAWLS: GDScript = preload("res://tests/test_crawl_water_look.gd")
## What a stone's place drew before the slice, and how much more it may.
const SURFACES: int = 109 + 5
const TRIS: int = 56076 + 15000
## The drawn ground is never farther than this over the ground one stands on, m.
const NEAR_M: float = 0.04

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
	return await _scenes._at_each(func(_scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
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
	return await _scenes._at_each(func(_scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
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
	return await _scenes._at_each(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		var form := UmbraGround.new(post, scene.area)
		var met: Dictionary[int, int] = {}
		var slim: Dictionary[int, float] = {}
		var crown: Dictionary[int, float] = {}
		var tall: Dictionary[int, int] = {}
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
		return "")


func test_it_is_the_same_every_time() -> String:
	return await _scenes._at_each(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		var again: Array = UmbraGround.new(post, scene.area).ground()[0].surface_get_arrays(0)
		var shown: Array = _shown(place, "Ground").mesh.surface_get_arrays(0)
		for which: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
			if again[which] != shown[which]:
				return "a second visit shows another ground"
		return "")


func test_the_meshes_are_whole_and_within_the_budget() -> String:
	return await _scenes._at_each(func(scene: WalkAreaScene, place: UmbraStonePlace, _post: int) -> String:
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
			if shown.mesh != null:
				surfaces += shown.mesh.get_surface_count()
				tris += shown.mesh.get_faces().size() / 3
		if surfaces > SURFACES or tris > TRIS:
			return "%d surfaces and %d triangles" % [surfaces, tris]
		return "")
