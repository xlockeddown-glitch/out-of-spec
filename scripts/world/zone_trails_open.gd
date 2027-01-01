class_name ZoneTrailsOpen
extends RefCounted
## Slice 211 (Outer Moons added in slice 249): the faint trail on the open hub decks (Phobos, Deimos,
## the Belt, the Outer Moons), from where the walker arrives to each site and the way down. The decks
## are built from constants, so what stands on them is read from the built scene: anything standing is
## walked round, anything flat is ground the dashes lie on. Around each site a fixed block stands in for
## its meshes: nothing inside it is read, standing or flat, since those may change with synced state (an
## opened crate, a pitched camp), so a host and a guest plan the same trail. The only seeded parts are
## ZoneScatter (kept off) and the dashes' jitter. The drawing is ZoneTrail's. Numbers [PLACEHOLDER].

## Open hub decks that get a trail (Phobos, Deimos, the Belt; Outer Moons added in slice 249).
const MOONS: Array[String] = [Shuttle.PHOBOS, Shuttle.DEIMOS, BeltHub.BELT, Shuttle.OUTER_MOONS]
## Routing cell, and the half width routed over (inside PhobosWalker.EDGE_M and the Belt's rim).
const STEP_M := 0.5
const HALF_M := 34.0
const BELT_HALF_M := 23.5
## Room kept between the route and anything standing (the walker and half a dash).
const BODY_M := 0.7
## A mesh whose top is no higher than this is ground; one that starts above HEAD_M is overhead.
const FLAT_TOP_M := 0.13
const HEAD_M := 1.8
## Wider and taller than this together is a body in the sky.
const SKY_WIDE_M := 40.0
const SKY_TALL_M := 20.0
## The square that stands in for a site. A mesh wholly within it (BODY_M round it) is not read;
## one reaching past it is fixed furniture (the shop counter) and is read.
const SITE_BLOCK_M := 2.0
## A model that is flat ground with a few things standing on it (the cute look's landing pad) says so
## here, and is read from this instead of from its meshes, whose boxes would block all of it:
## { "radius", "top", "stands": Array[Vector3] (x, z, radius) }, in the model's own frame.
const GROUND_META := &"trail_ground"
## On a thing that is somewhere else every day: it is not read, so the trail is the same whatever day the hub was built.
const DAILY_META := &"trail_daily"
## On the drawn trail: its routes (routes()), for whoever keeps off it.
const ROUTES_META := &"routes"
const CAMP_SIZE := Vector2(4.0, 3.0)
## How far past the Outer Moons shelter's open front its trail target sits [PLACEHOLDER].
const SHELTER_FRONT_M := 0.5
## How far from a site its route may end.
const NEAR_SITE_M := 4.0
## Round the way in, only a thing itself blocks the route (with half a routing step round it, so no
## step crosses even a thin one), not the BODY_M kept round it elsewhere.
const START_CLEAR_M := 2.0
## A drift is lifted off when it lies this close to a dash [PLACEHOLDER].
const DRIFT_PATH_GAP_M := 0.3
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1)]


## Two routes that run side by side (they share a trunk but were pulled straight by different
## goals) keep one line of dashes: nearer than this, a later dash is dropped. A route's own dashes
## are only held MIN_GAP_M apart, so a bent route keeps its dashes [PLACEHOLDER].
const SHARED_GAP_M: float = 2.2


static func _is_belt_deck(moon: String) -> bool:
	return moon == BeltHub.BELT or moon == Shuttle.OUTER_MOONS


static func entrance(moon: String) -> Vector3:
	return BeltHub.DOCK_ARRIVE_AT if _is_belt_deck(moon) else PhobosHub.ARRIVE_AT


## Where the trail goes: name -> position. The way down is where a walker steps out beside it.
static func sites(moon: String) -> Dictionary:
	var out: Dictionary = {}
	match moon:
		Shuttle.PHOBOS:
			out.merge(PhobosHub.SPOTS)
		Shuttle.DEIMOS:
			out.merge(DeimosHub.DEIMOS_SPOTS)
			out["Hatch"] = DeimosHub.DEEP_HATCH_AT
			out["Camp"] = Camp.position(moon)
		BeltHub.BELT:
			out.merge(BeltHub.BELT_SPOTS)
			out["Rack"] = BeltHub.RACK_AT
			out.erase("Dock")  # the way in
			out["Camp"] = Camp.position(moon)
		Shuttle.OUTER_MOONS:
			out.merge(BeltHub.BELT_SPOTS)
			out.erase("Dock")  # the way in
			out["Camp"] = Camp.position(moon)
			out["Rack"] = MoonHub.SHELF_AT
			out["Shelter"] = MoonHub.SHELTER_AT + Vector3(0.0, 0.0, MoonHub.SHELTER_HALF.y + SHELTER_FRONT_M)
	return out


