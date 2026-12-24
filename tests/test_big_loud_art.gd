extends RefCounted
## Slice 499: BIG LOUD and Asterisk are modelled, keep every size and word the quest uses,
## and fall back to simple clay bodies when a model is missing, damaged or lacks a part.

const MOST_SURFACES: int = 60
## Paths no body can be read from: nothing there, and something that is not a model.
const BAD: Array[String] = [
	"res://assets/voxels_cute/nobody.glb",
	"res://data/slam_cards.json"]


func test_the_models_are_whole_and_within_budget() -> String:
	for job: Array in [[BigLoud.model_path, BigLoud.PARTS, 45000, 2.0], [Asterisk.model_path, Asterisk.NEEDED, 25000, 1.0]]:
		var needed: Array[String] = []
		needed.assign(job[1])
		var found: Dictionary = TadahArt.parts(job[0], needed)
		if found.is_empty():
			return "%s lacks a part." % job[0]
		var triangles: int = 0
		var surfaces: int = 0
		for part: String in found:
			var mesh: Mesh = found[part]["mesh"]
			triangles += mesh.get_faces().size() / 3
			surfaces += mesh.get_surface_count()
		if triangles > job[2] or surfaces > MOST_SURFACES:
			return "%s: %d triangles in %d surfaces." % [job[0], triangles, surfaces]
		# An exported game has only the imported scene, so the source file is weighed where it exists.
		if FileAccess.file_exists(job[0]):
			var megabytes: float = FileAccess.get_file_as_bytes(job[0]).size() / 1000000.0
			if megabytes > job[3]:
				return "%s: %.2f MB." % [job[0], megabytes]
		# All of it but one part is still not a model anybody may use.
		needed.append("nope")
		if not TadahArt.parts(job[0], needed).is_empty():
			return "%s lacks a part, and should give nothing at all." % job[0]
	return ""


func test_the_game_shows_the_models() -> String:
	var figure := BigLoud.new()
	var bodies: Dictionary[String, Node3D] = _bodies(figure)
	var why: String = ""
	if bodies.size() != BigLoud.PARTS.size() or not bodies.has_all(BigLoud.PARTS):
		why = "Some part of BIG LOUD is not looked at here."
	var found: Dictionary = TadahArt.parts(BigLoud.model_path, BigLoud.PARTS)
	if found.is_empty():
		why = "BIG LOUD has no model."
	for part: String in bodies:
		var meshes: Array[Mesh] = _own_meshes(bodies[part])
		if why == "" and (meshes.size() != 1 or meshes[0] != found[part]["mesh"]):
			why = "BIG LOUD's %s is not the model's." % part
	figure.free()
	var town := _penned()
	var goat := town.get_node_or_null("GoatPen/Goat") as Node3D
	if why == "" and goat == null:
		why = "There is no goat in the pen."
	elif why == "" and (not goat is Asterisk or absf(goat.position.y - 0.08) > 0.001):
		why = "The modelled goat should stand on the pen's floor."
	_free_town(town)
	return why


## Every part of the figure that may be a model's, by the model's name for it.
func _bodies(figure: BigLoud) -> Dictionary[String, Node3D]:
	var bodies: Dictionary[String, Node3D] = {"face": figure._face, "sign": figure._sign}
	for i: int in 6:
		bodies["leg_%d" % i] = figure._legs[i]
	for i: int in LoudCase.PANEL_STAGES.size():
		bodies["panel_" + LoudCase.PANEL_STAGES[i]] = figure._panels[i]
	return bodies


func _own_meshes(body: Node3D) -> Array[Mesh]:
	var meshes: Array[Mesh] = []
	for piece: Node in body.get_children():
		if piece is MeshInstance3D:
			meshes.append((piece as MeshInstance3D).mesh)
	return meshes


