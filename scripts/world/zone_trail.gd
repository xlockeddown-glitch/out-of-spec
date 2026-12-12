class_name ZoneTrail
extends RefCounted
## A faint wayfinding trail on the ground: short flat dashes laid along a list of waypoints.
## General and reusable (the rock zones feed it ZoneTrails' routes; open zones can feed it their
## own). Two steps, so tests and peers can compare the plan without drawing anything:
##   plan(routes, seed, avoid)  ->  Array of { "at", "yaw", "length", "width" } (pure, integer-hashed)
##   build(parent, markers)     ->  one MultiMeshInstance3D "ZoneTrail" (visual only, no collision)
## `routes` is an Array of routes, each an Array[Vector3] of waypoints (only x and z are read).
## `seed` is any integer the caller derives from the world seed (ZoneDepth.stream is the usual one);
## the same routes and seed always give the same markers, never Godot's random numbers, so a host and
## a guest build the same trail with nothing sent. Every number here is a [PLACEHOLDER].

## Distance along a route between dashes, and the closest two dashes may be (a shared start of two
## routes gives the same dash twice; the second is dropped).
const STEP_M := 2.4
const MIN_GAP_M := 1.2
## A dash: long, thin and flat, so it reads as a worn line and never as an obstacle.
const DASH_LENGTH_M := 0.9
const DASH_WIDTH_M := 0.2
const THICKNESS_M := 0.02
const HEIGHT_M := 0.02
## The hash nudges each dash sideways and in length by up to these, so the line looks trodden.
const SIDE_JITTER_M := 0.12
const LENGTH_JITTER_M := 0.2
## Dashes keep this far from a point to avoid (a prop's footprint), so the trail never overlaps one.
const CLEAR_M := 2.0
## Low contrast on purpose: it must not outshine the lift beacon (emission 2.6).
const COLOUR := Color(0.78, 0.86, 0.92, 0.30)
const EMISSION_ENERGY := 0.30
## The trail fades out by this distance (a per-pixel material fade; a whole-MultiMesh visibility range would
## cull every dash at once by the distance to the mesh's middle).
const VISIBLE_M := 70.0
## Scatter props are small, so dashes keep less room round them.
const SMALL_CLEAR_M := 0.7
## Across-the-dash sample distance for its tilt on sloping ground.
const SLOPE_SIDE_M := 0.5


## The dashes for `routes`, in order. `avoid` are world points no dash lies within `clear_m` of (the
## jittered dash is what is checked); `small_avoid` are smaller things (scatter) kept SMALL_CLEAR_M off.
static func plan(routes: Array, seed: int, avoid: Array[Vector3] = [], clear_m: float = CLEAR_M, small_avoid: Array[Vector3] = [], gap_m: float = MIN_GAP_M) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var placed: Dictionary = {}
	var earlier: Dictionary = {}  # dashes of routes already done: kept gap_m apart from the later ones
	var avoid_index: Dictionary = _index(avoid, clear_m)
	var small_index: Dictionary = _index(small_avoid, SMALL_CLEAR_M)
	for route: Array in routes:
		var mine: Array[Vector2] = []
		var travelled := 0.0
		var next := STEP_M * 0.5
		for index: int in range(route.size() - 1):
			var from: Vector3 = route[index]
			var to: Vector3 = route[index + 1]
			var span := Vector2(to.x - from.x, to.z - from.z)
			var length: float = span.length()
			if length < 0.001:
				continue
			var heading: Vector2 = span / length
			while next <= travelled + length:
				var dash: Dictionary = _dash(Vector2(from.x, from.z) + heading * (next - travelled), heading, seed)
				var at := Vector2((dash["at"] as Vector3).x, (dash["at"] as Vector3).z)
				if not _near(avoid_index, clear_m, at, clear_m) and not _near(small_index, SMALL_CLEAR_M, at, SMALL_CLEAR_M) 						and not _near(placed, MIN_GAP_M, at, MIN_GAP_M) and not _near(earlier, gap_m, at, gap_m):
					_add(placed, MIN_GAP_M, at)
					mine.append(at)
					out.append(dash)
				next += STEP_M
			travelled += length
		for at: Vector2 in mine:
			_add(earlier, gap_m, at)
	return out


## Points bucketed by `size`, so a nearness test looks at nine buckets, not every point. A `size` of
## zero or less means no clearance is asked: nothing is indexed (and nothing divides by zero).
static func _index(points: Array[Vector3], size: float) -> Dictionary:
	var index: Dictionary = {}
	if size <= 0.0:
		return index
	for point: Vector3 in points:
		_add(index, size, Vector2(point.x, point.z))
	return index


