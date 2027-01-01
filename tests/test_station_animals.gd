extends "res://tests/moon_animal_play.gd"
## Slice 1216: the hamster at Phobos Station and the raccoon at Deimos Outpost. What the host checks is in
## test_moon_meetings.gd, which goes through every animal.

const HAMSTER: String = "station_hamster"
const RACCOON: String = "cargo_raccoon"


## The cards hold the right number once, in order, and the right one is not always in the same place.
func test_the_seeds_can_be_counted() -> String:
	var spots: Dictionary = {}
	var seen: Dictionary = {}
	var drops := 0
	for day: int in 400:
		var made := MoonMeetings.plan(77, HAMSTER, day, day % 3)
		if made != MoonMeetings.plan(77, HAMSTER, day, day % 3):
			return "Two screens count different seeds."
		var spec: Dictionary = MoonMeetings.words(HAMSTER).tries.filter(func(one: Dictionary) -> bool: return one.id == made.id)[0]
		var total := 0
		var slips := 0
		for put: int in made.puts:
			if put not in [-1, 1, 2] or (put == 2 and not spec.get("pairs", false)):
				return "%s puts %d." % [made.id, put]
			total += put
			slips += int(put == -1)
			if total < 1:
				return "It drops a seed it does not have."
		if slips != int(spec.get("drops", false)) or (spec.get("pairs", false) and 2 not in made.puts):
			return "%s is not what it says: %s." % [made.id, made.puts]
		drops += slips
		if made.answer != total or made.cards.size() != MoonMeetings.CARDS or made.cards.count(total) != 1:
			return "%d seeds, and the cards say %s." % [total, made.cards]
		for i: int in range(1, made.cards.size()):
			if made.cards[i] != made.cards[i - 1] + 1 or made.cards[0] < 1:
				return "The cards say %s." % [made.cards]
		spots[made.cards.find(total)] = int(spots.get(made.cards.find(total), 0)) + 1
		seen[made.id] = true
	for which: int in MoonMeetings.CARDS:
		if int(spots.get(which, 0)) < 60:
			return "Card %d is right %d times in 400." % [which, spots.get(which, 0)]
	return "" if seen.size() == MoonMeetings.words(HAMSTER).tries.size() and drops > 0 else "Only %s." % [seen.keys()]


## Only the try that says so has one lamp two times running.
func test_the_raccoons_order_is_fair() -> String:
	var first: Dictionary = {}
	var seen: Dictionary = {}
	for day: int in 400:
		var made := MoonMeetings.plan(77, RACCOON, day, day % 3)
		if made != MoonMeetings.plan(77, RACCOON, day, day % 3):
			return "Two screens see different lamps."
		var spec: Dictionary = MoonMeetings.words(RACCOON).tries.filter(func(one: Dictionary) -> bool: return one.id == made.id)[0]
		var order: Array = made.order
		if order.size() < int(spec.lamps[0]) or order.size() > int(spec.lamps[1]) or made.answer != MoonMeetings.order_code(made.order):
			return "%s is %s." % [made.id, order]
		var again := 0
		for i: int in order.size():
			if order[i] < 0 or order[i] >= MoonMeetings.LAMPS:
				return "There is no lamp %d." % order[i]
			again += int(i > 0 and order[i] == order[i - 1])
		if again != int(spec.get("twice", false)):
			return "%s touches %s." % [made.id, order]
		first[order[0]] = true
		seen[made.id] = true
	return "" if first.size() == MoonMeetings.LAMPS and seen.size() == MoonMeetings.words(RACCOON).tries.size() else "Only %s, %s." % [first.keys(), seen.keys()]