## What the built hub `root` stands on its deck: { "blocks": Array[Rect2], "circles": Array[Vector3]
## (x, z, radius), "flats": Array[Dictionary] { "rect", "radius" (0 for a box), "top" }, "places":
## Array[Rect2] (each site's block and the BODY_M ring round it, whose props are not read) }.
static func survey(root: Node3D, moon: String, world_seed: int = GameState.world_seed) -> Dictionary:
	var blocks: Array[Rect2] = []
	var circles: Array[Vector3] = []
	var flats: Array[Dictionary] = []
	var places: Array[Rect2] = []
	for site: String in sites(moon):
		var at: Vector3 = sites(moon)[site]
		var size: Vector2 = CAMP_SIZE if site == "Camp" else Vector2(SITE_BLOCK_M, SITE_BLOCK_M)
		var stand := Rect2(Vector2(at.x, at.z) - size * 0.5, size)
		blocks.append(stand)
		places.append(stand.grow(BODY_M))
	circles.append_array(craters(moon, world_seed))
	var stack: Array = []
	for child: Node in root.get_children():
		stack.append([child, Transform3D.IDENTITY])
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		var node: Node = entry[0]
		# (A CanvasLayer or Viewport holds the HUD's previews, and a camera the look's screen effect: not on the deck.)
		if node.name == &"ZoneScatter" or node.name == &"ZoneTrail" or node is CampProps or node is PhobosWalker or node is CanvasLayer or node is Viewport or node is Camera3D or node.has_meta(DAILY_META):
			continue
		var to_root: Transform3D = entry[1]
		if node is Node3D:
			to_root = to_root * (node as Node3D).transform
		if node.has_meta(GROUND_META):
			var ground: Dictionary = node.get_meta(GROUND_META)
			var radius: float = ground["radius"]
			var middle: Vector3 = to_root.origin
			flats.append({ "rect": Rect2(middle.x - radius, middle.z - radius, radius * 2.0, radius * 2.0), "radius": radius, "top": middle.y + float(ground["top"]) })
			for stand: Vector3 in ground["stands"]:
				circles.append(Vector3(middle.x + stand.x, middle.z + stand.y, stand.z))
			continue
		for child: Node in node.get_children():
			stack.append([child, to_root])
		var mesh_node := node as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			continue
		var box: AABB = to_root * mesh_node.mesh.get_aabb()
		# The deck itself, what is overhead, and the sky's huge bodies (Mars and its glow).
		if box.position.y > HEAD_M or box.end.y <= 0.001 or maxf(box.size.x, box.size.z) > SKY_WIDE_M and box.size.y > SKY_TALL_M:
			continue
		var rect := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		if places.any(func(place: Rect2) -> bool: return place.encloses(rect)):
			continue
		if box.end.y <= FLAT_TOP_M:
			flats.append({ "rect": rect, "radius": _round_radius(mesh_node.mesh, to_root), "top": box.end.y })
		else:
			blocks.append(rect)
	return { "blocks": blocks, "circles": circles, "flats": flats, "places": places }


## The world radius of an upright, evenly scaled disc; 0 (a box footprint) for anything else.
static func _round_radius(mesh: Mesh, to_root: Transform3D) -> float:
	var disc := mesh as CylinderMesh
	if disc == null or to_root.basis.y.normalized().dot(Vector3.UP) < 0.99:
		return 0.0
	var wide: float = to_root.basis.x.length()
	if not is_equal_approx(wide, to_root.basis.z.length()):
		return 0.0
	return maxf(disc.top_radius, disc.bottom_radius) * wide


## The crater pits the moon hubs draw: (x, z, radius). Walked round, rim and all.
static func craters(moon: String, world_seed: int = GameState.world_seed) -> Array[Vector3]:
	if moon == Shuttle.PHOBOS or moon == Shuttle.DEIMOS:
		return MoonPlans.craters(moon, world_seed)
	return []


## The ground's height at `at`: the highest flat thing there, else the deck (0).
static func height_at(flats: Array, at: Vector2) -> float:
	var top := 0.0
	for flat: Dictionary in flats:
		var rect: Rect2 = flat["rect"]
		var radius: float = flat["radius"]
		if rect.has_point(at) and (radius <= 0.0 or at.distance_to(rect.get_center()) <= radius):
			top = maxf(top, flat["top"])
	return top


static func half_of(moon: String) -> float:
	return BELT_HALF_M if _is_belt_deck(moon) else HALF_M


static func _cell(at: Vector2) -> Vector2i:
	return Vector2i(roundi(at.x / STEP_M), roundi(at.y / STEP_M))


