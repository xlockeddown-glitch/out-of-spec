extends RefCounted
## What the main characters do beside walking and waiting (HeroLife): what each thing looks like,
## and that walking off, sitting down, a page or being a guest ends it or keeps it the same.

const STEP_S: float = 1.0 / 60.0
const ME: String = "p_life"
const RUN: float = 7.2


## Runs `check` on a fresh model of every body, worn by a player.
func _each(check: Callable) -> String:
	for id: String in HeroBody.ids():
		var model: WalkerModel = _hero(id, ME)
		var problem: String = check.call(model)
		model.free()
		if problem != "":
			return "%s: %s" % [id, problem]
	return ""


func _hero(body: String, player: String) -> WalkerModel:
	var model := WalkerModel.new(player, body)
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	# Far from whatever another test left standing.
	model.position = Vector3(3000, 0, 3000)
	return model


func _step(model: WalkerModel, speed: float = 0.0, turn: float = 0.0) -> void:
	model.speed_mps = speed
	model.rotation.y += turn * STEP_S
	model.position += model.basis * Vector3.FORWARD * speed * STEP_S
	model._process(STEP_S)
	model._hero.settle(STEP_S)


func _go(model: WalkerModel, seconds: float, speed: float = 0.0, turn: float = 0.0) -> void:
	for i: int in roundi(seconds / STEP_S):
		_step(model, speed, turn)


## How far the nose points to the left of where the model stands, in degrees.
func _nose(model: WalkerModel) -> float:
	var way: Vector3 = model.global_basis.inverse() * model._head.global_basis * Vector3.FORWARD
	return rad_to_deg(atan2(-way.x, -way.z))


## How far the back bends forward, in degrees.
func _bend(model: WalkerModel) -> float:
	var up: Vector3 = model.global_basis.inverse() * model._upper.global_basis * Vector3.UP
	return rad_to_deg(atan2(-up.z, up.y))


func _palm(model: WalkerModel, side: int) -> Vector3:
	return model.to_local(model._hands[side].global_position) / WalkerModel.FIGURE_SCALE


func _someone(model: WalkerModel, at: Vector3) -> NpcFigure:
	var npc: NpcFigure = NpcFigure.make("bram")
	model.get_parent().add_child(npc)
	npc.global_position = model.to_global(at)
	return npc


func _thing(model: WalkerModel, at: Vector3) -> Clickable:
	var thing := Clickable.new()
	model.get_parent().add_child(thing)
	thing.global_position = model.to_global(at)
	return thing


func test_it_looks_at_somebody_near_and_then_lets_them_be() -> String:
	return _each(func(model: WalkerModel) -> String:
		for left: float in [1.0, -1.0]:
			model._motion.reset()
			var npc: NpcFigure = _someone(model, Vector3(-2.5 * left, 0, -1.5))
			_go(model, 1.2)
			var nose: float = _nose(model)
			_go(model, 4.0)
			var stares: bool = model._motion.life.notice.seen() != null
			npc.free()
			if nose * left < 35.0:
				return "Somebody stands %s and the nose points %.0f degrees left." % ["left" if left > 0 else "right", nose]
			if stares:
				return "It goes on staring."
		return ""
	)


func test_it_looks_at_the_thing_in_reach_first_and_not_at_one_it_cannot_use() -> String:
	return _each(func(model: WalkerModel) -> String:
		var npc: NpcFigure = _someone(model, Vector3(2.0, 0, -2.0))
		var thing: Clickable = _thing(model, Vector3(-1.2, 0.5, -1.2))
		_go(model, 1.0)
		var seen: Node3D = model._motion.life.notice.seen()
		model._motion.reset()
		thing.enabled = false
		_go(model, 1.0)
		var other: Node3D = model._motion.life.notice.seen()
		# Compared before they go: a freed thing counts as null.
		var problem: String = ""
		if seen != thing:
			problem = "It looked at %s before the thing in reach." % seen
		elif other != npc:
			problem = "With the thing switched off it looked at %s." % other
		npc.free()
		thing.free()
		return problem
	)


func test_it_looks_at_nothing_behind_it_or_hidden_or_far_away() -> String:
	return _each(func(model: WalkerModel) -> String:
		for at: Vector3 in [Vector3(0.3, 0, 3.0), Vector3(0, 0, -9.0), Vector3(1, 0, -2)]:
			var npc: NpcFigure = _someone(model, at)
			npc.visible = at.x != 1.0
			_go(model, 1.0)
			var looks: bool = model._motion.life.notice.seen() != null
			npc.free()
			if looks:
				return "It looks at somebody at %s." % at
		return ""
	)


