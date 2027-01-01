extends RefCounted
## Slice 1161. Plays a story as the host. After every step the other player's press arrives, made on the page from
## before that step. Nothing may be judged, paid, used up or lost by it: the whole farm and the clock stay as they
## were, or the press does what its own page said (`harmless`).

const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "guest"
## Where the walkers keep who stands where.
const PLACES: Array[String] = ["out", "on_moon", "in_area", "in_zone", "in_dome"]


## `steps` in play order: [action, arguments], or [action, arguments, presses] where each of `presses` is such a
## pair that the other player chose instead. Without them it is the same press twice. A Callable moves
## the host ("" or what is wrong), or gives the next such row once it can be worked out.
static func play(farm: Node, steps: Array, harmless: Array = []) -> String:
	var held: Array = [FarmCommands.state, CoopSession.players.duplicate(), GameClock.morning_waits, FarmCommands.guest, FarmCommands.walkers]
	FarmCommands.state = farm
	FarmCommands.walkers = farm._walkers()
	FarmCommands.guest = false
	if GUEST not in CoopSession.players:
		CoopSession.players.append(GUEST)
	GameClock.morning_waits = false
	var issues: PackedStringArray = []
	for step: Variant in steps:
		var now: Variant = step.call() if step is Callable else step
		var refused: String = _step(farm, now, harmless, issues) if now is Array else (now if now is String else "")
		if refused != "":
			issues.append(refused)
			break
	FarmCommands.state = held[0]
	CoopSession.players.assign(held[1])
	GameClock.morning_waits = held[2]
	FarmCommands.guest = held[3]
	FarmCommands.walkers = held[4]
	return "\n".join(issues)


## "" or why the host could not go on. What a late press changed goes in `issues`.
static func _step(farm: Node, step: Array, harmless: Array, issues: PackedStringArray) -> String:
	var presses: Array = step[2] if step.size() > 2 else [step]
	var pages: Array = presses.map(func(press: Array) -> Array: return page(farm, press[0], press[1]))
	for i: int in presses.size():
		if FarmCommands.problem(presses[i][0], pages[i]) != "":
			return FarmCommands.problem(presses[i][0], pages[i])
	stand_with_host(farm)
	var was: Dictionary = all(farm)
	var said: Variant = FarmCommands.execute(HOST, step[0], page(farm, step[0], step[1]))
	if not went(said) and (said is Dictionary or change(was, all(farm)) == ""):
		return "%s %s was refused: %s" % [step[0], step[1], said]
	for i: int in presses.size():
		if presses[i][0] == step[0] and StringName(step[0]) in harmless:
			continue
		stand_with_host(farm)
		var before: Dictionary = all(farm)
		var answer: Variant = FarmCommands.execute(GUEST, presses[i][0], pages[i])
		var changed: String = change(before, all(farm))
		if changed != "":
			issues.append("After %s %s, a late %s %s changed %s. It was told: %s" % [step[0], step[1], presses[i][0], presses[i][1], changed, answer])
		if word(answer) == "" and not went(answer):
			issues.append("After %s, a late %s was refused without a word." % [step[0], presses[i][0]])
	return ""


## The press as a guest's screen sends it now: what was left out gets its default, and a `step` the one the card shows.
static func page(farm: Node, action: StringName, arguments: Array) -> Array:
	var sent: Array = arguments.duplicate()
	for method: Dictionary in farm.get_method_list():
		if method.name != action:
			continue
		for i: int in range(sent.size(), method.args.size()):
			if method.args[i].name == "player_id":
				break
			sent.append(_shown(farm, action.get_slice("_", 0)) if method.args[i].name == "step" else method.default_args[i - method.args.size() + method.default_args.size()])
		break
	return FarmCommands.with_stage(action, sent)


static func _shown(farm: Node, story: String) -> int:
	match story:
		"ring": return RingCase.step_of(farm)
		"vote": return VoteCase.step_of(farm)
		"bridge": return BridgeCase.step_of(farm)
	return int(farm.get(story + "_state").get("step", 0))


static func went(said: Variant) -> bool:
	return said.get("ok", true) if said is Dictionary else str(said) == ""


static func word(answer: Variant) -> String:
	if not answer is Dictionary:
		return str(answer)
	return str(answer.get("line", "")) + str(answer.get("reason", "")) + str(answer.get("said", ""))


## The other player is wherever the host is.
static func stand_with_host(farm: Node, host: String = HOST) -> void:
	farm.player_places[GUEST] = farm.player_places.get(host, [ZonePresence.FARM, 0])
	var walkers: Node = farm._walkers()
	for field: String in PLACES:
		if field in walkers:
			walkers.get(field).erase(GUEST)
			if walkers.get(field).has(host):
				walkers.get(field)[GUEST] = walkers.get(field)[host].duplicate(true)


static func all(farm: Node) -> Dictionary:
	return bytes_to_var(var_to_bytes(farm.farm_to_dict().merged({"clock": GameClock.elapsed_days})))


static func change(before: Dictionary, after: Dictionary) -> String:
	var out: PackedStringArray = []
	for key: Variant in after:
		if before.get(key) != after[key]:
			out.append("%s (%s, now %s)" % [key, str(before.get(key)).left(160), str(after[key]).left(160)])
	return "; ".join(out)


## Listens at `commands` while a story is played, and sends each press that went through once more, late, by somebody
## else. What it changed is put in `faults`. For the stories whose own tests play them by request.
static func shadow(commands: Node, host: Node, faults: Array[String], harmless: Array = []) -> void:
	commands.answered.connect(func(action: StringName, arguments: Array, answer: Variant) -> void:
		if not went(answer) or action in harmless:
			return
		var farm: Node = host._farm()
		var held: Array = [farm.player_places.duplicate(true), CoopSession.players.duplicate()]
		if GUEST not in CoopSession.players:
			CoopSession.players.append(GUEST)
		stand_with_host(farm, commands._farm().local_player_id)
		var before: Dictionary = all(farm)
		var late: Variant = host.execute(GUEST, action, arguments)
		var changed: String = change(before, all(farm))
		if changed != "":
			faults.append("A late %s %s changed %s. It was told: %s" % [action, arguments, changed, late])
		elif word(late) == "" and not went(late):
			faults.append("A late %s was refused without a word." % action)
		leave(farm)
		farm.player_places = held[0]
		CoopSession.players.assign(held[1]))


static func leave(farm: Node) -> void:
	for field: String in PLACES:
		if field in farm._walkers():
			farm._walkers().get(field).erase(GUEST)