## The routing cells something stands on, BODY_M round it: { cell: true }.
static func blocked_cells(found: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for block: Rect2 in found["blocks"]:
		var grown: Rect2 = block.grow(BODY_M)
		for y: int in range(ceili(grown.position.y / STEP_M), floori(grown.end.y / STEP_M) + 1):
			for x: int in range(ceili(grown.position.x / STEP_M), floori(grown.end.x / STEP_M) + 1):
				out[Vector2i(x, y)] = true
	for circle: Vector3 in found["circles"]:
		var radius: float = circle.z + BODY_M
		var middle := Vector2(circle.x, circle.y)
		for y: int in range(ceili((middle.y - radius) / STEP_M), floori((middle.y + radius) / STEP_M) + 1):
			for x: int in range(ceili((middle.x - radius) / STEP_M), floori((middle.x + radius) / STEP_M) + 1):
				if (Vector2(x, y) * STEP_M).distance_to(middle) <= radius:
					out[Vector2i(x, y)] = true
	return out


## Frees every cell within START_CLEAR_M of `start` that is only in the room kept round something,
## not on the thing itself or half a step from it, so a thing standing near the way in cannot shut the walker in.
static func _clear_start(blocked: Dictionary, found: Dictionary, start: Vector2i) -> void:
	var reach: int = ceili(START_CLEAR_M / STEP_M)
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			var cell: Vector2i = start + Vector2i(x, y)
			var at: Vector2 = Vector2(cell) * STEP_M
			if Vector2(x, y).length() * STEP_M > START_CLEAR_M:
				continue
			if (found["blocks"] as Array).any(func(block: Rect2) -> bool: return block.grow(STEP_M * 0.5 + 0.01).has_point(at)):
				continue
			if (found["circles"] as Array).any(func(circle: Vector3) -> bool: return at.distance_to(Vector2(circle.x, circle.y)) <= circle.z + STEP_M * 0.5):
				continue
			blocked.erase(cell)
	blocked.erase(start)


static func _free(blocked: Dictionary, cell: Vector2i, limit: int) -> bool:
	return absi(cell.x) <= limit and absi(cell.y) <= limit and not blocked.has(cell)


## Breadth-first over free cells, eight ways, never cutting a corner: { cell: came from }.
static func _tree(blocked: Dictionary, from: Vector2i, limit: int) -> Dictionary:
	var parents: Dictionary = { from: from }
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for side: Vector2i in SIDES:
			var next: Vector2i = cell + side
			if parents.has(next) or not _free(blocked, next, limit):
				continue
			if side.x != 0 and side.y != 0 and (blocked.has(cell + Vector2i(side.x, 0)) or blocked.has(cell + Vector2i(0, side.y))):
				continue
			parents[next] = cell
			queue.append(next)
	return parents


## True if every cell the straight line passes through is free. Through a corner, both cells beside
## it must be free too (as _tree never cuts one).
static func _clear_line(blocked: Dictionary, from: Vector2i, to: Vector2i) -> bool:
	var span: Vector2i = (to - from).abs()
	var step: Vector2i = (to - from).sign()
	var cell: Vector2i = from
	var done := Vector2i.ZERO
	while not blocked.has(cell):
		if done == span:
			return true
		var side: int = (1 + 2 * done.x) * span.y - (1 + 2 * done.y) * span.x
		if side == 0 and (blocked.has(cell + Vector2i(step.x, 0)) or blocked.has(cell + Vector2i(0, step.y))):
			return false
		if side <= 0:
			cell.x += step.x
			done.x += 1
		if side >= 0:
			cell.y += step.y
			done.y += 1
	return false


## The corners of a cell path: each straight run goes as far as it can be seen.
static func _pulled(blocked: Dictionary, cells: Array[Vector2i]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var index := 0
	while true:
		out.append(Vector3(cells[index].x * STEP_M, 0.0, cells[index].y * STEP_M))
		if index == cells.size() - 1:
			break
		var next: int = index + 1
		while next + 1 < cells.size() and _clear_line(blocked, cells[index], cells[next + 1]):
			next += 1
		index = next
	return out


## One route per site that can be reached, in sites() order: { name: Array[Vector3] }.
static func routes(found: Dictionary, moon: String) -> Dictionary:
	var blocked: Dictionary = blocked_cells(found)
	var way_in: Vector3 = entrance(moon)
	var start: Vector2i = _cell(Vector2(way_in.x, way_in.z))
	_clear_start(blocked, found, start)
	var parents: Dictionary = _tree(blocked, start, floori(half_of(moon) / STEP_M))
	var out: Dictionary = {}
	for site: String in sites(moon):
		var at: Vector3 = sites(moon)[site]
		var goal := Vector2(at.x, at.z)
		var best := Vector2i.ZERO
		var best_cost := INF
		var reach: int = ceili(NEAR_SITE_M / STEP_M)
		for y: int in range(-reach, reach + 1):
			for x: int in range(-reach, reach + 1):
				var cell: Vector2i = _cell(goal) + Vector2i(x, y)
				var cost: float = (Vector2(cell) * STEP_M).distance_to(goal)
				if cost < best_cost and cost <= NEAR_SITE_M and parents.has(cell):
					best = cell
					best_cost = cost
		if best_cost < INF:
			out[site] = _pulled(blocked, ZoneTrails.cells_to(parents, best))
		else:
			push_warning("ZoneTrailsOpen: no way to %s on %s." % [site, moon])
	return out


## The dashes for the built hub: what peers compare and the scene draws. `lines` gets the routes they lie on.
static func markers(found: Dictionary, moon: String, world_seed: int, lines: Dictionary = {}) -> Array[Dictionary]:
	lines.assign(routes(found, moon))
	var scatter: Array[Vector3] = []
	for prop: Dictionary in ZoneScatter.zone_props(moon, 0, world_seed, 0):
		scatter.append(ZoneScatter.world_position(prop, ZoneScatter.MOON_GRID_SIZE))
	var none: Array[Vector3] = []
	var dashes: Array[Dictionary] = ZoneTrail.plan(lines.values(),
			ZoneDepth.stream(world_seed, moon, 0, 0), none, ZoneTrail.CLEAR_M, scatter, SHARED_GAP_M)
	var places: Array = found.get("places", [])
	return dashes.filter(func(dash: Dictionary) -> bool:
		var box: Rect2 = dash_rect(dash)
		return not places.any(func(place: Rect2) -> bool: return place.intersects(box)))


## The ground a dash covers (the box round it, turned as it lies).
static func dash_rect(dash: Dictionary) -> Rect2:
	var at: Vector3 = dash["at"]
	var yaw: float = dash["yaw"]
	var length: float = dash["length"]
	var width: float = dash["width"]
	var size := Vector2(absf(cos(yaw)) * length + absf(sin(yaw)) * width, absf(sin(yaw)) * length + absf(cos(yaw)) * width)
	return Rect2(Vector2(at.x, at.z) - size * 0.5, size)


## Draws the trail under the hub `root`, after its props are built; null for any other moon.
static func add(root: Node3D, moon: String, world_seed: int) -> MultiMeshInstance3D:
	if not moon in MOONS:
		return null
	var found: Dictionary = survey(root, moon, world_seed)
	var lines: Dictionary = {}
	var dashes: Array[Dictionary] = markers(found, moon, world_seed, lines)
	# The dashes ignore flat ground, so a regolith drift lying across them is lifted off before the
	# deck is read again (slice 309: the playtest saw tan plates under the path).
	if clear_drifts(root, dashes) > 0:
		found = survey(root, moon, world_seed)
	var flats: Array = found["flats"]
	var drawn := ZoneTrail.build(root, dashes,
			func(at: Vector2) -> float: return height_at(flats, at))
	drawn.set_meta(ROUTES_META, lines)
	return drawn


## How far `at` (x, z) is from the trail drawn under the hub `root`; INF without one.
static func away_from_trail(root: Node3D, at: Vector2) -> float:
	var away := INF
	var drawn := root.get_node_or_null("ZoneTrail")
	for route: Array in (drawn.get_meta(ROUTES_META, {}) as Dictionary).values() if drawn != null else []:
		for i: int in range(1, route.size()):
			var from := Vector2(route[i - 1].x, route[i - 1].z)
			away = minf(away, at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, Vector2(route[i].x, route[i].z))))
	return away


## Takes every regolith drift (the "Drift" nodes of MoonLook.add_regolith_scatter) that a dash crosses,
## or lies within DRIFT_PATH_GAP_M of, off `root`'s deck. Returns how many went. Display only.
static func clear_drifts(root: Node3D, dashes: Array[Dictionary]) -> int:
	var scatter: Node = root.get_node_or_null("RegolithScatter")
	if scatter == null:
		return 0
	var gone: int = 0
	for drift: Node in scatter.get_children():
		if not String(drift.name).begins_with("Drift"):
			continue
		var rect: Rect2 = drift_rect(drift as Node3D).grow(DRIFT_PATH_GAP_M)
		if dashes.any(func(dash: Dictionary) -> bool: return dash_rect(dash).intersects(rect)):
			scatter.remove_child(drift)
			drift.free()
			gone += 1
	return gone


## The ground a drift covers: the box round its pieces, as the survey reads them.
static func drift_rect(drift: Node3D) -> Rect2:
	var out := Rect2()
	var first: bool = true
	for piece: Node in drift.get_children():
		var mesh_node := piece as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			continue
		var box: AABB = mesh_node.transform * mesh_node.mesh.get_aabb()
		var rect := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		out = rect if first else out.merge(rect)
		first = false
	return out
