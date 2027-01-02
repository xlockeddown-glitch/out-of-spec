extends RefCounted
## The plush tarantulas (PlushSpider, PlushLooks, PlushMesh): every species builds, each is still
## a tarantula with its own marks, moods move the pose, a tank never shows two spiders or none,
## and spiders share what they are drawn with.

const Fit: GDScript = preload("res://tests/test_tarantula_fit.gd")
const MOST_TRIANGLES: int = 4000
const MARKS: Dictionary = {
	"banded_regolith_runner": ["band", "collar", "leg bands"],
	"rime_carapace_spinner": ["frost cap", "frost ridge"],
	"brass_glint_reticle": ["glint plate", "reticle"],
	"low_g_titan_carapace": ["dorsal plate", "big"],
	"mexican_redknee": ["knees"],
	"curlyhair": ["curls"],
}


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _species() -> Array[String]:
	var out: Array[String] = []
	for id: StringName in DataManager.get_ids(GameState.SPECIES_TABLE):
		out.append(String(id))
	return out


func _bone_poses(her: PlushSpider) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for bone: int in her.bones().get_bone_count():
		out.append(her.bones().get_bone_pose(bone))
	return out


func _moved(a: Array[Transform3D], b: Array[Transform3D], from: int, to: int) -> int:
	var count: int = 0
	for bone: int in range(from, to):
		if not a[bone].is_equal_approx(b[bone]):
			count += 1
	return count


func test_every_species_builds() -> String:
	var all: Array[String] = _species()
	if all.size() < 10:
		return "Only %d species found." % all.size()
	for id: String in all:
		var one: Node3D = PairingTank.spider(id)
		var plush: bool = one is PlushSpider
		one.free()
		if not plush:
			return "%s is not plush." % id
		if not PlushLooks.has_look(id):
			return "%s has no plush look of its own." % id
	return ""


## An id nobody has a look for, from an old save or a newer friend's farm, still shows a tarantula.
func test_an_unknown_species_is_still_a_spider() -> String:
	for id: String in ["", "no_such_spider"]:
		if PlushLooks.has_look(id):
			return "The test needs an id without a look, not '%s'." % id
		var holder := Node3D.new()
		var model := Node3D.new()
		holder.add_child(model)
		var one: Node3D = PairingTank.spider(id)
		var her := one as PlushSpider
		var why: String = ""
		if her == null or her.build().triangles < 1000:
			why = "'%s' builds no spider." % id
		elif not PlushSpider.dress(holder, id) or model.visible or holder.find_children("*", "Skeleton3D", true, false).size() != 1:
			why = "'%s' leaves a tank without its one spider." % id
		one.free()
		holder.free()
		if why != "":
			return why
	return ""


func test_each_is_a_tarantula_within_its_triangles() -> String:
	for id: String in PlushLooks.ids():
		for form: PlushLooks.Form in [PlushLooks.Form.ADULT, PlushLooks.Form.MALE, PlushLooks.Form.YOUNG]:
			var her: PlushSpider = PlushSpider.make(id, form)
			var made: PlushLooks.Build = her.build()
			var why: String = ""
			if made.hips.size() != 8 or made.knees.size() != 8 or made.ankles.size() != 8:
				why = "does not have eight legs"
			elif made.shoulders.size() != 2 or made.elbows.size() != 2:
				why = "does not have two pedipalps"
			elif her.bones().get_bone_count() != PlushLooks.BONES:
				why = "has %d bones" % her.bones().get_bone_count()
			elif made.mesh.get_surface_count() != 1:
				why = "has %d surfaces" % made.mesh.get_surface_count()
			elif made.triangles > MOST_TRIANGLES or made.triangles < 1000:
				why = "has %d triangles" % made.triangles
			else:
				var used: Dictionary = {}
				var bound: PackedInt32Array = made.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES]
				for i: int in range(0, bound.size(), 4):
					used[bound[i]] = true
				if used.size() != PlushLooks.BONES:
					why = "moves only %d of its %d parts" % [used.size(), PlushLooks.BONES]
				# Two body parts: the abdomen sits behind the head end and is the bigger.
				var box: AABB = made.mesh.get_aabb()
				if box.end.z < 0.3 or box.position.z > -0.25:
					why = "is not long enough for two body parts"
			her.free()
			if why != "":
				return "%s (form %d) %s." % [id, form, why]
	return ""


