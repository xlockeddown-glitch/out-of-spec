class_name PathNetwork
extends RefCounted
## The surface road network (slice 335): every road is a path between two named nodes, read
## from the "paths" list in data/station_layout.json. A path is {from, to, via}: `from` and `to`
## are node ids (a StationLayout junction, a site, or a biome with a marker), never points; `via`
## holds optional bends (x, z). Where a path starts and ends is worked out here:
##  - a junction: its point;
##  - a pad (a biome's marker, a zone pad, the tunnel pad): the pad's edge facing the path;
##  - a site with a building: the door, the nearest point of the building's footprint grown
##    just past the road strip (the landing slab and the terminal keep their cells off road
##    cells, so their apron stands a cell further out);
##  - any other site: its point.
## Nothing here reads BiomeData.rows() or spots(): the rocks are placed off these lines, and
## rows() checks the table against the rocks, so the biomes are read raw. Nothing is saved.
## docs/design/station_layout.md has the plan.

## A path's end stands this far off a building's footprint: the strip stays just clear of it.
const DOOR_CLEAR_M: float = BiomeData.ROAD_HALF_M + 0.1
## The landing slab and the terminal keep their cells off road cells (LandingDressing.clear),
## so a path stops a cell further out from them.
const APRON_CLEAR_M: float = BiomeData.ROAD_HALF_M + Terrain.CELL_M + 0.1
## A way in counts as on the network when a node on it stands this close (the lava tubes'
## mouth is 3.5 m from the tunnel pad).
const ENTRANCE_REACH_M: float = 4.0
## Keep the full painted widths apart, including the fade at each edge.
const APART_M: float = 2.0 * (BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M)
## Limit the approach to a shared node even when the roads leave it at an acute angle.
## The Badlands and Valles paint edges take just over 10 m to separate at Wash Fork.
const END_SPAN_M: float = 10.25
## Sites whose path ends at a rover pad's edge (the biome markers are pads too).
const PAD_SITES: Array[String] = ["aquifer_pad", "mine_pad", "tunnel_pad", "ice_pad", "valles_pad", "olympus_pad", "polar_pad"]
## The zone each branch road leads to, and the pad it ends at.
const ZONE_SITES: Dictionary[StringName, String] = {
	&"flooded_aquifer": "aquifer_pad",
	&"colony_mine": "mine_pad",
	&"ice_caves": "ice_pad",
	&"valles_marineris": "valles_pad",
	&"olympus_caves": "olympus_pad",
	&"polar_caps": "polar_pad",
}
const FARM: String = "farm"
## A sign and lamp stretch is at least this long: a shorter tail takes in the way before it.
const LIT_MIN_M: float = 16.0

static var _lines: Array[Array] = []
static var _ready: bool = false
static var _routes: Dictionary[String, Array] = {}
static var _branches: Dictionary[StringName, Array] = {}
static var _lit: Dictionary[StringName, Array] = {}
static var _parts_ready: bool = false
static var _aliases: Dictionary = {}
static var _aliases_ready: bool = false


## Forget what was worked out (for tests that change the data).
static func reset() -> void:
	BiomeData.path_mark = true
	_lines = []
	_ready = false
	_routes.clear()
	_branches.clear()
	_lit.clear()
	_parts_ready = false
	_aliases = {}
	_aliases_ready = false
	StationLayout._lists.clear()
	BiomeData.invalidate_road_data()
	BiomeMarkers.reset()
	RoadLamps.reset()
	ExitSignposts.reset()
	HillDressing.reset()  # Also resets EnvScatter and the big scatter table.
	OrePocket.reset()
	SurfaceScatter.reset()
	FarmBoulders.reset()
	BasaltDressing.reset()
	FrostDressing.reset()
	LandingDressing.reset()


static func _sync_with_biomes() -> void:
	if not BiomeData.path_mark:
		reset()


## The path rows, as the file holds them. Read-only.
static func paths() -> Array[Dictionary]:
	_sync_with_biomes()
	return StationLayout._list("paths")


