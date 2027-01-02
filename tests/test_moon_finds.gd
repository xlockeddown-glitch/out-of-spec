extends RefCounted
## The finds outside the stations on Phobos and Deimos (MoonFindField): the belt's daily finds in two more coats, so what
## is the same there is checked in test_drift_finds.gd, and here what is their own: the kinds, the ground they lie on,
## the parcels on their ribbons, the dust bunnies and the racks.

const Belt: GDScript = preload("res://tests/test_drift_finds.gd")
const Pad: GDScript = preload("res://tests/test_moon_pad.gd")
const State := preload("res://scripts/autoload/GameState.gd")
const Look: GDScript = preload("res://scripts/world/moon_find_models.gd")
const ME: String = "player_1"
const PAL: String = "player_2"
const DAY: int = 65
const MOONS: Array[String] = [Shuttle.PHOBOS, Shuttle.DEIMOS]
const MANY: Dictionary[String, int] = { Shuttle.PHOBOS: 4, Shuttle.DEIMOS: 6, Shuttle.OWN: 6 }
const OWN: Dictionary[String, Array] = {
	Shuttle.PHOBOS: ["phobos_potato", "wind_up_shuttle"],
	Shuttle.DEIMOS: ["chocolate_coin", "mars_marble"],
	Shuttle.OWN: ["whisker_rock", "radish_boot", "eclipse_cookie", "royal_pea"],
}

var _belt: RefCounted = Belt.new()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `body` at both stations, one after the other.
func _on(body: Callable, world_seed: int = GameState.world_seed) -> String:
	for moon: String in MOONS:
		var said: String = await _belt._on(body, world_seed, moon)
		if said != "":
			return "%s: %s" % [moon, said]
	return ""


func test_every_kind_has_its_words_its_good_and_its_look() -> String:
	if DriftFinds.kinds(Shuttle.OWN).size() != 10:
		return "The shelf by the flag needs ten kinds."
	for moon: String in MANY:
		var said: String = _belt._check_kinds(moon, Look.find)
		if said != "":
			return said
		var own: Array = DriftFinds.kinds(moon).filter(func(kind: String) -> bool:
			return DataManager.get_value(DriftFinds.TABLE, "places").values().filter(func(place: Dictionary) -> bool: return kind in place.kinds).size() == 1)
		if own != OWN[moon]:
			return "Only on %s: %s" % [moon, own]
	return ""


func test_a_day_deals_four_and_six_and_every_kind_comes_up() -> String:
	for moon: String in MANY:
		var seen: Dictionary = {}
		for day: int in 60:
			var deal := DriftFinds.deal(77, moon, day)
			if deal.size() != MANY[moon] or deal != DriftFinds.deal(77, moon, day):
				return "Day %d on %s deals %s." % [day, moon, deal]
			for kind: String in deal:
				seen[kind] = true
				if deal.count(kind) > MANY[moon] / 3:
					return "Day %d on %s has too many of %s." % [day, moon, kind]
		if seen.size() != DriftFinds.kinds(moon).size():
			return "In sixty days on %s only %s come up." % [moon, seen.keys()]
	return ""


func test_the_host_gives_each_find_once_and_saves_it() -> String:
	return _belt._with_day(func() -> String:
		for moon: String in MANY:
			var farm: State = _belt._farm(moon)
			var many := MANY[moon]
			var say := func(key: String) -> String: return DriftFinds.word(key, moon)
			if farm.grab_drifter(moon + ":0", DAY - 1, ME) != say.call("moved") or farm.grab_drifter("%s:%d" % [moon, many], DAY, ME) != say.call("moved"):
				return "Something that is not there was taken on %s." % moon
			for other: String in [Shuttle.BELT] + MANY.keys():
				if other != moon and farm.grab_drifter(other + ":0", DAY, ME) != DriftFinds.word("closer", other):
					return "One takes what is at %s from %s." % [other, moon]
			var deal := DriftFinds.deal(77, moon, DAY)
			for i: int in many:
				var good: String = DriftFinds.spec(deal[i]).good
				var stock := TradeRules.stock(farm, good)
				var who: String = ME if i % 2 == 0 else PAL
				if farm.grab_drifter("%s:%d" % [moon, i], DAY, who) != "" or TradeRules.stock(farm, good) != stock + 1 or not deal[i] in DriftFinds.found(farm, moon, who):
					return "Find %d on %s gave nothing." % [i, moon]
				for other: String in [ME, PAL]:
					if farm.grab_drifter("%s:%d" % [moon, i], DAY, other) != say.call("gone"):
						return "Find %d on %s was taken twice." % [i, moon]
			if DriftFinds.left(farm, moon) != 0 or DriftFinds.left(farm, Shuttle.BELT) != 8:
				return "The places are mixed up."
			var book: Dictionary = farm.farm_to_dict()
			farm.belt_finds_taken = {}
			if farm.farm_from_dict(book) != "" or DriftFinds.left(farm, moon) != 0:
				return "A save does not bring it back."
			farm.free()
		return "")


