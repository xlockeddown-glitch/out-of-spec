extends RefCounted
## Slice 490: the ten fish of Pucker Lake, before slice 482 puts them in the lake. Both looks.

const SETTINGS_PATH: String = "user://test_pucker_fish_settings.cfg"
const CARD_SIZE := Vector2i(256, 160)
## The share of an 32x20 grid of squares in which two fish outlines must differ.
const MOST_ALIKE: float = 0.05
const MOST_TRIANGLES: int = 9000


func test_all_ten_have_their_parts_and_a_model_or_plain_pieces() -> String:
	if PuckerFish.IDS.size() != 10:
		return "there should be ten fish, not %d" % PuckerFish.IDS.size()
	var fault: String = ""
	for id: String in PuckerFish.IDS:
		var fish: PuckerFish = PuckerFish.make(id)
		for part: String in PuckerFish.parts_for(id):
			if fish.part(part) == null:
				fault = "%s has no %s" % [id, part]
		if CuteLook.enabled() and not fish.is_modelled():
			fault = "%s should be drawn from its model in the cute look" % id
		if not CuteLook.enabled() and fish.is_modelled():
			fault = "%s should be plain pieces in the classic look" % id
		if fault == "":
			fault = _triangle_fault(fish, id)
		fish.free()
		if fault != "":
			return fault
	return ""


func test_each_has_a_see_through_picture() -> String:
	for id: String in PuckerFish.IDS:
		var picture: Texture2D = PuckerFish.picture(id)
		if picture == null:
			return "%s has no picture" % id
		var image: Image = picture.get_image()
		if Vector2i(image.get_width(), image.get_height()) != CARD_SIZE:
			return "%s picture is %dx%d, not 256x160" % [id, image.get_width(), image.get_height()]
		if image.get_pixel(0, 0).a > 0.01 or image.get_pixel(CARD_SIZE.x - 1, CARD_SIZE.y - 1).a > 0.01:
			return "%s picture should be see-through at its corners" % id
		if _mask(image).count(true) < 40:
			return "%s picture is nearly empty" % id
	return ""


func test_no_two_outlines_are_alike() -> String:
	var masks: Dictionary[String, Array] = {}
	for id: String in PuckerFish.IDS:
		var picture: Texture2D = PuckerFish.picture(id)
		if picture == null:
			return "%s has no picture" % id
		masks[id] = _mask(picture.get_image())
	for a: int in PuckerFish.IDS.size():
		for b: int in range(a + 1, PuckerFish.IDS.size()):
			var share: float = _unlike(masks[PuckerFish.IDS[a]], masks[PuckerFish.IDS[b]])
			if share < MOST_ALIKE:
				return "%s and %s have almost the same outline (%.3f apart)" % [PuckerFish.IDS[a], PuckerFish.IDS[b], share]
	return ""


func test_swimming_moves_the_tail_and_comes_back() -> String:
	var fault: String = _with_effects(false, func() -> String:
		for id: String in PuckerFish.IDS:
			var fish: PuckerFish = PuckerFish.make(id)
			var start: float = fish.part("tail").rotation.y
			var swing: float = 0.0
			var bob_low: float = INF
			var bob_high: float = -INF
			for step: int in 48:
				fish.advance(0.25)
				swing = maxf(swing, absf(fish.part("tail").rotation.y - start))
				bob_low = minf(bob_low, fish._fish.position.y)
				bob_high = maxf(bob_high, fish._fish.position.y)
			var back: float = absf(fish.part("tail").rotation.y - start)
			# The clock wraps at the end of a swim, so also look at the moment just before: it must meet the start.
			fish.advance(PuckerFish.CYCLE_S - 0.01)
			var seam: float = absf(fish.part("tail").rotation.y - start) + absf(fish.part("fin_l").rotation.y - 0.0)
			fish.free()
			if seam > 0.04:
				return "%s swim jumps where it starts over (%.3f)" % [id, seam]
			if swing < 0.1:
				return "%s tail hardly moves in a swim (%.3f)" % [id, swing]
			if back > 0.0001:
				return "%s tail is not back where it began after a whole swim (%.4f off)" % [id, back]
			if bob_high - bob_low < 0.004:
				return "%s does not bob" % id
		return "")
	return fault


func test_time_does_not_grow() -> String:
	var fish: PuckerFish = PuckerFish.make("pucker_dace")
	for i: int in 5000:
		fish.advance(0.37)
	var time: float = fish._time
	fish.free()
	if time < 0.0 or time >= PuckerFish.CYCLE_S:
		return "the swim clock ran away to %f" % time
	return ""