## Site ids that another node stands for, as the file lists them: {site: node}. The house
## shares the cal lab's airlock; the rover's start is inside the farm plot.
static func served_by() -> Dictionary:
	return _served_by().duplicate()


static func _served_by() -> Dictionary:
	_sync_with_biomes()
	if not _aliases_ready:
		var raw: Variant = StationLayout._table().get("served_by", {})
		_aliases = raw.duplicate() if raw is Dictionary else {}
		_aliases_ready = true
	return _aliases


## Every path's line (x, z waypoints), in file order, each path once. Read-only.
static func lines() -> Array[Array]:
	_sync_with_biomes()
	if not _ready:
		_lines = []
		for row: Dictionary in paths():
			var line: Array[Vector2] = line_of(row)
			line.make_read_only()
			_lines.append(line)
		_lines.make_read_only()
		_ready = true
	return _lines


static func _valid_via(raw: Variant) -> bool:
	if not raw is Array:
		return false
	for point: Variant in raw:
		if not point is Array or point.size() != 2 or not StationLayout.point(point).is_finite():
			return false
	return true


## A row's line: its start, its bends, its end.
static func line_of(row: Dictionary) -> Array[Vector2]:
	var from: String = String(row.get("from", ""))
	var to: String = String(row.get("to", ""))
	var via: Array[Vector2] = []
	var raw: Variant = row.get("via", [])
	var out: Array[Vector2] = []
	if not _valid_via(raw):
		push_error("Path %s-%s has malformed bends" % [from, to])
		return out
	for point: Variant in raw:
		via.append(StationLayout.point(point))
	var a: Vector2 = node_at(from)
	var b: Vector2 = node_at(to)
	if a == Vector2.INF or b == Vector2.INF:
		push_error("Path %s-%s has unknown node %s" % [from, to, from if a == Vector2.INF else to])
		return out
	out.append(end_at(from, via.front() if not via.is_empty() else b))
	out.append_array(via)
	out.append(end_at(to, via.back() if not via.is_empty() else a))
	return out


## Where node `id` is (x, z): a junction, a site, or a biome's marker. INF if none.
static func node_at(id: String) -> Vector2:
	var at: Vector2 = StationLayout.node_at(id)
	if at == Vector2.INF:
		at = BiomeData.raw_marker(StringName(id))
	return at


static func is_junction(id: String) -> bool:
	for row: Dictionary in StationLayout.junctions():
		if String(row.get("id", "")) == id:
			return true
	return false


## Whether node `id`'s path ends at a rover pad's edge.
static func is_pad(id: String) -> bool:
	return PAD_SITES.has(id) or BiomeData.raw_marker(StringName(id)) != Vector2.INF


## The building a path to `id` stops outside, grown by the clearance, or an empty Rect2.
static func footprint(id: String) -> Rect2:
	match id:
		FARM:
			return Rect2(-Vector2.ONE * BiomeData.PLOT_HALF_M, Vector2.ONE * BiomeData.PLOT_HALF_M * 2.0).grow(DOOR_CLEAR_M)
		MaybeShed.ID:
			return MaybeShed.footprint().grow(DOOR_CLEAR_M)
		"cal_lab":  # The road still ends where it did, which is in front of the bigger dome's door.
			return FirstDome.FOOT.grow(DOOR_CLEAR_M)
		"colony_ruin":
			return LandmarkDressing.footprint(ColonyRuin.FOOTPRINT_AT, ColonyRuin.FOOTPRINT_HALF).grow(DOOR_CLEAR_M)
		"landing_slab":
			return LandmarkDressing.footprint(LandingDressing.SLAB_AT, Vector2.ONE * LandingDressing.SLAB_HALF_M).grow(APRON_CLEAR_M)
		"shuttle_terminal":
			return LandmarkDressing.footprint(LandingDressing.TERMINAL_AT, LandingDressing.TERMINAL_HALF).grow(APRON_CLEAR_M)
	if is_junction(id) or is_pad(id):
		return Rect2()
	# A scene building that holds the site's point (the dome and its airlock, the bay, the board).
	var at: Vector2 = node_at(id)
	var found := Rect2()
	for box: Vector4 in BiomeData.first_scene():
		var rect := LandmarkDressing.footprint(Vector2(box.x, box.y), Vector2(box.z, box.w))
		if rect.has_point(at):
			found = rect if not found.has_area() else found.merge(rect)
	return found.grow(DOOR_CLEAR_M) if found.has_area() else Rect2()


