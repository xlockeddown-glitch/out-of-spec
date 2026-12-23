class_name RoadLamps
extends Node3D
## Low lamp posts along each spoke biome's road (docs/design/biomes.md section 6,
## step 9), dark while the biome is closed and warm once it is open (BiomeData.is_open
## from the lab level and the audits done). A hint only: nothing is blocked and no
## road changes. The Basalt Ridge's lamps stand along its short road from the farm (slice 302) and,
## separately, along the way to its tunnel mouth. The branch roads to the zone pads (slices 205 and 206) carry their own,
## keyed by zone id, lit once the lab level reaches the zone's band start (the level at
## which its soft-gate warning stops).
## Lamps sit just outside a road's strip, off pads, signs and built things, and ride
## the ground as dug leaves it. Meshes and numbers are stand-ins [PLACEHOLDER]; no
## OmniLight, only an emissive head. Nothing is saved or sent: it reads lab_xp and
## audit_log, which a guest already has.

const CuteProps := preload("res://scripts/world/cute_props.gd")

## Metres along a road to the first lamp, then between lamps [PLACEHOLDER].
const FIRST_M: float = 3.0
const SPACING_M: float = 12.0
## How far beside the road line a lamp stands, so its cell is clear of the strip.
const SIDE_M: float = 4.0
## A branch road's lamps stand further out, and every lamp keeps this far from a branch
## line, clear of its 6 m strip and the rover's side.
const BRANCH_SIDE_M: float = 4.6
## A lamp keeps this far from any built thing or rock in BiomeData.spots().
const SPOT_CLEAR_M: float = 0.5
## A zone pad's corner lamps (Aquifer, Mine, Valles) keep outside the pad's use reach
## (GameState.TUNNEL_PAD_REACH_M), so they stand this far off on each axis.
const WAY_IN_LAMP_M: float = 4.5
## The ring round a zone pad tried when its corners and road leave it under two lamps,
## just outside the pad's use reach (GameState.TUNNEL_PAD_REACH_M) [PLACEHOLDER].
const RING_LAMP_M: float = 6.5
## The first Basalt road lamp starts farther along to clear the tunnel and marker pads.
const BASALT_FIRST_M: float = 6.0
## The Basalt Ridge's extra lamps along the north side of the way to the tunnel mouth.
## The two pad approaches and the road leave room on this side [PLACEHOLDER].
const BASALT_WAY_SPOTS: Array[Vector2] = [Vector2(25.2, -22.6), Vector2(22.5, -22.8), Vector2(26.5, -24.0)]
## No road lamp stands within a plaza's radius plus this (slice 335): the plaza has its own ring.
const PLAZA_CLEAR_M: float = 1.0
## No two lamps of a biome stand closer than this.
const MIN_GAP_M: float = 1.5
const POST_HEIGHT_M: float = 1.1
const HEAD_SIZE_M: float = 0.28

static var _spots: Dictionary = {}

var _lit: Dictionary[StringName, bool] = {}
var _glowing: bool = false
var _poll_s: float = 0.0
const POLL_S: float = 0.5 # [PLACEHOLDER]
var _heads: Dictionary[StringName, Array] = {}
var _posts: Array[Node3D] = []
static var _unlit_material: StandardMaterial3D
static var _lit_material: StandardMaterial3D


## What carries lamps: the spoke biomes, then the zones with a branch road.
static func lamp_ids() -> Array[StringName]:
	var out: Array[StringName] = BiomeMarkers.spoke_ids().duplicate()
	out.append_array(BiomeData.branches().keys())
	return out


## Where a biome's lamps stand (x, z): along its road every SPACING_M, alternating
## sides (the Basalt Ridge adds three along its way to the tunnel mouth). Spots that would sit on a road
## cell, a pad or sign cell, or a built thing are dropped. Worked out once.
static func spots(id: StringName) -> Array[Vector2]:
	if _spots.is_empty():
		_work_out_spots()
	var empty: Array[Vector2] = []
	return _spots.get(id, empty)


