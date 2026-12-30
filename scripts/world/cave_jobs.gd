class_name CaveJobs
extends RefCounted
## Registry of small jobs placed inside walk areas. CaveTurns runs their turns.
## One entry here is not all a new cave job needs. It also needs:
## - its world script (places, words, deal, accepts) and a view that extends CaveJobView;
## - in GameState: the book, turns and answers vars, a signal, start, finish and cancel wrappers,
##   the book in SAVED_LATER, and turns and answers in NOT_SAVED;
## - its actions in FarmCommands.ACTIONS and CoopWalkers.ON_FOOT;
## - its signal in FarmSync.SHOWN_BY;
## - its farm game's screen, which reads the view's site() in place of the farm spot, and tests.

const CaveCoresScript: GDScript = preload("res://scripts/world/cave_cores.gd")
const CaveCoresViewScript: GDScript = preload("res://scripts/world/cave_cores_view.gd")
const CaveFrostScript: GDScript = preload("res://scripts/world/cave_frost.gd")
const CaveFrostViewScript: GDScript = preload("res://scripts/world/cave_frost_view.gd")
const CaveSieveScript: GDScript = preload("res://scripts/world/cave_sieve.gd")
const CaveSieveViewScript: GDScript = preload("res://scripts/world/cave_sieve_view.gd")

static var _entries: Dictionary = {}


static func entries() -> Dictionary:
	if _entries.is_empty():
		_entries = {
			CaveCoresScript.ID: {
				"id": CaveCoresScript.ID,
				"script": CaveCoresScript,
				"view": CaveCoresViewScript,
				"area": CaveCoresScript.AREA,
				"book": "cave_cores",
				"signal": &"cave_cores_changed",
				"turns": "_cave_core_turns",
				"answers": "_cave_core_answers",
				"start": &"cave_core_start",
				"finish": &"cave_core_finish",
				"cancel": &"cave_core_cancel",
				"pose": CaveCoresScript.POSE,
				"count": CaveCoresScript.COUNT,
			},
			CaveFrostScript.ID: {
				"id": CaveFrostScript.ID,
				"script": CaveFrostScript,
				"view": CaveFrostViewScript,
				"area": CaveFrostScript.AREA,
				"book": "cave_frost",
				"signal": &"cave_frost_changed",
				"turns": "_cave_frost_turns",
				"answers": "_cave_frost_answers",
				"start": &"cave_frost_start",
				"finish": &"cave_frost_finish",
				"cancel": &"cave_frost_cancel",
				"pose": CaveFrostScript.POSE,
				"count": CaveFrostScript.COUNT,
			},
			CaveSieveScript.ID: {
				"id": CaveSieveScript.ID,
				"script": CaveSieveScript,
				"view": CaveSieveViewScript,
				"area": CaveSieveScript.AREA,
				"book": "cave_sieve",
				"signal": &"cave_sieve_changed",
				"turns": "_cave_sieve_turns",
				"answers": "_cave_sieve_answers",
				"start": &"cave_sieve_start",
				"finish": &"cave_sieve_finish",
				"cancel": &"cave_sieve_cancel",
				"pose": CaveSieveScript.POSE,
				"count": CaveSieveScript.COUNT,
			},
		}
	return _entries


static func job(id: String) -> Dictionary:
	return entries().get(id, {})


static func books() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in entries().values():
		out.append(entry.book)
	return out


static func has_book(field: String) -> bool:
	for entry: Dictionary in entries().values():
		if entry.book == field:
			return true
	return false


static func is_action(action: StringName, kind: String = "") -> bool:
	for entry: Dictionary in entries().values():
		if kind != "":
			if entry[kind] == action:
				return true
		elif action in [entry.start, entry.finish, entry.cancel]:
			return true
	return false


static func replay_answer(farm: Node, player_id: String, action: StringName, arguments: Array) -> Variant:
	for entry: Dictionary in entries().values():
		if action == entry.finish:
			var answers: Dictionary = farm.get(entry.answers)
			if answers.get(player_id, {}).get("ticket") == arguments[0]:
				return CaveTurns.finish(farm, entry, player_id, arguments[0], arguments[1])
	return null