func test_a_thing_that_goes_away_while_it_looks_is_no_trouble() -> String:
	return _each(func(model: WalkerModel) -> String:
		var npc: NpcFigure = _someone(model, Vector3(-2, 0, -1))
		_go(model, 1.0)
		npc.free()
		_go(model, 2.0)
		return "" if absf(_nose(model)) < 50.0 and model._motion.life.notice.seen() == null else "It still looks there."
	)


func test_walking_off_lets_go_of_the_thing_but_still_sees_people() -> String:
	return _each(func(model: WalkerModel) -> String:
		var thing: Clickable = _thing(model, Vector3(-1.2, 0.5, -1.2))
		_go(model, 1.0)
		_go(model, 0.5, 2.0)
		var looks: bool = model._motion.life.notice.seen() == thing
		thing.free()
		model._motion.reset()
		var npc: NpcFigure = _someone(model, Vector3(-2.5, 0, -3.0))
		_go(model, 0.7, 2.0)
		var nose: float = _nose(model)
		npc.free()
		if looks:
			return "It walks on and looks at the thing."
		return "" if nose > 20.0 else "It walks past somebody with its nose at %.0f degrees." % nose
	)


func test_a_page_or_a_seat_ends_the_looking() -> String:
	var was: String = GameState.local_player_id
	GameState.local_player_id = ME
	var problem: String = _each(func(model: WalkerModel) -> String:
		var npc: NpcFigure = _someone(model, Vector3(-2.5, 0, -0.5))
		_go(model, 1.0)
		var before: float = _nose(model)
		var page := Control.new()
		page.add_to_group(QuestsUI.MODAL_GROUP)
		model.get_parent().add_child(page)
		_go(model, 1.2)
		var life: HeroLife = model._motion.life
		var look: float = life._look
		page.free()
		_go(model, 1.0)
		var again: float = life._look
		model.set_seated(true)
		_step(model)
		var looks: bool = life._look > 0.0
		npc.free()
		if before < 45.0:
			return "It never looked, %.0f." % before
		if look > 0.0:
			return "It looks round while its player reads a page."
		if again < 1.0:
			return "It does not look again after the page."
		return "" if not looks else "It looks round from its seat."
	)
	GameState.local_player_id = was
	return problem


func test_it_leans_into_a_turn_with_the_head_first() -> String:
	return _each(func(model: WalkerModel) -> String:
		for left: float in [1.0, -1.0]:
			model._motion.reset()
			_go(model, 1.0, RUN)
			_go(model, 0.5, RUN, 3.0 * left)
			var side: Vector3 = model.global_basis.inverse() * model._upper.global_basis * Vector3.UP
			if rad_to_deg(asin(-side.x)) * left < 7.0:
				return "It leans %.1f degrees to the left in a turn to the %s." % [rad_to_deg(asin(-side.x)), "left" if left > 0 else "right"]
			if _nose(model) * left < 5.0:
				return "Its head does not go first."
		return ""
	)


func test_it_trips_only_after_a_long_run_and_not_again_soon() -> String:
	return _each(func(model: WalkerModel) -> String:
		var life: HeroLife = model._motion.life
		for run: Array in [[0.8, RUN, false], [3.0, 4.0, false], [3.0, RUN, true], [3.0, RUN, false]]:
			_go(model, 1.5)
			_go(model, run[0], run[1])
			_step(model)
			if life.is_stumbling() != run[2]:
				return "After %.1f s at %.1f m/s it %s." % [run[0], run[1], "trips" if life.is_stumbling() else "stands still at once"]
			if run[2]:
				_go(model, 0.25)
				var bend: float = _bend(model)
				var apart: float = absf((model._hero.feet[0].global_position - model._hero.feet[1].global_position).length())
				_go(model, 0.7)
				if bend < 9.0:
					return "It trips with its back at %.1f degrees." % bend
				if life.is_stumbling() or life.step_m > 0.01:
					return "It is still tripping after a second."
				if apart < 0.2:
					return "No foot catches it, they are %.2f m apart." % apart
		return ""
	)


