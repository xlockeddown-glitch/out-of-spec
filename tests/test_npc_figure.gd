extends RefCounted


class StandIn extends Node3D:
	var front: float = 0.0
	var expression: String = ""

	func step(value: float) -> void:
		front = value

	func set_mood(value: String) -> void:
		expression = value


func test_different_silhouettes() -> String:
	var parts := {"bram": "PipeWrench", "lin": "SpecimenSatchel", "kestrel": "TraderPack", "tibby": "Teacup", "roz": "SunHat", "rill": "HoseCoil", "ondine": "Pencils", "nana": "Goggles", "bunting": "Megaphone", "fizz": "StarredBox", "otto": "Thermometer", "pru": "Kerning", "odile": "Whistle", "merritt": "PillboxCap", "aurelia": "GuestBook", "leopold": "Towels"}
	var sizes: Dictionary = {}
	var heights: Dictionary = {}
	for id: String in NpcFigure.IDS:
		var figure := NpcFigure.make(id)
		var prop := figure.find_child(parts[id], true, false)
		var meshes := figure.find_children("*", "MeshInstance3D", true, false)
		var bounds := AABB()
		for mesh: MeshInstance3D in meshes:
			if not mesh.visible:
				continue  # Fizz's bowler waits until its quest is done (slice 615).
			var transform := mesh.transform
			var parent := mesh.get_parent() as Node3D
			while parent != figure:
				transform = parent.transform * transform
				parent = parent.get_parent() as Node3D
			bounds = bounds.merge(transform * mesh.get_aabb())
		var tag := figure.get_node("NameTag") as Label3D
		var icon := figure.get_node("MoodIcon") as Sprite3D
		heights[id] = Vector3(bounds.size.y, tag.position.y, icon.position.y)
		# Leopold has no character file: he answers in Aurelia's (slice 539).
		var expected_name: String = "Roz Tandy" if id == "roz" else "Leopold Penhallow" if id == "leopold" else NpcMoods.definition(id).name
		var valid: bool = figure.npc_id == id and prop != null and tag.text == expected_name
		if id == "roz":
			valid = valid and bounds.size.y < 1.6 and tag.position.y > bounds.end.y
		elif id in ["rill", "nana", "otto"]:
			valid = valid and bounds.size.y > 1.2 and bounds.size.y < 1.6 and tag.position.y > bounds.end.y
		elif id != "tibby":
			valid = valid and bounds.size.y > 1.5 and bounds.size.y < 1.9
		figure.free()
		if not valid or sizes.has(bounds.size):
			return "%s missing signature prop or unexpected dimensions %s" % [id, bounds.size]
		sizes[bounds.size] = true
	var lin: Vector3 = heights.lin
	var tibby: Vector3 = heights.tibby
	if absf(tibby.x / lin.x - 0.75) > 0.05 or tibby.y >= lin.y or tibby.z >= lin.z or tibby.y <= tibby.x or tibby.z <= tibby.y:
		return "Tibby and her billboards should sit below Lin's."
	return ""


func test_moods_and_fallback() -> String:
	for id: String in NpcFigure.IDS:
		var problem := _check_moods(id)
		if problem != "":
			return id + ": " + problem
	return ""


func _check_moods(id: String) -> String:
	var figure := NpcFigure.make(id)
	var icon := figure.get_node("MoodIcon") as Sprite3D
	var head := figure.get_node("Body/Upper/Head") as Node3D
	var poses: Array[Vector3] = []
	var images: Array[PackedByteArray] = []
	for value: String in ["neutral", "happy", "grumpy", "worried", "excited"]:
		figure.set_mood(value)
		var pixels := icon.texture.get_image().get_data()
		if figure.mood() != value or figure.icon_mood() != value or head.rotation in poses or pixels in images:
			figure.free()
			return "Missing or repeated pose or icon for " + value
		poses.append(head.rotation)
		images.append(pixels)
	figure.set_mood("unknown")
	var reset: bool = figure.mood() == "neutral" and figure.icon_mood() == "neutral" and head.rotation == poses[0]
	figure.free()
	return "" if reset else "Unknown mood should restore neutral"


func test_walk_and_stop() -> String:
	for id: String in NpcFigure.IDS:
		var problem := _check_walk(id)
		if problem != "":
			return id + ": " + problem
	return ""


func _check_walk(id: String) -> String:
	var figure := NpcFigure.make(id)
	var left := figure.get_node("Body/LegL") as Node3D
	var right := figure.get_node("Body/LegR") as Node3D
	figure.speed_mps = WalkerModel.STEP_M
	figure.advance(0.5)
	var first: float = left.position.z
	var opposite: bool = first < 0 and right.position.z > 0
	figure.advance(1.0)
	var swapped: bool = left.position.z > 0 and right.position.z < 0
	figure.speed_mps = 0.1
	figure.advance(0.1)
	var stopped: bool = is_zero_approx(left.position.z) and is_zero_approx(right.position.z)
	figure.free()
	return "" if opposite and swapped and stopped else "Legs should alternate and settle when stopped"


func test_body_builder() -> String:
	var previous := NpcFigure.body_builder
	NpcFigure.body_builder = func(id: String) -> Node3D:
		var body := StandIn.new()
		body.name = id
		return body
	var figure := NpcFigure.make("kestrel")
	NpcFigure.body_builder = previous
	var body := figure.get_node_or_null("kestrel") as StandIn
	figure.speed_mps = 1.0
	figure.advance(0.2)
	figure.set_mood("happy")
	var forwarded: bool = body != null and body.front > 0 and body.expression == "happy"
	var retained: bool = figure.has_node("NameTag") and figure.icon_mood() == "happy" and not figure.has_node("Body")
	figure.free()
	return "" if forwarded and retained else "Replacement should get walk and mood while figure keeps both billboards"
