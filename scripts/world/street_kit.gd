class_name StreetKit
extends Node3D
## The same few street things along every road: cable poles and their cables, painted signs,
## vending machines and benches, and around Station Square a small shrine, signposts, planters, crates,
## bikes and homemade tanks. All of it is only for looks: nothing here has a body, a prompt
## or a save. data/street_kit.json says what stands where; the seed and the players' own work
## only take pieces away. Everything in one part of the map is merged into a single mesh.

const PATH := "res://data/street_kit.json"
const ROOT := "res://assets/voxels_cute/cute_street_%s.glb"
const ZONE_ROOT := "res://assets/voxels_cute/cute_%s.glb"
const WORDS_FONT: Font = preload("res://assets/fonts/patrickhand/PatrickHand-Regular.ttf")
const POLE := &"pole"
const SIGN := &"sign"
const SIGNPOST := &"signpost"
const KINDS: Array[StringName] = [POLE, &"vendor", SIGN, &"bench", &"shrine", &"lamp", &"planter", &"pots", &"crates", &"bike", &"cart", &"tank",
		&"coldframe", SIGNPOST]
## Small models that only ever hang on something else.
const ARROW := &"arrow"
const BLADE := &"blade"
const LANTERN := &"lantern"
## Half a footprint, along the front and away from it.
const HALF_M: Dictionary[StringName, Vector2] = {
	&"pole": Vector2(0.3, 0.3), &"vendor": Vector2(0.55, 0.5), &"sign": Vector2(1.06, 0.3), &"bench": Vector2(0.84, 0.42),
	&"shrine": Vector2(1.22, 0.74), &"lamp": Vector2(0.3, 0.25), &"planter": Vector2(0.63, 0.36), &"pots": Vector2(0.58, 0.4),
	&"crates": Vector2(0.88, 0.49), &"bike": Vector2(0.93, 0.32), &"cart": Vector2(1.0, 0.5), &"tank": Vector2(0.78, 0.8),
	&"coldframe": Vector2(1.05, 0.64), &"signpost": Vector2(0.46, 0.32)}
## Where the three cables sit on a pole: across the road line, up, and along it.
const CAPS: Array[Vector3] = [Vector3(-0.6, 3.43, 0.1), Vector3(0, 3.73, 0), Vector3(0.6, 3.43, 0.1)]
const CABLE := Color("#4a3d47")
const PENNANTS: Array[Color] = [Color("#FFC857"), Color("#CD8065"), Color("#FFE4AC")]
const PAINT := Color("#55323F")
## Signs are drawn this much bigger than their model, so their words can be read from the game camera.
const SIGN_SCALE: float = 1.25
## A board turns towards its place at most this far, so its words still face the camera.
const BOARD_TURN: float = deg_to_rad(25.0)
## The flat face of a sign, where its words go.
const FACE_M := Vector3(0, 1.28, 0.094)
const CABLE_SIDES: int = 5
const CABLE_STEPS: int = 12

static var _models: Dictionary[StringName, Bag] = {}
static var _material: ShaderMaterial
static var _table: Dictionary = {}

## What the map wants to show with this seed, before the players' own work is counted.
var placed: Array[Dictionary] = []
var spans: Array[Dictionary] = []
## Which of `placed` and `spans` are on show.
var shown: Array[bool] = []
var shown_spans: Array[bool] = []
var _zones: Dictionary[Vector2i, MeshInstance3D] = {}
var _by_cell: Dictionary[Vector2i, Array] = {}
var _poll_s: float = 0.0
## Where the rovers are, as circles Vector3(x, z, radius). The farm sets this.
var rover_spots := Callable()
var _rovers: Array[Vector3] = []
## The rovers that stood still since the last look. Nothing of the kit shows where one is parked.
var _parked: Array[Vector3] = []