## A claim at the belt and the other hubs are built on the same class, and have none of these.
func test_the_belt_does_not_have_the_moons_finds() -> String:
	return await _belt._on(func(hub: BeltHub) -> String:
		return "" if hub.finds == null and hub.find_children("FindsRack", "", true, false).size() == 1 else "The belt has the moons' finds.")


## Every spot a find could ever take is clear of solid things and in sight, and one can walk there.
func test_finds_lie_where_one_can_walk_and_see_them() -> String:
	return await _on(func(hub: PhobosHub) -> String:
		var said: String = await _belt._check_spots(hub, MANY[hub.finds.place])
		if said == "":
			said = await _belt._check_seen(hub, 100)
		return said if said != "" else await _belt._check_walk(hub, PhobosHub.ARRIVE_AT))


## A visit to Phobos is an hour long, so a find is never far from the trail, and nothing else with a key is so near that
## it is in the way. The lane of the long jump on Deimos stays clear, too.
func test_finds_are_near_the_trail_and_in_nobodys_way() -> String:
	return await _on(func(hub: PhobosHub) -> String:
		var own: Array = hub.finds.lumps.map(func(lump: DriftField.Lump) -> Clickable: return lump.click)
		var others: Array[Node] = hub.find_children("*", "Area3D", true, false).filter(func(area: Node) -> bool: return area is Clickable and not area in own)
		if others.size() < 8:
			return "Only %d things have a key." % others.size()
		for world_seed: int in [1, 77, 40312, 9000001]:
			GameState.world_seed = world_seed
			var free := hub.finds.free_ground()
			for day: int in 60:
				for at: Vector2 in hub.finds.spots_on(day, free):
					if ZoneTrailsOpen.away_from_trail(hub, at) > 5.0 or at.length() > 27.0:
						return "A find at %s is far from the trail." % at
					var lane := MoonPlay.on_lane(Vector3(at.x, 0, at.y))
					if hub.finds.place == Shuttle.DEIMOS and absf(lane.y) < 4.0 and lane.x > -7.0 and lane.x < 15.0:
						return "A find at %s is in the long jump's lane." % at
					for other: Node3D in others:
						if at.distance_to(Vector2(other.global_position.x, other.global_position.z)) < DriftField.REACH_M + 0.5:
							return "A find at %s is next to %s." % [at, other.name]
		return "")


func test_the_trail_is_the_same_on_every_day() -> String:
	for moon: String in MOONS:
		var said: String = await _belt._check_trail(moon)
		if said != "":
			return said
	return ""


func test_a_find_is_taken_with_the_key_the_pad_and_a_finger() -> String:
	return await _on(func(hub: PhobosHub) -> String:
		var finds := hub.finds
		var foil := finds.place == Shuttle.PHOBOS
		_belt._run(finds, 0.1)
		await _tree().process_frame
		var n: int = 0
		for way: String in ["key", "pad", "finger", "mouse"]:
			var lump := finds.lumps[n]
			var good: String = DriftFinds.spec(lump.kind).good
			var stock := TradeRules.stock(GameState, good)
			var had: Array = finds.lumps.slice(0, n).map(func(other: DriftField.Lump) -> String: return other.kind)
			_belt._stand_by(hub, lump.home, Vector3(0.9, 0.1, 0.7))
			if hub._nearby_pick() != lump.click or lump.click.verb != ("Unwrap it" if foil else "Look under it") or lump.find.visible or not lump.dust.visible:
				return "The key does not find number %d, or one can see what is in it. The mouse is on %s." % [n, Clickable.hovered]
			if way in ["key", "pad"]:
				_belt._press(way == "pad")
			else:
				lump.click.clicked.emit()
			if lump.show_s < 0.0 or GameState.belt_finds_taken.ids.size() != n + 1 or TradeRules.stock(GameState, good) != stock + 1:
				return "The %s does not take it." % way
			_belt._run(finds, 0.25)
			if lump.find.visible:
				return "One sees the find at once."
			if foil and (lump.root.get_node("Ribbon") as Node3D).visible:
				return "The ribbon hangs in the air."
			_belt._run(finds, 0.9)
			await _tree().process_frame
			if lump.dust.visible == foil or not lump.find.visible or hub._hint.text != DriftFinds.line(lump.kind, lump.kind not in had, finds.place):
				return "Nothing to see with the %s: %s" % [way, hub._hint.text]
			_belt._run(finds, 1.0)
			if lump.dust.visible:
				return "The bunny never gets away."
			if lump.body.global_position.distance_to(hub.walker.global_position + Vector3.UP * DriftField.OVER_M) > 0.1:
				return "The find does not come to the walker."
			_belt._run(finds, 1.5)
			if lump.root.visible or lump.click.enabled or hub._nearby_pick() == lump.click:
				return "It is still there after the %s." % way
			n += 1
		GameClock.elapsed_days += 1.0
		_belt._run(finds, 0.1)
		for lump: DriftField.Lump in finds.lumps:
			if not lump.root.visible or not lump.dust.visible or lump.find.visible or not lump.shadow.visible or lump.body.scale != Vector3.ONE:
				return "The next day's find does not look new."
			if foil and (not (lump.root.get_node("Ribbon") as Node3D).visible or (lump.root.get_node("Peg") as Node3D).scale != Vector3.ONE):
				return "The next day's parcel has no ribbon."
		return "")


