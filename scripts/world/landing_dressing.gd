class_name LandingDressing
extends Node3D
## The shuttle pad and its terminal at the Landing Field (docs/design/biomes.md
## section 6, step 12): a flat concrete slab with edge lights, a small gantry over
## the way in and a terminal post with a screen beside it. Scene dressing built the
## same on every machine from the constants below: nothing saved, nothing sent.
## The edge lights are emissive heads (no OmniLight), dark until the Landing
## Field is open (BiomeData.is_open, as RoadLamps) and warm after. There is no
## collision: a rover drives over the slab as over the biome pads, and the gantry
## and terminal are small and stand on ground that follows the digging. The
## terminal is clickable (a Clickable, layer 8, which blocks nothing); the panel
## is ShuttleUI. Every number is a stand-in [PLACEHOLDER].

const CuteProps = preload("res://scripts/world/cute_props.gd")

const BIOME: StringName = &"landing_field"
## The slab's middle and its half-width (an 8 by 8 m slab), south of the biome's
## rover pad and its sign.
const SLAB_AT := Vector2(0.0, 106.0)
const SLAB_HALF_M: float = 4.0
const SLAB_THICKNESS_M: float = 0.6
const SLAB_LIFT_M: float = 0.03
## The terminal: its middle, and the box it fills (x, z half-widths).
const TERMINAL_AT: Vector2 = Shuttle.TERMINAL_AT
const TERMINAL_HALF := Vector2(0.45, 0.35)
const TERMINAL_HEIGHT_M: float = 1.5
## The edge lights: one at each corner and one in the middle of each edge, a
## little in from the edge.
const LIGHT_INSET_M: float = 0.35
const LIGHT_SIZE_M: float = 0.3
## The gantry: two posts and a beam on the slab's north side, just off the slab: a gate over
## the way in, behind the shuttle as the camera sees it.
const GANTRY_Z_M: float = 101.0
const GANTRY_X_M: float = 3.0
const GANTRY_POST_M: float = 0.4
const GANTRY_HEIGHT_M: float = 5.0
const GANTRY_BEAM_M: float = 0.35
## In the cute look the hubs' round pad lies on the slab, this much of its size: it reaches the
## slab's edges, and leaves the corners.
const DECK_SCALE: float = SLAB_HALF_M / MoonLook.CUTE_PAD_RADIUS_M
## A built thing keeps this far (plus its own half-width) from a built thing, a
## rock or a fissure, and from a lamp.
const SPOT_CLEAR_M: float = 1.0
const LAMP_CLEAR_M: float = 1.0
const HINT: String = "Shuttle terminal: launch windows and day trips"
## Where the Larder harvest crate lands when due (LarderWing.PAD_CRATE_AT).
const CRATE_AT := LarderWing.PAD_CRATE_AT
const CRATE_MODEL_PATH: String = "res://assets/voxels/harvest_crate.glb"
const CRATE_MODEL_SCALE: float = 0.1

static var _plants: Array[HillDressing.Placed] = []
static var _plants_ready: bool = false
static var _plants_seed: int = 0

var terminal_click: Clickable
var _landmarks: LandmarkDressing

var _lights: Array[MeshInstance3D] = []
var _slab_mesh: BoxMesh
var _posts: Array[MeshInstance3D] = []
var _beam: MeshInstance3D
var _terminal_post: MeshInstance3D
var _screen: MeshInstance3D
var _click_shape: CollisionShape3D
var _slab: MeshInstance3D
## The round pad on the slab, or null in the classic look.
var _deck: Node3D
var _gantry: Node3D
var _terminal: Node3D
var _larder_crate: ModelSlot
var _lit: bool = false
var _unlit_material: StandardMaterial3D
var _lit_material: StandardMaterial3D


## Forget the worked-out plants (for tests that reload the table).
static func reset() -> void:
	_plants_ready = false


## The natural hill plants, cached.
static func plants(world_seed: int = GameState.world_seed) -> Array[HillDressing.Placed]:
	if not _plants_ready or _plants_seed != world_seed:
		_plants = HillDressing.plants(world_seed)
		_plants_seed = world_seed
		_plants_ready = true
	return _plants


