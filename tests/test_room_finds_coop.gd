extends "res://tests/coop_net.gd"

const Cave: GDScript = preload("res://tests/test_echo_coop.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const Miner: GDScript = preload("res://tests/helpers/miner.gd")
var cave: Cave = Cave.new()


func test_guest_from_farm() -> String:
	return cave._net._play(_visit)


func _refill() -> void:
	for link: Dictionary in cave._net._host_end._links.values():
		link.tokens = float(SessionScript.BURST)


func _visit(farm: GameStateScript, guest: Node) -> String:
	var net: RefCounted = cave._net
	var copy: GameStateScript = guest.commands.state
	var who := copy.local_player_id
	var why := cave._found(farm, guest)
	if why != "":
		return why
	_refill()
	why = cave._go_in(guest)
	if why != "" or farm.place_of(who) != ZonePresence.FARM:
		return "Guest missed the cave mouth. " + why
	var day := GameClock.get_day_index()
	var today := Meetings.rooms_for_day(farm.world_seed, day)
	if not today.any(func(m: Dictionary) -> bool: return m.id == "song_rabbit"):
		day += 1
		GameClock.elapsed_days += 1.0
		today = Meetings.rooms_for_day(farm.world_seed, day)
	var rabbit := ZoneDepth.find_in({"finds": today}, "song_rabbit")
	var area := WalkArea.get_area(SingingCave.ID)
	var row: Dictionary = area.nodes.front()
	farm.add_skill_xp(who, "hand_mining", farm.xp_for_level(row.min_level))
	cave._stand(guest, row.cell)
	var args: Array = [area.id, row.id, 0]
	var stone := farm.stone
	var quest: Dictionary = farm.quest_state[EchoCase.QUEST_ID]
	farm.quest_state.erase(EchoCase.QUEST_ID)
	var shut: Variant = net._ask(guest, &"mine_start", args)
	farm.quest_state[EchoCase.QUEST_ID] = quest
	if shut.ok or shut.reason != "You are outside that area." or farm.stone != stone:
		return "Mined through a shut door."
	if net._ask(guest, &"mine_start", [area.id, "fake", 0]).reason != "There is no deposit here.":
		return "Accepted a forged seam."
	cave._stand(guest, SingingCave.SPAWN)
	if net._ask(guest, &"mine_start", args).reason != "Too far.":
		return "Mined from the landing."
	cave._stand(guest, row.cell)
	_refill()
	if not net._ask(guest, &"mine_start", args).ok:
		return "Guest could not start."
	Miner.wait(farm, who)
	if not net._ask(guest, &"mine_finish", [0]).ok or farm.stone != stone + row.count:
		return "Guest lost the stone."
	cave._stand(net._host_end, row.cell)
	if net._host_end.commands.execute(HOST, &"mine_start", args).reason != Miner.TAKEN:
		return "Host could mine a friend's deposit."
	for end: Node in [guest, net._host_end]:
		cave._stand(end, rabbit.cell)
	_refill()
	var greeting: Array = [rabbit.id, day]
	var pending: Array = net._request(guest, &"meet_animal", greeting)
	var answer: String = net._host_end.commands.execute(HOST, &"meet_animal", greeting)
	var words: Dictionary = DataManager.get_value(&"animals", "meetings/song_rabbit")
	if not net._both(func() -> bool: return not pending.is_empty()) or answer != words.lines[(day - 1) % 3] or pending[0] != answer:
		return "Both players should hear the rabbit. %s %s" % [answer, pending]
	if net._ask(guest, &"meet_animal", greeting) != "You've already stopped here today.":
		return "Guest met the rabbit twice."
	net._now += 1000000
	net._host_sync.tick(net._now)
	if not net._both(func() -> bool: return copy.met_today(rabbit.id, HOST) and copy.met_today(rabbit.id, who)):
		return "Missing visits on the guest."
	var late: Node = net._join()
	if late == null:
		return "Late join failed."
	var book := farm.farm_to_dict().duplicate(true)
	var loaded: GameStateScript = GameStateScript.new()
	loaded.build_registry()
	why = loaded.farm_from_dict(book)
	var xp: int = DataManager.get_record(&"skills", "meet_song_rabbit", "xp_sources").xp
	for side: GameStateScript in [farm, copy, late.commands.state, loaded]:
		var state := side.walk_area_state(area.id)
		if state.area.nodes != area.nodes or HandMining.available(state, row, day - 1) or side.stone != stone + row.count:
			why += " Deposit did not travel."
		if Meetings.rooms_for_day(side.world_seed, day) != today or side.animals_met != farm.animals_met:
			why += " Different room meetings."
		for player: String in [HOST, who]:
			if not side.met_today(rabbit.id, player) or side.skill_xp("taming", player) != xp:
				why += " Missing personal XP or visit for " + player
	loaded.free()
	return why
