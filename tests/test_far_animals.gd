extends "res://tests/moon_animal_play.gd"
## The water bear on Phobos and the crate crab on Deimos: what a day deals, and the games as they are played with the
## key, the pad and a click, also with the games' own setting. What the host says to them is in test_moon_meetings.gd
## and test_moon_meetings_coop.gd.

const KINDS: Array[String] = ["water_bear", "crate_crab"]


func _mode(mode: MinigameSettings.Mode, body: Callable) -> String:
	var held := MinigameSettings.mode()
	MinigameSettings.set_mode(mode)
	var said: String = await body.call()
	MinigameSettings.set_mode(held)
	return said


func _step(way: String, click: Clickable) -> void:
	if way == "click":
		click.clicked.emit()
	else:
		_press(way == "pad")


func _animal_ready(hub: PhobosHub) -> MoonAnimal:
	var animal: MoonAnimal = hub.animal
	animal.set_process(false)
	# The crab is met on the side away from the tunnel's hatch.
	_stand_by(hub, animal.global_position, Vector3(-1.9, 0.1, -1.9) if animal is CrateCrab else Vector3(1.9, 0.1, 1.9))
	return animal


# --- The button while a game is on ----------------------------------------------------

## The animals of the hubs, the older ones too.
const AT_HUBS: Dictionary[String, StringName] = {
	"water_bear": &"animal", "crate_crab": &"animal", "station_hamster": &"station_animal", "cargo_raccoon": &"station_animal", "moon_mouse": &"mouse", "station_cat": &"cat", "snow_weasel": &"weasel"}


## Counts the presses that reach anything here but the animal.
func _count_others(hub: PhobosHub, animal: MoonAnimal, hits: Array) -> void:
	var own: Array = [animal.click, animal.get("lamp_click"), animal.get("knock_click")]
	if animal is SnowWeasel:
		own.append_array(animal.hole_clicks)
	own.append_array(_choices(animal))
	for found: Node in hub.find_children("*", "Clickable", true, false):
		var click := found as Clickable
		if not click in own:
			click.clicked.connect(func() -> void: hits.append(click.verb if click.verb != "" else String(click.name)))


## The cards or the lamps one picks from.
func _choices(animal: MoonAnimal) -> Array:
	return animal.card_clicks if animal is BallHamster else animal.lamp_clicks if animal is LampRaccoon else []


func _two_presses(hub: PhobosHub, kind: String, pad: bool) -> String:
	var animal: MoonAnimal = hub.get(AT_HUBS[kind])
	animal.set_process(false)
	var hits: Array = []
	_count_others(hub, animal, hits)
	var tried: bool = false
	for turn: int in 8:
		_stand_by(hub, animal.global_position, Vector3(animal.near_m * 0.9, 0.1, 0.0).rotated(Vector3.UP, turn * PI / 4.0))
		animal.go(MoonAnimal.Stage.IDLE)
		if (hub._nearest_pick() if pad else hub._nearby_pick()) != animal.click:
			continue  # something else is nearer from there
		_press(pad)
		if animal.stage != MoonAnimal.Stage.READY:
			return "The %s does not start." % kind
		_press(pad)
		if not hits.is_empty() or hub._leaving:
			return "The second press beside the %s goes to something else: %s" % [kind, hits]
		for stage: MoonAnimal.Stage in [MoonAnimal.Stage.READY, MoonAnimal.Stage.PLAY, MoonAnimal.Stage.CHOOSE, MoonAnimal.Stage.SHOW]:
			# The older ones show how it went for a moment, and the bear and the crab are used while they play.
			if (stage == MoonAnimal.Stage.PLAY and AT_HUBS[kind] != &"station_animal") \
					or (stage == MoonAnimal.Stage.SHOW and not AT_HUBS[kind] in [&"animal", &"station_animal"]):
				continue
			animal.go(stage)
			if stage == MoonAnimal.Stage.CHOOSE and (animal is SnowWeasel or not _choices(animal).is_empty()):
				continue  # its holes, cards or lamps can be picked then
			for i: int in 3:  # a hint that was cut short comes back once
				hub._toast_left = 0.0
				hub._process(0.0)
			if hub._verb_prompt.visible:
				return "While the %s is busy the words hang over something else: %s" % [kind, hub._verb_prompt._shown_verb]
			if hub._hint.text != String(animal.words().name):
				return "While the %s is busy the line names something else: %s" % [kind, hub._hint.text]
			_press(pad)
		if not hits.is_empty() or hub._leaving:
			return "While the %s waits a press goes to something else: %s" % [kind, hits]
		tried = true
	return "" if tried else "Nowhere beside the %s does the button start it." % kind


