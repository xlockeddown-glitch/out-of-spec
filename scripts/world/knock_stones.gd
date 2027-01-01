class_name KnockStones
extends RefCounted

const COUNT := 4
const RADIUS_M := 0.8
const FINDS := [
	["Pale quartz", "common", Color("fff4dd"), "The stone was hollow, with pale crystals inside."],
	["Berry spikes", "common", Color("ee8292"), "The little spikes grow in a bunch, like berries."],
	["Mint cubes", "common", Color("8fe3be"), "The stone is round, but everything inside is square."],
	["Honey fan", "common", Color("ffbf55"), "It opens out like a fan the color of honey."],
	["Layered shell", "uncommon", Color("ffae89"), "It has thin layers, like a seashell."],
	["Blue buttons", "uncommon", Color("86cafa"), "They're round and blue, like coat buttons."],
	["Violet crown", "uncommon", Color("caa6fa"), "It would fit a very small head."],
	["Sun drop", "rare", Color("ffe66a"), "It's bright yellow all the way through."],
	["Pool star", "rare", Color("58edda"), "It's a star the color of pool water."],
	["Little knock", "legendary", Color("ffd5a2"), "When you tapped it, it knocked back."]]
static var _key: Array = []
static var _spots: Array[Vector2] = []

static func find_index(world: int, day: int, slot: int) -> int:
	var roll := ZoneDepth.stream(world, "hollow", slot, day)
	var face := ZoneDepth.draw(roll, 0, 100)
	for tier: Array in [[0, 4], [4, 3], [7, 2]]:
		face -= int(Fishing.rarity_weight(FINDS[tier[0]][1]))
		if face < 0:
			return tier[0] + ZoneDepth.draw(roll, 1, tier[1])
	return 9

# Deal the mains first, then two rounds of spares. Never reserve this ground.
static func spots(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _spots
	var kept := [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]
	Forage._sites = Forage._sites.duplicate()
	var ground := FarmBorders.open_ground(world)
	var layout := Forage.layout(world, day)
	var finds: Array[Dictionary] = layout.finds + Forage.layout(world, day, true).finds
	var sand := OldShapes.sites(world, day)
	# Start clear of the nails on bare land. A building can shift a nail later.
	var bare: Node = GameState.get_script().new()
	bare.world_seed = world
	var paths := SurveyNails.paths(bare)
	var nails := SurveyNails.spots(bare, day)
	bare.free()
	Forage._ground = kept[0]
	Forage._morning = kept[1]
	Forage._sites = kept[2]
	Forage._pearls = kept[3]
	var roll := ZoneDepth.stream(world, "knock", 0, day)
	var cells := Forage.WIDTH * Forage.WIDTH
	_spots = []
	for i: int in cells:
		var at := Forage._candidate((roll + i * 1931) % cells, 0, false)
		if Terrain.cell_at(at) not in paths or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0:
			continue
		if not ground.is_free(at, RADIUS_M, {Terrain.cell_at(at): true}) or not Forage._free(at, ground, finds, layout.homes):
			continue
		if nails.any(func(p: Vector2) -> bool: return p.distance_to(at) <= 2.5):
			continue
		if sand.any(func(p: Vector2) -> bool: return p.distance_to(at) < 3):
			continue
		if _spots.any(func(p: Vector2) -> bool: return p.distance_to(at) < 15):
			continue
		_spots.append(at)
		if _spots.size() == COUNT * 3:
			break
	_spots.make_read_only()
	_key = [world, day]
	return _spots

static func place(farm: Node, slot: int, day: int) -> Vector2:
	return KeptSpots.today(farm, "knock_stones", slot, day, _pick)

static func _pick(farm: Node, slot: int, day: int) -> Vector2:
	var sites := spots(farm.world_seed, day)
	var nails := SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	for i: int in range(slot, sites.size(), COUNT):
		var at := sites[i]
		if OldShapes.open(farm, at) and Terrain.cell_at(at) in paths and not nails.any(func(p: Vector2) -> bool: return p.distance_to(at) <= 2.5):
			return at
	return Vector2.INF

static func today(book: Dictionary, day: int) -> Dictionary:
	return book if book.is_empty() or book.day == day else {"day": day, "done": {}}

static func valid(book: Variant, players: Array, count: int = COUNT) -> bool:
	if not book is Dictionary or book.is_empty():
		return book is Dictionary
	if book.size() != 2 or not book.get("day") is int or book.day < 0 or book.day > SurveyNails.LIMIT \
			or not book.get("done") is Dictionary or book.done.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	for who: Variant in book.done:
		var slots: Variant = book.done[who]
		if not who is String or who not in players or not slots is Array or slots.size() > count:
			return false
		for slot: Variant in slots:
			if not slot is int or slot < 0 or slot >= count or slots.count(slot) != 1:
				return false
	return true

# A joiner can see a tap before the farm arrives. Send the exact inner-grid cell.
static func grid_id(at: Vector2) -> int:
	return int(at.x + 77) / 2 + Forage.WIDTH * (int(at.y + 77) / 2)



static func pose_id(at: Vector2, item: int = 0) -> String:
	return str(grid_id(at) * 10 + item)

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	queue_pose(walkers, who, phase, mode, {"at": Forage._candidate(id.to_int() / 10, 0, false), "knock": id.to_int() % 10})

static func prize(find: Dictionary) -> bool:
	return find.has("knock") or find.has("mug") or find.has("egg") or find.has("core") or find.has("frost") or find.has("puff") or find.has("wash") or find.has("dew") or find.has("pollen") or find.has("radio") or find.has("grit") or find.has("display") or find.has("asterisk") or find.has("rabbit") or find.has("tortoise")





static func queue_pose(walkers: Node, who: String, phase: String, mode: int, find: Dictionary) -> void:
	var held: Dictionary = walkers.gathering.get(who, {})
	var play := {"phase": phase, "mode": mode, "start": Time.get_ticks_msec(), "ms": 3100 if phase == "cheer" else 190000,
		"find": find}
	if find.has("tortoise") and phase == "aim":
		play.ms = TortoiseSun.WAIT * 1000
	# Hold each prize through the lift and another 2.3 seconds. A tap can be superseded.
	while held.get("phase") == "cheer" and prize(held.find):
		if held.get("next", {}).get("phase") != "cheer":
			if phase.is_empty():
				held.erase("next")
			else:
				held.next = play
			return
		held = held.next
	if phase.is_empty():
		walkers.gathering.erase(who)
	else:
		walkers.gathering[who] = play

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._knocking:
		var turn: Dictionary = walkers.farm._knocking[who]
		if not turn.seams.is_empty():
			walkers.session.tell_pick(who, "knock", pose_id(turn.at), "tap", turn.answer.mode, player)