func test_the_hamsters_seeds_are_counted_with_the_key_the_pad_and_a_click() -> String:
	return await _on(Shuttle.PHOBOS, func(hub: PhobosHub) -> String:
		var hamster := hub.station_animal as BallHamster
		hamster.set_process(false)
		var stage := MoonAnimal.Stage
		var wide: float = hub.camera.ortho_size_m
		_stand_by(hub, hamster.global_position, Vector3(5.5, 0.1, 5.5))
		if hub._nearby_pick() == hamster.click:
			return "The key works from far away."
		for right: bool in [false, true]:
			for way: String in ["key", "pad", "click"]:
				GameState.animals_met = {}
				_stand_by(hub, hamster.global_position, MoonAnimal.TO_CAMERA * 3.0 + Vector3.UP * 0.1)
				if hub._nearby_pick() != hamster.click or hamster.click.verb != "Count its seeds":
					return "The key does not find the hamster."
				if hub._playing_animal() != null:
					return "The button is only for the hamster before it starts."
				if hamster.card_clicks.any(func(card: Clickable) -> bool: return card.enabled) or hamster.cards[0].visible:
					return "The cards are there before it starts."
				var xp := GameState.skill_xp("taming", ME)
				if way == "click":
					hamster.click.clicked.emit()
				else:
					_press(way == "pad")
				if hamster.stage != stage.READY:
					return "The %s does not start it." % way
				var most := [0]
				if not _run(hamster, func() -> bool:
						most[0] = maxi(most[0], hamster.held)
						return hamster.stage == stage.CHOOSE) or hamster.held != hamster.plan.answer or most[0] < hamster.held:
					return "%d seeds are in its cheeks, not %d." % [hamster.held, hamster.plan.answer]
				_run(hamster, func() -> bool: return hamster._clock > 0.3)
				var at: int = hamster.plan.cards.find(hamster.plan.answer)
				var which := at if right else (at + 1) % MoonMeetings.CARDS
				var card := hamster.card_clicks[which]
				if not hamster.cards[which].visible or hamster.numbers[which].text != str(hamster.plan.cards[which]):
					return "The card does not say %d." % hamster.plan.cards[which]
				_stand_by(hub, hamster.cards[which].global_position, MoonAnimal.TO_CAMERA * 0.8 + Vector3.UP * 0.1)
				if hub._key_pick() != card or hub._find_nearest() != card or card.verb != "Pick this number":
					return "The key does not take the nearest card."
				if way == "click":
					card.clicked.emit()
				else:
					_press(way == "pad")
				if not _run(hamster, func() -> bool: return hamster.stage == stage.SHOW, 2.0) or hamster.good != right:
					return "%s with the %s: %s" % [right, way, hamster._reply]
				if GameState.met_today(HAMSTER, ME) != right or GameState.skill_xp("taming", ME) - xp != (14 if right else 0):
					return "It did not count right with the %s." % way
				if not _run(hamster, func() -> bool: return hamster.stage == stage.IDLE) or hamster.held != 0:
					return "It does not go back to its bowl."
		_run(hamster, func() -> bool: return hamster._close == 0.0, 3.0)
		hamster._process(0.05)
		return "" if hub.camera.target == hub.walker and absf(hub.camera.ortho_size_m - wide) < 0.01 else "The picture stays with the hamster.")


## What one sees is what is counted: as many seeds go up to its mouth as the plan says, and its cheeks grow.
func test_every_seed_is_seen() -> String:
	return await _on(Shuttle.PHOBOS, func(hub: PhobosHub) -> String:
		var hamster := hub.station_animal as BallHamster
		hamster.set_process(false)
		_stand_by(hub, hamster.global_position, MoonAnimal.TO_CAMERA * 3.0)
		for i: int in MoonMeetings.words(HAMSTER).tries.size():
			hamster.use()
			_run(hamster, func() -> bool: return hamster.stage == MoonAnimal.Stage.PLAY)
			var thin: float = hamster._cheeks[1].scale.x
			var shown: Dictionary = {}
			_run(hamster, func() -> bool:
				if hamster.stage == MoonAnimal.Stage.PLAY:
					var out := int(hamster._seeds[0].visible) + int(hamster._seeds[1].visible)
					shown[hamster._step] = maxi(int(shown.get(hamster._step, 0)), out)
				return hamster.stage == MoonAnimal.Stage.CHOOSE)
			for step: int in hamster.plan.puts.size():
				if int(shown.get(step, 0)) != absi(hamster.plan.puts[step]):
					return "%s: %s, and one sees %s." % [hamster.plan.id, hamster.plan.puts, shown]
			_run(hamster, func() -> bool: return hamster._clock > 0.5)
			if hamster._cheeks[1].scale.x < thin + 0.25:
				return "Its cheeks stay thin."
			hamster.pick_card(hamster.plan.cards.find(hamster.plan.answer))
			_run(hamster, func() -> bool: return hamster.stage == MoonAnimal.Stage.IDLE)
		return "")