## Triangles gathered into one surface. Colors are sRGB; alpha says how much of it glows.
class Bag:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()

	func add(v: PackedVector3Array, n: PackedVector3Array, i: PackedInt32Array, color: Color) -> void:
		var base: int = verts.size()
		verts.append_array(v)
		norms.append_array(n)
		var fill := PackedColorArray()
		fill.resize(v.size())
		fill.fill(color)
		colors.append_array(fill)
		for k: int in i:
			index.append(base + k)

	func put(other: Bag, pose: Transform3D) -> void:
		var base: int = verts.size()
		verts.append_array(pose * other.verts)
		norms.append_array(Transform3D(pose.basis.orthonormalized(), Vector3.ZERO) * other.norms)
		colors.append_array(other.colors)
		for k: int in other.index:
			index.append(base + k)

	func mesh() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = index
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(0, StreetKit.material())
		return out


static func reset() -> void:
	_models.clear()
	_table.clear()


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _table


static func number(key: String, fallback: float) -> float:
	return float((table().get("numbers", {}) as Dictionary).get(key, fallback))


## The poles of every cable line, in order: {id, pennants, lanterns, poles}.
static func lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line: Dictionary in table().get("lines", []):
		var poles: Array[Vector2] = []
		for at: Array in line["poles"]:
			poles.append(Vector2(at[0], at[1]))
		out.append({"id": str(line["id"]), "pennants": bool(line["pennants"]), "lanterns": bool(line.get("lanterns", false)), "poles": poles})
	return out


## Every row in the table: {kind, at, turn, picture, words, boards, down}. A pole turns to face along its line,
## towards the camera, and lines that meet at a pole share it.
static func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary[Vector2, bool] = {}
	for line: Dictionary in lines():
		var poles: Array[Vector2] = line["poles"]
		for k: int in poles.size():
			if seen.has(poles[k]):
				continue
			seen[poles[k]] = true
			var along: Vector2 = (poles[mini(k + 1, poles.size() - 1)] - poles[maxi(k - 1, 0)]).normalized()
			if along.x + along.y < 0.0:
				along = -along
			out.append({"kind": POLE, "at": poles[k], "turn": atan2(along.x, along.y)})
	for piece: Dictionary in table().get("pieces", []):
		out.append({"kind": StringName(piece["kind"]), "at": Vector2(piece["at"][0], piece["at"][1]),
				"turn": deg_to_rad(float(piece["turn"])), "picture": str(piece.get("picture", "")), "words": str(piece.get("words", "")),
				"boards": piece.get("boards", []), "down": str(piece.get("down", ""))})
	return out


## The ground a row stands on.
static func footprint(row: Dictionary) -> Rect2:
	var half: Vector2 = HALF_M[row["kind"]]
	var side: Vector2 = Vector2(cos(row["turn"]), -sin(row["turn"])).abs() * half.x
	var deep: Vector2 = Vector2(sin(row["turn"]), cos(row["turn"])).abs() * half.y
	return Rect2(Vector2(row["at"]) - side - deep, (side + deep) * 2.0)


