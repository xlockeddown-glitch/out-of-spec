extends "res://tests/moon_animal_play.gd"
## The station cat at the belt hub, the brick tortoise in Hairbreadth and the slipper hedgehog in the Quiet House:
## what a day deals, and the games as they are played with the key, the pad and the mouse, also with the games' own
## setting. What the host says to them is in test_moon_meetings.gd and test_moon_meetings_coop.gd.

const Yard: GDScript = preload("res://tests/test_maybe_yard.gd")
const ROOMS: Dictionary[String, String] = {"brick_tortoise": Hairbreadth.ID, "slipper_hedgehog": QuietHouse.ID}


func _mode(mode: MinigameSettings.Mode, body: Callable) -> String:
	var held := MinigameSettings.mode()
	MinigameSettings.set_mode(mode)
	var said: String = await body.call()
	MinigameSettings.set_mode(held)
	return said


## Runs `body(scene, animal)` in the animal's room.
func _in_room(kind: String, body: Callable) -> String:
	var yard: RefCounted = Yard.new()
	var met: Dictionary = GameState.animals_met.duplicate(true)
	var asked: bool = FarmCommands.guest
	return await yard._held(func() -> String:
		return await StateHelper.new()._with_state(func() -> String:
			GameState.local_player_id = ME
			GameState.animals_met = {}
			GameClock.elapsed_days = DAY + 0.4
			var scene: WalkAreaScene = yard._scene(ROOMS[kind])
			await _tree().physics_frame
			await _tree().physics_frame
			var animal: RoomAnimal = null
			for job: Node3D in scene.cave_jobs:
				if job is RoomAnimal:
					animal = job
			var said := "There is no animal in %s." % ROOMS[kind]
			if animal != null:
				animal.set_process(false)
				said = await body.call(scene, animal)
			scene.free()
			GameState.animals_met = met
			FarmCommands.guest = asked
			return said))


func _walk_to(scene: WalkAreaScene, at: Vector3) -> void:
	scene.walker.global_position = Vector3(at.x, scene.walker.global_position.y, at.z)
	scene.walker.velocity = Vector3.ZERO


func _step(way: String, click: Clickable) -> void:
	if way == "click":
		click.clicked.emit()
	else:
		_press(way == "pad")


# --- What a day deals -------------------------------------------------------------

func test_every_try_can_be_done() -> String:
	var orders: Dictionary = {}
	var first: Dictionary = {}
	for day: int in 60:
		for turn: int in 3:
			for kind: String in ["station_cat", "brick_tortoise", "slipper_hedgehog"]:
				if MoonMeetings.plan(77, kind, day, turn) != MoonMeetings.plan(77, kind, day, turn):
					return "The %s has two minds." % kind
			var cat := MoonMeetings.plan(77, "station_cat", day, turn)
			if cat.path[0] != 3 or cat.path[-1] != 0 or cat.answer != cat.path.size() - 1 or cat.waits.size() != cat.answer or cat.feints.size() != cat.answer:
				return "The cat does not come down from the top: %s" % cat
			if cat.path.slice(0, -1).has(0) or cat.waits.min() < 1000 or cat.waits.max() > 2400:
				return "The cat is down early, or makes one wait: %s" % cat
			var shell := MoonMeetings.plan(77, "brick_tortoise", day, turn)
			var bricks: Dictionary = {}
			for which: int in shell.order:
				bricks[which] = true
			var falls: Array = shell.falls.duplicate()
			falls.sort()
			if bricks.size() != shell.order.size() or falls != range(shell.order.size()) or shell.order.size() not in [3, 4]:
				return "Bricks that are there twice, or two on one spot: %s" % shell
			orders[shell.answer] = true
			var hog := MoonMeetings.plan(77, "slipper_hedgehog", day, turn)
			first[hog.path[0]] = true
			if hog.path.size() != 5:
				return "Not enough corners for every stop and every fright: %s" % hog
			for i: int in range(1, hog.path.size()):
				if hog.path[i] / 3 == hog.path[i - 1] / 3 or hog.path[i] % 3 == hog.path[i - 1] % 3:
					return "It only goes next door: %s" % hog
	if orders.size() < 20 or first.size() != MoonMeetings.CORNERS:
		return "Too much the same: %d orders, %d corners." % [orders.size(), first.size()]
	# A right order is told from every other one.
	var all: Dictionary = {}
	for a: int in 4:
		for b: int in 4:
			for c: int in 4:
				all[MoonMeetings.order_code([a, b, c] as Array[int])] = true
				all[MoonMeetings.order_code([a, b, c, 0] as Array[int])] = true
	return "" if all.size() == 128 else "Two orders are one number."