func test_the_raccoons_lamps_are_touched_with_the_key_the_pad_and_a_click() -> String:
	return await _on(Shuttle.DEIMOS, func(hub: PhobosHub) -> String:
		var raccoon := hub.station_animal as LampRaccoon
		raccoon.set_process(false)
		var stage := MoonAnimal.Stage
		var wide: float = hub.camera.ortho_size_m
		_stand_by(hub, raccoon.global_position, Vector3(5.5, 0.1, 5.5))
		if hub._nearby_pick() == raccoon.click:
			return "The key works from far away."
		for right: bool in [false, true]:
			for way: String in ["key", "pad", "click"]:
				GameState.animals_met = {}
				_stand_by(hub, raccoon.global_position, MoonAnimal.TO_CAMERA * 2.6 + Vector3.UP * 0.1)
				if hub._nearby_pick() != raccoon.click or raccoon.click.verb != "Copy the raccoon":
					return "The key does not find the raccoon."
				if raccoon.lamp_clicks.any(func(lamp: Clickable) -> bool: return lamp.enabled):
					return "One may touch the lamps before it starts."
				if way == "click":
					raccoon.click.clicked.emit()
				else:
					_press(way == "pad")
				if raccoon.stage != stage.READY:
					return "The %s does not start it." % way
				var lit: Array[int] = []
				var on := [-1, -1]
				_run(raccoon, func() -> bool:
					if raccoon.stage == stage.PLAY:
						for i: int in MoonMeetings.LAMPS:
							if raccoon._lights[i].emission_energy_multiplier > 0.6 and on != [i, raccoon._step]:
								on[0] = i
								on[1] = raccoon._step
								lit.append(i)
					return raccoon.stage == stage.CHOOSE)
				if lit != raccoon.plan.order:
					return "The lamps lit up %s, and the order is %s." % [lit, raccoon.plan.order]
				var order: Array = raccoon.plan.order.duplicate()
				if not right:
					order[1] = (order[1] + 1) % MoonMeetings.LAMPS
				for which: int in order:
					if raccoon._asked:
						break
					_stand_by(hub, raccoon.lamps[which].global_position, MoonAnimal.TO_CAMERA * 0.8 + Vector3.UP * 0.1)
					if hub._key_pick() != raccoon.lamp_clicks[which] or hub._find_nearest() != raccoon.lamp_clicks[which]:
						return "The key does not take the nearest lamp."
					if way == "click":
						raccoon.lamp_clicks[which].clicked.emit()
					else:
						_press(way == "pad")
					raccoon._process(0.05)
				if not right and raccoon.touched.size() != 2:
					return "It went on after a wrong lamp: %s." % [raccoon.touched]
				if not _run(raccoon, func() -> bool: return raccoon.stage == stage.SHOW, 2.0) or raccoon.good != right:
					return "%s with the %s: %s" % [right, way, raccoon._reply]
				if GameState.met_today(RACCOON, ME) != right:
					return "It did not count right with the %s." % way
				_run(raccoon, func() -> bool: return raccoon.stage == stage.IDLE)
		_run(raccoon, func() -> bool: return raccoon._close == 0.0, 3.0)
		raccoon._process(0.05)
		return "" if hub.camera.target == hub.walker and absf(hub.camera.ortho_size_m - wide) < 0.01 else "The picture stays with the raccoon.")


func test_walking_away_costs_nothing_and_every_try_ends_well() -> String:
	for place: String in [Shuttle.PHOBOS, Shuttle.DEIMOS]:
		for calm: bool in [false, true]:
			var why := await _on(place, func(hub: PhobosHub) -> String:
				var animal: MoonAnimal = hub.station_animal
				GameSettings.set_reduced_effects(calm)
				animal.set_process(false)
				var near := MoonAnimal.TO_CAMERA * 3.0
				_stand_by(hub, animal.global_position, near)
				animal.use()
				_run(animal, func() -> bool: return animal.stage == MoonAnimal.Stage.CHOOSE)
				_stand_by(hub, animal.global_position, Vector3(10, 0, 0))
				animal._process(0.05)
				if animal.stage != MoonAnimal.Stage.IDLE or not GameState.animals_met.is_empty() or GameState.skill_xp("taming", ME) != 0:
					return "Walking away does not end it."
				_stand_by(hub, animal.global_position, near)
				var seen: Dictionary = {}
				for i: int in animal.words().tries.size():
					animal.use()
					seen[animal.plan.id] = true
					if not _run(animal, func() -> bool: return animal.stage == MoonAnimal.Stage.CHOOSE):
						return "%s never ends." % animal.plan.id
					_run(animal, func() -> bool: return animal._clock > 0.3)
					if animal is BallHamster:
						(animal as BallHamster).pick_card(animal.plan.cards.find(animal.plan.answer))
					else:
						for which: int in animal.plan.order:
							(animal as LampRaccoon).touch(which)
					if not _run(animal, func() -> bool: return animal.stage == MoonAnimal.Stage.SHOW, 2.0) or not animal.good:
						return "%s was right, and it said: %s" % [animal.plan.id, animal._reply]
					if not _run(animal, func() -> bool: return animal.stage == MoonAnimal.Stage.IDLE):
						return "%s goes on and on." % animal.plan.id
				return "" if seen.size() == animal.words().tries.size() else "Only %s." % [seen.keys()])
			if why != "":
				return "%s: %s" % [place, why]
	return ""


