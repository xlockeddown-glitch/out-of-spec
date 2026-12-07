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
## Culled beyond this, so a long trail costs little.
const VISIBLE_M := 70.0


## The dashes for `routes`, in order. `avoid` are world points; no dash lies within `clear_m` of one.
static func plan(routes: Array, seed: int, avoid: Array[Vector3] = [], clear_m: float = CLEAR_M) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var placed: Array[Vector2] = []
	for route: Array in routes:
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
				var at := Vector2(from.x, from.z) + heading * (next - travelled)
				if _is_free(at, placed, avoid, clear_m):
					placed.append(at)
					out.append(_dash(at, heading, seed))
				next += STEP_M
			travelled += length
	return out


static func _is_free(at: Vector2, placed: Array[Vector2], avoid: Array[Vector3], clear_m: float) -> bool:
	for point: Vector3 in avoid:
		if at.distance_to(Vector2(point.x, point.z)) < clear_m:
			return false
	for other: Vector2 in placed:
		if at.distance_to(other) < MIN_GAP_M:
			return false
	return true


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


## Draws `markers` (from plan) as one MultiMesh under `parent`, with no collision. `ground` is an
## optional Callable(Vector2) -> float for ground that is not level (open zones); the rock zones' floors are.
static func build(parent: Node3D, markers: Array, ground: Callable = Callable()) -> MultiMeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3(1.0, THICKNESS_M, 1.0)
	box.material = _material()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = box
	multi.instance_count = markers.size()
	var placed: Array[Transform3D] = []
	for index: int in markers.size():
		var marker: Dictionary = markers[index]
		var at: Vector3 = marker["at"]
		if ground.is_valid():
			at.y += float(ground.call(Vector2(at.x, at.z)))
		var basis := Basis(Vector3.UP, float(marker["yaw"])) * Basis.from_scale(Vector3(float(marker["length"]), 1.0, float(marker["width"])))
		multi.set_instance_transform(index, Transform3D(basis, at))
		placed.append(Transform3D(basis, at))
	var node := MultiMeshInstance3D.new()
	node.name = "ZoneTrail"
	node.set_meta(&"dashes", placed)  # for tests: a headless renderer does not hand instance transforms back
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = VISIBLE_M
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
	return material