## With a controller: the stick walks up to a find, the prompt names it, and A takes it. The mouse may lie anywhere.
func test_the_stick_walks_to_a_find_and_a_takes_it() -> String:
	var pad: RefCounted = Pad.new()
	return await _on(func(hub: PhobosHub) -> String:
		return await pad._on_pad(func() -> String:
			var lump := hub.finds.lumps[0]
			_belt._run(hub.finds, 0.1)
			hub.walker.global_position = lump.home + (Vector3(0, 0.1, 7) - lump.home).normalized() * 4.5
			hub.camera.global_position = hub.camera._desired_position()
			await _tree().physics_frame
			await _tree().process_frame
			if hub._nearest_pick() == lump.click:
				return "The walk starts too near."
			Clickable.hovered = hub.console_click
			for frame: int in Pad.WALK_FRAMES:
				var way: Vector3 = lump.click.global_position - hub.walker.global_position
				var view: Basis = hub.get_viewport().get_camera_3d().global_basis
				pad._stick(Vector2(way.dot(Vector3(view.x.x, 0, view.x.z).normalized()), way.dot(Vector3(view.z.x, 0, view.z.z).normalized())).normalized())
				await _tree().physics_frame
				if hub._nearest_pick() == lump.click:
					break
			pad._stick(Vector2.ZERO)
			await _tree().process_frame
			await _tree().process_frame
			if hub._nearest_pick() != lump.click or not hub._verb_prompt.visible or hub._verb_prompt.text != VerbPrompt.text_for(lump.click.verb):
				return "At the find A works on %s, and the prompt says '%s'." % [hub._nearest_pick(), hub._verb_prompt.text]
			pad._press(JOY_BUTTON_A)
			if GameState.belt_finds_taken.ids != [lump.id]:
				return "A took %s." % [GameState.belt_finds_taken.ids]
			if hub._nearest_pick() == lump.click:
				return "A still works on a find that is taken."
			_belt._run(hub.finds, 4.0)
			_belt._stand_by(hub, hub.finds._rack.position, Vector3(1.0, 0.1, 1.0))
			return "" if hub._nearest_pick() == hub.finds.rack_click else "A does not read the rack."))


## Whatever else has the key keeps it, and nobody takes a find on the way into the cave.
func test_the_rest_of_the_hub_keeps_its_keys() -> String:
	return await _on(func(hub: PhobosHub) -> String:
		var lump := hub.finds.lumps[0]
		_belt._run(hub.finds, 0.1)
		await _tree().process_frame
		_belt._stand_by(hub, lump.home, Vector3(0.9, 0.1, 0.7))
		hub._entering_deep = true
		var early := hub._nearby_pick()
		hub._entering_deep = false
		if early != null or hub._nearby_pick() != lump.click:
			return "The key finds %s on the way into the cave, and %s before." % [early, hub._nearby_pick()]
		if hub.slab_click == null:
			return ""
		# The practice wall's key reaches nine meters. A find in that ring gets the key, and then the wall has it back.
		lump.home = PracticeSlab.SITE + Vector3(-5.5, lump.home.y, 2.5)
		_belt._run(hub.finds, 0.1)
		_belt._stand_by(hub, lump.home, Vector3(0.9, 0.1, 0.7))
		if not hub.slab_near() or hub._nearby_pick() != lump.click:
			return "The practice wall takes the key from a find: %s" % hub._nearby_pick()
		lump.click.enabled = false
		return "" if hub._nearby_pick() == hub.slab_click else "The practice wall does not get its key back.")