func test_their_words_fit() -> String:
	for kind: String in ["station_cat", "brick_tortoise", "slipper_hedgehog", "garden_mole"]:
		var say := MoonMeetings.words(kind)
		for key: String in say:
			if not say[key] is String:
				continue
			var line: String = say[key]
			if line.length() > (36 if key in ["verb", "pull", "lift", "knock", "name", "sign"] else 120) or line.split(" ").size() > 18 or "—" in line:
				return "Mend '%s' of the %s: %s" % [key, kind, line]
			if key in ["verb", "pull", "lift", "knock"] and line.ends_with("."):
				return "A key has no full stop: %s" % line
	return ""


func test_the_notebook_says_where_to_look() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.local_player_id = ME
		var held: Dictionary = GameState.action_counts.duplicate(true)
		GameState.action_counts = {}
		var text := ""
		for page: Dictionary in Notebook.PAGES:
			text += str(Notebook.sections(page.id, GameState, ME))
		GameState.action_counts = {ME: {"meet_station_cat": 1, "meet_brick_tortoise": 1}}
		var later := ""
		for page: Dictionary in Notebook.PAGES:
			later += str(Notebook.sections(page.id, GameState, ME))
		GameState.action_counts = held
		if text.count("Somewhere at the asteroid belt.") != 1 or "Station cat" in text or "Slipper hedgehog" in text:
			return "No hint for the cat, or its name before one has met it."
		if "Slipper hedgehog" in later or not "Station cat" in later or not "Brick tortoise" in later:
			return "The ones one has met are not named."
		return "")


# --- The station cat --------------------------------------------------------------

func _cat_ready(hub: BeltHub) -> StationCat:
	var cat := hub.cat
	cat.set_process(false)
	_stand_by(hub, cat.global_position, Vector3(1.4, 0.1, 2.6))
	return cat


## The words with the key hang over the cat's helmet, not in front of its face.
func _words_over(hub: BeltHub, cat: StationCat) -> String:
	hub._update_verb_prompt(cat.pull_click)
	var words := hub._verb_prompt.get_rect()
	var top := INF
	for mesh: MeshInstance3D in cat.rig.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree():
			var box := mesh.global_transform * mesh.get_aabb()
			top = minf(top, hub.camera.unproject_position(box.get_center() + Vector3.UP * box.size.y * 0.5).y)
	return "" if hub._verb_prompt.visible and words.end.y < top else "On seat %d the words end at %.0f and the cat begins at %.0f." % [cat.seat, words.end.y, top]