## Every part's footprint as { name: Vector4(x, z, half x, half z) }: the slab, each
## gantry post and the terminal. The beam is above the slab's edge, over the posts.
static func parts() -> Dictionary[String, Vector4]:
	var out: Dictionary[String, Vector4] = {}
	out["slab"] = Vector4(SLAB_AT.x, SLAB_AT.y, SLAB_HALF_M, SLAB_HALF_M)
	out["gantry_west"] = Vector4(-GANTRY_X_M, GANTRY_Z_M, GANTRY_POST_M * 0.5, GANTRY_POST_M * 0.5)
	out["gantry_east"] = Vector4(GANTRY_X_M, GANTRY_Z_M, GANTRY_POST_M * 0.5, GANTRY_POST_M * 0.5)
	out["terminal"] = Vector4(TERMINAL_AT.x, TERMINAL_AT.y, TERMINAL_HALF.x, TERMINAL_HALF.y)
	return out


## Where the pad's edge lights stand (x, z).
static func light_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var edge: float = SLAB_HALF_M - LIGHT_INSET_M
	for step: Vector2 in [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0)]:
		out.append(SLAB_AT + step * edge)
	return out


## Whether a part (x, z, half x, half z) may stand: inside the Landing Field and on
## the land, off the plot, roads, pads and signs, built things, rocks, plants, the
## biome's lamps and the ways in.
static func clear(part: Vector4) -> bool:
	var at := Vector2(part.x, part.y)
	var half := Vector2(part.z, part.w)
	for corner: Vector2 in [at - half, at + half, Vector2(at.x - half.x, at.y + half.y), Vector2(at.x + half.x, at.y - half.y)]:
		if absf(corner.x) > Terrain.HALF_M - 2.0 or absf(corner.y) > Terrain.HALF_M - 2.0:
			return false
		if BiomeData.biome_at(corner) != BIOME or corner.distance_to(BiomeData.centre(BIOME)) > BiomeData.reach(BIOME):
			return false
	var reach: float = maxf(half.x, half.y)
	if BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + reach:
		return false
	# Off the plazas (slice 335).
	if StationPlazas.near(at, reach):
		return false
	var first: Vector2i = Terrain.cell_at(at - half)
	var last: Vector2i = Terrain.cell_at(at + half)
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			if BiomeData.is_road_cell(Vector2i(x, z)) or BiomeMarkers.is_blocked_cell(Vector2i(x, z)):
				return false
	if absf(at.x) < BiomeData.PLOT_HALF_M + half.x and absf(at.y) < BiomeData.PLOT_HALF_M + half.y:
		return false
	for box: Vector4 in BiomeData.spots():
		if absf(at.x - box.x) < box.z + half.x + SPOT_CLEAR_M and absf(at.y - box.y) < box.w + half.y + SPOT_CLEAR_M:
			return false
	for id: StringName in BiomeData.ids():
		for zone: StringName in BiomeData.zones(id):
			var way: Variant = BiomeData.entrance_at(id, zone)
			if way is Vector2 and absf(at.x - (way as Vector2).x) < 4.0 + half.x and absf(at.y - (way as Vector2).y) < 4.0 + half.y:
				return false
	for plant: HillDressing.Placed in plants():
		if absf(at.x - plant.at.x) < plant.half_m() + half.x and absf(at.y - plant.at.z) < plant.half_m() + half.y:
			return false
	for lamp: Vector2 in RoadLamps.spots(BIOME):
		if absf(at.x - lamp.x) < half.x + LAMP_CLEAR_M and absf(at.y - lamp.y) < half.y + LAMP_CLEAR_M:
			return false
	return true


## Whether the parts keep off each other: no two footprints overlap.
static func parts_apart() -> bool:
	var found: Dictionary[String, Vector4] = parts()
	var names: Array = found.keys()
	for i: int in names.size():
		for j: int in range(i + 1, names.size()):
			var a: Vector4 = found[names[i]]
			var b: Vector4 = found[names[j]]
			if absf(a.x - b.x) < a.z + b.z and absf(a.y - b.y) < a.w + b.w:
				return false
	return true