## What each rare one's mark is made of in its mesh: [what, colour, kind (-1 for any), at least so many points].
func _paint() -> Dictionary:
	var terra: Color = ScopeTheme.TERRA
	return {
		"banded_regolith_runner": [["amber band, collar and leg bands", ScopeTheme.AMBER, -1.0, 150]],
		"rime_carapace_spinner": [["frost cap", ScopeTheme.INK, -1.0, 300], ["frost ridge", Color(0.62, 0.8, 0.92), -1.0, 16],
			["ice", Color(0.75, 0.93, 1.0), PlushMesh.GEM, 24]],
		"brass_glint_reticle": [["brass plate and reticle", ScopeTheme.AMBER, PlushMesh.METAL, 300]],
		"low_g_titan_carapace": [["dorsal plate", terra, -1.0, 60], ["plate rim", terra.darkened(0.3), -1.0, 16]],
		"basalt_thermal_vent": [["cracks and slag", terra.lightened(0.1), -1.0, 200]],
	}


func test_species_keep_their_marks_and_sizes() -> String:
	# The names are a list written by hand: the paint is what the mesh really holds.
	var plain: PlushSpider = PlushSpider.make("")
	var paint: Dictionary = _paint()
	for id: String in paint:
		var rare: PlushSpider = PlushSpider.make(id)
		var lost: String = ""
		for row: Array in paint[id]:
			if rare.painted(row[1], row[2]) < int(row[3]) or plain.painted(row[1], row[2]) >= int(row[3]):
				lost = row[0]
		rare.free()
		if lost != "":
			plain.free()
			return "%s has lost its %s." % [id, lost]
	plain.free()
	for id: String in MARKS:
		var her: PlushSpider = PlushSpider.make(id)
		var missing: String = ""
		for mark: String in MARKS[id]:
			if not her.has_mark(mark):
				missing = mark
		her.free()
		if missing != "":
			return "%s has lost its mark '%s'." % [id, missing]
	var titan: PlushSpider = PlushSpider.make("low_g_titan_carapace")
	var curly: PlushSpider = PlushSpider.make("curlyhair")
	var bigger: bool = titan.scale.x > curly.scale.x * 1.2
	# A mark is paint too: the banded runner's coat has more than one colour of felt on it.
	var banded: PlushSpider = PlushSpider.make("banded_regolith_runner")
	var colours: Dictionary = {}
	for color: Color in banded.build().mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		colours[color.to_html(false)] = true
	var differs: bool = banded.build().mesh != curly.build().mesh
	titan.free()
	curly.free()
	banded.free()
	if not bigger:
		return "The titan is not bigger than a Curlyhair."
	if colours.size() < 4 or not differs:
		return "The banded runner has only %d colours on it." % colours.size()
	return ""


func test_the_young_and_the_male_are_their_own_shapes() -> String:
	var adult: PlushSpider = PlushSpider.make("curlyhair")
	var young: PlushSpider = PlushSpider.make("curlyhair", PlushLooks.Form.YOUNG)
	var male: PlushSpider = PlushSpider.make("curlyhair", PlushLooks.Form.MALE)
	var reach: Callable = func(her: PlushSpider) -> float:
		return Vector2(her.build().ankles[0].x, her.build().ankles[0].z).length()
	var why: String = ""
	if young.build().mesh == adult.build().mesh or male.build().mesh == adult.build().mesh:
		why = "A young one or a male shares the adult's shape."
	elif reach.call(young) >= reach.call(adult) or reach.call(male) <= reach.call(adult):
		why = "A young one should have shorter legs than an adult, and a male longer."
	adult.free()
	young.free()
	male.free()
	return why