func test_the_cat_comes_down_with_the_key_the_pad_and_a_click() -> String:
	return await _on(Shuttle.BELT, func(hub: BeltHub) -> String:
		var cat := _cat_ready(hub)
		var stage := MoonAnimal.Stage
		if hub._nearby_pick() != cat.click or cat.click.verb != "Play with the cat":
			return "The key does not find the cat."
		for way: String in ["key", "pad", "click"]:
			GameState.animals_met = {}
			if not _run(cat, func() -> bool: return cat._asleep):
				return "It does not go back to sleep."
			_step(way, cat.click)
			if cat.stage != stage.READY or not _run(cat, func() -> bool: return cat.stage == stage.PLAY):
				return "The %s does not wake it." % way
			if cat.click.enabled or not cat.pull_click.enabled or hub._nearby_pick() != cat.pull_click or cat.sign.visible:
				return "The string is not what the key works on."
			var jumps := 0
			while cat.stage == stage.PLAY and jumps < 9:
				if not _run(cat, func() -> bool: return cat.doing == StationCat.Do.WIGGLE and not cat.leaping()):
					return "It never wiggles."
				var covered := _words_over(hub, cat)
				if covered != "":
					return covered
				_step(way, cat.pull_click)
				if cat.doing != StationCat.Do.LEAP:
					return "The %s does not pull the string." % way
				jumps += 1
				if not _run(cat, func() -> bool: return cat.doing != StationCat.Do.LEAP or cat.stage != stage.PLAY):
					return "It never lands."
			if jumps != cat.plan.answer or cat.seat != 0 or not _run(cat, func() -> bool: return cat.stage == stage.SHOW, 1.0):
				return "%d jumps, and it sits on %d." % [jumps, cat.seat]
			if not cat.good or not GameState.met_today("station_cat", ME):
				return "It came down for nothing: %s" % cat._reply
			if not _run(cat, func() -> bool: return cat.stage == stage.IDLE):
				return "It stays there for good."
		# It is back up on its pipe, and the picture goes back.
		_run(cat, func() -> bool: return cat._asleep and cat._close == 0.0)
		cat._process(0.05)
		return "" if cat.seat == 3 and cat.bun.visible and hub.camera.target == hub.walker else "It is not back on its pipe.")


func test_pulling_early_or_late_costs_the_cat_nothing_but_patience() -> String:
	return await _on(Shuttle.BELT, func(hub: BeltHub) -> String:
		var cat := _cat_ready(hub)
		var stage := MoonAnimal.Stage
		var xp := GameState.skill_xp("taming", ME)
		for early: bool in [true, false]:
			cat.use()
			_run(cat, func() -> bool: return cat.stage == stage.PLAY)
			var misses := 0
			while cat.stage == stage.PLAY and misses < 9:
				if early:
					_run(cat, func() -> bool: return cat.stage != stage.PLAY or cat.doing == StationCat.Do.WATCH)
					if cat.stage == stage.PLAY:
						cat.pull()
						misses += 1
						if cat.doing != StationCat.Do.SULK or cat.seat != 3:
							return "An early pull is not noticed."
				else:
					if _run(cat, func() -> bool: return cat.stage != stage.PLAY or cat.doing == StationCat.Do.WIGGLE) and cat.stage == stage.PLAY:
						misses += 1
						_run(cat, func() -> bool: return cat.doing != StationCat.Do.WIGGLE or cat.stage != stage.PLAY)
			if misses != (3 if early else 6):
				return "It waits for %d misses, early: %s." % [misses, early]
			if not _run(cat, func() -> bool: return cat.stage == stage.SHOW, 1.0) or cat.good or not GameState.animals_met.is_empty() or GameState.skill_xp("taming", ME) != xp:
				return "A cat that is tired of it counted."
			_run(cat, func() -> bool: return cat.stage == stage.IDLE)
		cat.use()
		_run(cat, func() -> bool: return cat.stage == stage.PLAY)
		_stand_by(hub, cat.global_position, Vector3(0, 0, 12))
		cat._process(0.05)
		return "" if cat.stage == stage.IDLE and GameState.animals_met.is_empty() else "Walking away does not end it.")


func test_the_cat_takes_the_games_own_setting() -> String:
	var spans: Dictionary = {}
	for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.SHARP]:
		await _mode(mode, func() -> String:
			spans[mode] = StationCat.window_s()
			return "")
	if spans[MinigameSettings.Mode.RELAXED] < spans[MinigameSettings.Mode.STANDARD] * 1.4 or spans[MinigameSettings.Mode.SHARP] >= spans[MinigameSettings.Mode.STANDARD]:
		return "The wiggle takes as long with every setting: %s" % spans
	return await _mode(MinigameSettings.Mode.OFF, func() -> String:
		return await _on(Shuttle.BELT, func(hub: BeltHub) -> String:
			var cat := _cat_ready(hub)
			cat.use()
			_run(cat, func() -> bool: return cat.stage == MoonAnimal.Stage.PLAY)
			for i: int in cat.plan.answer:
				cat.pull()
				if cat.doing != StationCat.Do.LEAP:
					return "With the games off it is still a matter of timing."
				_run(cat, func() -> bool: return cat.doing != StationCat.Do.LEAP or cat.stage != MoonAnimal.Stage.PLAY)
			_run(cat, func() -> bool: return cat.stage == MoonAnimal.Stage.SHOW, 1.0)
			return "" if cat.good else "It does not come down."))