## Place in layout order so shared stretches have the same spacing whichever
## biome is queried first. Pad and tunnel-mouth lamps have their own spacing.
static func _work_out_spots() -> void:
	var used: Dictionary = {}
	var branches: Dictionary = BiomeData.branches()
	for id: StringName in lamp_ids():
		var found: Array[Vector2] = []
		var line: Array[Vector2] = PathNetwork.lit_road(id)
		if branches.has(id):
			found = _along(line, BRANCH_SIDE_M, FIRST_M, used)
			# Short branches also light the usable corners of their pads.
			if found.size() < 2:
				for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
					# Keep Valles's north-west corner available for its fork sign.
					if id == &"valles_marineris" and corner == Vector2(-1, -1):
						continue
					var spot: Vector2 = BiomeData.zone_pad(id) + corner * WAY_IN_LAMP_M
					if _clear(spot) and _apart(spot, found):
						found.append(spot)
			# A branch whose whole approach another biome lights (the Mine's, slice 335) still
			# needs its own pair: try a ring round the pad, off every road's paint.
			if found.size() < 2:
				for step: int in 24:
					var angle: float = deg_to_rad(step * 15.0)
					var spot: Vector2 = BiomeData.zone_pad(id) + Vector2(cos(angle), sin(angle)) * RING_LAMP_M
					if _clear(spot) and BiomeData.road_gap(spot) >= BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M \
							and found.all(func(other: Vector2) -> bool: return spot.distance_to(other) >= SPACING_M * 0.5):
						found.append(spot)
						if found.size() >= 2:
							break
		elif line.size() >= 2:
			found = _along(line, SIDE_M, BASALT_FIRST_M if id == &"basalt_ridge" else FIRST_M, used)
		if id == &"basalt_ridge":
			for spot: Vector2 in BASALT_WAY_SPOTS:
				if _clear(spot) and _apart(spot, found):
					found.append(spot)
		_spots[id] = found


## Forget the worked-out spots (for tests that reload the table).
static func reset() -> void:
	_spots.clear()


static func _along(line: Array, side_m: float, first_m: float, used: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var walked: float = 0.0
	var next: float = first_m
	var side: float = 1.0
	for i: int in range(line.size() - 1):
		var run: Vector2 = line[i + 1] - line[i]
		var length: float = run.length()
		if length <= 0.0:
			continue
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var segment: Array = [a, b] if a < b else [b, a]
		var earlier: Array = used.get(segment, [])
		var placed_here: Array[Vector2] = []
		var across: Vector2 = Vector2(-run.y, run.x) / length
		while next <= walked + length:
			var on_line: Vector2 = line[i] + run * ((next - walked) / length)
			var placed: bool = false
			for trial: float in [side, -side]:
				var spot: Vector2 = on_line + across * side_m * trial
				if _clear(spot) and not earlier.any(func(other: Vector2) -> bool:
						return spot.distance_to(other) < SPACING_M):
					out.append(spot)
					placed_here.append(spot)
					placed = true
					break
			if placed:
				side = -side
			next += SPACING_M
		if not placed_here.is_empty():
			used[segment] = earlier + placed_here
		walked += length
	return out


## Every pad a rover is used from: the tunnel pad, the zone pads and the biome markers.
static func _pads() -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(GameState.TUNNEL_PAD.x, GameState.TUNNEL_PAD.z)]
	for zone: StringName in PathNetwork.ZONE_SITES:
		out.append(BiomeData.zone_pad(zone))
	for id: StringName in BiomeMarkers.spoke_ids():
		out.append(BiomeData.marker(id))
	return out


## Whether `at` keeps MIN_GAP_M from every lamp already in `found`.
static func _apart(at: Vector2, found: Array[Vector2]) -> bool:
	for other: Vector2 in found:
		if at.distance_to(other) < MIN_GAP_M:
			return false
	return true


## Whether a lamp may stand at `at`: on land, off every road cell, pad and sign cell,
## and clear of the built things and rocks.
static func _clear(at: Vector2) -> bool:
	if absf(at.x) > Terrain.HALF_M - 1.0 or absf(at.y) > Terrain.HALF_M - 1.0:
		return false
	if absf(at.x) < BiomeData.PLOT_HALF_M and absf(at.y) < BiomeData.PLOT_HALF_M:
		return false
	if WestRiver.shore_m(at) < WestRiver.PROPS_M or WestRiver.on_bridge(at, 0.8) or PuckerLake.reserved(at, PuckerLake.CLEAR_M):
		return false
	var cell := Vector2i(floori(at.x / Terrain.CELL_M), floori(at.y / Terrain.CELL_M))
	if BiomeData.on_road(at) or BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
		return false
	if BiomeData.branch_gap(at) < BRANCH_SIDE_M - 0.01:
		return false
	# A plaza has its own ring of lamps (StationPlazas): no road lamp on its paint or the metre round it.
	if StationPlazas.near(at, PLAZA_CLEAR_M):
		return false
	# No lamp stands where a rover pad is used from (a route to another biome may pass one).
	for pad: Vector2 in _pads():
		if at.distance_to(pad) <= GameState.TUNNEL_PAD_REACH_M:
			return false
	# Lamp and sign positions are fixed, including when the world seed is loaded later.
	for box: Vector4 in BiomeData.spots(0):
		if absf(at.x - box.x) < box.z + SPOT_CLEAR_M and absf(at.y - box.y) < box.w + SPOT_CLEAR_M:
			return false
	return true


func _ready() -> void:
	name = "RoadLamps"
	build(GameState.dug)
	GameState.lab_xp_changed.connect(refresh)
	GameState.audit_completed.connect(_on_audit_completed)
	GameState.farm_loaded.connect(refresh)
	GameState.terrain_changed.connect(_on_terrain_changed)


