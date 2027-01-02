extends RefCounted
## Slice 1265: the four people of Nearly, built from their models.

const Circus := preload("res://tests/test_cast_art_circus.gd")
const NAMES: Dictionary[String, String] = {"mabs": "Mabs Dollop", "tobin": "Tobin Pockett", "bettina": "Bettina Thrum", "osric": "Osric Fenn"}
const TALL: Dictionary[String, Vector2] = {"mabs": Vector2(1.5, 1.7), "tobin": Vector2(1.5, 1.8), "bettina": Vector2(1.5, 1.8), "osric": Vector2(1.5, 1.8)}
## What each of them carries.
const OWN: Dictionary[String, String] = {"mabs": "ArmR/Whisk", "tobin": "ArmL/Tray", "bettina": "ArmR/Windmill", "osric": "ArmL/Lantern"}
var circus := Circus.new()


func _each(body: Callable) -> String:
	for id: String in NAMES:
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: Variant = body.call(figure, id)
		figure.free()
		if not fault is String or fault != "":
			return "%s: %s" % [id, fault]
	return ""


func test_models_are_there_and_within_their_limits() -> String:
	return _each(func(figure: NpcFigure, id: String) -> String:
		var file: FileAccess = FileAccess.open(Circus.MODEL % id, FileAccess.READ)
		if file == null or not CastArt.has(id) or file.get_length() > Circus.MOST_BYTES:
			return "no model, or one that is too large."
		var triangles: int = 0
		var surfaces: int = 0
		for part: MeshInstance3D in circus._meshes(figure):
			triangles += part.mesh.get_faces().size() / 3
			surfaces += part.mesh.get_surface_count()
		if triangles > Circus.MOST_TRIANGLES or surfaces > Circus.MOST_SURFACES:
			return "%d triangles and %d surfaces." % [triangles, surfaces]
		var box: AABB = circus._box_of(circus._corners(figure, figure))
		if box.end.y < TALL[id].x or box.end.y > TALL[id].y or absf(box.position.y) > 0.05 or maxf(box.size.x, box.size.z) > Circus.WIDEST:
			return "stands from %.3f to %.3f m and is %s wide." % [box.position.y, box.end.y, box.size]
		var tag := figure.get_node(^"NameTag") as Label3D
		return "" if tag.text == NAMES[id] and tag.position.y > box.end.y else "the name is %s at %.2f m." % [tag.text, tag.position.y])


func test_they_blink_and_keep_their_own_thing_in_a_walk() -> String:
	return _each(func(figure: NpcFigure, id: String) -> String:
		var own := figure.get_node_or_null("Body/Upper/" + OWN[id]) as MeshInstance3D
		var eyes := figure.get_node_or_null(^"Body/Upper/Head/Eyes") as Node3D
		var shut := figure.get_node_or_null(^"Body/Upper/Head/EyesShut") as Node3D
		if own == null or eyes == null or shut == null:
			return "no %s, or no eyes." % OWN[id]
		var place: Transform3D = own.transform
		var leg := Vector2.ZERO
		var blinks: int = 0
		figure.speed_mps = 1.4
		for step: int in 250:
			figure.advance(0.02)
			leg = circus._wider(leg, (figure.get_node(^"Body/LegL") as Node3D).rotation.x)
			if eyes.visible == shut.visible:
				return "both pairs of eyes show, or neither."
			blinks += int(shut.visible)
		if own.transform != place or leg.y - leg.x < 0.3:
			return "a walk swings the legs and leaves the %s alone." % OWN[id]
		return "" if blinks > 0 and blinks <= 20 else "%d of 250 looks with shut eyes." % blinks)