# --- The brick tortoise -----------------------------------------------------------

## Plays up to the moment the bricks lie about.
func _sneezed(t: BrickTortoise) -> bool:
	t.use()
	return _run(t, func() -> bool: return t.stage == MoonAnimal.Stage.CHOOSE) and _run(t, func() -> bool: return t._flying.is_empty(), 2.0)


func test_the_bricks_go_back_with_the_key_the_pad_and_a_click() -> String:
	return await _in_room("brick_tortoise", func(scene: WalkAreaScene, t: BrickTortoise) -> String:
		var stage := MoonAnimal.Stage
		for way: String in ["key", "pad", "click"]:
			GameState.animals_met = {}
			_walk_to(scene, t.global_position + Vector3(0.4, 0, 1.5))
			t._process(0.05)
			if t.sign.visible or not "Look at its shell" in scene.nearest_target().get("hint", ""):
				return "The key does not find the tortoise: %s" % scene.nearest_target()
			_step(way, t.click)
			if t.stage != stage.READY or t.brick_clicks.any(func(on: Clickable) -> bool: return on.enabled):
				return "The %s does not start it." % way
			if not _run(t, func() -> bool: return t.stage == stage.CHOOSE) or not _run(t, func() -> bool: return t._flying.is_empty(), 2.0):
				return "It never sneezed."
			for which: int in t.plan.order:
				if t.bricks[which].global_position.y > 0.3:
					return "A brick hangs in the air: %s" % t.bricks[which].global_position
				_walk_to(scene, t.bricks[which].global_position + (t.bricks[which].global_position - t.global_position).normalized() * 0.3)
				if t.nearest() != which or not "Put this brick back" in scene.nearest_target().get("hint", ""):
					return "The key takes another brick."
				_step(way, t.brick_clicks[which])
				if t.picks[-1] != which or t.is_down(which):
					return "The %s does not put it back." % way
			if not _run(t, func() -> bool: return t.stage == stage.SHOW, 3.0) or not t.good or not GameState.met_today("brick_tortoise", ME):
				return "The right order does not count: %s" % t._reply
			for which: int in t.plan.order:
				if t.bricks[which].position.distance_to(t.slot(t.plan.order.find(which))) > 0.5:
					return "A brick is not on its back."
			if not _run(t, func() -> bool: return t.stage == stage.IDLE):
				return "It shows itself for good."
		return "")


func test_a_wrong_order_and_walking_away_cost_nothing() -> String:
	return await _in_room("brick_tortoise", func(scene: WalkAreaScene, t: BrickTortoise) -> String:
		var stage := MoonAnimal.Stage
		var xp := GameState.skill_xp("taming", ME)
		_walk_to(scene, t.global_position + Vector3(0.4, 0, 1.5))
		if not _sneezed(t):
			return "It never sneezed."
		var order: Array = t.plan.order.duplicate()
		order.reverse()
		for which: int in order:
			_walk_to(scene, t.bricks[which].global_position)
			t.lift(which)
			t.lift(which)
		if t.picks != order or not _run(t, func() -> bool: return t.stage == stage.SHOW, 3.0) or t.good:
			return "The wrong way round was good enough."
		_run(t, func() -> bool: return t._flying.is_empty(), 2.0)
		for nth: int in t.plan.order.size():
			if t.bricks[t.plan.order[nth]].position.distance_to(t.slot(nth)) > 0.02:
				return "It does not sort them itself."
		if not _run(t, func() -> bool: return t.stage == stage.IDLE) or not GameState.animals_met.is_empty() or GameState.skill_xp("taming", ME) != xp:
			return "A wrong order counted."
		_walk_to(scene, t.global_position + Vector3(0.4, 0, 1.5))
		if not _sneezed(t):
			return "It does not play twice."
		_walk_to(scene, t.global_position + Vector3(11, 0, 2))
		if t.nearest() != -1:
			return "One puts a brick back from far away."
		t._process(0.05)
		if t.stage != stage.IDLE or t.bricks.any(func(brick: Node3D) -> bool: return brick.visible and brick.global_position.y < 0.5):
			return "Walking away leaves its bricks on the floor."
		return "")