## The day's finds lie clear of them, and the other grounds built on the same class have neither.
func test_they_have_room_and_stand_only_at_their_own_station() -> String:
	for place: String in [Shuttle.PHOBOS, Shuttle.DEIMOS, BeltHub.BELT, Shuttle.OUTER_MOONS]:
		var why := await _on(place, func(hub: PhobosHub) -> String:
			var mine := place in [Shuttle.PHOBOS, Shuttle.DEIMOS]
			if (hub.station_animal != null) != mine:
				return "The animal is %s." % hub.station_animal
			if not mine:
				return ""
			var at := Vector2(hub.station_animal.position.x, hub.station_animal.position.z)
			for spot: Vector3 in [hub.ARRIVE_AT, Vector3(-14, 0, 1)]:
				if at.distance_to(Vector2(spot.x, spot.z)) < hub.station_animal.near_m:
					return "It is in the way at %s." % spot
			for taken: Vector3 in MoonFindField.TAKEN[place]:
				if Vector2(taken.x, taken.y).distance_to(at) < 0.1 and taken.z >= hub.station_animal.near_m + DriftField.REACH_M:
					return ""
			return "The day's finds do not know it is there.")
		if why != "":
			return "%s: %s" % [place, why]
	return ""


## Two animals live at each station. The key is for the nearer one, and while one has a game on the other waits.
func test_the_nearer_of_the_two_is_met_and_a_game_silences_the_other() -> String:
	for place: String in [Shuttle.PHOBOS, Shuttle.DEIMOS]:
		var why := await _on(place, func(hub: PhobosHub) -> String:
			var two: Array[MoonAnimal] = [hub.animal, hub.station_animal]
			for one: MoonAnimal in two:
				one.set_process(false)
			for i: int in 2:
				var near := two[i]
				var other := two[1 - i]
				# On the line between them, so that on Phobos both are in reach.
				var way := (other.global_position - near.global_position).normalized()
				var off := minf(near.near_m - 0.1, near.global_position.distance_to(other.global_position) * 0.5 - 0.1)
				_stand_by(hub, near.global_position, way * off + Vector3.UP * 0.1)
				if place == Shuttle.PHOBOS and other.distance() > other.near_m:
					return "Both should be in reach there: %.2f m." % other.distance()
				if hub._nearby_pick() != near.click:
					return "The key is not for %s, which is nearer." % near.kind
				near.use()
				if other.pick() != null or hub._playing_animal() != near:
					return "%s plays, and the key still does something with %s." % [near.kind, other.kind]
				other.click.clicked.emit()
				if other.stage != MoonAnimal.Stage.IDLE:
					return "%s begins its game while %s plays." % [other.kind, near.kind]
				# The picture is only for the one that plays, also when the other has just finished.
				other._close = 0.8
				near._close = 1.0
				near._look(0.0)
				var size: float = hub.camera.ortho_size_m
				other._look(0.01)
				if other._close != 0.0 or hub.camera.ortho_size_m != size:
					return "%s moves the picture while %s plays." % [other.kind, near.kind]
				near.finish()
				if other.distance() <= other.near_m and other.pick() == null:
					return "%s stays silent after the game." % other.kind
			return "")
		if why != "":
			return "%s: %s" % [place, why]
	return ""