func test_a_second_press_goes_to_nothing_else() -> String:
	var device: Controls.Device = Controls.last_device
	var present: bool = Controls.pad_present_override
	var problems: Array[String] = []
	for pad: bool in [true, false]:
		Controls.pad_present_override = pad
		for kind: String in AT_HUBS:
			Controls.last_device = Controls.Device.PAD if pad else Controls.Device.KEY
			var said: String = await _on(MoonMeetings.KINDS[kind].place, func(hub: PhobosHub) -> String: return _two_presses(hub, kind, pad))
			if said != "":
				problems.append("%s: %s" % ["Pad" if pad else "Key", said])
	Controls.pad_present_override = present
	Controls.last_device = device
	return " ".join(problems)


# --- What a day deals -------------------------------------------------------------

func test_every_try_can_be_done() -> String:
	var counts: Dictionary = {}
	var shivers: Dictionary = {}
	for day: int in 60:
		for turn: int in 3:
			for kind: String in KINDS:
				if MoonMeetings.plan(77, kind, day, turn) != MoonMeetings.plan(77, kind, day, turn):
					return "The %s has two minds." % kind
			var bear := MoonMeetings.plan(77, "water_bear", day, turn)
			if bear.shivers.size() != WaterBear.PAIRS or bear.answer != 1:
				return "The bear has the wrong number of legs: %s" % bear
			shivers[bear.shivers] = true
			var crab := MoonMeetings.plan(77, "crate_crab", day, turn)
			var code := 0
			for i: int in crab.rounds.size():
				var knocks: int = crab.rounds[i]
				if knocks < 2 or knocks >= CrateCrab.DOTS or (i > 0 and knocks == crab.rounds[i - 1]):
					return "Too many knocks, or as many as before: %s" % crab
				code = code * 10 + knocks
			if crab.rounds.size() != 3 or crab.answer != code:
				return "The crab wants something else than it knocks: %s" % crab
			counts[code] = true
	return "" if counts.size() >= 15 and shivers.size() >= 6 else "Too much the same: %d knocks, %d shivers." % [counts.size(), shivers.size()]


func test_their_words_fit() -> String:
	for kind: String in KINDS:
		var say := MoonMeetings.words(kind)
		for key: String in say:
			if not say[key] is String:
				continue
			var line: String = say[key]
			var short: bool = key in ["verb", "on", "off", "knock", "name", "sign", "hint"]
			if line.length() > (36 if short else 120) or line.split(" ").size() > 18 or "—" in line:
				return "Mend '%s' of the %s: %s" % [key, kind, line]
			if key in ["verb", "on", "off", "knock"] and line.ends_with("."):
				return "A key has no full stop: %s" % line
	return ""


func test_nothing_stands_in_their_way() -> String:
	for kind: String in KINDS:
		var said: String = await _on(MoonMeetings.KINDS[kind].place, func(hub: PhobosHub) -> String:
			await _tree().physics_frame
			await _tree().physics_frame
			var animal := hub.animal
			if animal == null or animal.kind != kind or animal.sign.text != MoonMeetings.words(kind).sign:
				return "There is no %s, or no sign." % kind
			var at := animal.global_position
			if at.distance_to(hub.ARRIVE_AT) < 4.0 or at.distance_to(Vector3(-14, 0, 1)) < 8.0:
				return "The %s stands where one lands." % kind
			for name: String in hub._spots():
				if at.distance_to(hub._spots()[name]) < 4.5:
					return "The %s is too close to %s." % [kind, name]
			if at.distance_to(Camp.position(hub._moon())) < 4.5:
				return "The %s is in the camp." % kind
			for pit: Vector3 in MoonPlans.craters(hub._moon(), GameState.world_seed):
				if Vector2(at.x - pit.x, at.z - pit.y).length() < pit.z + 0.8:
					return "The %s stands in a crater." % kind
			# One can walk right up to it from every side.
			for i: int in 8:
				var from := at + Vector3.BACK.rotated(Vector3.UP, i * TAU / 8.0) * 3.0
				var ask := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.6, at + Vector3.UP * 0.6, 1)
				var hit := hub.get_world_3d().direct_space_state.intersect_ray(ask)
				if not hit.is_empty() and not animal.is_ancestor_of(hit.collider):
					return "%s is in the way of the %s." % [hit.collider.name, kind]
			return "")
		if said != "":
			return said
	return ""