func _ready() -> void:
	name = "LandingDressing"
	build(GameState.dug)
	cover(GameState.stone_pieces)
	GameState.lab_xp_changed.connect(refresh)
	GameState.audit_completed.connect(_on_audit_completed)
	GameState.farm_loaded.connect(refresh)
	GameState.terrain_changed.connect(_on_terrain_changed)
	GameState.stone_changed.connect(_on_stone_changed)
	GameState.larder_changed.connect(refresh_larder)
	GameClock.day_started.connect(_on_day_started)


func _on_audit_completed(_report: Dictionary) -> void:
	refresh()


func _on_terrain_changed() -> void:
	settle(GameState.dug)


func _on_stone_changed() -> void:
	cover(GameState.stone_pieces)


## Whether stone covers any cell under a part's footprint.
static func covered_by(part: Vector4, pieces: Dictionary[Vector2i, int]) -> bool:
	var first: Vector2i = Terrain.cell_at(Vector2(part.x - part.z, part.y - part.w))
	# A hair under the far edge, so an edge that lies on a cell line stays out of the next cell.
	var last: Vector2i = Terrain.cell_at(Vector2(part.x + part.z - 0.001, part.y + part.w - 0.001))
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			if pieces.has(Vector2i(x, z)):
				return true
	return false


## Hides the slab (and its lights), a gantry or the terminal while a stone piece
## covers its footprint.
func cover(pieces: Dictionary[Vector2i, int]) -> void:
	_landmarks.cover(pieces)
	var found: Dictionary[String, Vector4] = parts()
	var slab_hidden: bool = covered_by(found["slab"], pieces)
	_slab.visible = not slab_hidden
	if _deck != null:
		_deck.visible = not slab_hidden
	for head: MeshInstance3D in _lights:
		head.visible = not slab_hidden
	_gantry.visible = not (covered_by(found["gantry_west"], pieces) or covered_by(found["gantry_east"], pieces))
	_terminal.visible = not covered_by(found["terminal"], pieces)
	# A hidden terminal cannot be clicked or hinted either.
	if terminal_click.enabled != _terminal.visible:
		terminal_click.enabled = _terminal.visible
		if Clickable.hovered == terminal_click:
			Clickable.hovered = null


## Which of the slab, the gantry and the terminal are showing.
func shown() -> Dictionary[String, bool]:
	return {"slab": _slab.visible, "gantry": _gantry.visible, "terminal": _terminal.visible}


## The highest ground under a footprint (x, z, half x, half z): every metre across it
## and its edges, so no vertex under a slab pokes through its top.
static func highest_under(part: Vector4, dug: Dictionary[Vector2i, int], natural_only: bool = false) -> float:
	return _extreme(part, dug, true, natural_only)


## The lowest ground under a footprint, so a part there has no foot in the air.
static func lowest_under(part: Vector4, dug: Dictionary[Vector2i, int]) -> float:
	return _extreme(part, dug, false)


static func _extreme(part: Vector4, dug: Dictionary[Vector2i, int], highest: bool, natural_only: bool = false) -> float:
	var found: float = -INF if highest else INF
	var nx: int = maxi(2, ceili(part.z * 2.0))
	var nz: int = maxi(2, ceili(part.w * 2.0))
	for i: int in nx + 1:
		for j: int in nz + 1:
			var at := Vector2(part.x - part.z + part.z * 2.0 * float(i) / float(nx), part.y - part.w + part.w * 2.0 * float(j) / float(nz))
			var ground: float = Terrain.height(at, dug, natural_only)
			found = maxf(found, ground) if highest else minf(found, ground)
	return found


## Where the slab's top is: the highest ground under it, a little lifted.
static func slab_top(dug: Dictionary[Vector2i, int]) -> float:
	return highest_under(parts()["slab"], dug) + SLAB_LIFT_M