## An open road's lamps glow only when a surface rover's headlights would be on (night or storm).
func _process(delta: float) -> void:
	_poll_s -= delta
	if _poll_s > 0.0:
		return
	_poll_s = POLL_S
	var now: bool = glow_now()
	if now != _glowing:
		refresh()


static func glow_now() -> bool:
	return RoverLights.surface_wants_lights(GameClock.get_hour(), StormLook.storm_today(),
			DataManager.get_number(RoverLights.CONFIG_TABLE, "dawn_hour", 4.5),
			DataManager.get_number(RoverLights.CONFIG_TABLE, "dusk_hour", 19.5))


## Shared by the roads and the always-open plazas.
static func head_material(glowing: bool) -> StandardMaterial3D:
	if CuteLook.enabled():
		return TunnelLook.glow_mat(CuteProps.GOLD, 2.5) if glowing else TunnelLook.flat_mat(CuteProps.CREAM)
	if _unlit_material == null:
		_unlit_material = StandardMaterial3D.new()
		_unlit_material.albedo_color = Color(0.16, 0.16, 0.18)
		_lit_material = StandardMaterial3D.new()
		_lit_material.albedo_color = Color(1.0, 0.82, 0.5)
		_lit_material.emission_enabled = true
		_lit_material.emission = Color(1.0, 0.7, 0.3)
		_lit_material.emission_energy_multiplier = 2.5
	return _lit_material if glowing else _unlit_material


func _on_audit_completed(_report: Dictionary) -> void:
	refresh()


func _on_terrain_changed() -> void:
	settle(GameState.dug)


## Puts the posts in on the ground as `dug` leaves it, lit or dark as the game says.
func build(dug: Dictionary[Vector2i, int]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_posts.clear()
	_heads.clear()
	_lit.clear()
	var pole_material := StandardMaterial3D.new()
	pole_material.albedo_color = Color(0.3, 0.3, 0.33)
	for id: StringName in lamp_ids():
		var heads: Array = []
		var index: int = 0
		for at: Vector2 in (DrawnPosts.lamps(id) if CuteLook.enabled() else spots(id)):
			var post := Node3D.new()
			post.name = "Lamp_%s_%d" % [id, index]
			post.position = Vector3(at.x, Terrain.height(at, dug), at.y)
			var pole := MeshInstance3D.new()
			var pole_mesh := CylinderMesh.new()
			pole_mesh.top_radius = 0.04
			pole_mesh.bottom_radius = 0.05
			pole_mesh.height = POST_HEIGHT_M
			pole_mesh.material = pole_material
			pole.mesh = pole_mesh
			pole.position = Vector3(0.0, POST_HEIGHT_M * 0.5, 0.0)
			post.add_child(pole)
			var head := MeshInstance3D.new()
			head.name = "Head"
			var head_mesh := BoxMesh.new()
			head_mesh.size = Vector3(HEAD_SIZE_M, HEAD_SIZE_M, HEAD_SIZE_M)
			head.mesh = head_mesh
			head.position = Vector3(0.0, POST_HEIGHT_M + HEAD_SIZE_M * 0.5, 0.0)
			post.add_child(head)
			if CuteLook.enabled():
				CuteProps.lantern(pole, head, POST_HEIGHT_M, HEAD_SIZE_M)
			add_child(post)
			_posts.append(post)
			heads.append(head)
			index += 1
		_heads[id] = heads
	refresh()


## Whether the biome, or the branch road's zone, is open at this progress.
static func is_open(id: StringName, level: int, audits: int) -> bool:
	if BiomeData.branches().has(id):
		return level >= ZoneData.band_of(ZoneData.zone(id)).x
	return BiomeData.is_open(id, level, audits)


## Lights the lamps of every open biome and zone and darkens the rest.
func refresh() -> void:
	var level: int = GameState.lab_level()
	var audits: int = GameState.audit_log.size()
	_glowing = glow_now()
	for id: StringName in lamp_ids():
		var open: bool = is_open(id, level, audits)
		_lit[id] = open
		for head: MeshInstance3D in _heads.get(id, []) as Array:
			head.material_override = head_material(open and _glowing)


## Whether a biome's lamps are switched on (its road is open); they only glow at night or in a storm.
func is_lit(id: StringName) -> bool:
	return _lit.get(id, false)


## How many lamps a biome has.
func lamp_count(id: StringName) -> int:
	return (_heads.get(id, []) as Array).size()


## Re-seats every post on the ground as `dug` leaves it.
func settle(dug: Dictionary[Vector2i, int]) -> void:
	for post: Node3D in _posts:
		post.position.y = Terrain.height(Vector2(post.position.x, post.position.z), dug)
