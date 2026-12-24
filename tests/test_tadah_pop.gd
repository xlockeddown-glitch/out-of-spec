extends RefCounted
## Slice 505: Ta-Dah is modelled in the cute look. It keeps every solid where it was, leaves the walkways
## flat and the finds in the open, stays within its budget, and goes back to its plain shapes one piece at
## a time when a model is missing or lacks a part.

const LOOK_FILE: String = "res://scripts/world/cute_look.gd"
## The most triangles each model may have, all its parts together.
const MOST: Dictionary[String, int] = {
	"homes": 75000, "gantry": 15000, "stall": 15000, "signs": 24000, "yard": 25000, "heap": 15000, "wall": 30000,
	"ground": 15000, "rocks": 15000, "house": 15000}
const MOST_MB: float = 6.0
const MORE_TRIANGLES: int = 150000
const MORE_SURFACES: int = 60
## What lies on the ground may be this high where people walk.
const FLAT_M: float = 0.0505
const HEAD_M: float = 1.6
## Things that stand in a solid of their own: how far a shape may lean out of it, below head height. The
## awning over a door and the seats round a parasol always did.
const LEAN_M: Dictionary[String, float] = {"Home": 0.6, "Gantry": 0.35, "Parasol": 0.75, "Crate": 0.25, "ReturnsMountain": 0.75}
const MARK: String = "[PLACEHOLDER] "
const MOST_SIGNS: int = 6
## The fewest plain shapes each piece of the town is made of when it has no model.
const LEAST_PLAIN: Dictionary[String, int] = {
	"homes": 50, "gantry": 18, "stall": 25, "signs": 60, "yard": 30, "heap": 30, "wall": 150, "ground": 28, "rocks": 80, "house": 9}
## The loose pieces of the modelled floor, and the fewest that must be left.
const LEAST_LOOSE: Dictionary[String, int] = {"Pebbles": 30, "Craterlet": 25, "Tuft": 30}


func test_the_models_are_whole_and_within_budget() -> String:
	if not CuteLook.enabled():
		return ""
	var megabytes: float = 0.0
	for title: String in HullabalooTown.MODELS:
		var found: Dictionary = HullabalooTown.model(title)
		if found.is_empty():
			return "The model %s is missing or lacks a part." % title
		var triangles: int = 0
		for part: String in found:
			triangles += (found[part]["mesh"] as Mesh).get_faces().size() / 3
		if triangles > MOST[title]:
			return "%s has %d triangles." % [title, triangles]
		# An exported game has only the imported scene, so the source file is weighed where it exists.
		var path: String = HullabalooTown.model_path % title
		if FileAccess.file_exists(path):
			megabytes += FileAccess.get_file_as_bytes(path).size() / 1000000.0
	return "" if megabytes <= MOST_MB else "The models weigh %.1f MB." % megabytes


## The cute look shows the models, and the plain look none of them.
func test_the_town_shows_the_models() -> String:
	var town: HullabalooTown = _town()
	var shown: Dictionary[Mesh, bool] = {}
	for piece: GeometryInstance3D in town.find_children("*", "GeometryInstance3D", true, false):
		if _mesh(piece) != null:
			shown[_mesh(piece)] = true
	var why: String = ""
	if not CuteLook.enabled():
		for mesh: Mesh in shown:
			if mesh.resource_path.contains("tadah_"):
				why = "The plain look shows %s." % mesh.resource_path
	else:
		for title: String in HullabalooTown.MODELS:
			var found: Dictionary = HullabalooTown.model(title)
			for part: String in HullabalooTown.MODELS[title]:
				if why == "" and (found.is_empty() or not shown.has(found[part]["mesh"])):
					why = "The town does not show %s of %s." % [part, title]
	for kept: String in ["Road", "Gantry/Horn", "Mars", "Ground", "TownFloor"]:
		if town.get_node_or_null(kept) == null:
			why = "%s is gone." % kept
	town.get_parent().free()
	return why