func test_the_tortoise_takes_the_games_own_setting() -> String:
	return await _in_room("brick_tortoise", func(scene: WalkAreaScene, t: BrickTortoise) -> String:
		var spans: Dictionary = {}
		for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.OFF]:
			var why: String = await _mode(mode, func() -> String:
				spans[mode] = t.look_s()
				if mode != MinigameSettings.Mode.OFF:
					return ""
				# With the games off the right brick says so itself.
				_walk_to(scene, t.global_position + Vector3(0.4, 0, 1.5))
				if not _sneezed(t):
					return "It never sneezed."
				for nth: int in t.plan.order.size():
					var most: Dictionary = {}
					for i: int in 30:
						t._process(0.05)
						for which: int in t.plan.order:
							if t.is_down(which):
								most[which] = maxf(most.get(which, 0.0), t.bricks[which].global_position.y)
					var best: int = most.keys()[0]
					for which: int in most:
						if most[which] > most[best]:
							best = which
					if best != t.plan.order[nth]:
						return "Brick %d hops, and %d is next." % [best, t.plan.order[nth]]
					_walk_to(scene, t.bricks[best].global_position)
					t.lift(best)
				_run(t, func() -> bool: return t.stage == MoonAnimal.Stage.SHOW, 3.0)
				return "" if t.good else "The right order does not count.")
			if why != "":
				return why
		return "" if spans[MinigameSettings.Mode.RELAXED] > spans[MinigameSettings.Mode.STANDARD] * 1.4 \
				and spans[MinigameSettings.Mode.OFF] >= spans[MinigameSettings.Mode.RELAXED] else "One has as long to look with every setting: %s" % spans)


# --- The slipper hedgehog ---------------------------------------------------------

## Walks up to where it sits, `mps` fast, and stands still for a while whenever it has heard `most`. False when it
## curled up, or after a minute.
func _follow(scene: WalkAreaScene, hog: SlipperHedgehog, mps: float, most: float) -> bool:
	var stops := hog.stops
	var frights := hog.frights
	var waits := false
	for i: int in 1200:
		if hog.stops != stops or hog.stage != MoonAnimal.Stage.PLAY:
			return hog.stops != stops
		if hog.frights != frights:
			return false
		if hog.doing == SlipperHedgehog.Do.LISTEN:
			waits = hog.heard > (0.05 if waits else most)
			if not waits:
				var off := hog.global_position - scene.walker.global_position
				off.y = 0.0
				_walk_to(scene, scene.walker.global_position + off.limit_length(mps * 0.05))
		hog._process(0.05)
	return false


func _start_hog(scene: WalkAreaScene, hog: SlipperHedgehog, way: String = "click") -> bool:
	_run(hog, func() -> bool: return hog._way.is_empty() and hog.stage == MoonAnimal.Stage.IDLE)
	_walk_to(scene, hog.global_position + Vector3(0, 0, 1.1 if hog.global_position.z < 0 else -1.1))
	hog._process(0.05)
	hog._process(0.05)
	_step(way, hog.click)
	return _run(hog, func() -> bool: return hog.stage == MoonAnimal.Stage.PLAY)