static func cells(box: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var low: Vector2i = Terrain.cell_at(box.position)
	var high: Vector2i = Terrain.cell_at(box.end)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			out.append(Vector2i(x, z))
	return out


## The rows this seed leaves room for. Rolled scenery was there first, so a row gives way to it.
static func standing(world_seed: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = rows()
	var ore: Dictionary = SurfaceScatter._seed_delta(world_seed)
	var boxes: Array[Rect2] = []
	for entry: Dictionary in RoadEdges.pieces(world_seed):
		boxes.append(entry["foot"])
	for entry: Dictionary in BigScatter.props(world_seed):
		var size: Vector3 = entry["size"]
		boxes.append(LandmarkDressing.footprint(entry["at"], Vector2(size.x, size.z) * 0.5))
	for entry: Dictionary in SurfaceScatter.props(world_seed):
		boxes.append(LandmarkDressing.footprint(Vector2(entry["at"]), Vector2.ONE * 0.2))
	for entry: Dictionary in MapFillNear.layout(world_seed):
		if not entry["patch"]:
			boxes.append(LandmarkDressing.footprint(entry["at"], Vector2.ONE * float(entry["radius"]) * 0.8))
	return out.filter(func(row: Dictionary) -> bool:
		var foot: Rect2 = footprint(row)
		return not cells(foot).any(func(cell: Vector2i) -> bool: return ore.has(cell)) \
				and not boxes.any(func(box: Rect2) -> bool: return box.intersects(foot)))


## The model of one kind, with the glowing parts marked. With a picture, only that painted picture.
static func model(kind: StringName, picture: String = "") -> Bag:
	var key := StringName("%s/%s" % [kind, picture])
	if _models.has(key):
		return _models[key]
	var bag := Bag.new()
	var path := (ZONE_ROOT if kind.begins_with("zone_") or kind.begins_with("waterside_cottage_") else ROOT) % kind
	var source: Node = (load(path) as PackedScene).instantiate()
	for node: Node in source.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if String(part.name) != "art_" + picture if picture != "" else part.name.begins_with("art_"):
			continue
		for surface: int in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			var paint := part.mesh.surface_get_material(surface) as BaseMaterial3D
			var color: Color = paint.albedo_color
			# At night the painted board shines a little too, so its words stay readable.
			color.a = 1.0 if part.name.begins_with("emit_") else 0.2 if part.name.begins_with("shine_") \
					or kind in [SIGN, ARROW, BLADE] and color.get_luminance() > 0.5 else 0.0
			bag.add(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], color)
	source.free()
	_models[key] = bag
	return bag


## Painted words, standing in the middle of `at` and reading towards +Z.
static func words(text: String, height_m: float, width_m: float, color: Color = PAINT) -> Bag:
	var drawn := TextMesh.new()
	drawn.font = WORDS_FONT
	drawn.font_size = 32
	drawn.depth = 0.0
	drawn.curve_step = 2.0
	drawn.text = text
	drawn.pixel_size = height_m / 32.0
	var wide: float = drawn.get_aabb().size.x
	if wide > width_m:
		drawn.pixel_size *= width_m / wide
	var bag := Bag.new()
	var arrays: Array = drawn.get_mesh_arrays()
	color.a = 0.0
	bag.add(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], color)
	return bag


## A whole painted sign: the board, its picture on the left and its words beside it.
static func sign_board(picture: String, text: String) -> Bag:
	var bag := Bag.new()
	var big := Transform3D(Basis.from_scale(Vector3.ONE * SIGN_SCALE), Vector3.ZERO)
	bag.put(model(SIGN), big)
	if picture != "":
		# The picture is modeled in the middle, and moves over when there are words beside it.
		bag.put(model(SIGN, picture), big * Transform3D(Basis.IDENTITY, Vector3(-0.5 if text != "" else 0.0, 0, 0)))
	if text != "":
		var left: float = -0.2 if picture != "" else -0.7
		bag.put(words(text, number("words_m", 0.5), 0.7 - left), big * Transform3D(Basis.IDENTITY, FACE_M + Vector3((0.7 + left) * 0.5, 0, 0)))
	return bag


## How a board hangs on its post: which side it points to, 1 for its right, and how far it turns
## towards `to`. Both are measured from the front of the post.
static func board_way(at: Vector2, turn: float, to: Vector2) -> Dictionary:
	var local: Vector2 = (to - at).rotated(turn)
	var side: float = 1.0 if local.x >= 0.0 else -1.0
	return {"side": side, "turn": clampf(-side * atan2(local.y, absf(local.x)), -BOARD_TURN, BOARD_TURN)}


## A post with its boards, from the top down.
static func signpost(row: Dictionary) -> Bag:
	var bag := Bag.new()
	bag.put(model(SIGNPOST), Transform3D.IDENTITY)
	var big := Basis.from_scale(Vector3.ONE * SIGN_SCALE)
	var high: float = number("board_top_m", 2.5)
	for board: Dictionary in row["boards"]:
		var way: Dictionary = board_way(row["at"], row["turn"], Vector2(board["to"][0], board["to"][1]))
		var side: float = way["side"]
		var pose := Transform3D(Basis(Vector3.UP, way["turn"]), Vector3.UP * high) * Transform3D(Basis.IDENTITY, Vector3(side * 0.3, 0, 0.13))
		bag.put(model(ARROW), pose * Transform3D(big * Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3.ZERO))
		bag.put(words(board["words"], number("board_words_m", 0.4), 1.5), pose * Transform3D(Basis.IDENTITY, Vector3(-side * 0.04, 0, 0.05)))
		high -= number("board_step_m", 0.64)
	var down: String = row["down"]
	if down != "":
		var size: float = number("down_scale", 1.6)
		var pose := Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(size * 0.45, 2.1, 0.0))
		bag.put(model(BLADE), pose)
		var step: float = 1.4 / down.length()
		for k: int in down.length():
			bag.put(words(down[k], minf(step * 1.15, 0.45), 0.36), pose * Transform3D(Basis.IDENTITY, Vector3(0, 0.7 - step * (k + 0.5), 0.054)))
	return bag