## Where a path to node `id` ends, coming from `toward`.
static func end_at(id: String, toward: Vector2) -> Vector2:
	var at: Vector2 = node_at(id)
	if is_junction(id):
		return at
	if is_pad(id):
		var run: Vector2 = toward - at
		var most: float = maxf(absf(run.x), absf(run.y))
		return at if most <= 0.0 else at + run * (BiomeData.PAD_HALF_M / most)
	# The strip ends at the turning space. The drawn drive rounds into the deck.
	if id == "bram_bay":
		return at + Vector2.RIGHT * 7.0
	var box: Rect2 = footprint(id)
	if box.has_area():
		return Vector2(clampf(toward.x, box.position.x, box.end.x), clampf(toward.y, box.position.y, box.end.y))
	return at


## Every node id a path names, in file order.
static func nodes() -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in paths():
		for key: String in ["from", "to"]:
			var id: String = String(row.get(key, ""))
			if not out.has(id):
				out.append(id)
	return out


## How many paths meet at node `id`.
static func degree(id: String) -> int:
	var count: int = 0
	for row: Dictionary in paths():
		if String(row.get("from", "")) == id:
			count += 1
		if String(row.get("to", "")) == id:
			count += 1
	return count


## Whether a route may pass through node `id`: a junction, or a site its paths all meet at one
## point (no pad, no door). Farm approaches terminate at separate plot edges,
## so a route through the farm would need a separate connection between them.
static func _passable(id: String) -> bool:
	return is_junction(id) or (not is_pad(id) and not footprint(id).has_area())


## The nodes on the shortest way along the paths from `from` to `to` (both included), or empty.
static func route_nodes(from: String, to: String, through_farm: bool = false) -> Array[String]:
	var aliases: Dictionary = _served_by()
	from = String(aliases.get(from, from))
	to = String(aliases.get(to, to))
	var key: String = "%s>%s%s" % [from, to, ">farm" if through_farm else ""]
	if _routes.has(key):
		return _routes[key]
	var all: Array[Array] = lines()
	var rows: Array[Dictionary] = paths()
	var dist: Dictionary[String, float] = {from: 0.0}
	var back: Dictionary[String, String] = {}
	var done: Dictionary[String, bool] = {}
	var out: Array[String] = []
	while true:
		var best: String = ""
		for id: String in dist:
			if not done.has(id) and (best.is_empty() or dist[id] < dist[best]):
				best = id
		if best.is_empty():
			break
		done[best] = true
		if best == to:
			var at: String = to
			out.append(at)
			while back.has(at):
				at = back[at]
				out.push_front(at)
			break
		if best != from and not (through_farm and best == FARM) and not _passable(best):
			continue
		for i: int in rows.size():
			var a: String = String(rows[i].get("from", ""))
			var b: String = String(rows[i].get("to", ""))
			var next: String = b if a == best else (a if b == best else "")
			if next.is_empty() or done.has(next) or (all[i] as Array).is_empty():
				continue
			var cost: float = dist[best] + ExitSignposts.line_length(all[i])
			if not dist.has(next) or cost < dist[next]:
				dist[next] = cost
				back[next] = best
	if out.is_empty() and not through_farm and from != FARM and to != FARM:
		# Every road starts at the farm, a building and so not a way through; two gates
		# are still joined by it (the line crosses the plot between its two doors).
		out = route_nodes(from, to, true)
		_routes[key] = out
		return out
	out.make_read_only()
	_routes[key] = out
	return out