## Both looks have the same solids, and the cute town costs little more than the plain one.
func test_both_looks_have_the_same_solids() -> String:
	var plain: Array = _in_look(0, func() -> Array: return _solids_and_cost())
	var cute: Array = _in_look(1, func() -> Array: return _solids_and_cost())
	if plain[0].size() < 30 or plain[0] != cute[0]:
		return "The cute town has %d solids and the plain one %d, or some of them moved." % [cute[0].size(), plain[0].size()]
	if cute[1] > plain[1] + MORE_TRIANGLES or cute[2] > plain[2] + MORE_SURFACES:
		return "The cute town draws %d triangles in %d surfaces, and the plain one %d in %d." % [cute[1], cute[2], plain[1], plain[2]]
	return ""


## Every model alone can be lost: its piece of the town goes back to plain shapes, and the rest stay.
func test_a_bad_model_leaves_the_plain_shapes() -> String:
	if not CuteLook.enabled():
		return ""
	var whole: Array = _solids_and_cost()
	var why: String = ""
	for title: String in HullabalooTown.MODELS:
		var path: String = HullabalooTown.model_path % title
		var found: Dictionary = HullabalooTown.model(title)
		if found.is_empty():
			return "%s should be whole before it is broken." % title
		var part: String = HullabalooTown.MODELS[title][-1]
		var lacking: Dictionary = found.duplicate()
		lacking.erase(part)
		TadahArt._read[path] = lacking
		var town: HullabalooTown = _town()
		var had: Array = HullabalooTown.MODELS[title].map(func(name: String) -> Mesh: return found[name]["mesh"])
		var pieces: int = 0
		for piece: GeometryInstance3D in town.find_children("*", "GeometryInstance3D", true, false):
			pieces += 1
			if _mesh(piece) in had:
				why = "Without its %s, %s should not be shown at all." % [part, title]
		if _solids(town) != whole[0] or pieces < 100:
			why = "Without %s the town should keep its solids and its shapes." % title
		town.get_parent().free()
		TadahArt._read[path] = found
	var before: String = HullabalooTown.model_path
	HullabalooTown.model_path = "res://assets/voxels_cute/nobody_%s.glb"
	var bare: Array = _solids_and_cost()
	HullabalooTown.model_path = before
	if why == "" and (bare[0] != whole[0] or bare[2] < whole[2]):
		why = "With no model at all the town should be built from plain shapes."
	return why


## A model that lacks a part brings back the plain shapes of its own piece of the town, each in its place, and
## nobody else's. The house has none of its own: the field house is always built from plain shapes and the
## model only goes round it, so there it is asked that the shapes stay and the model does not.
func test_each_piece_goes_back_to_its_own_plain_shapes() -> String:
	return _in_look(1, func() -> Array: return [_each_piece_alone()])[0]


func _each_piece_alone() -> String:
	var whole: Dictionary = _plain_shapes()
	var before: String = HullabalooTown.model_path
	HullabalooTown.model_path = "res://assets/voxels_cute/nobody_%s.glb"
	var bare: Dictionary = _plain_shapes()
	HullabalooTown.model_path = before
	for title: String in HullabalooTown.MODELS:
		if bare[title].size() < LEAST_PLAIN[title]:
			return "Without models %s is only %d plain shapes." % [title, bare[title].size()]
		if title == "house":
			if whole[title] != bare[title]:
				return "The field house should always have its own plain shapes."
		elif not whole[title].is_empty():
			return "With its model %s should have no plain shapes: %s." % [title, whole[title][0]]
	for title: String in HullabalooTown.MODELS:
		var path: String = HullabalooTown.model_path % title
		var found: Dictionary = HullabalooTown.model(title)
		var lacking: Dictionary = found.duplicate()
		lacking.erase(HullabalooTown.MODELS[title][-1])
		TadahArt._read[path] = lacking
		var now: Dictionary = _plain_shapes()
		TadahArt._read[path] = found
		for other: String in HullabalooTown.MODELS:
			if now[other] != (bare[other] if other == title else whole[other]):
				return "Without a whole %s, %s has %d plain shapes, not its own %d." % [title, other, now[other].size(),
						(bare[other] if other == title else whole[other]).size()]
	return ""


## Everyone gets the same models, so nobody may change them.
func test_the_models_cannot_be_changed() -> String:
	if not CuteLook.enabled():
		return ""
	for title: String in HullabalooTown.MODELS:
		var found: Dictionary = HullabalooTown.model(title)
		if not found.is_read_only():
			return "Anyone could change %s." % title
		for part: String in found:
			if not (found[part] as Dictionary).is_read_only():
				return "Anyone could change the %s of %s." % [part, title]
	return ""