## The clutter of a farm, the loose stones, and the trail of every layout stay where they were and leave them room.
func test_nothing_lies_under_them_on_any_farm() -> String:
	for kind: String in KINDS:
		var place: String = MoonMeetings.KINDS[kind].place
		var at := Vector2(WaterBear.AT.x, WaterBear.AT.z) if kind == "water_bear" else Vector2(CrateCrab.AT.x, CrateCrab.AT.z)
		for world_seed: int in 120:
			for prop: Dictionary in ZoneScatter.zone_props(place, 0, world_seed, 0):
				var lies := ZoneScatter.transform_of(prop, ZoneScatter.MOON_GRID_SIZE).origin
				if at.distance_to(Vector2(lies.x, lies.z)) < 1.8:
					return "Farm %d: a %s lies under the %s." % [world_seed, prop.kind, kind]
		for spot: Vector2 in FarTalks.cells(place):
			if at.distance_to(spot) < 4.0:
				return "Somebody stands on the %s at %s." % [kind, spot]
		var held := GameState.world_seed
		var seen: Array[int] = []
		var said := ""
		for world_seed: int in 60:
			var layout := MoonPlans.variant(place, world_seed)
			if layout in seen or said != "":
				continue
			seen.append(layout)
			GameState.world_seed = world_seed
			said = await _on(place, func(hub: PhobosHub) -> String:
				var trail := ZoneTrailsOpen.away_from_trail(hub, at)
				if trail < 1.6:
					return "Layout %d: the trail runs %.1f m from the %s." % [layout, trail, kind]
				for pit: Vector3 in MoonPlans.craters(place, world_seed):
					if Vector2(pit.x, pit.y).distance_to(at) < pit.z + 0.8:
						return "Layout %d: the %s stands in a crater." % [layout, kind]
				for stone: Node3D in hub.find_children("Stone*", "MeshInstance3D", true, false):
					if Vector2(stone.global_position.x, stone.global_position.z).distance_to(at) < 1.5:
						return "The %s stands on a stone." % kind
				return "")
		GameState.world_seed = held
		if said != "":
			return said
	return ""


# --- The water bear ---------------------------------------------------------------

## Keeps the thermometer in the green, the way a player does: on when it is at the bottom of it, off at the top.
func _warm_it(bear: WaterBear, way: String) -> bool:
	return _run(bear, func() -> bool:
		if bear.stage != MoonAnimal.Stage.PLAY:
			return true
		var span := WaterBear.green()
		if bear.lamp_on and bear.heat > span.y - 0.05 or not bear.lamp_on and bear.heat < span.x + 0.05:
			_step(way, bear.lamp_click)
		return false, 60.0)


func test_the_bear_is_warmed_with_the_key_the_pad_and_a_click() -> String:
	return await _on(Shuttle.PHOBOS, func(hub: PhobosHub) -> String:
		var bear := _animal_ready(hub) as WaterBear
		var stage := MoonAnimal.Stage
		if hub._nearby_pick() != bear.click or bear.click.verb != "Warm it up":
			return "The key does not find the bear."
		for way: String in ["key", "pad", "click"]:
			GameState.animals_met = {}
			_step(way, bear.click)
			if bear.stage != stage.READY or not _run(bear, func() -> bool: return bear.stage == stage.PLAY):
				return "The %s does not start it." % way
			if bear.click.enabled or not bear.lamp_click.enabled or hub._nearby_pick() != bear.lamp_click or bear.sign.visible or not bear.lamp_on:
				return "The lamp is not what the key works on."
			if bear.lamp_click.verb != "Turn the lamp off":
				return "The key says the wrong thing: %s" % bear.lamp_click.verb
			_step(way, bear.lamp_click)
			if bear.lamp_on or bear.lamp_click.verb != "Turn the lamp on":
				return "The %s does not switch the lamp off." % way
			if not _warm_it(bear, way) or not _run(bear, func() -> bool: return bear.stage == stage.SHOW, 1.0):
				return "It does not get warm."
			if not bear.good or bear.out != WaterBear.PAIRS or bear._legs.any(func(leg: Node3D) -> bool: return not leg.visible) or not GameState.met_today("water_bear", ME):
				return "It is warm for nothing: %s" % bear._reply
			if not _run(bear, func() -> bool: return bear.stage == stage.IDLE):
				return "It stays there for good."
			if not _run(bear, func() -> bool: return bear.out == 0.0 and bear.heat == 0.0):
				return "It never curls up again."
		_run(bear, func() -> bool: return bear._close == 0.0)
		bear._process(0.05)
		return "" if hub.camera.target == hub.walker else "The picture does not go back.")