func test_moods_move_the_pose() -> String:
	var her: PlushSpider = PlushSpider.make("curlyhair")
	_root().add_child(her)
	her.idles = false
	her._pose()
	var calm: Array[Transform3D] = _bone_poses(her)
	var why: String = ""
	her.sulk = 1.0
	her._pose()
	var sulking: Array[Transform3D] = _bone_poses(her)
	if _moved(calm, sulking, PlushLooks.PALP, PlushLooks.LEG) < 2 or _moved(calm, sulking, PlushLooks.LEG, PlushLooks.BONES) < 8:
		why = "A sulk does not draw her in."
	her.sulk = 0.0
	her.curl = 1.0
	her._pose()
	var curled: Array[Transform3D] = _bone_poses(her)
	if _moved(calm, curled, PlushLooks.LEG, PlushLooks.BONES) < 16 or _moved(sulking, curled, PlushLooks.LEG, PlushLooks.BONES) < 8:
		why = "A curl does not fold her legs, or is the same as a sulk."
	her.curl = 0.0
	her._pose()
	if _moved(calm, _bone_poses(her), 0, PlushLooks.BONES) != 0:
		why = "She does not stand up again."
	PlushSpider.walk(her, 1.0, false)
	for step: int in 6:
		her._process(0.05)
	if _moved(calm, _bone_poses(her), PlushLooks.LEG, PlushLooks.BONES) < 8:
		why = "Walking does not move her legs."
	PlushSpider.walk(her, 0.0, false, false, true)
	for step: int in 12:
		her._process(0.05)
	var eating: Array[Transform3D] = _bone_poses(her)
	PlushSpider.walk(her, 0.0, false, true, false)
	for step: int in 20:
		her._process(0.05)
	if _moved(calm, eating, 0, PlushLooks.LEG) < 2 or _moved(eating, _bone_poses(her), 0, PlushLooks.LEG) < 1:
		why = "Eating and drinking do not move her."
	her.wash = Color(1.0, 1.0, 1.0, 0.5)
	if her._coat.get_instance_shader_parameter(&"wash") != Color(1.0, 1.0, 1.0, 0.5):
		why = "A wash does not reach her coat."
	_root().remove_child(her)
	her.free()
	return why


## A meal and a drink are not a still picture: she chews, laps and breathes, though she may not look about.
func test_she_keeps_moving_over_a_meal_and_at_her_dish() -> String:
	var settings: String = GameSettings.path
	GameSettings.path = "user://test_plush_spiders_settings.cfg"
	var her: PlushSpider = PlushSpider.make("curlyhair")
	_root().add_child(her)
	her._alive = true
	her._look_left = 1.0e6
	var why: String = ""
	for reduced: bool in [false, true]:
		GameSettings.set_reduced_effects(reduced)
		for meal: bool in [true, false]:
			PlushSpider.walk(her, 0.0, false, not meal, meal)
			for step: int in 40:
				her._process(0.05)
			var then: Array[Transform3D] = _bone_poses(her)
			for step: int in 4:
				her._process(0.05)
			var moved: int = _moved(then, _bone_poses(her), 0, PlushLooks.BONES)
			if moved == 0 and not reduced:
				why = "She is frozen %s." % ("over her meal" if meal else "at her dish")
			elif moved != 0 and reduced:
				why = "With reduced effects she still moves %s." % ("over her meal" if meal else "at her dish")
	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	GameSettings.path = settings
	_root().remove_child(her)
	her.free()
	return why


## Out of sight (not caught yet, or away) her bones are left alone.
func test_a_hidden_one_is_not_posed() -> String:
	var her: PlushSpider = PlushSpider.make("curlyhair")
	_root().add_child(her)
	her._alive = true
	her._look_left = 1.0e6
	her._process(0.05)
	her.visible = false
	var then: Array[Transform3D] = _bone_poses(her)
	PlushSpider.walk(her, 1.0, true)
	for step: int in 8:
		her._process(0.05)
	var hidden: int = _moved(then, _bone_poses(her), 0, PlushLooks.BONES)
	her.visible = true
	her._process(0.05)
	var shown: int = _moved(then, _bone_poses(her), 0, PlushLooks.BONES)
	_root().remove_child(her)
	her.free()
	if hidden != 0:
		return "A hidden spider is still posed."
	return "" if shown > 0 else "Shown again, she does not catch up."