## Puts the pad, the gantry and the terminal in on the ground as `dug` leaves it.
func build(dug: Dictionary[Vector2i, int]) -> void:
	for child: Node in get_children():
		LandmarkDressing.release_hover(child)
		remove_child(child)
		child.queue_free()
	_lights.clear()
	_posts.clear()
	terminal_click = null
	if _unlit_material == null:
		_unlit_material = StandardMaterial3D.new()
		_unlit_material.albedo_color = Color(0.16, 0.16, 0.18)
		_lit_material = StandardMaterial3D.new()
		_lit_material.albedo_color = Color(1.0, 0.82, 0.5)
		_lit_material.emission_enabled = true
		_lit_material.emission = Color(1.0, 0.7, 0.3)
		_lit_material.emission_energy_multiplier = 2.5
	var concrete: StandardMaterial3D
	if CuteLook.enabled():
		concrete = CuteLook.cream_pad(SLAB_HALF_M)
	else:
		concrete = StandardMaterial3D.new()
		concrete.albedo_texture = VoxelLook.pad_texture(SLAB_HALF_M, Color(0.56, 0.52, 0.48), 1)
		concrete.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		concrete.roughness = 0.95
		VoxelLook.pad_mapping(concrete, SLAB_HALF_M)
	var screen_material := StandardMaterial3D.new()
	screen_material.albedo_color = Color(0.1, 0.4, 0.38)
	screen_material.emission_enabled = true
	screen_material.emission = Color(0.22, 0.88, 0.78)
	screen_material.emission_energy_multiplier = 0.6
	var found: Dictionary[String, Vector4] = parts()
	# The slab: flat, its top over the highest ground under it.
	_slab = MeshInstance3D.new()
	_slab.name = "Slab"
	var slab_mesh := BoxMesh.new()
	slab_mesh.size = Vector3(SLAB_HALF_M * 2.0, SLAB_THICKNESS_M, SLAB_HALF_M * 2.0)
	slab_mesh.material = concrete
	_slab_mesh = slab_mesh
	_slab.mesh = slab_mesh
	add_child(_slab)
	_deck = MoonLook.cute_pad(MoonLook.FARM_PAD)
	if _deck != null:
		_deck.name = "Deck"
		_deck.scale = Vector3.ONE * DECK_SCALE
		add_child(_deck)
	# The edge lights: small posts' heads, riding on the slab's top. The round pad has lamps of
	# its own on its rim, so with it only the slab's corners are lit.
	var index: int = 0
	for at: Vector2 in light_spots():
		if _deck != null and at.distance_to(SLAB_AT) < SLAB_HALF_M:
			continue
		var head := MeshInstance3D.new()
		head.name = "EdgeLight_%d" % index
		var head_mesh := BoxMesh.new()
		head_mesh.size = Vector3(LIGHT_SIZE_M, LIGHT_SIZE_M * 0.6, LIGHT_SIZE_M)
		head.mesh = head_mesh
		head.position = Vector3(at.x, 0.0, at.y)
		add_child(head)
		_lights.append(head)
		index += 1
	# The gantry: two posts and a beam across them.
	_gantry = Node3D.new()
	_gantry.name = "Gantry"
	for key: String in ["gantry_west", "gantry_east"]:
		var post := VoxelRock.prop("counter", Vector3(GANTRY_POST_M, GANTRY_HEIGHT_M, GANTRY_POST_M), PROP_STEEL)
		post.name = "Post_" + key.trim_prefix("gantry_")
		post.position = Vector3(found[key].x, 0.0, found[key].y)
		_gantry.add_child(post)
		_posts.append(post)
	var beam := VoxelRock.prop("counter", Vector3(GANTRY_X_M * 2.0 + GANTRY_POST_M, GANTRY_BEAM_M, GANTRY_POST_M), PROP_STEEL)
	beam.name = "Beam"
	beam.position = Vector3(0.0, 0.0, GANTRY_Z_M)
	_gantry.add_child(beam)
	_beam = beam
	if CuteLook.enabled():
		for post: MeshInstance3D in _posts:
			CuteProps.column(post, GANTRY_HEIGHT_M, GANTRY_POST_M * 1.65, CuteProps.INK)
		CuteProps.header(beam, GANTRY_X_M * 2.0 + GANTRY_POST_M, GANTRY_POST_M, CuteProps.CORAL)
	add_child(_gantry)
	# The terminal: a post, a screen on its north face and a clickable box.
	_terminal = Node3D.new()
	_terminal.name = "Terminal"
	if CuteLook.enabled():
		_build_cute_kiosk(screen_material)
	else:
		_terminal_post = VoxelRock.prop("station", Vector3(TERMINAL_HALF.x * 2.0, TERMINAL_HEIGHT_M, TERMINAL_HALF.y * 2.0), PROP_STEEL)
		_terminal_post.name = "Kiosk"
		_terminal.add_child(_terminal_post)
		var screen := MeshInstance3D.new()
		screen.name = "Screen"
		var screen_mesh := BoxMesh.new()
		screen_mesh.size = Vector3(TERMINAL_HALF.x * 2.0 - 0.1, 0.55, 0.05)
		screen_mesh.material = screen_material
		screen.mesh = screen_mesh
		screen.position = Vector3(0.0, 0.0, -TERMINAL_HALF.y - 0.05)
		screen.rotation_degrees = Vector3(12.0, 0.0, 0.0)
		_screen = screen
		_terminal.add_child(screen)
	terminal_click = Clickable.new()
	terminal_click.name = "TerminalClick"
	terminal_click.collision_layer = 8
	terminal_click.collision_mask = 0
	terminal_click.hint = HINT
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(TERMINAL_HALF.x * 2.0 + 0.3, TERMINAL_HEIGHT_M, TERMINAL_HALF.y * 2.0 + 0.3)
	shape.shape = box
	_click_shape = shape
	terminal_click.add_child(shape)
	_terminal.add_child(terminal_click)
	_terminal.position = Vector3(TERMINAL_AT.x, 0.0, TERMINAL_AT.y)
	add_child(_terminal)
	_larder_crate = ModelSlot.new()
	_larder_crate.name = "LarderHarvestCrate"
	_larder_crate.model_path = CRATE_MODEL_PATH
	_larder_crate.model_scale = CRATE_MODEL_SCALE
	_larder_crate.position = Vector3(CRATE_AT.x, 0.0, CRATE_AT.y)
	_larder_crate.visible = false
	add_child(_larder_crate)
	_build_landmarks()
	settle(dug)
	refresh()


