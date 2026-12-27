extends RefCounted
## Race both ways over a live link, then join with a third player.

const Net: GDScript = preload("res://tests/test_pucker_coop.gd")
const Deposits: GDScript = preload("res://tests/test_crawl_deposits.gd")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Miner: GDScript = preload("res://tests/helpers/miner.gd")

var _net: Net


func test_two_miners_one_payment_and_a_late_guest() -> String:
	_net = Net.new()
	return _net._play(_play)


func _play(farm: Farm, guest: Node) -> String:
	var copy: Farm = guest.commands.state
	preload("res://tests/test_load_offers.gd")._done(farm, EchoCase.QUEST_ID)
	farm.side_state[GalleryQuests.ID].stage = "agreed"
	farm.side_state[DeepLockers.QUEST].merge({"stage": "told", "found": 7}, true)
	farm.tools["ice_pickaxe"] = 1
	for who: String in [farm.local_player_id, copy.local_player_id]:
		farm.add_skill_xp(who, "hand_mining", farm.xp_for_level(99))
	for id: String in Deposits.LEVELS:
		var area: WalkArea = WalkArea.get_area(id)
		farm.walk_areas[id] = Deposits.stages(area).back().to_dict()
		for i: int in area.nodes.size():
			var problem: String = _race(farm, guest, area, area.nodes[i], i % 2 == 1)
			if problem != "":
				return "%s: %s" % [area.nodes[i].id, problem]
	var late: Node = _net._join()
	if late == null:
		return "The third player could not join."
	for id: String in Deposits.LEVELS:
		var state: WalkAreaState = late.commands.state.walk_area_state(id)
		for row: Dictionary in state.area.nodes:
			if HandMining.available(state, row, floori(GameClock.elapsed_days)):
				return "The late joiner can still mine " + row.id
	return ""


func _race(farm: Farm, guest: Node, area: WalkArea, row: Dictionary, guest_first: bool) -> String:
	var copy: Farm = guest.commands.state
	var host: Node = _net._host_end
	var at: Vector3 = area.cell_to_world(row.cell)
	var before: Dictionary[String, int] = {}
	for who: String in [farm.local_player_id, copy.local_player_id]:
		host.commands.walkers.enter_area(who, area.id, [at.x, at.y, at.z, 0.0, 0.0])
		before[who] = farm.skill_xp("hand_mining", who)
	var stock: int = Deposits.stock(farm, row)
	for link: Dictionary in host._links.values():
		link.tokens = float(Net.SessionScript.BURST)
	for who: String in before:
		if not host.commands.execute(who, &"mine_start", [area.id, row.id, 0]).ok:
			return "Could not start for " + who
		Miner.wait(farm, who)
	FarmCommands.guest = true
	var reply: Array = _net._request(guest, &"mine_finish", [0])
	FarmCommands.guest = false
	if not reply.is_empty():
		return "The guest request never reached the wire."
	# Both presses are in flight before the guest gets an answer.
	if guest_first and not _net._both(func() -> bool: return Deposits.stock(farm, row) > stock):
		return "The guest failed to mine first."
	var answer: Dictionary = host.commands.execute(farm.local_player_id, &"mine_finish", [0])
	if not _net._both(func() -> bool: return not reply.is_empty() and Deposits.stock(copy, row) > stock):
		return "Missing reply or farm update."
	var lost: Dictionary = answer if guest_first else reply[0]
	if answer.ok == guest_first or reply[0].ok != guest_first or lost.reason != Miner.TAKEN:
		return "Unexpected answers %s and %s." % [answer, reply]
	var winner: String = copy.local_player_id if guest_first else farm.local_player_id
	var xp: int = int(DataManager.get_record(&"skills", row.source, "xp_sources").xp)
	for who: String in before:
		if farm.skill_xp("hand_mining", who) != before[who] + (xp if who == winner else 0):
			return "Wrong personal XP for " + who
	for side: Farm in [farm, copy]:
		if Deposits.stock(side, row) != stock + row.count or HandMining.available(side.walk_area_state(area.id), row, floori(GameClock.elapsed_days)):
			return "Expected one shared payment and an empty seam."
	return ""