func test_it_lands_softly_from_a_fall_and_not_from_a_slope_or_a_jump_to_another_place() -> String:
	return _each(func(model: WalkerModel) -> String:
		var life: HeroLife = model._motion.life
		_go(model, 0.5)
		for i: int in 60:
			model.position.y -= 0.5 * 4.0 * STEP_S
			_step(model, 4.0)
			if life.is_falling() or life.lands() > 0.0:
				return "Walking down a slope is a fall."
		model.position.y -= 30.0
		_go(model, 0.3)
		if life.is_falling() or life.lands() > 0.0:
			return "Being put somewhere lower is a fall."
		var stood: float = model._upper.position.y
		var fell: bool = false
		for i: int in 30:
			model.position.y -= 9.8 * i * STEP_S * STEP_S
			_step(model)
			fell = fell or life.is_falling()
		var lowest: float = INF
		for i: int in 40:
			_step(model)
			lowest = minf(lowest, model._upper.position.y)
		_go(model, 1.0)
		if not fell:
			return "A fall of a meter is no fall."
		if stood - lowest < 0.025:
			return "The knees give only %.3f m." % (stood - lowest)
		return "" if absf(model._upper.position.y - stood) < 0.03 else "It stays down."
	)


func test_a_long_run_leaves_it_out_of_breath_with_its_hands_on_its_legs() -> String:
	return _each(func(model: WalkerModel) -> String:
		var life: HeroLife = model._motion.life
		_go(model, 4.0, RUN)
		_go(model, 1.0)
		if life.is_tired():
			return "Four seconds of running tire it."
		_go(model, 12.0, RUN)
		_go(model, 2.2)
		if not life.is_tired():
			return "It is not tired."
		if _bend(model) < 18.0:
			return "It stands up straight, %.0f degrees." % _bend(model)
		for side: int in 2:
			var hero: HeroBody = model._hero
			var leg: Vector3 = (hero.thighs[side].global_position + hero.shins[side].global_position) * 0.5
			var off: float = leg.distance_to(model._hands[side].global_position)
			if off > 0.17:
				return "Hand %d is %.2f m from its leg." % [side, off]
		_go(model, 4.0)
		return "" if not life.is_tired() and _bend(model) < 12.0 else "It never gets its breath back."
	)


func test_full_hands_stay_where_they_are_while_it_catches_its_breath() -> String:
	return _each(func(model: WalkerModel) -> String:
		model._hero.closed = [true, true]
		_go(model, 14.0, RUN)
		model.both_hands_held = true
		_go(model, 1.5)
		return "" if not model._motion.life.is_tired() and model._motion._reaching.max() < 0.01 else "It lets go of what it holds."
	)


func test_walking_off_or_sitting_down_ends_every_pose_at_once() -> String:
	return _each(func(model: WalkerModel) -> String:
		var life: HeroLife = model._motion.life
		for end: String in ["walk", "sit"]:
			for what: String in ["trip", "tired", "happy", "cold"]:
				model._motion.reset()
				life._steady_s = 0.0
				life._content_s = 0.0
				model.in_cold = what == "cold"
				match what:
					"trip":
						_go(model, 3.0, RUN)
					"tired":
						_go(model, 13.0, RUN)
						_go(model, 1.0)
					"happy":
						life.good_news()
					"cold":
						_go(model, 1.5)
				_go(model, 0.2)
				var on: bool = { "trip": life.is_stumbling(), "tired": life.is_tired(), "happy": life.is_happy(), "cold": model._motion._reaching.max() > 0.1 }[what]
				if not on:
					return "%s never began." % what
				if end == "walk":
					_step(model, 4.0)
				else:
					model.set_seated(true)
				if life.is_stumbling() or life.is_tired() or life.is_happy():
					return "%s goes on after it starts to %s." % [what, end]
				if end == "walk":
					_go(model, 0.7, 4.0)
				if life.step_m > 0.0 or model._motion._reaching.max() > 0.05:
					return "A hand or foot is still in %s after it starts to %s." % [what, end]
				model.set_seated(false)
				model.in_cold = false
		return ""
	)


func test_in_the_cold_it_hugs_itself_and_shivers() -> String:
	return _each(func(model: WalkerModel) -> String:
		model.in_cold = true
		_go(model, 2.0)
		var left: Vector3 = _palm(model, 0)
		var right: Vector3 = _palm(model, 1)
		if left.x < 0.0 or right.x > 0.0:
			return "The hands are not across the chest: %.2f and %.2f." % [left.x, right.x]
		var shook: float = 0.0
		var last: float = model._upper.rotation.z
		for i: int in 120:
			_step(model)
			shook += absf(model._upper.rotation.z - last)
			last = model._upper.rotation.z
		_go(model, 2.0)
		if _palm(model, 0).x > 0.0:
			return "It never lets go of itself."
		model.in_cold = false
		_go(model, 3.0)
		if shook < 0.05:
			return "It does not shiver, %.3f." % shook
		return "" if model._motion.life.coldness() == 0.0 else "It stays cold in the warm."
	)