## Everything one row shows.
static func look(row: Dictionary) -> Bag:
	match row["kind"]:
		SIGN:
			return sign_board(row["picture"], row["words"])
		SIGNPOST:
			return signpost(row)
	return model(row["kind"])


## A cable drooping from one point to another, lowest in the middle.
static func cable_point(from: Vector3, to: Vector3, sag_m: float, t: float) -> Vector3:
	return from.lerp(to, t) + Vector3.DOWN * sag_m * 4.0 * t * (1.0 - t)


static func cable(from: Vector3, to: Vector3, sag_m: float, radius_m: float) -> Bag:
	var bag := Bag.new()
	var along: Vector3 = to - from
	var side: Vector3 = Vector3(-along.z, 0, along.x).normalized()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var index := PackedInt32Array()
	for step: int in CABLE_STEPS + 1:
		var t: float = float(step) / CABLE_STEPS
		var way: Vector3 = (along + Vector3.DOWN * sag_m * 4.0 * (1.0 - 2.0 * t)).normalized()
		var up: Vector3 = side.cross(way)
		for k: int in CABLE_SIDES:
			var out: Vector3 = side * cos(TAU * k / CABLE_SIDES) + up * sin(TAU * k / CABLE_SIDES)
			verts.append(cable_point(from, to, sag_m, t) + out * radius_m)
			norms.append(out)
			if step < CABLE_STEPS:
				var a: int = step * CABLE_SIDES + k
				var b: int = step * CABLE_SIDES + (k + 1) % CABLE_SIDES
				index.append_array([a, a + CABLE_SIDES, b, b, a + CABLE_SIDES, b + CABLE_SIDES])
	bag.add(verts, norms, index, Color(CABLE, 0.0))
	return bag


## Little cloth flags along a cable, in the three colors of the market awnings.
static func pennants(from: Vector3, to: Vector3, sag_m: float) -> Bag:
	var bag := Bag.new()
	var gap: float = number("pennant_gap_m", 0.62)
	var count: int = int((to - from).length() / gap) - 1
	for k: int in count:
		var mid: float = (k + 1.0) / (count + 1.0)
		var half: float = gap * 0.34 / (to - from).length()
		var a: Vector3 = cable_point(from, to, sag_m, mid - half)
		var b: Vector3 = cable_point(from, to, sag_m, mid + half)
		var tip: Vector3 = (a + b) * 0.5 + Vector3.DOWN * gap * 0.72
		var out: Vector3 = (b - a).cross(tip - a).normalized()
		var color := Color(PENNANTS[k % PENNANTS.size()], 0.0)
		bag.add(PackedVector3Array([a, b, tip]), PackedVector3Array([-out, -out, -out]), PackedInt32Array([0, 1, 2]), color)
		bag.add(PackedVector3Array([a, b, tip]), PackedVector3Array([out, out, out]), PackedInt32Array([0, 2, 1]), color)
	return bag


## Paper lanterns hanging from a cable.
static func lanterns(from: Vector3, to: Vector3, sag_m: float) -> Bag:
	var bag := Bag.new()
	var count: int = int((to - from).length() / number("lantern_gap_m", 2.1))
	for k: int in count:
		bag.put(model(LANTERN), Transform3D(Basis(Vector3.UP, k).scaled(Vector3.ONE * number("lantern_scale", 1.25)), cable_point(from, to, sag_m, (k + 0.5) / count)))
	return bag