## The barrel stretches with the ground. The display stays just below the canopy.
func _build_cute_kiosk(screen_material: StandardMaterial3D) -> void:
	const TEAL := Color("#397577")
	const APRICOT := Color("#F58C50")
	var barrel := CylinderMesh.new()
	barrel.height = TERMINAL_HEIGHT_M
	barrel.top_radius = 0.39
	barrel.bottom_radius = 0.43
	barrel.radial_segments = 24
	_terminal_post = MeshInstance3D.new()
	_terminal_post.name = "Kiosk"
	_terminal_post.mesh = barrel
	_terminal_post.scale.z = TERMINAL_HALF.y / TERMINAL_HALF.x
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("#FFE9B9")
	_terminal_post.material_override = enamel
	_terminal.add_child(_terminal_post)
	LandmarkDressing.primitive(_terminal_post, "sphere", Vector3(1.02, 0.3, 1.02),
		Vector3.DOWN * 0.61, TEAL, 0.0)
	LandmarkDressing.primitive(_terminal_post, "cylinder", Vector3(0.89, 0.09, 0.89),
		Vector3.DOWN * 0.44, APRICOT, 0.0)
	LandmarkDressing.primitive(_terminal_post, "sphere", Vector3(1.1, 0.42, 1.14),
		Vector3.UP * 0.62, APRICOT, 0.0)
	# A small porthole on the side visible from the field.
	LandmarkDressing.primitive(_terminal_post, "sphere", Vector3(0.47, 0.47, 0.21),
		Vector3(0, 0.13, 0.36), TEAL, 0.0)
	LandmarkDressing.primitive(_terminal_post, "sphere", Vector3(0.32, 0.32, 0.13),
		Vector3(0, 0.13, 0.43), Color("#96EADB"), 0.0)
	_screen = LandmarkDressing.primitive(_terminal, "sphere", Vector3(0.72, 0.44, 0.18),
		Vector3.FORWARD * 0.36, TEAL, 0.0)
	_screen.name = "Screen"
	_screen.material_override = screen_material
	LandmarkDressing.primitive(_screen, "sphere", Vector3(1.16, 1.28, 1.3),
		Vector3.BACK * 0.34, TEAL, 0.0)