func test_reduced_effects_keeps_it_still() -> String:
	return _with_effects(true, func() -> String:
		for id: String in PuckerFish.IDS:
			var fish: PuckerFish = PuckerFish.make(id)
			var before: Array[Vector3] = _pose(fish)
			for i: int in 20:
				fish.advance(0.4)
			var after: Array[Vector3] = _pose(fish)
			fish.free()
			if before != after:
				return "%s moves with reduced effects on" % id
		return "")


func test_unknown_ids_and_unreadable_models_are_safe() -> String:
	for id: String in ["", "no_such_fish", "pucker_commodore"]:
		var fish: PuckerFish = PuckerFish.make(id)
		var fault: String = ""
		if fish == null or fish.part("tail") == null or fish.part("body") == null:
			fault = "'%s' should still give a plain fish" % id
		if fault == "" and fish.is_modelled():
			fault = "'%s' should not claim to have a model" % id
		if fault == "":
			fish.advance(1.0)
			if PuckerFish.picture(id) != null:
				fault = "'%s' should have no picture" % id
		if fish != null:
			fish.free()
		if fault != "":
			return fault
	# A file that is not a model, a model that is not there, and another fish's model (which lacks the lights).
	var bad: Array[String] = ["res://project.godot", "res://assets/voxels_cute/fish_nothing_here.glb", PuckerFish.MODEL_DIR % "pucker_dace"]
	for path: String in bad:
		var trout: PuckerFish = PuckerFish.make("blue_hour_trout", path)
		var fault: String = ""
		if trout.is_modelled() or trout.part("body__Lights") == null or trout.part("tail") == null:
			fault = "the trout should fall back to plain pieces when given %s" % path
		trout.advance(0.5)
		trout.free()
		if fault != "":
			return fault
	return ""


func test_the_trouts_lights_take_a_glow_of_their_own() -> String:
	var first: PuckerFish = PuckerFish.make("blue_hour_trout")
	var second: PuckerFish = PuckerFish.make("blue_hour_trout")
	first.glow = 0.0
	second.glow = 1.0
	var dim: float = _lamp_energy(first)
	var bright: float = _lamp_energy(second)
	first.glow = 7.0
	var clamped: float = first.glow
	var again: float = _lamp_energy(first)
	var dace: PuckerFish = PuckerFish.make("pucker_dace")
	dace.glow = 0.0  # no lights to dim; it must simply not mind
	first.free()
	second.free()
	dace.free()
	if not dim < bright:
		return "glow 0 (%.2f) should be darker than glow 1 (%.2f), and not touch the other trout" % [dim, bright]
	if clamped != 1.0 or absf(again - bright) > 0.001:
		return "glow should stop at 1"
	return ""


func _lamp_energy(fish: PuckerFish) -> float:
	return fish._lamp.emission_energy_multiplier if fish._lamp != null else -1.0


## Runs `check` with reduced effects on or off, in a settings file of this test's own.
func _with_effects(reduced: bool, check: Callable) -> String:
	var prev_path: String = GameSettings.path
	GameSettings.path = SETTINGS_PATH
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	GameSettings.set_reduced_effects(reduced)
	var fault: String = check.call()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = prev_path
	GameSettings.reset()
	return fault


func _pose(fish: PuckerFish) -> Array[Vector3]:
	var out: Array[Vector3] = [fish._fish.position, fish._fish.rotation]
	for key: String in PuckerFish.parts_for(fish.fish_id):
		var node: Node3D = fish.part(key)
		out.append(node.position)
		out.append(node.rotation)
		out.append(node.scale)
	return out


func _triangle_fault(fish: PuckerFish, id: String) -> String:
	var triangles: int = 0
	for node: Node in fish.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for surface: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangles += indices.size() / 3 if indices.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	if triangles > MOST_TRIANGLES or triangles < 200:
		return "%s has %d triangles" % [id, triangles]
	return ""


## Which squares of a 32x20 grid hold any of the picture.
func _mask(image: Image) -> Array:
	var cell_w: int = image.get_width() / 32
	var cell_h: int = image.get_height() / 20
	var out: Array = []
	for gy: int in 20:
		for gx: int in 32:
			var filled: int = 0
			for y: int in range(gy * cell_h, (gy + 1) * cell_h):
				for x: int in range(gx * cell_w, (gx + 1) * cell_w):
					if image.get_pixel(x, y).a > 0.5:
						filled += 1
			out.append(filled * 2 > cell_w * cell_h)
	return out


func _unlike(a: Array, b: Array) -> float:
	var apart: int = 0
	for i: int in a.size():
		if a[i] != b[i]:
			apart += 1
	return float(apart) / float(a.size())
