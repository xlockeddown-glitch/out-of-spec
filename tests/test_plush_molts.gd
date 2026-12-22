extends RefCounted
## A molt on the plush tarantulas of the cute look (PlushSpider.molt), the plush old skin, and
## Kestrel's show tarantulas as plush toys. The classic look keeps its own.

const Mood: GDScript = preload("res://tests/test_spider_mood.gd")
const CURLY: String = "curlyhair"
const SHOWN: Array[String] = ["goliath_birdeater", "gooty_sapphire", "greenbottle_blue"]


## Runs `body` on the dome's own tank in one look, and puts the look back.
func _tank_in(cute: bool, body: Callable) -> String:
	var was: int = CuteLook._forced
	CuteLook._forced = int(cute)
	var said: String = await Mood.new()._dome(func(dome: Node) -> String:
		return body.call(dome.get_node("Terrarium") as Terrarium))
	CuteLook._forced = was
	return said


## Puts her last molt `ago` days back and lets the tank see it. The stage she is in now.
func _at(tank: Terrarium, ago: float) -> Molts.Stage:
	GameState.last_molts[CURLY] = GameClock.elapsed_days - ago
	tank._first_look = true
	tank._process(1.0)
	return Molts.stage(GameState, CURLY)


## One `ago` for each stage, in the order of Molts.Stage.
func _agos() -> Array[float]:
	var length: float = Molts.length(CURLY)
	return [3.0, length - 1.0, length - 0.01, 0.01]


func _legs(her: PlushSpider) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for bone: int in range(PlushLooks.LEG, PlushLooks.BONES):
		out.append(her.bones().get_bone_pose(bone))
	return out


func _stirred(her: PlushSpider) -> int:
	her._alive = true
	her._look_left = 1.0e6
	var before: Array[Transform3D] = _legs(her)
	for i: int in 8:
		her._process(0.3)
	var after: Array[Transform3D] = _legs(her)
	var count: int = 0
	for i: int in before.size():
		if not before[i].is_equal_approx(after[i]):
			count += 1
	return count


func test_each_stage_shows_on_her_in_both_looks() -> String:
	for cute: bool in [true, false]:
		var said: String = await _tank_in(cute, func(tank: Terrarium) -> String:
			var her := tank._model as PlushSpider
			if (her != null) != cute or tank.tarantula.find_children("*", "Skeleton3D", true, false).size() != int(cute):
				return "The %s look has the wrong spider in the tank." % ("cute" if cute else "classic")
			var poses: Array = []
			for stage: int in 4:
				if _at(tank, _agos()[stage]) != stage:
					return "The test's days are off for %s." % Molts.Stage.keys()[stage]
				var name: String = "%s %s" % ["cute" if cute else "classic", Molts.Stage.keys()[stage]]
				var up: float = (tank.tarantula.global_basis * tank._model.basis * Vector3.UP).normalized().y
				if (up < -0.99) != (stage == Molts.Stage.MOLTING) or (tank.tarantula.scale.y < 0.9) != (stage == Molts.Stage.PRE_MOLT):
					return "%s: up %.2f, as tall as %.2f." % [name, up, tank.tarantula.scale.y]
				var over: Material = (tank.tarantula.find_children("*", "MeshInstance3D", true, false).back() as MeshInstance3D).material_overlay
				if not cute:
					if over != [null, tank._dim_mat, tank._dim_mat, tank._pale_mat][stage]:
						return "%s: the classic model is dimmed and paled as before." % name
					continue
				if over != null or her._coat.material_overlay != null:
					return "%s: nothing lies over a plush coat." % name
				if her.wash != [PlushSpider.NO_WASH, PlushSpider.DULL_WASH, PlushSpider.DULL_WASH, PlushSpider.SOFT_WASH][stage]:
					return "%s: her coat is washed %s." % [name, her.wash]
				if her.curl != float(stage == Molts.Stage.MOLTING) or her.shedding != (stage == Molts.Stage.MOLTING) or her.resting != (stage != Molts.Stage.BRIGHT):
					return "%s: curl %.2f, shedding %s, resting %s." % [name, her.curl, her.shedding, her.resting]
				her._pose()
				poses.append(_legs(her))
			if cute:
				var drawn_in: int = 0
				for i: int in poses[0].size():
					drawn_in += int(not (poses[0][i] as Transform3D).is_equal_approx(poses[Molts.Stage.MOLTING][i]))
				if drawn_in < 12:
					return "On her back only %d of her leg parts are drawn in." % drawn_in
				if PlushSpider.DULL_WASH.get_luminance() > 0.4 or PlushSpider.SOFT_WASH.get_luminance() < 0.8 or PlushSpider.DULL_WASH.a < 0.5 or PlushSpider.SOFT_WASH.a < 0.5:
					return "Dull must be dark and soft pale enough to tell from across the dome."
			return "")
		if said != "":
			return said
	return ""