## Re-seats everything on the ground as `dug` leaves it, as FrostDressing does: the
## slab's top is over the highest ground under it and it reaches down to the lowest,
## and each post stands on the lowest ground under it with its top at the set height
## over the highest, so digging beside it neither buries nor hangs it.
func settle(dug: Dictionary[Vector2i, int]) -> void:
	_landmarks.settle(dug)
	var found: Dictionary[String, Vector4] = parts()
	var top: float = slab_top(dug)
	var bottom: float = minf(top - SLAB_THICKNESS_M, lowest_under(found["slab"], dug) - 0.05)
	_slab_mesh.size.y = top - bottom
	_slab.position = Vector3(SLAB_AT.x, (top + bottom) * 0.5, SLAB_AT.y)
	if _deck != null:
		_deck.position = Vector3(SLAB_AT.x, top, SLAB_AT.y)
	for head: MeshInstance3D in _lights:
		head.position.y = top + LIGHT_SIZE_M * 0.3
	var gantry_top: float = -INF
	for key: String in ["gantry_west", "gantry_east"]:
		gantry_top = maxf(gantry_top, highest_under(found[key], dug) + GANTRY_HEIGHT_M)
	for i: int in _posts.size():
		var foot: float = lowest_under(found["gantry_west" if i == 0 else "gantry_east"], dug)
		_seat(_posts[i], foot, gantry_top, GANTRY_HEIGHT_M)
	_beam.position.y = gantry_top - GANTRY_BEAM_M * 0.5
	var terminal: Vector4 = found["terminal"]
	var terminal_foot: float = lowest_under(terminal, dug)
	var terminal_top: float = highest_under(terminal, dug) + TERMINAL_HEIGHT_M
	_seat(_terminal_post, terminal_foot, terminal_top, TERMINAL_HEIGHT_M)
	_screen.position.y = terminal_top - 0.4
	(_click_shape.shape as BoxShape3D).size.y = terminal_top - terminal_foot
	_click_shape.position.y = (terminal_top + terminal_foot) * 0.5
	if _larder_crate != null:
		_larder_crate.position = Vector3(CRATE_AT.x, Terrain.height(CRATE_AT, dug), CRATE_AT.y)


## Stretches the voxel post between the ground and its fixed top.
func _seat(post: MeshInstance3D, foot: float, top: float, height: float) -> void:
	post.position.y = (top + foot) * 0.5
	post.scale.y = (top - foot) / height
	if CuteLook.enabled():
		CuteProps.hold_trims(post, height)


## Lights the pad when the Landing Field is open, dark otherwise, and refreshes the Larder crate.
func refresh() -> void:
	_lit = BiomeData.is_open(BIOME, GameState.lab_level(), GameState.audit_log.size())
	for head: MeshInstance3D in _lights:
		head.material_override = _lit_material if _lit else _unlit_material
	if _deck != null:
		(_deck.find_child("emit_pad", true, false) as MeshInstance3D).material_override = null if _lit else _unlit_material
	refresh_larder()


func _on_day_started(_day: int) -> void:
	refresh_larder()


## Shows the Larder harvest crate at the pad while the first harvest is due and waiting.
func refresh_larder() -> void:
	if _larder_crate != null:
		_larder_crate.visible = GameState.larder_harvest_waiting()