func test_the_hedgehog_is_followed_by_standing_still_in_between() -> String:
	return await _in_room("slipper_hedgehog", func(scene: WalkAreaScene, hog: SlipperHedgehog) -> String:
		var stage := MoonAnimal.Stage
		for way: String in ["key", "pad", "click"]:
			GameState.animals_met = {}
			if not _start_hog(scene, hog, way):
				return "The %s does not start it: %s" % [way, scene.nearest_target()]
			var began: float = hog._life
			if not _follow(scene, hog, 4.0, 0.6) or not _follow(scene, hog, 4.0, 0.6) or hog.frights != 0:
				return "Careful steps are too loud."
			if hog._life - began > 30.0 or hog._life - began < 6.0:
				return "It takes %.0f seconds." % (hog._life - began)
			if not _run(hog, func() -> bool: return hog.stage == stage.SHOW, 1.0) or not hog.good or not GameState.met_today("slipper_hedgehog", ME):
				return "It did not stay: %s" % hog._reply
			_run(hog, func() -> bool: return hog._way.is_empty(), 2.0)
			if hog.distance() > 1.6:
				return "It does not come to the player."
			if not _run(hog, func() -> bool: return hog.stage == stage.IDLE):
				return "It shows itself for good."
		return "")


func test_running_makes_it_curl_up_and_costs_nothing() -> String:
	return await _in_room("slipper_hedgehog", func(scene: WalkAreaScene, hog: SlipperHedgehog) -> String:
		var xp := GameState.skill_xp("taming", ME)
		if not _start_hog(scene, hog):
			return "It does not start."
		for nth: int in 3:
			_run(hog, func() -> bool: return hog.doing == SlipperHedgehog.Do.LISTEN)
			# From the other side of the room.
			_walk_to(scene, hog.global_position + Vector3(0, 0, 5.0 if hog.global_position.z < 0 else -5.0))
			hog._process(0.05)
			if _follow(scene, hog, 6.4, 9.0):
				return "Nobody hears it when one runs the whole way."
			if nth < 2 and (hog.doing != SlipperHedgehog.Do.ROLLED or not _run(hog, func() -> bool: return hog.doing == SlipperHedgehog.Do.LISTEN)):
				return "It does not go somewhere else."
		if not _run(hog, func() -> bool: return hog.stage == MoonAnimal.Stage.SHOW, 1.0) or hog.good:
			return "Three frights are not enough for it."
		if not _run(hog, func() -> bool: return hog.stage == MoonAnimal.Stage.IDLE) or not GameState.animals_met.is_empty() or GameState.skill_xp("taming", ME) != xp:
			return "A fright counted."
		# With the games off, steps make no noise.
		return await _mode(MinigameSettings.Mode.OFF, func() -> String:
			if not _start_hog(scene, hog):
				return "It does not play twice."
			return "" if _follow(scene, hog, 6.4, 9.0) and _follow(scene, hog, 6.4, 9.0) else "It still listens with the games off."))


## Two things want the same key here, and the nearer one gets it.
func test_the_thermometer_and_the_hedgehog_share_the_key_by_distance() -> String:
	return await _in_room("slipper_hedgehog", func(scene: WalkAreaScene, hog: SlipperHedgehog) -> String:
		var held: Dictionary = GameState.quiet_state.duplicate(true)
		GameState.quiet_state = {"step": 13, "met": true, "fed": true, "letters": true, "asks": 2, "watch": true, "most": 1, "alarm": 1}
		var dial: Vector3 = DailyDials.SPOTS["quiet_warm"]
		var reads: String = DailyDials.row("quiet_warm").prompt
		hog._way.clear()
		hog.position = SlipperHedgehog.CORNERS[5]
		hog._process(0.01)
		var said := "" if DailyDials.is_open(GameState, "quiet_warm") else "The thermometer is not to be read yet."
		for share: float in [0.1, 0.3, 0.45, 0.55, 0.7, 0.9]:
			# From the hedgehog to the thermometer.
			_walk_to(scene, hog.position.lerp(Vector3(dial.x, 0, dial.z), share))
			if hog.target().is_empty() or scene._dist(dial) > WalkArea.REACH_M:
				said = "Both are to be in reach at %s." % share
			var hint: String = scene.nearest_target().get("hint", "")
			if hint.contains(reads if share < 0.5 else hog.words().name) or not hint.contains(hog.words().name if share < 0.5 else reads):
				said = "%d%% of the way to the thermometer the key says: %s" % [share * 100, hint]
			if said != "":
				break
		if said == "":
			# The key does what it says: it starts the round and opens no book.
			_walk_to(scene, hog.position + Vector3(-0.3, 0, -0.2))
			_press()
			if hog.stage != MoonAnimal.Stage.READY:
				said = "The key does not reach the hedgehog in its corner."
		GameState.quiet_state = held
		return said)