func test_spiders_share_what_they_are_drawn_with() -> String:
	var a: PlushSpider = PlushSpider.make("cobalt_sentinel")
	var b: PlushSpider = PlushSpider.make("cobalt_sentinel")
	var c: PlushSpider = PlushSpider.make("mexican_redknee")
	var skin: PlushSpider = PlushSpider.make("cobalt_sentinel", PlushLooks.Form.ADULT, true)
	_root().add_child(a)
	_root().add_child(skin)
	a._look()
	var why: String = ""
	if a.build().mesh != b.build().mesh or skin.build().mesh != a.build().mesh:
		why = "Two of a species, or her old skin, do not share a mesh."
	elif a.build().mesh.surface_get_material(0) != c.build().mesh.surface_get_material(0) \
			or a.build().mesh.surface_get_material(0) != PlushSpider.material():
		why = "Two species do not share the one material."
	elif a._coat.skin != c._coat.skin:
		why = "Two spiders do not share their skin binds."
	elif a.bones().find_children("*", "MeshInstance3D", true, false).size() != 1 or a.fur_showing() != 0:
		why = "A spider far from the camera is drawn more than once."
	elif skin.name != &"PlushHusk" or skin.is_processing():
		why = "An old skin is not a still husk."
	elif not a.is_processing():
		why = "A live spider does not move."
	_root().remove_child(a)
	_root().remove_child(skin)
	for one: PlushSpider in [a, b, c, skin]:
		one.free()
	return why


func test_only_the_nearest_wear_fur() -> String:
	var camera := Camera3D.new()
	_root().add_child(camera)
	camera.make_current()
	var all: Array[PlushSpider] = []
	for away: float in [0.5, 0.55, 0.58, 0.9, 5.0]:
		var her: PlushSpider = PlushSpider.make("curlyhair")
		_root().add_child(her)
		her.global_position = camera.global_position + Vector3(0.0, 0.0, -away)
		all.append(her)
	for round: int in 2:
		for her: PlushSpider in all:
			her._near = false
			her._look()
	var furred: Array[int] = []
	for her: PlushSpider in all:
		furred.append(her.fur_showing())
	# One on its own a little further off still gets its fur.
	for her: PlushSpider in all.slice(0, 3):
		her.visible = false
		her._look()
	all[3]._look()
	var alone: int = all[3].fur_showing()
	for her: PlushSpider in all:
		_root().remove_child(her)
		her.free()
	_root().remove_child(camera)
	camera.free()
	if furred != [PlushSpider.FUR_SHELLS, PlushSpider.FUR_SHELLS, 0, 0, 0]:
		return "Fur shells by distance were %s." % str(furred)
	if alone != PlushSpider.FUR_SHELLS:
		return "A spider alone in the close-up has no fur."
	return ""


## The wild spiders wear plush now too. The old box builder still works on its own,
## and the pose helpers must leave its output and an empty hand alone.
func test_plush_helpers_leave_the_old_box_models_alone() -> String:
	if PlushSpider.dress(null, "curlyhair") or PlushSpider.instead_of(null, "curlyhair") != null:
		return "There is nothing to dress."
	for id: String in [RareSpiderLook.VENT_ID, RareSpiderLook.BANDED_ID]:
		var holder := Node3D.new()
		var legacy: Node3D = RareSpiderLook.build(id)
		holder.add_child(legacy)
		var parts: int = legacy.find_children("*", "MeshInstance3D", true, false).size()
		var exuvia := Node3D.new()
		PlushSpider.shed(exuvia, legacy)
		PlushSpider.feel(legacy, 1.0)
		PlushSpider.molt(legacy, Molts.Stage.SOFT, 0.0)
		PlushSpider.walk(legacy, 1.0, true)
		var why: String = ""
		if parts == 0 or not legacy.visible or not legacy.find_children("*", "Skeleton3D", true, false).is_empty():
			why = "The legacy %s has %d parts, or is a toy." % [id, parts]
		elif PlushSpider.band_legs(holder, null):
			why = "The legacy %s got plush leg bands." % id
		elif exuvia.get_child_count() != 0:
			why = "The legacy %s got a plush old skin." % id
		elif holder.get_child_count() != 1 or legacy.find_children("*", "MeshInstance3D", true, false).size() != parts:
			why = "The legacy %s was changed." % id
		exuvia.free()
		holder.free()
		if why != "":
			return why
	return ""