func test_reduced_effects_shows_the_find_and_nothing_moves() -> String:
	return await _on(func(hub: PhobosHub) -> String:
		GameSettings.set_reduced_effects(true)
		var finds := hub.finds
		var lump := finds.lumps[0]
		_belt._run(finds, 0.05)
		var was := [lump.body.global_transform, lump.dust.transform]
		for i: int in 120:
			_belt._run(finds, 0.05)
			if [lump.body.global_transform, lump.dust.transform] != was:
				return "It moves."
		_belt._stand_by(hub, lump.home, Vector3(0.9, 0.1, 0.7))
		finds.grab(lump)
		_belt._run(finds, 1.1)
		if lump.dust.visible or lump.body.global_position.distance_to(hub.walker.global_position + Vector3.UP * DriftField.OVER_M) > 0.1 or hub._hint.text != DriftFinds.line(lump.kind, true, finds.place):
			return "The find is not over the walker."
		_belt._run(finds, 3.0)
		return "" if not lump.root.visible else "It stays.")


func test_the_rack_stands_clear_and_fills_up() -> String:
	return await _on(func(hub: PhobosHub) -> String:
		var finds := hub.finds
		var moon := finds.place
		var said: String = _belt._stands_in_rack(hub)
		if said != "":
			return said
		_belt._stand_by(hub, finds._rack.position, Vector3(1.0, 0.1, 1.0))
		if hub._nearby_pick() != finds.rack_click:
			return "The key does not find the rack."
		_belt._press()
		if not hub._hint.text.begins_with(DriftFinds.word("rack_none", moon)) or not str(MANY[moon]) in hub._hint.text:
			return "An empty rack says: %s" % hub._hint.text
		GameState.action_counts[ME] = { "drift_" + OWN[moon][0]: 1, "drift_ice_penny": 4 }
		GameState.action_counts[PAL] = { "drift_" + OWN[moon][1]: 1 }
		_belt._run(finds, 0.6)
		var kept: Array = finds._rack.find_children("Kept_*", "", false, false).map(func(node: Node) -> String: return String(node.name))
		if kept != ["Kept_" + OWN[moon][0]]:
			return "On the rack: %s" % [kept]
		for kind: String in DriftFinds.kinds(moon):
			GameState.action_counts[ME]["drift_" + kind] = 1
		_belt._run(finds, 0.6)
		var spots: Dictionary = {}
		for node: Node3D in finds._rack.find_children("Kept_*", "", false, false):
			spots[node.position] = true
			if absf(node.position.x) > finds._rack_wide() * 0.5:
				return "%s is beside the rack." % node.name
		if spots.size() != 6:
			return "%d places on the rack for six kinds." % spots.size()
		GameState.belt_finds_taken = { "day": DAY, "ids": range(MANY[moon]).map(func(i: int) -> String: return "%s:%d" % [moon, i]) }
		var full := DriftFinds.rack_text(GameState, moon, ME)
		return "" if full == "%s %s" % [DriftFinds.word("rack_all", moon).format({"all": 6}), DriftFinds.word("left_none", moon)] else "A full rack says: %s" % full)


func test_a_guests_screen_follows_the_hosts_finds() -> String:
	for moon: String in MOONS:
		var said: String = await _belt._as_guest(func(hub: PhobosHub, host: RefCounted) -> String:
			var finds := hub.finds
			_belt._run(finds, 0.1)
			await _tree().process_frame
			var theirs := finds.lumps[3]
			GameState.belt_finds_taken = { "day": DAY, "ids": [theirs.id] }
			GameState.belt_finds_changed.emit()
			_belt._run(finds, 0.1)
			if theirs.root.visible or theirs.click.enabled:
				return "What the host took stays on the guest's screen."
			var own := finds.lumps[1]
			_belt._stand_by(hub, own.home, Vector3(0.9, 0.1, 0))
			_belt._press()
			if host.asked != [[own.id, DAY]] or not own.mine or own.show_s >= 0.0:
				return "The guest does not wait for the host: %s" % [host.asked]
			host.reply.emit(DriftFinds.word("gone", moon))
			if own.show_s >= 0.0 or hub._busy or hub._hint.text != DriftFinds.word("gone", moon):
				return "The host's no: %s" % hub._hint.text
			_belt._press()
			host.reply.emit("")
			if own.show_s < 0.0:
				return "The host's yes shows nothing."
			_belt._run(finds, 4.0)
			return "" if not own.root.visible and hub._hint.text == DriftFinds.line(own.kind, true, moon) else "After the show: %s" % hub._hint.text, moon)
		if said != "":
			return "%s: %s" % [moon, said]
	return ""