## No pebble, small crater or tuft touches the pad, a place, a person or what they read, a find, or the road
## as far as BIG LOUD walks. Every corner of every one is measured.
func test_loose_pieces_keep_clear() -> String:
	return _in_look(1, func() -> Array: return [_loose_pieces()])[0]


func _loose_pieces() -> String:
	var kept: Dictionary[String, Vector3] = {}  # right, away, and how far round it must be clear
	var ring := func(title: String, at: Vector2, radius: float) -> void: kept[title] = Vector3(at.x, at.y, radius)
	# The hub's own list: people, signs, places and where the arrivals stand. It is in the scene's directions.
	var hub := HullabalooHub.new()
	var spots: Dictionary[String, Vector3] = hub._spots()
	for title: String in spots:
		var at: Vector3 = spots[title].rotated(Vector3.UP, -deg_to_rad(HullabalooTown.TURN_DEG))
		ring.call(title, Vector2(at.x, -at.z), 0.6)
	hub.free()
	for title: String in ["Pru", "Fizz", "Otto", "Board", "Console", "Bench", "FieldHouse"]:
		if not kept.has(title):
			return "The hub no longer says where %s is." % title
	for title: String in HullabalooHub.PLACES:
		ring.call("place " + title, HullabalooHub.PLACES[title], {"FieldHouse": 3.35, "Junk": 2.7, "Goat": 2.7}.get(title, 1.7))
	for home: Array in HullabalooTown.HOMES:
		ring.call("home " + str(home[2]), home[0], 1.75)
	ring.call("shuttle pad", HullabalooHub.PAD_AT, MoonLook.CUTE_PAD_RADIUS_M)
	ring.call("Brag Shelf", ReturnsMountain.SHELF_AT, ReturnsMountain.SHELF_SIZE.x * 0.5)
	for i: int in ReturnsMountain.STANDS.size():
		var stand: Vector3 = ReturnsMountain.STANDS[i]
		ring.call("find %d" % (i + 1), HullabalooHub.PLACES["Junk"] + Vector2(stand.x, -stand.z), 0.58)
	for deg: int in range(int(BigLoud.FROM_DEG), int(BigLoud.TO_DEG) + 1, 3):
		ring.call("BIG LOUD at %d" % deg, BigLoud.spot_at(deg), 2.0)
	var town: HullabalooTown = _town()
	var why: String = ""
	for title: String in LEAST_LOOSE:
		var many: int = (town.crowds.get(title, []) as Array).size()
		if many < LEAST_LOOSE[title]:
			why = "Only %d %s are left." % [many, title]
		for point: Vector3 in _points(town.get_node_or_null(title) as GeometryInstance3D):
			for near: String in kept:
				var gap: float = Vector2(point.x - kept[near].x, -point.z - kept[near].y).length()
				if why == "" and gap < kept[near].z:
					why = "%s at %.1f, %.1f lies %.2f m from the middle of %s." % [title, point.x, -point.z, gap, near]
	town.get_parent().free()
	return why


## Nothing on the road, the ways out or the rest of the floor is high enough to walk into.
func test_the_walkways_are_flat() -> String:
	var town: HullabalooTown = _town()
	var why: String = ""
	var seen: int = 0
	for title: String in ["Road", "Plaza", "Way", "Steps", "Craterlet", "Pebbles", "Tuft"]:
		var piece := town.get_node_or_null(title) as GeometryInstance3D
		for point: Vector3 in _points(piece):
			var out: float = Vector2(point.x, point.z).length()
			if out > HullabalooTown.WALL_M - 0.6 and not _in_a_gate(point):
				continue
			seen += 1
			# A tuft is grass: it may be as high as it likes, but not on the road or in a gate.
			if title == "Tuft" and out > HullabalooTown.ROAD_M.y and not _in_a_gate(point):
				continue
			if point.y > FLAT_M:
				why = "%s stands %.2f m high at %.1f, %.1f." % [title, point.y, point.x, -point.z]
	town.get_parent().free()
	return why if why != "" or seen > 100 else "Nothing of the floor was measured."