## The caves tell how cold everybody is, for a friend as well.
func test_the_cold_of_the_ice_caves_shows_on_the_one_who_has_it() -> String:
	var places: Dictionary = GameState.player_places.duplicate(true)
	var since: Dictionary = GameState.cold_since.duplicate(true)
	GameState.player_places[ME] = [IceDepth.ZONE, 0]
	GameState.cold_since[ME] = GameClock.elapsed_days - 30.0
	var chilled: WalkerModel = _hero("mika", ME)
	var other: WalkerModel = _hero("timo", "p_warm")
	var cold: float = GameState.cold_of(ME)
	var shows: bool = chilled.feels_cold()
	var wrong: bool = other.feels_cold()
	GameState.cold_since[ME] = GameClock.elapsed_days
	var early: bool = chilled.feels_cold()
	GameState.player_places.assign(places)
	GameState.cold_since.assign(since)
	chilled.free()
	other.free()
	if not shows:
		return "It is %.0f cold and does not show it." % cold
	return "" if not wrong and not early else "Somebody warm shivers."


func _record(by: String, result: String) -> Dictionary:
	return { "performed_by": by, "result": result, "instrument_id": "" }


func test_each_is_happy_about_its_own_good_calibration() -> String:
	return _each(func(model: WalkerModel) -> String:
		var life: HeroLife = model._motion.life
		for news: Array in [[ME, CalUncertainty.FAIL, false], ["p_other", CalUncertainty.PASS, false], [ME, CalUncertainty.PASS, true]]:
			model._hear_of_calibration(_record(news[0], news[1]))
			_step(model)
			if life.is_happy() != news[2]:
				return "A %s by %s makes it %s." % [news[1], news[0], "happy" if life.is_happy() else "nothing"]
		var from: Vector3 = _palm(model, 1)
		var most: float = 0.0
		for i: int in 80:
			_step(model)
			most = maxf(most, from.distance_to(_palm(model, 1)))
		if most < 0.2:
			return "Its hand moves %.2f m for joy." % most
		_go(model, 0.6)
		if life.is_happy():
			return "It is happy for ever."
		model._hear_of_calibration(_record(ME, CalUncertainty.PASS))
		_step(model)
		return "" if not life.is_happy() else "Two in a row are two parties."
	)


## On the host and on a guest the same news comes, and each screen shows the one who did it.
func test_host_and_guest_show_the_same_one_happy() -> String:
	var was: String = GameState.local_player_id
	var problem: String = ""
	for here: String in ["p_host", "p_guest"]:
		GameState.local_player_id = here
		var host: WalkerModel = _hero("mika", "p_host")
		var guest: WalkerModel = _hero("tuss", "p_guest")
		guest.position.x += 20.0
		for model: WalkerModel in [host, guest]:
			if not GameState.calibration_recorded.is_connected(model._hear_of_calibration):
				problem = "It does not hear of calibrations."
			model._hear_of_calibration(_record("p_guest", CalUncertainty.PASS))
			_step(model)
		if host._motion.life.is_happy() or not guest._motion.life.is_happy():
			problem = "On the screen of %s the wrong one is happy." % here
		host.free()
		guest.free()
	GameState.local_player_id = was
	return problem


func test_it_waits_for_the_page_to_close_before_it_is_happy() -> String:
	var was: String = GameState.local_player_id
	GameState.local_player_id = ME
	var problem: String = _each(func(model: WalkerModel) -> String:
		var page := Control.new()
		page.add_to_group(QuestsUI.MODAL_GROUP)
		model.get_parent().add_child(page)
		_go(model, 0.5)
		model._hear_of_calibration(_record(ME, CalUncertainty.PASS))
		_go(model, 3.0)
		var early: bool = model._motion.life.is_happy()
		page.free()
		_go(model, 0.5)
		if early:
			return "It jumps behind the page."
		return "" if model._motion.life.is_happy() else "It forgets."
	)
	GameState.local_player_id = was
	return problem


