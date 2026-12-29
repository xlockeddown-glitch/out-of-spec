extends RefCounted
## Cooks a dish the way the game does: a start, a full turn at the stove and a finish.


## Has `who` visit and stand at the stove for one poor turn, so there is one dish and no bonus on any day.
static func cook(farm: Node, id: String, who: String = GameState.HOST_PLAYER_ID) -> Dictionary:
	return at_stove(farm, who, func() -> Dictionary:
		var answer: Dictionary = farm.cook_start(id, MinigameSettings.Mode.STANDARD, who)
		if answer.ok:
			farm._cooking[who].started -= 5700
			answer = farm.cook_finish(answer.ticket, 0, who)
		return answer)


## Has `who` visit the kitchen and put `ids` in the pot.
static func experiment(farm: Node, ids: Array, who: String = GameState.HOST_PLAYER_ID) -> Dictionary:
	return at_stove(farm, who, func() -> Dictionary: return farm.experiment_dish(ids, who))


## Runs `body` with `who` on the farm and in the dome's kitchen, then puts them back.
static func at_stove(farm: Node, who: String, body: Callable) -> Dictionary:
	var held: Variant = farm.player_places.get(who)
	var away: bool = who not in farm.players_present()
	if away:
		CoopSession.players.append(who)
	farm.player_places[who] = [ZonePresence.DOME, 0]
	var answer: Dictionary = body.call()
	if away:
		CoopSession.players.erase(who)
	if held == null:
		farm.player_places.erase(who)
	else:
		farm.player_places[who] = held
	return answer