## Nobody walks through a wall: what stands in a solid leans out of it only as far as it always did.
func test_things_stay_in_their_solids() -> String:
	var town: HullabalooTown = _town()
	var why: String = ""
	var seen: int = 0
	for group: Node in town.get_children():
		var title: String = String(group.name).rstrip("0123456789")
		if not LEAN_M.has(title):
			continue
		seen += 1
		var solid: float = _solid_at(town, (group as Node3D).position)
		if solid <= 0.0:
			why = "%s has no solid at its spot." % group.name
			continue
		var most: float = 0.0
		for piece: Node in group.find_children("*", "GeometryInstance3D", true, false):
			for point: Vector3 in _points(piece as GeometryInstance3D, group):
				if point.y > 0.3 and point.y < HEAD_M:
					most = maxf(most, Vector2(point.x, point.z).length())
		if most > solid + LEAN_M[title]:
			why = "%s reaches out %.2f m, and its solid %.2f m." % [group.name, most, solid]
	town.get_parent().free()
	return why if why != "" or seen == 17 else "Only %d things were measured." % seen


## The radius of the round solid that stands at `at` in the town, or 0 if there is none.
func _solid_at(town: HullabalooTown, at: Vector3) -> float:
	for body: Node in town.get_children():
		if not body is StaticBody3D or Vector2(body.position.x - at.x, body.position.z - at.z).length() > 0.01:
			continue
		for hull: Node in body.get_children():
			if hull is CollisionShape3D and hull.shape is CylinderShape3D:
				return hull.shape.radius
	return 0.0


## The six finds of the day lie round the heap: none of it may cover them, or hang between them and the camera.
func test_the_finds_lie_in_the_open() -> String:
	var town: HullabalooTown = _town()
	var heap: Node3D = town.get_node(^"ReturnsMountain")
	var to_camera := Vector3(0.0, sin(deg_to_rad(35.0)), cos(deg_to_rad(35.0)))
	var why: String = ""
	for piece: Node in heap.find_children("*", "MeshInstance3D", true, false):
		var points: PackedVector3Array = _points(piece as MeshInstance3D, heap)
		for i: int in ReturnsMountain.STANDS.size():
			var middle: Vector3 = ReturnsMountain.STANDS[i] + Vector3.UP * 0.5
			for j: int in range(0, points.size(), 3):
				if why == "" and Geometry3D.segment_intersects_triangle(middle, middle + to_camera * 12.0, points[j], points[j + 1], points[j + 2]) != null:
					why = "%s hides find %d." % [piece.name, i + 1]
	town.get_parent().free()
	return why


## Nor may anything else in the town: pebbles, parasols, the stall, houses, crates, signs, flags or lamps.
func test_nothing_in_town_hides_a_find() -> String:
	var town: HullabalooTown = _town()
	var heap: Node3D = town.get_node(^"ReturnsMountain")
	var to_camera := Vector3(0.0, sin(deg_to_rad(35.0)), cos(deg_to_rad(35.0))) * 24.0
	var why: String = ""
	var seen: Dictionary[String, bool] = {}
	for piece: Node in town.find_children("*", "GeometryInstance3D", true, false):
		if heap.is_ancestor_of(piece) or _mesh(piece as GeometryInstance3D) == null:
			continue
		var top: Node = piece
		while top.get_parent() != town:
			top = top.get_parent()
		seen[String(top.name).rstrip("0123456789")] = true
		var points: PackedVector3Array = _points(piece as GeometryInstance3D)
		for i: int in ReturnsMountain.STANDS.size():
			for side: float in [-0.3, 0.0, 0.3]:
				var from: Vector3 = heap.position + ReturnsMountain.STANDS[i] + Vector3(side, 0.5, 0.0)
				for j: int in range(0, points.size(), 3):
					# The ray goes straight to the camera, so most triangles are off to one side.
					if (points[j].x < from.x and points[j + 1].x < from.x and points[j + 2].x < from.x) \
							or (points[j].x > from.x and points[j + 1].x > from.x and points[j + 2].x > from.x):
						continue
					if why == "" and Geometry3D.segment_intersects_triangle(from, from + to_camera, points[j], points[j + 1], points[j + 2]) != null:
						why = "%s hides find %d." % [town.get_path_to(piece), i + 1]
	town.get_parent().free()
	for title: String in ["Parasol", "Stall", "Home", "Billboard", "TownSign", "Crate", "Footnotes"] + (["Pebbles", "WallSign"] if CuteLook.enabled() else []):
		if why == "" and not seen.has(title):
			why = "%s was not measured." % title
	return why