func larder_crate_position() -> Vector3:
	return _larder_crate.global_position if _larder_crate != null else Vector3(CRATE_AT.x, 0.0, CRATE_AT.y)


## Whether the pad's lights are lit right now.
func is_lit() -> bool:
	return _lit


## How many edge lights there are.
func light_count() -> int:
	return _lights.size()


## The slab's top as it stands now (the node's), for a test.
func slab_top_now() -> float:
	return _slab.position.y + _slab_mesh.size.y * 0.5


## Where the shuttle stands: on the round pad in the cute look, else on the slab.
func deck_now() -> Vector3:
	var up: float = MoonLook.CUTE_PAD_TOP_M * DECK_SCALE if _deck != null else 0.0
	return Vector3(SLAB_AT.x, slab_top_now() + up, SLAB_AT.y)


# [PLACEHOLDER] Shared hover name for the three scrap pieces.
const SCRAPYARD_HINT: String = "Scrapyard"

# [PLACEHOLDER] The approach is open down the middle. Cargo rows sit to the west,
# away from the terminal and Larder delivery spot to the east.
const TAXI_X_M: Array[float] = [-2.4, 2.4]
const TAXI_Z_M: Array[float] = [94.6, 96.0, 98.0, 100.0, 103.5, 105.5, 107.5]
const CARGO_X_M: Array[float] = [-12.5, -8.5]
const CARGO_Z_M: Array[float] = [99.0, 103.0, 107.0]
const TANK_SPOTS: Array[Vector2] = [Vector2(12, 95), Vector2(12, 98)]
const POST_SPOTS: Array[Vector2] = [Vector2(-5.5, 93), Vector2(5.5, 95), Vector2(-5.5, 108), Vector2(5.5, 108)]
const TAXI_YELLOW := Color(0.86, 0.64, 0.25)
const PROP_STEEL := Color(0.32, 0.34, 0.36) # [PLACEHOLDER]
## [PLACEHOLDER] Voxel props standing in for the old flat crates, drums and lamp posts.
const CARGO_FILES: PackedStringArray = ["harvest_crate", "ore_sorting_skip", "shipping_pallet"]
const CARGO_VOXEL_M: Array[float] = [0.18, 0.13, 0.13]
const TANK_VOXEL_M: float = 0.08
const DRYER_VOXEL_M: float = 0.12
const SCRAP_VOXEL_M: float = 0.14
const MAST_SCALE := Vector3(0.07, 0.15, 0.08)
const SCRAP_CARGO_VOXEL_M: float = 0.13
const SCRAP_HEAP_VOXEL_M: float = 0.12
const SCRAP_HEAP_HINT_M: float = 1.0
const SCRAP_CARGO_HINT_M: float = 1.3
const SCRAP_TANK_TILT_DEG: float = 25.0


static func landmark_footprints() -> Dictionary[String, Rect2]:
	var pocket: Dictionary = DensityData.pockets(BiomeData.density(BIOME))[0]
	var at: Vector2 = pocket["at"]
	var out: Dictionary[String, Rect2] = {
		"Generator": LandmarkDressing.footprint(at + Vector2(-2, -1.5), Vector2(1.5, 1.1)),
		"PumpingEngine": LandmarkDressing.footprint(at + Vector2(2, 1.5), Vector2(1.6, 0.8)),
		"ScrapHeap": LandmarkDressing.footprint(at + Vector2(-3, 2.5), Vector2(1.25, 1.0)),
		"ScrapCargo": LandmarkDressing.footprint(at + Vector2(2.5, -2.6), Vector2(1.4, 1.4)),
		"ScrapTank": LandmarkDressing.footprint(at + Vector2(0, 4.5), Vector2.ONE),
	}
	for x: int in TAXI_X_M.size():
		for z: int in TAXI_Z_M.size():
			out["Taxi_%d_%d" % [x, z]] = LandmarkDressing.footprint(Vector2(TAXI_X_M[x], TAXI_Z_M[z]), Vector2(0.10, 0.48))
	for x: int in CARGO_X_M.size():
		for z: int in CARGO_Z_M.size():
			out["Cargo_%d_%d" % [x, z]] = LandmarkDressing.footprint(Vector2(CARGO_X_M[x], CARGO_Z_M[z]), Vector2(0.95, 1.3))
	for i: int in TANK_SPOTS.size():
		out["Tank_%d" % i] = LandmarkDressing.footprint(TANK_SPOTS[i], Vector2.ONE * 0.68)
	for i: int in POST_SPOTS.size():
		out["LightPost_%d" % i] = LandmarkDressing.footprint(POST_SPOTS[i], Vector2.ONE * 0.35)
	return out