func test_too_warm_three_times_costs_nothing() -> String:
	return await _on(Shuttle.PHOBOS, func(hub: PhobosHub) -> String:
		var bear := _animal_ready(hub) as WaterBear
		var stage := MoonAnimal.Stage
		var xp := GameState.skill_xp("taming", ME)
		bear.use()
		_run(bear, func() -> bool: return bear.stage == stage.PLAY)
		for i: int in 3:
			if not bear.lamp_on:
				bear.switch()
			var had: int = int(bear.out)
			if not _run(bear, func() -> bool: return bear.stage != stage.PLAY or not bear.lamp_on) or bear.out > maxf(had, 0.0) + 1.0:
				return "It never gets too warm."
			if bear.stage == stage.PLAY:
				if bear._sulk_s <= 0.0 or bear.out != floorf(bear.out):
					return "It does not pull its legs in."
				bear.switch()
				if bear.lamp_on:
					return "The lamp goes on while it shakes its head."
				_run(bear, func() -> bool: return bear._sulk_s <= 0.0)
		if not _run(bear, func() -> bool: return bear.stage == stage.SHOW, 1.0) or bear.good or not GameState.animals_met.is_empty() or GameState.skill_xp("taming", ME) != xp:
			return "A bear that was too warm counted."
		_run(bear, func() -> bool: return bear.stage == stage.IDLE)
		bear.use()
		_run(bear, func() -> bool: return bear.stage == stage.PLAY)
		_stand_by(hub, bear.global_position, Vector3(0, 0, 12))
		bear._process(0.05)
		return "" if bear.stage == stage.IDLE and not bear.lamp_on and GameState.animals_met.is_empty() else "Walking away does not end it.")


func test_the_bear_takes_the_games_own_setting() -> String:
	var wide: Dictionary = {}
	for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.SHARP]:
		await _mode(mode, func() -> String:
			var span := WaterBear.green()
			wide[mode] = span.y - span.x if span.x > 0.1 and span.y < 0.95 else 0.0
			return "")
	if wide[MinigameSettings.Mode.RELAXED] < wide[MinigameSettings.Mode.STANDARD] * 1.3 or wide[MinigameSettings.Mode.SHARP] >= wide[MinigameSettings.Mode.STANDARD] or wide.values().min() <= 0.0:
		return "The green is as wide with every setting: %s" % wide
	return await _mode(MinigameSettings.Mode.OFF, func() -> String:
		return await _on(Shuttle.PHOBOS, func(hub: PhobosHub) -> String:
			var bear := _animal_ready(hub) as WaterBear
			bear.use()
			# Nobody touches the lamp again.
			return "" if _run(bear, func() -> bool: return bear.stage == MoonAnimal.Stage.SHOW, 30.0) and bear.good else "With the games off the lamp needs a hand."))


# --- The crate crab ---------------------------------------------------------------

## Waits for the crab to finish, and knocks `times`.
func _answer(crab: CrateCrab, way: String, times: int) -> bool:
	if not _run(crab, func() -> bool: return crab.doing == CrateCrab.Do.LISTEN and crab.knocked == 0):
		return false
	for i: int in times:
		_step(way, crab.knock_click)
		crab._process(0.05)
	return crab.knocked == times and _run(crab, func() -> bool: return crab.doing != CrateCrab.Do.LISTEN)


func test_the_crab_comes_out_for_the_key_the_pad_and_a_click() -> String:
	return await _on(Shuttle.DEIMOS, func(hub: PhobosHub) -> String:
		var crab := _animal_ready(hub) as CrateCrab
		var stage := MoonAnimal.Stage
		if hub._nearby_pick() != crab.click or crab.click.verb != "Knock on the crate":
			return "The key does not find the crate."
		for way: String in ["key", "pad", "click"]:
			GameState.animals_met = {}
			_step(way, crab.click)
			if crab.stage != stage.READY or not _run(crab, func() -> bool: return crab.stage == stage.PLAY):
				return "The %s does not start it." % way
			_step(way, crab.knock_click)
			if crab.knocked != 0 or hub._key_pick() != null or crab.sign.visible:
				return "One can knock while the crab is knocking."
			var lid := crab._lid.rotation.x
			for i: int in crab.plan.rounds.size():
				_run(crab, func() -> bool: return crab.heard == crab.plan.rounds[i])
				if crab._gold.filter(func(dot: Node3D) -> bool: return dot.visible).size() != crab.plan.rounds[i]:
					return "One cannot see how often it knocks."
				if not _answer(crab, way, crab.plan.rounds[i]) or crab.step != i + 1:
					return "The %s does not knock, or the right answer is wrong." % way
				if i < 2:
					_run(crab, func() -> bool: return crab.doing == CrateCrab.Do.KNOCK)
					if crab._lid.rotation.x <= lid + 0.1:
						return "The lid does not open."
					lid = crab._lid.rotation.x
			if not _run(crab, func() -> bool: return crab.stage == stage.SHOW, 3.0) or not crab.good or not GameState.met_today("crate_crab", ME):
				return "The right knocks do not count: %s" % crab._reply
			if not _run(crab, func() -> bool: return crab.stage == stage.IDLE):
				return "It stays out for good."
		_run(crab, func() -> bool: return crab._close == 0.0 and crab._lid.rotation.x < 0.03)
		crab._process(0.05)
		return "" if hub.camera.target == hub.walker and not crab._crab.visible and crab.rig.position.length() < 0.05 else "It is not back in its crate.")