## The line of the path between two neighbouring nodes, running from `a` to `b`; empty if none.
static func leg(a: String, b: String) -> Array[Vector2]:
	var rows: Array[Dictionary] = paths()
	var best: Array[Vector2] = []
	for i: int in rows.size():
		var from: String = String(rows[i].get("from", ""))
		var to: String = String(rows[i].get("to", ""))
		var line: Array[Vector2] = []
		if from == a and to == b:
			line.assign(lines()[i])
		elif from == b and to == a:
			line.assign(lines()[i])
			line.reverse()
		if not line.is_empty() and (best.is_empty() or ExitSignposts.line_length(line) < ExitSignposts.line_length(best)):
			best = line
	return best


## The road along the nodes, as one line (a shared waypoint where two paths meet is kept once).
static func line_along(stops: Array[String]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in range(stops.size() - 1):
		var part: Array[Vector2] = leg(stops[i], stops[i + 1])
		if not out.is_empty() and not part.is_empty() and out.back().is_equal_approx(part.front()):
			part.remove_at(0)
		out.append_array(part)
	return out


## The road from `from` to `to` along the network (shortest), or empty if there is none.
static func route(from: String, to: String) -> Array[Vector2]:
	return line_along(route_nodes(from, to))


## The biomes with a marker, in file order (read raw, see the class note).
static func spoke_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for row: Variant in BiomeData.raw_rows():
		if row is Dictionary and String((row as Dictionary).get("role", "")) != "hub":
			out.append(StringName(String((row as Dictionary).get("id", ""))))
	return out


## The part of the route from the farm to `to` past the last node that a node in `shared` names.
static func _past(to: String, shared: Dictionary, min_m: float = 0.0) -> Array[Vector2]:
	var stops: Array[String] = route_nodes(FARM, to)
	var first: int = 0
	for i: int in range(stops.size() - 1):
		if shared.has(stops[i]):
			first = i
	# A short tail has no room for a sign and lamps: take in more of the way before it.
	while first > 0 and ExitSignposts.line_length(line_along(stops.slice(first))) < min_m:
		first -= 1
	return line_along(stops.slice(first))


static func _work_out_parts() -> void:
	_sync_with_biomes()
	if _parts_ready:
		return
	_branches.clear()
	_lit.clear()
	var on_spokes: Dictionary = {}
	for id: StringName in spoke_ids():
		_lit[id] = _past(String(id), on_spokes, LIT_MIN_M)
		for stop: String in route_nodes(FARM, String(id)):
			on_spokes[stop] = true
	for row: Variant in BiomeData.raw_rows():
		for entrance: Variant in (row as Dictionary).get("entrances", []):
			var zone := StringName(String((entrance as Dictionary).get("zone", "")))
			if ZONE_SITES.has(zone):
				_branches[zone] = _past(ZONE_SITES[zone], on_spokes)
				_lit[zone] = _past(ZONE_SITES[zone], on_spokes, LIT_MIN_M)
	_parts_ready = true


## The branch road to each zone pad: the route from the farm, from where it leaves the spoke
## biomes' roads (its fork) to the pad. zone id -> line.
static func branches() -> Dictionary[StringName, Array]:
	_work_out_parts()
	return _branches.duplicate(true)


## Query cached branch lines without copying their waypoints.
static func branch_gap(at: Vector2) -> float:
	_work_out_parts()
	return BiomeData._gap_to(at, _branches.values())


## The stretch of road spoke biome `id`'s lamps stand along: its route from the farm, from
## where it leaves an earlier spoke's route, extended for short sign approaches.
static func lit_road(id: StringName) -> Array[Vector2]:
	_work_out_parts()
	var out: Array[Vector2] = []
	out.assign(_lit.get(id, []))
	return out


# --- Checks ------------------------------------------------------------------------

## What is wrong with the network: unknown nodes, a split graph, an unreached site, pad or way
## in, a dead-end junction, a path through a plaza, a strip on something, or two paths too close.
static func problems() -> Array[String]:
	var out: Array[String] = []
	var rows: Array[Dictionary] = paths()
	if rows.is_empty():
		return ["no paths"]
	for i: int in rows.size():
		var from: String = String(rows[i].get("from", ""))
		var to: String = String(rows[i].get("to", ""))
		for id: String in [from, to]:
			if node_at(id) == Vector2.INF:
				out.append("path %d: %s is no junction, site or biome" % [i, id])
		if not _valid_via(rows[i].get("via", [])):
			out.append("path %d (%s-%s): via must be an array of [x, z] pairs" % [i, from, to])
		if from == to:
			out.append("path %d: starts and ends at %s" % [i, from])
	if not out.is_empty():
		return out
	var all: Array[Array] = lines()
	var named: Array[String] = nodes()
	for id: String in named:
		if route_nodes(FARM, id).is_empty():
			out.append("%s is not joined to the farm" % id)
	var served: Dictionary = served_by()
	for id: String in StationLayout.site_ids():
		if not named.has(id) and not named.has(String(served.get(id, ""))):
			out.append("site %s is not on the network" % id)
	for zone: StringName in ZONE_SITES:
		if not named.has(ZONE_SITES[zone]):
			out.append("zone pad %s is not on the network" % ZONE_SITES[zone])
	for id: StringName in spoke_ids():
		if not named.has(String(id)):
			out.append("biome %s is not on the network" % id)
	for row: Dictionary in StationLayout.junctions():
		var id: String = String(row.get("id", ""))
		if degree(id) < 2:
			out.append("junction %s is a dead end (%d paths)" % [id, degree(id)])
	for at: Vector2 in entrances():
		if not named.any(func(id: String) -> bool: return node_at(id).distance_to(at) <= ENTRANCE_REACH_M):
			out.append("the way in at %s is not on the network" % at)
	for i: int in rows.size():
		var label: String = "%s-%s" % [rows[i].get("from", ""), rows[i].get("to", "")]
		out.append_array(_plaza_problems(label, rows[i], all[i]))
		var ends: Array[Vector2] = [node_at(String(rows[i]["from"])), node_at(String(rows[i]["to"]))]
		var pads: Array[Vector2] = []
		for id: String in [String(rows[i]["from"]), String(rows[i]["to"])]:
			if is_pad(id):
				pads.append(node_at(id))
		out.append_array(BiomeData.road_problems(label, all[i], ends, pads))
	out.append_array(apart_problems())
	return out


## Every placed way in: the biomes' entrances, the colony ruin and The Maybe.
static func entrances() -> Array[Vector2]:
	var out: Array[Vector2] = [ColonyRuin.ENTRANCE_AT, MaybeShed.ENTRANCE_AT]
	for row: Variant in BiomeData.raw_rows():
		for entrance: Variant in (row as Dictionary).get("entrances", []):
			var at: Vector2 = StationLayout.point((entrance as Dictionary).get("at"))
			if at != Vector2.INF:
				out.append(at)
	return out


## A path may come into a plaza's paint (radius + 1 m) only to end at the plaza's centre.
static func _plaza_problems(label: String, row: Dictionary, line: Array) -> Array[String]:
	var out: Array[String] = []
	for plaza: Dictionary in StationLayout.plazas():
		var centre: Vector2 = StationLayout.point(plaza.get("at"))
		var reach: float = StationLayout.plaza_radius(plaza) + 1.0
		var ends_here: Array[bool] = [(line.front() as Vector2).is_equal_approx(centre), (line.back() as Vector2).is_equal_approx(centre)]
		for i: int in range(line.size() - 1):
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var steps: int = maxi(1, ceili(a.distance_to(b) / 0.25))
			for k: int in range(steps + 1):
				var at: Vector2 = a.lerp(b, float(k) / steps)
				if at.distance_to(centre) >= reach:
					continue
				# Inside the paint is fine on the first or last run into the centre.
				var into_start: bool = ends_here[0] and i == 0
				var into_end: bool = ends_here[1] and i == line.size() - 2
				if not into_start and not into_end:
					out.append("%s crosses the %s plaza at %s" % [label, plaza.get("id", ""), at])
					return out
	return out


## When checking clearance near a shared node, the gap must open as the first path
## heads away from the node. Parallel strips and paths that swing back fail this check.
static func _diverges_at_shared_end(row: Dictionary, other: Dictionary, along: Vector2,
		lengths: Vector2, run: Vector2, offset: Vector2) -> bool:
	for end: String in ["from", "to"]:
		var id: String = row[end]
		var first: float = along.x if end == "from" else lengths.x - along.x
		if first > END_SPAN_M:
			continue
		for other_end: String in ["from", "to"]:
			if other[other_end] != id:
				continue
			var second: float = along.y if other_end == "from" else lengths.y - along.y
			if second > END_SPAN_M:
				continue
			if first <= 0.001 and second <= 0.001:
				return true
			var away: Vector2 = run if end == "from" else -run
			if not offset.is_zero_approx() and away.normalized().dot(offset) > 0.0001:
				return true
	return false


## Check both lines up to their endpoints. Paint can meet where paths diverge from
## a shared node, including two nearby doors at the farm, but centre lines cannot cross.
static func apart_problems() -> Array[String]:
	var rows: Array[Dictionary] = paths()
	var all: Array[Array] = lines()
	var lengths: Array[float] = []
	for line: Array in all:
		lengths.append(ExitSignposts.line_length(line))
	for i: int in all.size():
		var line: Array = all[i]
		var walked: float = 0.0
		for s: int in range(line.size() - 1):
			var a: Vector2 = line[s]
			var b: Vector2 = line[s + 1]
			var run: float = a.distance_to(b)
			if run <= 0.0:
				continue
			var steps: int = ceili(run / 0.25)
			for j: int in all.size():
				if i == j:
					continue
				var distances := Vector2(lengths[i], lengths[j])
				var probes: Array[Vector2] = []
				for k: int in range(steps + 1):
					probes.append(a.lerp(b, float(k) / steps))
				for t: int in range(all[j].size() - 1):
					var c: Vector2 = all[j][t]
					var d: Vector2 = all[j][t + 1]
					if c == d:
						continue
					var crossing: Variant = Geometry2D.segment_intersects_segment(a, b, c, d)
					if crossing != null:
						probes.append(crossing)
					# A collinear segment can miss the intersection test. Include its
					# projected ends so even an overlap shorter than a probe step is seen.
					probes.append(Geometry2D.get_closest_point_to_segment(c, a, b))
					probes.append(Geometry2D.get_closest_point_to_segment(d, a, b))
				for at: Vector2 in probes:
					var gap_sq: float = INF
					var offset := Vector2.ZERO
					var closest_along: float = 0.0
					var along_other: float = 0.0
					for t: int in range(all[j].size() - 1):
						var c: Vector2 = all[j][t]
						var d: Vector2 = all[j][t + 1]
						if c == d:
							continue
						var closest: Vector2 = Geometry2D.get_closest_point_to_segment(at, c, d)
						var candidate_sq: float = at.distance_squared_to(closest)
						if candidate_sq < gap_sq:
							gap_sq = candidate_sq
							offset = at - closest
							closest_along = along_other + c.distance_to(closest)
						along_other += c.distance_to(d)
					var along := Vector2(walked + a.distance_to(at), closest_along)
					if gap_sq < APART_M * APART_M and not _diverges_at_shared_end(rows[i], rows[j], along, distances, b - a, offset):
						return ["%s-%s runs within %.1f m of %s-%s at %s" % [
							rows[i]["from"], rows[i]["to"], APART_M, rows[j]["from"], rows[j]["to"], at]]
			walked += run
	return []