## The trolley with the lost cases stands by the raccoon. The words on the screen and the key mean the same thing.
func test_the_cases_wait_for_the_raccoon() -> String:
	return await _on(Shuttle.DEIMOS, func(hub: PhobosHub) -> String:
		var deimos := hub as DeimosHub
		var raccoon := hub.station_animal
		raccoon.set_process(false)
		hub.walker.global_position = Vector3(-5.6, 0.1, 14.4)
		if not deimos._case_in_reach() or hub._key_pick() != raccoon.click:
			return "Both the cases and the raccoon should be in reach there."
		var page := func() -> bool: return not hub.find_children("*", "StrayCaseUI", true, false).is_empty()
		for stage: MoonAnimal.Stage in [MoonAnimal.Stage.IDLE, MoonAnimal.Stage.READY, MoonAnimal.Stage.PLAY, MoonAnimal.Stage.SHOW]:
			if stage != MoonAnimal.Stage.IDLE:
				raccoon.go(stage)
			_press(false)
			if page.call():
				return "The key opens the cases in stage %d." % stage
			if stage == MoonAnimal.Stage.IDLE and raccoon.stage != MoonAnimal.Stage.READY:
				return "The key does not start the raccoon."
			if deimos._case_in_reach():
				return "The cases are offered in stage %d." % stage
		raccoon.go(MoonAnimal.Stage.IDLE)
		hub.walker.global_position = StrayCases.AT + Vector3(-1.5, 0.1, 1.5)
		if hub._key_pick() == raccoon.click:
			return "The raccoon is in reach behind the cases."
		_press(false)
		return "" if page.call() else "The cases do not open from their other side.")


## The games' own setting: how long one seed or one lamp takes, and the help when the timing is switched off.
func test_the_games_setting_counts_here_too() -> String:
	var held := MinigameSettings.mode()
	var why := ""
	for place: String in [Shuttle.PHOBOS, Shuttle.DEIMOS]:
		if why == "":
			why = await _on(place, func(hub: PhobosHub) -> String: return _setting_problem(hub.station_animal, hub))
	MinigameSettings.set_mode(held)
	return why


func _setting_problem(animal: MoonAnimal, hub: PhobosHub) -> String:
	var modes := MinigameSettings.Mode
	animal.set_process(false)
	_stand_by(hub, animal.global_position, MoonAnimal.TO_CAMERA * 2.6 + Vector3.UP * 0.1)
	var took: Dictionary = {}
	for mode: int in [modes.STANDARD, modes.RELAXED, modes.SHARP]:
		MinigameSettings.set_mode(mode)
		animal.turn = 0
		animal.use()
		_run(animal, func() -> bool: return animal.stage == MoonAnimal.Stage.PLAY)
		var from := animal._life
		_run(animal, func() -> bool: return animal.stage == MoonAnimal.Stage.CHOOSE)
		took[mode] = (animal._life - from) * MinigameSettings.speed_factor(mode)
		_run(animal, func() -> bool: return animal._clock > 0.6)
		if _points_out(animal) != -1:
			return "It gives the answer away in mode %d." % mode
		animal.finish()
	for mode: int in [modes.RELAXED, modes.SHARP]:
		if MinigameSettings.speed_factor(mode) == 1.0 or absf(took[mode] - took[modes.STANDARD]) > 0.15 * took[modes.STANDARD]:
			return "%s does not keep to the setting: %s" % [animal.kind, took]
	MinigameSettings.set_mode(modes.OFF)
	for calm: bool in [false, true]:
		GameSettings.set_reduced_effects(calm)
		animal.use()
		_run(animal, func() -> bool: return animal.stage == MoonAnimal.Stage.CHOOSE)
		var steps: int = animal.plan.order.size() if animal is LampRaccoon else 1
		for i: int in steps:
			_run(animal, func() -> bool: return animal._clock > 0.6)
			var shown: Array = [-1]
			var until := animal._life + 1.5
			_run(animal, func() -> bool:
				shown[0] = _points_out(animal)
				return shown[0] != -1 or animal._life > until)
			var want: int = animal.plan.order[i] if animal is LampRaccoon else animal.plan.cards.find(animal.plan.answer)
			if shown[0] != want:
				return "With the timing off it points to %d, not %d (step %d, calm %s)." % [shown[0], want, i, calm]
			if animal is LampRaccoon:
				(animal as LampRaccoon).touch(want)
				_run(animal, func() -> bool: return animal._lit[want] == 0.0 or animal._asked or animal._life > until + 3.0)
			else:
				(animal as BallHamster).pick_card(want)
		if not _run(animal, func() -> bool: return animal.stage == MoonAnimal.Stage.SHOW, 3.0) or not animal.good:
			return "Following the help is not right: %s" % animal._reply
		_run(animal, func() -> bool: return animal.stage == MoonAnimal.Stage.IDLE)
	return ""


## The card or the lamp that stands out from the others now. -1 when none does.
func _points_out(animal: MoonAnimal) -> int:
	var parts: Array = animal.get("cards" if animal is BallHamster else "lamps")
	var best := -1
	for i: int in parts.size():
		if parts[i].scale.x > parts[(i + 1) % parts.size()].scale.x * 1.05 and parts[i].scale.x > parts[(i + 2) % parts.size()].scale.x * 1.05:
			best = i
	return best