func test_a_tank_wears_the_plush_once() -> String:
	var holder := Node3D.new()
	var model := Node3D.new()
	holder.add_child(model)
	var why: String = ""
	if not PlushSpider.dress(holder, "rime_carapace_spinner") or holder.find_children("*", "Skeleton3D", true, false).size() != 1:
		why = "A tank has %d plush spiders." % holder.find_children("*", "Skeleton3D", true, false).size()
	elif model.visible or not PlushSpider.dress(holder, "rime_carapace_spinner") or holder.get_child_count() != 2:
		why = "Dressing a tank twice, or leaving the old model showing."
	else:
		var paint := StandardMaterial3D.new()
		if not PlushSpider.band_legs(holder, paint):
			why = "No leg bands on the plush."
		for band_name: String in ["LegBandLeft", "LegBandRight"]:
			var bands: Array[Node] = holder.find_children(band_name, "MeshInstance3D", true, false)
			if bands.size() != 1 or not bands[0].get_parent() is BoneAttachment3D:
				why = "%s does not ride a front leg." % band_name
	holder.free()
	if why != "":
		return why
	# On a stand: the plush takes the model's place and name, and a second time it stays.
	var stand := Node3D.new()
	var shown := Node3D.new()
	shown.name = &"SpiderModel"
	shown.rotation.y = 1.0
	stand.add_child(shown)
	var toy: Node3D = PlushSpider.instead_of(shown, "curlyhair")
	if not toy is PlushSpider or stand.get_child_count() != 1 or toy.name != &"SpiderModel" or not is_equal_approx(toy.rotation.y, 1.0):
		why = "The model on a stand was not swapped for its plush."
	elif PlushSpider.instead_of(toy, "curlyhair") != toy or stand.get_child_count() != 1:
		why = "A plush on a stand was swapped again."
	stand.free()
	return why


## What is wrong with the spiders to be seen under `holder`: there must be one plush, whole, and nothing else.
func _not_one(holder: Node3D) -> String:
	var seen: Array[Node] = []
	var other: int = 0
	for part: Node in holder.find_children("*", "MeshInstance3D", true, false):
		if not (part as MeshInstance3D).is_visible_in_tree() or (part as MeshInstance3D).mesh == null:
			continue
		var above: Node = part
		while above != holder and not above is PlushSpider:
			above = above.get_parent()
		if above == holder:
			other += 1
		elif not above in seen:
			seen.append(above)
	return "" if seen.size() == 1 and other == 0 else "%d plush spiders and %d other meshes" % [seen.size(), other]


## In the dome's own 12 tanks: one spider when it is dressed, dressed again, and all through a molt.
func test_each_tank_shows_one_spider_through_every_molt() -> String:
	return Fit.new()._with_dome(func(dome: Node) -> String:
		var bad: Array[String] = []
		for tank: Terrarium in dome._moody_tanks:
			var id: String = tank._who()
			var her := tank._model as PlushSpider
			if her == null or her.species != id or _not_one(tank.tarantula) != "":
				bad.append("%s: %s" % [id, _not_one(tank.tarantula)])
				continue
			var children: int = tank.tarantula.get_child_count()
			if not PlushSpider.dress(tank.tarantula, id) or tank.tarantula.get_child_count() != children or _not_one(tank.tarantula) != "":
				bad.append("%s dressed twice: %s" % [id, _not_one(tank.tarantula)])
			for ago: float in [3.0, Molts.length(id) - 1.0, Molts.length(id) - 0.01, 0.01, 3.0]:
				GameState.last_molts[id] = GameClock.elapsed_days - ago
				tank._first_look = true
				tank._process(1.0)
				var stage: Molts.Stage = Molts.stage(GameState, id)
				if tank._model != her or _not_one(tank.tarantula) != "":
					bad.append("%s %s: %s" % [id, Molts.Stage.keys()[stage], _not_one(tank.tarantula)])
				var skin: String = _not_one(tank.exuvia)
				if (skin == "") != (stage == Molts.Stage.SOFT) or tank.exuvia.is_visible_in_tree() != (stage == Molts.Stage.SOFT):
					bad.append("%s %s: old skin, %s" % [id, Molts.Stage.keys()[stage], skin])
		return "" if bad.is_empty() and dome._moody_tanks.size() == 13 else "%d tanks. %s" % [dome._moody_tanks.size(), ", ".join(bad)])