func test_each_has_its_own_ways_to_wait() -> String:
	var seen: Dictionary = {}
	for id: String in HeroBody.ids():
		var row: Dictionary = DataManager.get_record(HeroBody.TABLE, StringName(id), "bodies")
		for what: String in [row.gesture] + row.gesture_more + [row.idle, row.happy]:
			if seen.has(what):
				return "%s and %s both do %s." % [id, seen[what], what]
			seen[what] = id
	# The one that looks about in jerks turns its head much faster than the others.
	var fastest: Dictionary = {}
	var problem: String = _each(func(model: WalkerModel) -> String:
		_go(model, 1.0)
		var last: float = _nose(model)
		var most: float = 0.0
		for i: int in 600:
			_step(model)
			most = maxf(most, absf(_nose(model) - last))
			last = _nose(model)
		fastest[model._hero.id] = most
		# Every small thing really moves something.
		var tune: Dictionary = model._hero.tune
		for k: int in 1 + tune.gesture_more.size():
			model._motion.reset()
			_go(model, float(tune.gesture_every_s) * (k + 1) - 0.1)
			var far: float = 0.0
			var from: Vector3 = _palm(model, 1)
			for i: int in 120:
				_step(model)
				far = maxf(far, maxf(from.distance_to(_palm(model, 1)), absf(model._upper.position.y - model._upper_rest_y()) * 2.0))
			if far < 0.1:
				return "Its small thing %d moves %.2f m." % [k, far]
		return ""
	)
	if problem != "":
		return problem
	return "" if fastest.tuss > maxf(fastest.mika, fastest.timo) * 1.2 else "Tuss looks round no quicker than the others: %s." % fastest


func test_reduced_effects_keeps_it_calm() -> String:
	var was: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	var problem: String = _each(func(model: WalkerModel) -> String:
		var life: HeroLife = model._motion.life
		_go(model, 13.0, RUN)
		_step(model)
		if life.is_stumbling():
			return "It trips."
		_go(model, 2.0)
		var low: float = model._upper.position.y
		for i: int in 60:
			_step(model)
			if absf(model._upper.position.y - low) > 0.01:
				return "It pants."
		_go(model, 4.0)
		life.good_news()
		for i: int in 60:
			_step(model)
			if model._motion._jump > 0.0:
				return "It jumps."
		model.in_cold = true
		_go(model, 2.0)
		var at: float = model._upper.rotation.z
		for i: int in 60:
			_step(model)
			if absf(model._upper.rotation.z - at) > 0.02:
				return "It shivers."
		return ""
	)
	GameSettings.set_reduced_effects(was)
	return problem


## The poses are only looks: the player stands and turns where the game put it, at any frame rate.
func test_nothing_here_moves_the_player() -> String:
	return _each(func(model: WalkerModel) -> String:
		var npc: NpcFigure = _someone(model, Vector3(-2, 0, -1))
		for step: float in [1.0 / 144.0, 1.0 / 20.0]:
			_go(model, 13.0, RUN)
			model.in_cold = true
			model._motion.life.good_news()
			model.speed_mps = 0.0
			var stands: Transform3D = model.transform
			for i: int in roundi(8.0 / step):
				model._process(step)
				model._hero.settle(step)
				if model.transform != stands or model.speed_mps != 0.0:
					return "It moved by itself."
				for side: int in 2:
					if not model._hands[side].global_position.is_finite() or not model._hero.feet[side].global_position.is_finite():
						return "A pose broke."
			model.in_cold = false
		npc.free()
		return ""
	)


## The real walker, on real physics ticks: it starts as fast out of a stumble as from standing still.
func test_the_real_walker_starts_at_once_out_of_a_stumble() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var floor_box := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(40, 1, 40)
	floor_box.add_child(shape)
	tree.root.add_child(floor_box)
	floor_box.position = Vector3(10, 59.5, 10)
	var went: Array[float] = []
	var goes_on: bool = false
	for trips: bool in [false, true]:
		var walker := PhobosWalker.new()
		tree.root.add_child(walker)
		walker.set_physics_process(false)
		walker.global_position = Vector3(10, 60.02, 10)
		for i: int in 20:
			await tree.physics_frame
			walker.walk(Vector3.ZERO, 1.0 / 60.0)
		var life: HeroLife = walker.model._motion.life
		if trips:
			life._stumble_s = 0.7
			life._tired_s = 2.0
			life._happy_s = 1.0
		var from: Vector3 = walker.global_position
		for i: int in 12:
			await tree.physics_frame
			walker.walk(Vector3.RIGHT, 1.0 / 60.0)
		await tree.process_frame
		went.append((walker.global_position - from).length())
		goes_on = life.is_stumbling() or life.is_tired() or life.is_happy()
		walker.free()
	floor_box.free()
	if went[0] < 0.1 or went[0] > 5.0 or absf(went[0] - went[1]) > 0.001:
		return "It walks %.3f m, and %.3f m out of a stumble." % [went[0], went[1]]
	return "" if not goes_on else "It stumbles on while it walks."