## One material for the whole kit, so a merged part of the map is one draw. What hangs or
## stands between the camera and the player dithers away, like every other tall thing.
static func material() -> ShaderMaterial:
	if _material == null:
		OccluderFade.ensure_globals()
		var shader := Shader.new()
		shader.code = """shader_type spatial;
render_mode specular_disabled;
#include "res://assets/shaders/occluder_fade.gdshaderinc"
uniform float glow = 0.0;
uniform vec3 glow_tint = vec3(1.0, 0.66, 0.32);
vec3 linear(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
void fragment() {
	// Only the camera's own pass, so a cut piece still throws its whole shadow.
	if (dot(normalize(INV_VIEW_MATRIX[2].xyz), oos_fade_axis) > 0.999
			&& oos_fade_cut((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = linear(COLOR.rgb);
	ROUGHNESS = 0.9;
	EMISSION = ALBEDO * glow_tint * COLOR.a * glow;
}
"""
		_material = ShaderMaterial.new()
		_material.shader = shader
	return _material


func _ready() -> void:
	name = "StreetKit"
	build(GameState.world_seed)
	GameState.terrain_changed.connect(_refresh)
	GameState.stone_changed.connect(_refresh)
	GameState.structures_changed.connect(_refresh)
	GameState.second_changed.connect(_refresh)
	GameState.world_seed_changed.connect(func() -> void: build(GameState.world_seed), CONNECT_DEFERRED)


func _process(delta: float) -> void:
	_poll_s -= delta
	if _poll_s > 0.0:
		return
	_poll_s = RoadLamps.POLL_S
	light(RoadLamps.glow_now())
	if rover_spots.is_valid():
		look_for_rovers(rover_spots.call())


## Notes which rovers have not moved since the last look.
func look_for_rovers(spots: Array[Vector3]) -> void:
	var still: Array[Vector3] = spots.filter(func(spot: Vector3) -> bool:
		return _rovers.any(func(old: Vector3) -> bool: return old.distance_to(spot) < 0.05))
	_rovers = spots
	if still != _parked:
		_parked = still
		_refresh()


static func light(on: bool) -> void:
	material().set_shader_parameter("glow", number("glow_night", 2.2) if on else number("glow_day", 0.25))


func build(world_seed: int) -> void:
	placed = standing(world_seed)
	spans.clear()
	_by_cell.clear()
	var no_dig: Dictionary[Vector2i, int] = {}
	var heights: Dictionary[Vector2i, float] = {}
	var poles_at: Dictionary[Vector2, int] = {}
	for k: int in placed.size():
		var row: Dictionary = placed[k]
		var at: Vector2 = row["at"]
		if row["kind"] == POLE:
			poles_at[at] = k
		row["pose"] = Transform3D(Basis(Vector3.UP, row["turn"]), Vector3(at.x, RoadSurface.ground_m(at, no_dig, heights), at.y))
		for cell: Vector2i in cells(footprint(row)):
			_by_cell.get_or_add(cell, []).append(k)
	for line: Dictionary in lines():
		var poles: Array[Vector2] = line["poles"]
		for k: int in poles.size() - 1:
			if poles_at.has(poles[k]) and poles_at.has(poles[k + 1]):
				spans.append({"from": poles_at[poles[k]], "to": poles_at[poles[k + 1]], "pennants": line["pennants"],
						"lanterns": line["lanterns"]})
	shown.clear()
	shown_spans.clear()
	_refresh()