static func _add(index: Dictionary, size: float, at: Vector2) -> void:
	var key := Vector2i(floori(at.x / size), floori(at.y / size))
	if not index.has(key):
		index[key] = [] as Array[Vector2]
	(index[key] as Array[Vector2]).append(at)


## True if any indexed point (bucketed by `size`) is closer than `radius` (at most `size`) to `at`.
static func _near(index: Dictionary, size: float, at: Vector2, radius: float) -> bool:
	if index.is_empty() or size <= 0.0 or radius <= 0.0:
		return false
	var key := Vector2i(floori(at.x / size), floori(at.y / size))
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var bucket: Variant = index.get(key + Vector2i(dx, dy))
			if bucket != null:
				for other: Vector2 in (bucket as Array[Vector2]):
					if at.distance_to(other) < radius:
						return true
	return false


## One dash, jittered from the hash of the seed and its own (rounded) place, so it does not depend on
## how many dashes came before.
static func _dash(at: Vector2, heading: Vector2, seed: int) -> Dictionary:
	var h: int = ZoneDepth.mix(ZoneDepth.mix(seed & 0xFFFFFFFF, roundi(at.x * 8.0)), roundi(at.y * 8.0))
	var side: float = (float(ZoneDepth.mix(h, 1) % 2001) / 1000.0 - 1.0) * SIDE_JITTER_M
	var stretch: float = (float(ZoneDepth.mix(h, 2) % 2001) / 1000.0 - 1.0) * LENGTH_JITTER_M
	var across := Vector2(-heading.y, heading.x)
	var shifted: Vector2 = at + across * side
	return {
		"at": Vector3(shifted.x, HEIGHT_M, shifted.y),
		"yaw": atan2(-heading.y, heading.x),
		"length": DASH_LENGTH_M + stretch,
		"width": DASH_WIDTH_M,
	}


## The dashes' transforms. `ground` is an optional Callable(Vector2) -> float for ground that is not
## level (open zones): each dash sits on it and tilts to its slope, from the ground ahead, behind and
## to either side. The rock zones' floors are level, so they pass none.
static func transforms(markers: Array, ground: Callable = Callable()) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for marker: Dictionary in markers:
		var at: Vector3 = marker["at"]
		var yaw: float = float(marker["yaw"])
		var scale := Vector3(float(marker["length"]), 1.0, float(marker["width"]))
		if not ground.is_valid():
			out.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scale), at))
			continue
		var along := Vector3(cos(yaw), 0.0, -sin(yaw))
		var across := Vector3(sin(yaw), 0.0, cos(yaw))
		var half: float = float(marker["length"]) * 0.5
		var side: float = SLOPE_SIDE_M
		var front: Vector3 = _on_ground(ground, at + along * half)
		var back: Vector3 = _on_ground(ground, at - along * half)
		var left: Vector3 = _on_ground(ground, at + across * side)
		var right: Vector3 = _on_ground(ground, at - across * side)
		var x_axis: Vector3 = (front - back).normalized()
		var normal: Vector3 = (left - right).normalized().cross(x_axis).normalized()
		var basis := Basis(x_axis, normal, x_axis.cross(normal)) * Basis.from_scale(scale)
		var centre: Vector3 = _on_ground(ground, at)
		out.append(Transform3D(basis, Vector3(at.x, centre.y + at.y, at.z)))
	return out


static func _on_ground(ground: Callable, at: Vector3) -> Vector3:
	return Vector3(at.x, float(ground.call(Vector2(at.x, at.z))), at.z)


## Draws `markers` (from plan) as one MultiMesh under `parent`, with no collision.
## The node meta that holds the Array[Transform3D] build() placed.
const PLACED_META := &"placed"


static func build(parent: Node3D, markers: Array, ground: Callable = Callable()) -> MultiMeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3(1.0, THICKNESS_M, 1.0)
	box.material = _material()
	var placed: Array[Transform3D] = transforms(markers, ground)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = box
	multi.instance_count = placed.size()
	for index: int in placed.size():
		multi.set_instance_transform(index, placed[index])
	var node := MultiMeshInstance3D.new()
	node.name = "ZoneTrail"
	node.multimesh = multi
	# What was placed, kept on the node so tests can read the drawn trail back (headless Godot keeps
	# no multimesh instance transforms). Slice 249.
	node.set_meta(PLACED_META, placed)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func _material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = COLOUR
	material.roughness = 1.0
	material.emission_enabled = true
	material.emission = Color(COLOUR.r, COLOUR.g, COLOUR.b)
	material.emission_energy_multiplier = EMISSION_ENERGY
	# Reversed range (max below min): opaque near, gone by VISIBLE_M.
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = VISIBLE_M
	material.distance_fade_max_distance = VISIBLE_M - 20.0
	return material