## Nothing is frozen that should move: her legs stir while she sheds, and she is still when soft.
func test_she_stirs_on_her_back_and_lies_still_while_soft() -> String:
	return await _tank_in(true, func(tank: Terrarium) -> String:
		var her := tank._model as PlushSpider
		var was: bool = GameSettings.reduced_effects()
		GameSettings.set_reduced_effects(false)
		var why: String = ""
		_at(tank, _agos()[Molts.Stage.MOLTING])
		var shedding: int = _stirred(her)
		GameSettings.set_reduced_effects(true)
		var reduced: int = _stirred(her)
		GameSettings.set_reduced_effects(false)
		_at(tank, _agos()[Molts.Stage.SOFT])
		her._process(0.1)
		var soft: int = _stirred(her)
		_at(tank, _agos()[Molts.Stage.BRIGHT])
		her.idles = true
		her._process(0.1)
		var bright: int = _stirred(her)
		if shedding < 12:
			why = "Shedding, only %d of her leg parts stir." % shedding
		elif reduced != 0:
			why = "With reduced effects she lies still on her back."
		elif soft != 0:
			why = "Soft, she lies still: %d leg parts moved." % soft
		elif bright < 8 or her.wash.a != 0.0:
			why = "Bright again she moves and has her colours: %d parts, wash %s." % [bright, her.wash]
		GameSettings.set_reduced_effects(was)
		return why)


func test_the_old_skin_is_a_plush_husk_in_the_cute_look_only() -> String:
	for cute: bool in [true, false]:
		var said: String = await _tank_in(cute, func(tank: Terrarium) -> String:
			var name: String = "cute" if cute else "classic"
			var husk := tank.exuvia.get_node_or_null("PlushHusk") as PlushSpider
			if (husk != null) != cute:
				return "The %s look's old skin is the wrong one." % name
			for stage: int in 4:
				_at(tank, _agos()[stage])
				if tank.exuvia.is_visible_in_tree() != (stage == Molts.Stage.SOFT):
					return "%s %s: the old skin is %s." % [name, Molts.Stage.keys()[stage], "there" if tank.exuvia.visible else "gone"]
			_at(tank, _agos()[Molts.Stage.SOFT])
			var voxel: int = 0
			for skin: Node in tank.exuvia.get_children():
				voxel += int(skin is ModelSlot and (skin as ModelSlot).visible)
			if cute and (not husk.husk or not husk.is_visible_in_tree() or voxel != 0 or husk.species != (tank._model as PlushSpider).species or husk.wash.a != 0.0):
				return "The plush husk lies there alone, dry, in her own shape."
			if not cute and voxel != 1:
				return "The classic old skin is the voxel one."
			return "")
		if said != "":
			return said
	return ""


func test_show_tarantulas_are_plush_in_the_cute_look_only() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var was: int = CuteLook._forced
	var why: String = ""
	for cute: bool in [true, false]:
		CuteLook._forced = int(cute)
		for id: String in SHOWN:
			var tank: ShowTank = ShowTank.make(id)
			root.add_child(tank)
			var plush: Array[Node] = tank.find_children("*", "Skeleton3D", true, false)
			var paint: Dictionary = ShowTank.PAINT[id]
			if plush.size() != int(cute) or tank.spider.name != &"Tarantula":
				why = "%s has %d plush spiders in the %s look." % [id, plush.size(), "cute" if cute else "classic"]
			elif not cute and tank._lifts.size() != 2:
				why = "The classic %s lifts her two front legs." % id
			elif cute:
				var her := plush[0].get_parent() as PlushSpider
				if her.species != id or not PlushLooks.has_look(id) or her.build().marks.is_empty():
					why = "%s wears no look of her own." % id
				for part: String in ["front", "back", "leg", "mark"]:
					if her.painted(paint[part]) < 60:
						why = "%s: only %d points of her are her %s colour." % [id, her.painted(paint[part]), part]
				for other: String in SHOWN:
					if other != id and her.painted(ShowTank.PAINT[other]["back"]) + her.painted(ShowTank.PAINT[other]["leg"]) > 0:
						why = "%s wears the %s's colours." % [id, other]
				if why == "" and _stirred(her) < 8:
					why = "The plush %s stands frozen." % id
			tank.free()
			if why != "":
				break
		if why != "":
			break
	CuteLook._forced = was
	return why


## The one of the trees keeps her bark behind her in the close-up, in both looks.
func test_the_tree_spider_keeps_her_trunk_in_the_closeup() -> String:
	var kept: Dictionary = GameState.show_tarantulas
	var was: int = CuteLook._forced
	var why: String = ""
	for cute: bool in [true, false]:
		CuteLook._forced = int(cute)
		GameState.show_tarantulas = { SHOWN[1]: { "by": GameState.local_player_id, "day": 62 } }
		var said: String = await Mood.new()._dome(func(dome: Node) -> String:
			var holder: Node3D = (dome.get_node("ShowTanks") as ShowTanks).tanks[SHOWN[1]]
			ShowTanks.inspect_of(holder).activate()
			for i: int in 4:
				await (Engine.get_main_loop() as SceneTree).process_frame
				dome.closeup.advance(1.0)
			var trunk: Node = (holder.get_node("ShowTank") as ShowTank)._home.get_node("Solid")
			var away: Array[GeometryInstance3D] = dome.closeup.in_the_way()
			dome.closeup.leave()
			if away.is_empty():
				return "Something of the tank is in the way: the %s test looks at nothing." % ("cute" if cute else "classic")
			return "" if not trunk in away else "Her trunk is taken out of the %s close-up." % ("cute" if cute else "classic"))
		if why == "":
			why = said
	CuteLook._forced = was
	GameState.show_tarantulas = kept
	return why
