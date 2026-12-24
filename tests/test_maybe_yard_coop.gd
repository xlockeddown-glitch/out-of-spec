extends "res://tests/coop_net.gd"

const PeerSession = preload("res://tests/test_coop_any_peer.gd").FakeSession
const Walkers: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const Rovers: GDScript = preload("res://scripts/autoload/CoopRovers.gd")

var _nodes: Array[Node] = []


func _new_session() -> Node:
	return PeerSession.new()


func _guest(host: Node) -> Node:
	var guest: Node = _session()
	guest.to = host
	guest.id = 100 + _sessions.size()
	guest.join("test_yard")
	_until(func() -> bool: return _got(guest, "joined"))
	return guest


func _walkers(session: Node) -> Node:
	var rovers: Node = Rovers.new()
	rovers.start(session, session.commands.state)
	var walkers: Node = Walkers.new()
	walkers.start(session, session.commands.state, rovers)
	session.commands.walkers = walkers
	_nodes.append_array([walkers, rovers])
	return walkers


func _walk(walkers: Node, room: String, cell: Vector2i, now: int) -> void:
	var area: WalkArea = WalkArea.get_area(room)
	walkers.area_moved(room, area.cell_to_world(cell), 0.0, 0.0, now)


func test_the_guest_uses_the_yard_after_the_cannon() -> String:
	var host: Node = _host()
	var hw: Node = _walkers(host)
	var problem: String = _visit(host, hw)
	for node: Node in _nodes:
		node.free()
	_nodes.clear()
	return _finish(problem)


func _visit(host: Node, hw: Node) -> String:
	var guest: Node = _guest(host)
	var gw: Node = _walkers(guest)
	var who: String = gw.farm.local_player_id
	var owner: String = hw.farm.local_player_id
	var now: int = Time.get_ticks_msec()
	var shed: WalkArea = WalkArea.get_area(MaybeShed.ID)
	var at: Vector3 = shed.cell_to_world(MaybeYard.SHED_CELL)
	hw.enter_area(who, MaybeShed.ID, [at.x, at.y, at.z, 0.0, 0.0])
	_walk(gw, MaybeShed.ID, MaybeYard.SHED_CELL, now)
	host.poll()
	gw.leave_area(who, now + 100)
	_walk(gw, MaybeYard.ID, MaybeYard.DOOR_LAND, now + 200)
	host.poll()
	if hw.is_in_area(who, MaybeYard.ID):
		return "The host let the guest through a shut door."
	gw.leave_area(who, now + 300)
	host.poll()
	hw.farm.maybe_state.solved.append(MaybeYard.OPENED_BY)
	hw.enter_area(who, MaybeShed.ID, [at.x, at.y, at.z, 0.0, 0.0])
	hw.farm.maybe_holder = who
	hw.enter_area(owner, MaybeShed.ID)
	_walk(gw, MaybeShed.ID, MaybeYard.SHED_CELL, now + 400)
	host.poll()
	gw.leave_area(who, now + 500)
	host.poll()
	_walk(gw, MaybeYard.ID, MaybeYard.DOOR_LAND, now + 600)
	host.poll()
	if not hw.is_in_area(who, MaybeYard.ID) or hw.farm.maybe_holder != "":
		return "Guest in yard: %s. Bench holder: '%s'." % [hw.is_in_area(who, MaybeYard.ID), hw.farm.maybe_holder]
	var late: Node = _walkers(_guest(host))
	hw.tick(now + 2 * Walkers.STILL_MS + 6)
	late.session.poll()
	if not late.area_poses(MaybeYard.ID).has(who) or not late.area_poses(MaybeShed.ID).has(owner) or late.is_in_area(late.farm.local_player_id):
		return "A late guest should be on the farm and see each player in their room."
	hw._area_at[who] = now - 10000
	_walk(gw, MaybeYard.ID, MaybeYard.GATE_CELL, now + 2 * Walkers.STILL_MS + 7)
	host.poll()
	gw.leave_area(who, now + 2 * Walkers.STILL_MS + 8)
	host.poll()
	if not hw.is_out_on_farm(who) or hw.spot(hw.out[who]) != MaybeShed.gate_spot():
		return "The gate did not let the guest out beside the pad."
	return ""


func test_a_yard_save_reopens_on_the_farm() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var previous: Node = tree.current_scene
	var area: String = WalkAreaScene.area_id
	var open_scene: String = SaveGame.open_scene
	var yard := Node.new()
	yard.scene_file_path = WalkAreaScene.SCENE_PATH
	tree.root.add_child(yard)
	tree.current_scene = yard
	WalkAreaScene.area_id = MaybeYard.ID
	var saved: Dictionary = SaveGame.snapshot()
	tree.current_scene = previous
	yard.free()
	WalkAreaScene.area_id = area
	var decoded: Dictionary = SaveGame.from_file_bytes(SaveGame.to_file_bytes(saved), "yard.save")
	if decoded.has("problem"):
		return decoded["problem"]
	var problem: String = SaveGame.restore(decoded["data"])
	var landed: String = SaveGame.open_scene
	SaveGame.open_scene = open_scene
	if problem != "":
		return problem
	return "" if landed == SceneSwitcher.FARM_SCENE else "The yard save reopened in " + landed
