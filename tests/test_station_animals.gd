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
		var hamster := hub.animal as BallHamster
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
				if hub._only_pick() != null:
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
				if hub._nearby_pick() != card or hub._only_pick() != card or card.verb != "Pick this number":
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
		var hamster := hub.animal as BallHamster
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
		var raccoon := hub.animal as LampRaccoon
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
					if hub._nearby_pick() != raccoon.lamp_clicks[which] or hub._only_pick() != raccoon.lamp_clicks[which]:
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
				var animal: MoonAnimal = hub.animal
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
			if (hub.animal != null) != mine:
				return "The animal is %s." % hub.animal
			if not mine:
				return ""
			var at := Vector2(hub.animal.position.x, hub.animal.position.z)
			for spot: Vector3 in [hub.ARRIVE_AT, Vector3(-14, 0, 1)]:
				if at.distance_to(Vector2(spot.x, spot.z)) < hub.animal.near_m:
					return "It is in the way at %s." % spot
			for taken: Vector3 in MoonFindField.TAKEN[place]:
				if Vector2(taken.x, taken.y).distance_to(at) < 0.1 and taken.z >= hub.animal.near_m + DriftField.REACH_M:
					return ""
			return "The day's finds do not know it is there.")
		if why != "":
			return "%s: %s" % [place, why]
	return ""