func test_wrong_knocks_and_walking_away_cost_nothing() -> String:
	return await _on(Shuttle.DEIMOS, func(hub: PhobosHub) -> String:
		var crab := _animal_ready(hub) as CrateCrab
		var stage := MoonAnimal.Stage
		var xp := GameState.skill_xp("taming", ME)
		crab.use()
		_run(crab, func() -> bool: return crab.stage == stage.PLAY)
		if not _answer(crab, "key", crab.plan.rounds[0]):
			return "It does not hear the first answer."
		for i: int in 3:
			if not _answer(crab, "key", crab.plan.rounds[1] - 1) or crab.step != 1:
				return "One knock too few was good enough."
		if not _run(crab, func() -> bool: return crab.stage == stage.SHOW, 3.0) or crab.good or not GameState.animals_met.is_empty() or GameState.skill_xp("taming", ME) != xp:
			return "Three wrong answers counted."
		_run(crab, func() -> bool: return crab.stage == stage.IDLE)
		crab.use()
		_run(crab, func() -> bool: return crab.stage == stage.PLAY and crab.doing == CrateCrab.Do.LISTEN)
		# Nobody knocks, so it knocks again and is not angry.
		if not _run(crab, func() -> bool: return crab.doing == CrateCrab.Do.KNOCK, 9.0) or crab.patience != 3:
			return "It does not knock again for somebody who lost count."
		_stand_by(hub, crab.global_position, Vector3(0, 0, 12))
		crab._process(0.05)
		return "" if crab.stage == stage.IDLE and GameState.animals_met.is_empty() else "Walking away does not end it.")


func test_the_crab_takes_the_games_own_setting() -> String:
	return await _on(Shuttle.DEIMOS, func(hub: PhobosHub) -> String:
		var crab := _animal_ready(hub) as CrateCrab
		var beats: Dictionary = {}
		for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED]:
			await _mode(mode, func() -> String:
				beats[mode] = crab.beat_s(1)
				return "")
		if beats[MinigameSettings.Mode.RELAXED] <= beats[MinigameSettings.Mode.STANDARD]:
			return "It knocks as fast with every setting: %s" % beats
		return await _mode(MinigameSettings.Mode.OFF, func() -> String:
			crab.use()
			if not _run(crab, func() -> bool: return crab.stage == MoonAnimal.Stage.PLAY and crab.doing == CrateCrab.Do.LISTEN):
				return "It does not knock."
			crab._process(0.05)
			var left: int = crab._gold.filter(func(dot: Node3D) -> bool: return dot.visible).size()
			return "" if left == crab.plan.rounds[0] else "With the games off one still has to remember."))


# --- Both -------------------------------------------------------------------------

func test_everything_they_do_afterward_ends_where_it_began() -> String:
	for kind: String in KINDS:
		for calm: bool in [false, true]:
			var said: String = await _on(MoonMeetings.KINDS[kind].place, func(hub: PhobosHub) -> String:
				var animal := _animal_ready(hub)
				GameSettings.set_reduced_effects(calm)
				var rig: Node3D = animal.get("rig")
				for turn: int in MoonMeetings.words(kind).tries.size():
					animal.turn = turn
					animal.make_plan()
					animal.good = true
					if animal is CrateCrab:
						animal.step = 3
					else:
						animal.out = WaterBear.PAIRS
					animal.go(MoonAnimal.Stage.SHOW)
					var most := 0.0
					while animal.stage == MoonAnimal.Stage.SHOW:
						animal._process(0.05)
						most = maxf(most, rig.position.length())
						if rig.position.y < -0.05 or most > 4.0 or not rig.transform.is_finite():
							return "%s: %s goes off somewhere: %s" % [kind, animal.plan.id, rig.position]
					_run(animal, func() -> bool: return false, 2.0)
					if rig.position.length() > 0.1 or animal.stage != MoonAnimal.Stage.IDLE:
						return "%s: %s does not go home." % [kind, animal.plan.id]
				return "")
			if said != "":
				return said
	return ""
