extends RefCounted

const Net := preload("res://tests/test_pucker_coop.gd")
const Finds := preload("res://tests/test_greens_and_socks.gd")
const Room := preload("res://scripts/world/airing_cupboard.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const UPPER: String = ColonyRuin.UPPER_ID
var net: Net


func test_guest_picks_races_and_late_join() -> String:
	net = Net.new()
	return net._play(_visit)


func _race(guest: Node, action: StringName, args: Array, first: Callable, win: String) -> String:
	var host: Node = net._host_end
	for link: Dictionary in host._links.values():
		link.tokens = float(Net.SessionScript.BURST)
	FarmCommands.guest = true
	var pending := net._request(guest, action, args)
	FarmCommands.guest = false
	if not pending.is_empty() or not net._both(first):
		return "Guest missed the race for %s." % action
	var answer: String = host.commands.execute(HOST, action, args)
	if not net._both(func() -> bool: return not pending.is_empty()) or answer != Shuttle.text("moon_find_taken") or pending[0] != win:
		return "Wrong race answers %s and %s." % [answer, pending]
	return ""


func _visit(farm: Farm, guest: Node) -> String:
	var copy: Farm = guest.commands.state
	var who: String = copy.local_player_id
	var walkers: Node = farm._walkers()
	var why: String = preload("res://tests/test_vote_case.gd").new()._settled(farm, walkers, "stay")
	if why != "":
		return why
	Finds.Hill._put(farm, "open")
	var args: Array = [UPPER, "mint"]
	if net._ask(guest, &"walk_mine_node", args) != "You are outside that area.":
		return "Picked from outside."
	Finds.stand(walkers, who, UPPER, Vector2i(2, 2))
	if net._ask(guest, &"walk_mine_node", args) != "Too far.":
		return "Picked from the stairs."
	for player: String in [who, HOST]:
		Finds.stand(walkers, player, UPPER, Vector2i(9, 2))
	var before := farm.farm_to_dict()
	if net._ask(guest, &"walk_mine_node", [UPPER, "invented"]) == "" or net._ask(guest, &"walk_mine_node", args) == "":
		return "Forged or unpowered plant."
	if before != farm.farm_to_dict():
		return "Refusal changed the farm."
	var state := farm.walk_area_state(UPPER)
	state.breakers.append("greenhouse")
	farm.save_walk_area(UPPER, state)
	var xp := farm.skill_xp("scavenging", who)
	var other := farm.skill_xp("scavenging", HOST)
	why = _race(guest, &"walk_mine_node", args, func() -> bool: return farm.colony_item_count("hydro_herb") == 1, "")
	if why != "" or farm.skill_xp("scavenging", who) != xp + 9:
		return "Mint. " + why
	var picked := farm.walk_area_state(UPPER).node_taken_days
	var slot := Room.slot(farm)
	if net._ask(guest, &"pick_sock", [slot]) != SideCase.words("refused"):
		return "Sock outside the cupboard."
	Finds.stand(walkers, who, Room.ID, Room.SPAWN)
	if net._ask(guest, &"pick_sock", [slot]) != "Too far.":
		return "Sock taken from the door."
	var sequence := Room.order(farm.world_seed)
	var seen: Dictionary = {}
	var changes: Array[int] = []
	copy.socks_changed.connect(func() -> void: changes.append(copy.odd_socks.found.size()))
	for i: int in 15:
		slot = Room.slot(farm)
		for player: String in [who, HOST]:
			Finds.stand(walkers, player, Room.ID, Room.SLOTS[slot])
		before = farm.farm_to_dict()
		for fake: int in [-1, 6, (slot + 1) % 6]:
			net._ask(guest, &"pick_sock", [fake])
			if farm.farm_to_dict() != before:
				return "Forged sock slot."
		var pair: String = sequence[i].get_slice("_", 0)
		var win: String = Room.line(pair) if seen.has(pair) else Room.line("first") % Room.line(pair + "_name").to_lower()
		why = _race(guest, &"pick_sock", [slot], func() -> bool: return farm.odd_socks.found.size() == i + 1, win)
		if why != "" or not net._both(func() -> bool: return i + 1 in changes and copy.odd_socks == farm.odd_socks):
			return "Missing live find %d. %s" % [i, why]
		if seen.has(pair):
			break
		seen[pair] = true
		GameClock.elapsed_days += 1
	var late: Node = net._join()
	if late == null:
		return "No late join."
	for side: Farm in [farm, copy, late.commands.state]:
		if side.odd_socks != farm.odd_socks or side.colony_item_count("hydro_herb") != 1 or side.walk_area_state(UPPER).node_taken_days != picked:
			return "A shared find did not travel."
		if side.skill_xp("scavenging", who) != xp + 9 + 12 * farm.odd_socks.found.size() or side.skill_xp("scavenging", HOST) != other:
			return "The finder alone earns XP."
	return ""