## The flags follow the edition the player printed, all of them.
func test_the_flags_follow_the_edition() -> String:
	var town: HullabalooTown = _town()
	var before: Array[Color] = []
	var why: String = ""
	var flags: Array[Node] = []
	for i: int in 4:
		if CuteLook.enabled():
			var flag := town.get_node_or_null("Flags%d" % i) as MeshInstance3D
			if flag == null or flag.mesh.get_faces().size() < 30:
				why = "The flags of color %d are missing." % i
			elif not flag in town.window._banners:
				why = "The edition does not know the flags of color %d." % i
	flags.assign(town.window._banners)
	for flag: MeshInstance3D in flags:
		before.append((flag.material_override as StandardMaterial3D).albedo_color)
	town.window.refresh({"knob": {"stage": "chosen", "edition": "plain"}}, 0.0, true)
	for i: int in flags.size():
		var now: Color = ((flags[i] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color
		if why == "" and before[i] != HullabalooTown.CREAM and now == before[i]:
			why = "%s keeps its color in the plain edition." % flags[i].name
	# Each edition has a color of its own for every flag, also when it is the second or third of the day.
	for edition: String in ["plain", "festival", "plain", "", "festival"]:
		town.window.refresh({"knob": {"stage": "chosen", "edition": edition}} if edition != "" else {}, 0.0, true)
		for i: int in flags.size():
			var now: Color = ((flags[i] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color
			var want: Color = before[i]
			if edition == "plain":
				want = want.lerp(HullabalooTown.CREAM, 0.68)
			elif edition == "festival":
				want = want.lightened(0.22)
			if why == "" and not now.is_equal_approx(want):
				why = "%s is %s in the edition '%s', not %s." % [flags[i].name, now.to_html(), edition, want.to_html()]
	town.get_parent().free()
	return why if why != "" or flags.size() >= 4 else "There are no flags."


## The new signs are few, marked as not final, shown without the mark, and fit their boards.
func test_the_small_signs() -> String:
	var said: Array = DataManager.get_value(Hullabaloo.TABLE, "signs", [])
	if said.is_empty() or said.size() > MOST_SIGNS or said.size() != HullabalooTown.WALL_SIGNS.size():
		return "There are %d small signs." % said.size()
	# The game takes the mark off as it reads the file, so the file itself is asked.
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hullabaloo.json"))
	for line: String in file["signs"]:
		if not line.begins_with(MARK) or line.count("*") != 2:
			return "'%s' should be marked, and own up to something." % line
	var town: HullabalooTown = _town()
	var why: String = ""
	var shown: int = 0
	for group: Node in town.get_children():
		if not String(group.name).begins_with("WallSign"):
			continue
		var words := group.find_children("*", "Label3D", true, false)[0] as Label3D
		var font: Font = words.font if words.font != null else ThemeDB.fallback_font
		if words.text.contains("[") or not words.text in said:
			why = "A sign says '%s'." % words.text
		for line: String in words.text.split("\n"):
			if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, words.font_size).x > words.width:
				why = "'%s' does not fit its board." % line
		shown += 1
	town.get_parent().free()
	if why == "" and shown != (said.size() if CuteLook.enabled() else 0):
		why = "%d small signs are up." % shown
	return why


# --- Helpers ----------------------------------------------------------------------

## A town of its own, out of the tree. Free its parent.
func _town() -> HullabalooTown:
	return HullabalooTown.build(Node3D.new())


func _in_look(cute: int, work: Callable) -> Array:
	var look: GDScript = load(LOOK_FILE) as GDScript
	var was: int = look.get(&"_forced")
	look.set(&"_forced", cute)
	var answer: Array = work.call()
	look.set(&"_forced", was)
	return answer


## [the solids, triangles, surfaces] of a whole town.
func _solids_and_cost() -> Array:
	var town: HullabalooTown = _town()
	var triangles: int = 0
	var surfaces: int = 0
	for piece: GeometryInstance3D in town.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = _mesh(piece)
		if mesh == null:
			continue
		var many: int = (piece as MultiMeshInstance3D).multimesh.instance_count if piece is MultiMeshInstance3D else 1
		triangles += many * mesh.get_faces().size() / 3
		surfaces += mesh.get_surface_count()
	var solids: Array[String] = _solids(town)
	town.get_parent().free()
	return [solids, triangles, surfaces]


## The plain shapes of a new town, by the model that stands in for them: what each is, and where.
func _plain_shapes() -> Dictionary:
	var by_title: Dictionary = {}
	for title: String in HullabalooTown.MODELS:
		by_title[title] = []
	var groups: Dictionary[String, String] = {"Home": "homes", "Gantry": "gantry", "Stall": "stall", "Billboard": "signs", "TownSign": "signs",
		"Parasol": "yard", "Crate": "yard", "ReturnsMountain": "heap", "Lamp": "wall", "Rock": "rocks", "FieldHouse": "house"}
	var town: HullabalooTown = _town()
	for piece: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		if not piece.mesh is PrimitiveMesh:
			continue
		var at: Transform3D = piece.transform
		var top: Node = piece
		while top.get_parent() != town:
			top = top.get_parent()
			at = (top as Node3D).transform * at
		var title: String = groups.get(String(top.name).rstrip("0123456789"), "")
		var out: float = Vector2(at.origin.x, at.origin.z).length()
		if title == "" and top == piece and piece.name != &"Mars":  # laid straight on the town's floor
			if piece.mesh is BoxMesh:
				title = "ground" if at.origin.y < 0.1 else "wall"
			elif piece.mesh is TorusMesh or (piece.mesh is CylinderMesh and is_equal_approx(at.origin.y, 0.02)):
				title = "ground"
			elif piece.mesh is SphereMesh and out > HullabalooTown.WALL_M + 1.0 and at.origin.y < 0.1:
				title = "rocks"
		if title != "":
			by_title[title].append("%s %.2v" % [piece.mesh.get_class(), at.origin])
	town.get_parent().free()
	for title: String in by_title:
		by_title[title].sort()
	return by_title


## The town's own. The field past the launch gate is held by test_footnotes.
func _solids(town: HullabalooTown) -> Array[String]:
	var all: Array[String] = []
	for hull: CollisionShape3D in town.find_children("*", "CollisionShape3D", true, false):
		var body := hull.get_parent() as Node3D
		if body.get_parent() is Footnotes:
			continue
		var size: String = ""
		if hull.shape is CylinderShape3D:
			size = "%.2f %.2f" % [(hull.shape as CylinderShape3D).radius, (hull.shape as CylinderShape3D).height]
		elif hull.shape is BoxShape3D:
			size = "%.2v" % (hull.shape as BoxShape3D).size
		all.append("%s %.2v %.2v" % [size, body.position, body.rotation])
	all.sort()
	return all


func _mesh(piece: GeometryInstance3D) -> Mesh:
	if piece is MultiMeshInstance3D:
		return (piece as MultiMeshInstance3D).multimesh.mesh
	return (piece as MeshInstance3D).mesh if piece is MeshInstance3D else null


## The corners of every triangle of `piece`, in the directions of `top`, or of the town.
func _points(piece: GeometryInstance3D, top: Node = null) -> PackedVector3Array:
	var all := PackedVector3Array()
	if piece == null or _mesh(piece) == null:
		return all
	var at := Transform3D.IDENTITY
	var up: Node = piece
	while up is Node3D and up != top and not up is HullabalooTown:
		at = (up as Node3D).transform * at
		up = up.get_parent()
	var faces: PackedVector3Array = _mesh(piece).get_faces()
	if piece is MultiMeshInstance3D:
		# The town's own list, or the field's: without a screen a MultiMesh forgets where its copies stand.
		var body: Node = piece.get_parent()
		var places: Array = body.crowds[String(piece.name)] if body is HullabalooTown \
				else (body.get_parent() as Footnotes).copies[String(body.name)]
		for place: Transform3D in places:
			all.append_array(at * place * faces)
	else:
		all = at * faces
	return all


func _in_a_gate(point: Vector3) -> bool:
	for gate: float in HullabalooTown.GATES:
		var way := Vector2.from_angle(deg_to_rad(gate))
		var at := Vector2(point.x, -point.z)
		if at.dot(way) > 0.0 and absf(at.cross(way)) < 1.4:
			return true
	return false