## The horn's lip is the start of the 1 m mark, and the claim duel measures the tall figure.
func test_the_figure_keeps_the_sizes_the_quest_measures() -> String:
	var figure := BigLoud.new()
	figure.pose("", 0.0)
	var why: String = ""
	var body: AABB = _box(figure._face)
	if absf(body.end.z - BigLoud.FACE_M) > 0.06:
		why = "The horn's lip is %.2f m in front of the middle." % body.end.z
	elif absf(body.end.y - LoudCase.num("tall_m")) > 0.1 or absf(body.position.x) > 2.06 or body.end.x > 2.06:
		why = "The frame has another size: %s." % body
	for i: int in figure._legs.size():
		var foot: AABB = _box(figure._legs[i])
		var home := Vector2(BigLoud.LEG_X[i / 2], BigLoud.LEG_Z[i % 2]) * BigLoud.UNIT
		var middle := Vector2(foot.get_center().x, foot.get_center().z)
		if why == "" and (absf(foot.position.y) > 0.03 or middle.distance_to(home) > 0.25):
			why = "Leg %d is not under its own corner." % i
	# Nothing modelled may stand in front of the painted words.
	for board: Node3D in figure._panels + [figure._sign]:
		var words := board.find_children("*", "Label3D", true, false)[0] as Label3D
		if why == "" and _box(board).get_center().length() > 0.15:
			why = "%s hangs away from its words." % board.name
		for piece: MeshInstance3D in board.find_children("*", "MeshInstance3D", true, false):
			for point: Vector3 in piece.mesh.get_faces():
				if why == "" and point.z > words.position.z and absf(point.x) < words.width * words.pixel_size * 0.45 and absf(point.y) < 0.3:
					why = "%s covers its words." % board.name
	figure.free()
	return why


func test_a_bad_model_leaves_the_simple_bodies() -> String:
	var loud: String = BigLoud.model_path
	var goat: String = Asterisk.model_path
	var why: String = ""
	for i: int in BAD.size() + 1:
		# Last, each other's model: there and readable, but without the parts.
		BigLoud.model_path = goat if i == BAD.size() else BAD[i]
		Asterisk.model_path = loud if i == BAD.size() else BAD[i]
		var figure := BigLoud.new()
		figure.pose("checked", 0.0)
		var box: AABB = _box(figure._face)
		if box.size.y < 4.0 or figure._legs.size() != 6 or figure._panels[0].visible or _box(figure._legs[5]).size.y < 3.0:
			why = "BIG LOUD should be drawn in clay without its model."
		var bodies: Dictionary[String, Node3D] = _bodies(figure)
		for part: String in bodies:
			var meshes: Array[Mesh] = _own_meshes(bodies[part])
			if meshes.is_empty() or not meshes[0].resource_path.is_empty():
				why = "BIG LOUD's %s should be clay without its model." % part
		figure.free()
		var town := _penned()
		var simple: Node3D = town.find_child("Goat", true, false)
		if simple == null or simple is Asterisk or simple.get_child_count() < 10:
			why = "The simple goat should be back in its pen."
		_free_town(town)
	BigLoud.model_path = loud
	Asterisk.model_path = goat
	return why


func test_the_goat_blinks_and_stands_still_when_asked() -> String:
	var goat: Asterisk = Asterisk.build()
	if goat == null:
		return "The goat has no model."
	var tree := Engine.get_main_loop() as SceneTree
	var before: bool = GameSettings.reduced_effects()
	var why: String = ""
	GameSettings.set_reduced_effects(false)
	tree.root.add_child(goat)
	# The head turns on its neck, not on a point down by the hooves.
	if goat._nodes["head"].position.y < 1.0 or absf(_box(goat._nodes["head"]).position.y) > 0.6:
		why = "Its head should turn on its neck."
	goat.pose(CastArt.BLINK_EVERY_S - CastArt.BLINK_S * 0.5)
	if goat._nodes["eyes"].visible or not goat._nodes["eyes_shut"].visible:
		why = "Its eyes should shut for a blink."
	goat.pose(Asterisk.LOOK_EVERY_S - Asterisk.LOOK_S * 0.5)
	if goat._nodes["head"].rotation.y < 0.2 or not goat.is_processing():
		why = "It should look round now and then."
	GameSettings.set_reduced_effects(true)
	if goat.is_processing() or absf(goat._nodes["head"].rotation.y) > 0.01 or not goat._nodes["eyes"].visible:
		why = "With reduced effects it should stand still, eyes open."
	GameSettings.set_reduced_effects(before)
	goat.free()
	return why


## A town with nothing in it but the goat's pen.
func _penned() -> HullabalooTown:
	var town := HullabalooTown.new()
	town._pen(Vector2.ZERO)
	return town


## The window, its pointer and its labels only join the town along with the field house, so here
## they have to be freed by hand.
func _free_town(town: HullabalooTown) -> void:
	town.window._pointer.free()
	town.window._labels.free()
	town.window.free()
	town.free()


## Every mesh under `node`, boxed in `node`'s own meters. Boards that hang on it count too.
func _box(node: Node3D) -> AABB:
	var all := AABB()
	for piece: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var up: Node3D = piece
		while up != node:
			at = up.transform * at
			up = up.get_parent() as Node3D
		var box: AABB = at * piece.mesh.get_aabb()
		all = box if all.size == Vector3.ZERO else all.merge(box)
	return all