static func start(farm: Node, id: String, who: String, slot: int, day: int, mode: int, page: int = 0) -> Dictionary:
	return CaveTurns.start(farm, job(id), who, slot, day, mode, page)


static func cancel(farm: Node, id: String, who: String, ticket: int) -> String:
	return CaveTurns.cancel(farm, job(id), who, ticket)


static func finish(farm: Node, id: String, who: String, ticket: int, picks: int) -> Dictionary:
	return CaveTurns.finish(farm, job(id), who, ticket, picks)


static func holding_turn(farm: Node, who: String) -> bool:
	for entry: Dictionary in entries().values():
		if who in (farm.get(entry.turns) as Dictionary):
			return true
	return false


static func cancel_turn(farm: Node, who: String) -> void:
	for entry: Dictionary in entries().values():
		var turns: Dictionary = farm.get(entry.turns)
		if who in turns:
			CaveTurns.cancel(farm, entry, who, turns[who].ticket)


static func left_area(farm: Node, who: String) -> void:
	cancel_turn(farm, who)


static func prune(farm: Node) -> void:
	for entry: Dictionary in entries().values():
		CaveTurns.prune(farm, entry)


static func reset(farm: Node) -> void:
	for entry: Dictionary in entries().values():
		CaveTurns.reset(farm, entry)


static func clear_turns(farm: Node) -> void:
	for entry: Dictionary in entries().values():
		(farm.get(entry.turns) as Dictionary).clear()
		(farm.get(entry.answers) as Dictionary).clear()


static func clear_visits(farm: Node, keep: String = "") -> void:
	for entry: Dictionary in entries().values():
		for field: String in [entry.turns, entry.answers]:
			var held: Dictionary = farm.get(field)
			for who: String in held.keys():
				if who != keep:
					held.erase(who)


static func forget_answers(farm: Node, who: String) -> void:
	for entry: Dictionary in entries().values():
		(farm.get(entry.answers) as Dictionary).erase(who)


static func forget_guest(farm: Node, who: String) -> void:
	for entry: Dictionary in entries().values():
		(farm.get(entry.turns) as Dictionary).erase(who)
		(farm.get(entry.answers) as Dictionary).erase(who)
		CaveTurns.forget_guest(farm, entry, who)


static func prune_saved(out: Dictionary, day: int) -> void:
	for entry: Dictionary in entries().values():
		if out.has(entry.book):
			out[entry.book] = KnockStones.today(out[entry.book], day)


static func clean_book(field: String, value: Variant, players: Array, day: int) -> Dictionary:
	for entry: Dictionary in entries().values():
		if entry.book == field:
			return KnockStones.today(value, day).duplicate(true) if KnockStones.valid(value, players, entry.count) else {}
	return {}


static func emit_all(farm: Node) -> void:
	for entry: Dictionary in entries().values():
		farm.emit_signal(entry.signal)


static func tell_joiner(walkers: Node, player: String) -> void:
	for entry: Dictionary in entries().values():
		CaveTurns.tell_joiner(walkers, entry, player)


static func valid_pick(message: Array) -> bool:
	var entry := job(message[3])
	if entry.is_empty() or message[2] != entry.area:
		return false
	return message[4] in ["", entry.pose] and message[5] != MinigameSettings.Mode.OFF


static func show_pose(walkers: Node, who: String, room: String, id: String, phase: String, mode: int) -> bool:
	var entry := job(id)
	if entry.is_empty() or room != entry.area:
		return false
	if phase == entry.pose:
		walkers.cave_job_poses[who] = {"area": room, "id": id, "phase": phase, "mode": mode}
	else:
		walkers.cave_job_poses.erase(who)
	return true


static func build_views(scene: Node3D) -> Array[Node3D]:
	var built: Array[Node3D] = []
	for entry: Dictionary in entries().values():
		if scene.area.id == entry.area:
			var view: CaveJobView = entry.view.new()
			view.job = entry
			scene.add_child(view)
			built.append(view)
	return built


static func prompt_target(views: Array[Node3D]) -> Dictionary:
	for view: Node3D in views:
		var hit: Dictionary = view.target()
		if not hit.is_empty():
			return hit
	return {}