## Hides what a player has dug, built, planted or parked on, and hangs no cable over a building.
func _refresh() -> void:
	var now: Array[bool] = []
	now.resize(placed.size())
	now.fill(true)
	var built: Dictionary[Vector2i, bool] = {}
	for origin: Vector2i in GameState.structures:
		var rec: Dictionary = GameState.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, str(rec.get("kind", "")), int(rec.get("rot", 0))):
			built[cell] = true
	for cell: Vector2i in Structures.Lots.cells():
		built[cell] = true
	var kept: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in PingCase.pod_cells(PingCase.of(GameState.second_state)) + NanaCase.kept_cells(NanaCase.of(GameState.second_state)):
		kept[cell] = true
	for work: Dictionary in [GameState.dug, GameState.stone_pieces, GameState.Castles.clearing(), GameState.Shoes.clearing(), built, kept]:
		for cell: Vector2i in _by_cell:
			if work.has(cell):
				for k: int in _by_cell[cell]:
					now[k] = false
	for spot: Vector3 in _parked:
		var reach := Rect2(Vector2(spot.x, spot.y) - Vector2.ONE * spot.z, Vector2.ONE * spot.z * 2.0)
		for cell: Vector2i in cells(reach):
			for k: int in _by_cell.get(cell, []):
				now[k] = now[k] and not footprint(placed[k]).intersects(reach)
	var hung: Array[bool] = []
	for span: Dictionary in spans:
		hung.append(now[span["from"]] and now[span["to"]] and not _passes(span, built))
	if now == shown and hung == shown_spans:
		return
	var stale: Dictionary[Vector2i, bool] = {}
	for k: int in placed.size():
		if shown.is_empty() or shown[k] != now[k]:
			stale[_zone(k)] = true
	for k: int in spans.size():
		if shown_spans.is_empty() or shown_spans[k] != hung[k]:
			stale[_zone(spans[k]["from"])] = true
	if shown.is_empty():
		for zone: Vector2i in _zones:
			stale[zone] = true
	shown = now
	shown_spans = hung
	_draw(stale)


func _passes(span: Dictionary, built: Dictionary[Vector2i, bool]) -> bool:
	if built.is_empty():
		return false
	var from: Vector2 = placed[span["from"]]["at"]
	var to: Vector2 = placed[span["to"]]["at"]
	var steps: int = ceili(from.distance_to(to) * 2.0)
	for k: int in steps + 1:
		if built.has(Terrain.cell_at(from.lerp(to, float(k) / steps))):
			return true
	return false


## The ends of the three cables of a span, each {from, to, sag}.
func cables(span: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var from: Transform3D = placed[span["from"]]["pose"]
	var to: Transform3D = placed[span["to"]]["pose"]
	# A line that turns back on itself would cross its own cables.
	var flip: bool = from.basis.x.dot(to.basis.x) < 0.0
	for k: int in CAPS.size():
		var a: Vector3 = from * CAPS[k]
		var b: Vector3 = to * CAPS[CAPS.size() - 1 - k if flip else k]
		out.append({"from": a, "to": b, "sag": minf(a.distance_to(b) * number("sag", 0.07), number("sag_most_m", 0.5)) * (1.0 + 0.12 * k)})
	return out


## The part of the map row `k` is drawn with.
func _zone(k: int) -> Vector2i:
	return Vector2i((Vector2(placed[k]["at"]) / number("zone_m", 48.0)).floor())


## Merges the stale parts of the map again.
func _draw(stale: Dictionary[Vector2i, bool]) -> void:
	var bags: Dictionary[Vector2i, Bag] = {}
	for k: int in placed.size():
		if shown[k] and stale.has(_zone(k)):
			bags.get_or_add(_zone(k), Bag.new()).put(look(placed[k]), placed[k]["pose"])
	for k: int in spans.size():
		var zone: Vector2i = _zone(spans[k]["from"])
		if shown_spans[k] and stale.has(zone):
			var bag: Bag = bags[zone]
			var lines: Array[Dictionary] = cables(spans[k])
			for line: Dictionary in lines:
				bag.put(cable(line["from"], line["to"], line["sag"], number("cable_radius_m", 0.022)), Transform3D.IDENTITY)
			if spans[k]["pennants"]:
				bag.put(pennants(lines[0]["from"], lines[0]["to"], lines[0]["sag"]), Transform3D.IDENTITY)
			if spans[k]["lanterns"]:
				bag.put(lanterns(lines[1]["from"], lines[1]["to"], lines[1]["sag"]), Transform3D.IDENTITY)
	for zone: Vector2i in stale:
		if not bags.has(zone):
			if _zones.has(zone):
				_zones[zone].queue_free()
				_zones.erase(zone)
			continue
		if not _zones.has(zone):
			_zones[zone] = MeshInstance3D.new()
			add_child(_zones[zone])
		_zones[zone].mesh = bags[zone].mesh()
	light(RoadLamps.glow_now())
