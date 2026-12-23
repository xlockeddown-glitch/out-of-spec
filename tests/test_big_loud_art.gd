extends RefCounted
## Slice 499: BIG LOUD and Asterisk are modelled in the cute look, keep every size and word the quest
## uses, and fall back to their plain bodies when a model is missing, damaged or lacks a part.

const MOST_SURFACES: int = 60
## Paths no body can be read from: nothing there, and something that is not a model.
const BAD: Array[String] = [
	"res://assets/voxels_cute/nobody.glb",
	"res://data/slam_cards.json"]


func test_the_models_are_whole_and_within_budget() -> String:
	if not CuteLook.enabled():
		return ""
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
	return ""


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


func test_a_bad_model_leaves_the_plain_bodies() -> String:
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
		figure.free()
		var town := HullabalooTown.new()
		town._pen(Vector2.ZERO)
		var plain: Node3D = town.find_child("Goat", true, false)
		if plain == null or plain is Asterisk or plain.get_child_count() < 10:
			why = "The plain goat should be back in its pen."
		town.free()
	BigLoud.model_path = loud
	Asterisk.model_path = goat
	return why


func test_the_goat_blinks_and_stands_still_when_asked() -> String:
	var goat: Asterisk = Asterisk.build()
	if goat == null:
		return "The cute look has no goat." if CuteLook.enabled() else ""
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