func _build_landmarks() -> void:
	_landmarks = LandmarkDressing.new()
	_landmarks.name = "Landmarks"
	add_child(_landmarks)
	var slab_foot := LandmarkDressing.footprint(SLAB_AT, Vector2.ONE * SLAB_HALF_M)
	var paint_y: float = highest_under(parts()["slab"], {}, true) + SLAB_LIFT_M
	var feet: Dictionary[String, Rect2] = landmark_footprints()
	for label: String in feet:
		var foot: Rect2 = feet[label]
		var piece: Node3D = _landmarks.place(label, foot)
		if label.begins_with("Taxi_"):
			var on_slab: bool = slab_foot.encloses(foot)
			LandmarkDressing.paint(piece, Vector2.ZERO, foot.size * 0.5, TAXI_YELLOW, paint_y if on_slab else INF)
			if on_slab:
				_landmarks.watch_footprint(piece, slab_foot)
		elif label.begins_with("Cargo_") or label == "ScrapCargo":
			var scrap: bool = label == "ScrapCargo"
			piece.rotation_degrees.y = 23.0 if scrap else 0.0
			_cargo(piece, scrap)
		elif label.begins_with("Tank_") or label == "ScrapTank":
			_tank(piece, label == "ScrapTank")
		elif label.begins_with("LightPost_"):
			var mast := LandmarkDressing.model(piece, "plateau_weather_mast", MAST_SCALE.y)
			if mast != null:
				mast.scale = MAST_SCALE
		else:
			match label:
				"Generator":
					LandmarkDressing.model(piece, "woodlands_generator", 0.2)
				"PumpingEngine":
					LandmarkDressing.model(piece, "city_farm_pumping_engine", 0.2)
				"ScrapHeap":
					LandmarkDressing.model(piece, "env_old_lander_debris", SCRAP_HEAP_VOXEL_M)

		if label.begins_with("Scrap"):
			var height: float = SCRAP_HEAP_HINT_M
			match label:
				"ScrapCargo":
					height = SCRAP_CARGO_HINT_M
				"ScrapTank":
					height = 1.6
			var size := Vector3(foot.size.x, height, foot.size.y)
			LandmarkDressing.add_hint(piece, SCRAPYARD_HINT,
				AABB(Vector3(-size.x * 0.5, -0.1, -size.z * 0.5), size + Vector3.UP * 0.1))


static func _cargo(piece: Node3D, scrap: bool) -> void:
	var file := "ore_sorting_skip"
	var voxel := SCRAP_CARGO_VOXEL_M
	if not scrap:
		var slot: int = piece.name.get_slice("_", 1).to_int() + piece.name.get_slice("_", 2).to_int() * CARGO_X_M.size()
		file = CARGO_FILES[slot % CARGO_FILES.size()]
		voxel = CARGO_VOXEL_M[slot % CARGO_VOXEL_M.size()]
	LandmarkDressing.model(piece, file, voxel)


static func _tank(piece: Node3D, scrap: bool) -> void:
	var file := "sub_sump_cistern" if scrap else "water_cistern"
	var voxel := SCRAP_CARGO_VOXEL_M if scrap else TANK_VOXEL_M
	if not scrap and piece.name == "Tank_1":
		file = "twin_column_air_dryer"
		voxel = DRYER_VOXEL_M
	var model := LandmarkDressing.model(piece, file, voxel)
	if scrap and model != null:
		model.rotation_degrees.z = SCRAP_TANK_TILT_DEG