## After a round it walks to where the next one starts. Until it is there, nothing says that one can start.
func test_nobody_is_asked_to_follow_it_while_it_walks_home() -> String:
	return await _in_room("slipper_hedgehog", func(scene: WalkAreaScene, hog: SlipperHedgehog) -> String:
		var name_of: String = hog.words().name
		for way: String in ["key", "pad", "click"]:
			hog._way.clear()
			# The first time shows where the next round starts, and then it begins on the other side of the room.
			for from: int in 2:
				hog.turn = 0
				hog.go(MoonAnimal.Stage.SHOW)
				hog.position = SlipperHedgehog.CORNERS[3] if hog.corner(0).z < 0 else SlipperHedgehog.CORNERS[0]
				hog.finish()
			var steps := 0
			while not hog._way.is_empty():
				hog._process(0.1)
				if hog._way.is_empty():
					break
				_walk_to(scene, hog.global_position + Vector3(0.9, 0, 0))
				var hint: String = scene.nearest_target().get("hint", "")
				if hog.click.enabled or hog.pick() != null or not hog.target().is_empty() or hint.contains(name_of) or hog.sign.visible:
					return "It is offered on its way home: %s" % hint
				# Where nothing else is in reach, the key is pressed too. Elsewhere it opens that other thing.
				if way != "click" and hint == "":
					_step(way, hog.click)
				if hog.stage != MoonAnimal.Stage.IDLE:
					return "The %s starts a round on its way home." % way
				steps += 1
			if steps < 10 or hog.position != hog.corner(0):
				return "It goes home in %d steps." % steps
			scene._hint_dirty = false
			_walk_to(scene, hog.global_position + Vector3(0, 0, 0.3 if hog.position.z < 0 else -0.3))
			hog._process(0.05)
			if not hog.click.enabled or not scene.nearest_target().get("hint", "").contains(name_of):
				return "It is not offered again when it is home at %s: %s" % [hog.position, scene.nearest_target().get("hint", "")]
			_step(way, hog.click)
			if hog.stage != MoonAnimal.Stage.READY:
				return "The %s does not start the next round." % way
			hog.go(MoonAnimal.Stage.IDLE)
		# A new day has a new path, and it walks to where that one starts.
		for later: int in 12:
			GameClock.elapsed_days += 1.0
			hog.layout()
			_run(hog, func() -> bool: return hog._way.is_empty())
			if hog.position != hog.corner(0) or hog.corner(1).distance_to(hog.position) < 2.0:
				return "On day %d it starts at %s." % [later, hog.position]
		return "")


func _touches(scene: WalkAreaScene, at: Vector3, radius: float = 0.3) -> String:
	var ask := PhysicsShapeQueryParameters3D.new()
	var form := SphereShape3D.new()
	form.radius = radius
	ask.shape = form
	ask.collision_mask = 1
	ask.exclude = [scene.walker.get_rid()]
	ask.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.5)
	var hits := scene.get_world_3d().direct_space_state.intersect_shape(ask, 1)
	return "" if hits.is_empty() else str((hits[0].collider as Node).get_path())


func _walks_clear(scene: WalkAreaScene, hog: SlipperHedgehog) -> String:
	while not hog._way.is_empty():
		hog._walk(0.05)
		var why := _touches(scene, hog.global_position)
		if why != "":
			return "runs into %s at %s." % [why, hog.position]
	return ""


