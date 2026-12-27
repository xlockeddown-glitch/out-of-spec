extends RefCounted
## Cooks a dish the way the game does: a start, a full turn at the stove and a finish.


## Has `who` visit and stand at the stove for one poor turn, so there is one dish and no bonus on any day.
static func cook(farm: Node, id: String, who: String = GameState.HOST_PLAYER_ID) -> Dictionary:
	var held: Variant = farm.player_places.get(who)
	var away: bool = who not in farm.players_present()
	if away:
		CoopSession.players.append(who)
	farm.player_places[who] = [ZonePresence.DOME, 0]
	var answer: Dictionary = farm.cook_start(id, MinigameSettings.Mode.STANDARD, who)
	if answer.ok:
		farm._cooking[who].started -= 5700
		answer = farm.cook_finish(answer.ticket, 0, who)
	if away:
		CoopSession.players.erase(who)
	if held == null:
		farm.player_places.erase(who)
	else:
		farm.player_places[who] = held
	return answer
