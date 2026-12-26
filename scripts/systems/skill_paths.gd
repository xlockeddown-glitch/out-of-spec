class_name SkillPaths
extends RefCounted
## Only the ordered choices travel with a farm. Read the player's levels and choices afresh.


## Room for steps a later or older build knows that this one has dropped, and no more.
const MAX_ROW_FACTOR: int = 2


static func book() -> Dictionary:
	return DataManager.get_value(&"skill_paths", "")


static func earned(farm: Node, who: String) -> int:
	return mini(int(book().max_points), floori(Cosmetics.total_level(farm, who) / float(book().levels_per_point)))


static func path_for(id: String) -> Dictionary:
	for path: Dictionary in book().paths:
		if id in path.steps:
			return path
	return {}


static func cost(id: String) -> int:
	return int(book().costs[path_for(id).steps.find(id)])


static func left(farm: Node, who: String) -> int:
	var points: int = earned(farm, who)
	for id: String in farm.skill_picks.get(who, []):
		points -= cost(id)
	return points


static func factor(farm: Node, id: String, who: String = "") -> float:
	if id not in farm.skill_picks.get(farm.local_player_id if who == "" else who, []):
		return 1.0
	return 1.0 + float(book().steps[id][0]) / 100.0


static func xp(farm: Node, source: Dictionary, who: String) -> float:
	var key: String = source.get("id", "")
	if source.get("skill") == "hand_mining":
		key = "hand_mining"
	for prefix: String in ["hydro_tend_", "hydro_harvest_", "trade_sell_", "trade_buy_", "trade_barter_", "forage_"]:
		if key.begins_with(prefix):
			key = prefix
			break
	return factor(farm, key, who)


## Add whole credits to the existing payout. Never touch shop or trade rates.
static func pay(farm: Node, amount: int, id: String, who: String) -> int:
	if id not in farm.skill_picks.get(farm.local_player_id if who == "" else who, []):
		return amount
	return amount + floori(amount * float(book().steps[id][0]) / 100.0)


static func valid(rows: Dictionary, players: Array) -> bool:
	for who: Variant in rows:
		if not who is String or who not in players or not rows[who] is Array:
			return false
		var seen: Dictionary = {}
		if (rows[who] as Array).size() > book().steps.size() * MAX_ROW_FACTOR:
			return false
		for id: Variant in rows[who]:
			if not id is String or id == "" or (id as String).length() > CoopSession.MAX_TEXT or id in seen:
				return false
			seen[id] = true
			var path: Dictionary = path_for(id)
			if not path.is_empty():
				var at: int = path.steps.find(id)
				if at > 0 and path.steps[at - 1] not in seen:
					return false
	return true


## After XP conversion, retire vanished steps and any chain the player can no longer afford.
static func restore(farm: Node) -> void:
	for who: String in farm.skill_picks.keys():
		var points: int = earned(farm, who)
		var kept: Array = []
		for id: String in farm.skill_picks[who]:
			var path: Dictionary = path_for(id)
			if path.is_empty() or cost(id) > points:
				continue
			var at: int = path.steps.find(id)
			if at == 0 or path.steps[at - 1] in kept:
				points -= cost(id)
				kept.append(id)
		if kept.is_empty():
			farm.skill_picks.erase(who)
		else:
			farm.skill_picks[who] = kept


static func reason(farm: Node, who: String, id: String, take: bool) -> String:
	var path: Dictionary = path_for(id)
	if path.is_empty():
		return "Unknown step."
	var held: Array = farm.skill_picks.get(who, [])
	var at: int = path.steps.find(id)
	if not take:
		if id not in held:
			return "You do not hold this step."
		if at + 1 < path.steps.size() and path.steps[at + 1] in held:
			return "Give back step %d first." % (at + 2)
	elif id not in held:
		if at > 0 and path.steps[at - 1] not in held:
			return "Take step %d first." % at
		if left(farm, who) < cost(id):
			return "Needs %d point%s." % [cost(id), "" if cost(id) == 1 else "s"]
	return ""


static func choose(farm: Node, who: String, id: String, take: bool) -> String:
	if FarmCommands.guest or (who != farm.HOST_PLAYER_ID and who not in farm.guest_ids.values()):
		return "Only players on this farm can choose a path."
	var problem: String = reason(farm, who, id, take)
	var held: Array = farm.skill_picks.get(who, []).duplicate()
	if problem != "" or (take and id in held):
		return problem
	if take:
		held.append(id)
	else:
		held.erase(id)
	if held.is_empty():
		farm.skill_picks.erase(who)
	else:
		farm.skill_picks[who] = held
	farm.skill_picks_changed.emit()
	return ""