## From every corner, to a player on any side of it, and back home from there.
func test_it_runs_into_nothing_on_its_way_to_the_player_and_home() -> String:
	return await _in_room("slipper_hedgehog", func(scene: WalkAreaScene, hog: SlipperHedgehog) -> String:
		var tried := 0
		for nth: int in MoonMeetings.CORNERS:
			for turn: int in 16:
				for far: float in [0.8, 1.45]:
					var home: Vector3 = SlipperHedgehog.CORNERS[nth]
					var at := home + Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 16.0) * far
					if _touches(scene, at, 0.35) != "":
						continue
					tried += 1
					hog.position = home
					_walk_to(scene, at)
					hog.go(MoonAnimal.Stage.SHOW)
					hog._sit_beside()
					var why := _walks_clear(scene, hog)
					if why != "":
						return "From corner %d to a player at %s it %s" % [nth, at, why]
					var beside := hog.position
					for to: int in MoonMeetings.CORNERS:
						hog.position = beside
						hog.trot_to(SlipperHedgehog.CORNERS[to])
						why = _walks_clear(scene, hog)
						if why != "":
							return "From a player at %s next to corner %d back to corner %d it %s" % [at, nth, to, why]
		return "" if tried > 100 else "Only %d places tried." % tried)


func test_it_walks_round_the_furniture_and_sleeps_elsewhere_at_night() -> String:
	return await _in_room("slipper_hedgehog", func(scene: WalkAreaScene, hog: SlipperHedgehog) -> String:
		for from: int in MoonMeetings.CORNERS:
			for to: int in MoonMeetings.CORNERS:
				if from / 3 == to / 3:
					continue
				hog.position = SlipperHedgehog.CORNERS[from]
				hog.trot_to(SlipperHedgehog.CORNERS[to])
				while not hog._way.is_empty():
					var why := _touches(scene, hog.global_position)
					if why != "":
						return "It runs into %s at %s." % [why, hog.position]
					hog._walk(0.05)
		hog.trot_to(hog.corner(0))
		hog._process(0.05)
		if not hog.visible:
			return "It is out at day."
		var held: Dictionary = GameState.quiet_state.duplicate(true)
		GameState.quiet_state[BedsCase.KEY] = {"night": 1}
		var night := BedsCase.is_night(GameState.quiet_state)
		hog._process(0.05)
		_walk_to(scene, hog.global_position + Vector3(0.9, 0, 0.9))
		var awake: bool = hog.visible or hog.click.enabled or not hog.target().is_empty()
		GameState.quiet_state = held
		hog._process(0.05)
		if not night:
			return "This test makes no night."
		return "It is up at night." if awake else ("" if hog.visible else "It never comes back."))


# --- Their places -----------------------------------------------------------------

## Nothing else that is used in the room is as near as the animal, and a walker still gets everywhere.
func test_they_stand_in_nobodys_way() -> String:
	for kind: String in ROOMS:
		var why: String = await _in_room(kind, func(scene: WalkAreaScene, animal: RoomAnimal) -> String:
			var homes: Array[Vector3] = [animal.position]
			if kind == "slipper_hedgehog":
				homes.assign(SlipperHedgehog.CORNERS)
			else:
				for at: Vector3 in BrickTortoise.SPOTS:
					homes.append(animal.position + at)
			for home: Vector3 in homes:
				for target: Array in scene.area.targets():
					var off: Vector3 = scene.area.cell_to_world(target[2]) - home
					if Vector2(off.x, off.z).length() < 0.9:
						return "%s is on top of %s." % [kind, target]
			var yard: RefCounted = Yard.new()
			var from: Vector2 = yard._flat(scene.area.cell_to_world(scene.area.spawn_cell))
			var solid := animal.get_node_or_null(^"Solid") as CollisionObject3D
			var after: Dictionary = yard._flood(scene, from, 0.35)
			if solid != null:
				solid.collision_layer = 0
				await _tree().physics_frame
				await _tree().physics_frame
				var before: Dictionary = yard._flood(scene, from, 0.35)
				# Only its own box is gone from the floor: about 1.7 m by 2.2 m with the walker's width.
				var lost: float = (before.size() - after.size()) * Yard.STEP_M * Yard.STEP_M
				if lost > 4.6 or lost < 1.0:
					return "The %s takes %.1f square meters away." % [kind, lost]
			return "" if after.size() > 200 else "The walker stands still.")
		if why != "":
			return why
	return ""
