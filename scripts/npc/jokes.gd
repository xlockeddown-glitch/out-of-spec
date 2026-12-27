class_name Jokes
extends RefCounted
## Both screens can lay out the page. Only the host can mark the book.

const PEOPLE: Array[String] = ["bram", "lin", "kestrel", "roz", "rill", "ondine", "nana", "odile"]
const SUBJECTS: Array[String] = ["calibration", "dust", "goats", "spiders", "rovers", "coffee", "colony", "crops"]
const TELL := -1


static func words(id: String) -> Dictionary:
	return DataManager.get_raw(&"jokes")[id]


static func valid(id: String, own: Dictionary, today: int) -> bool:
	if not own.has("joked"):
		return not own.has("heard") and not own.has("groan")
	if id not in PEOPLE or not NpcMoods._whole(own.joked, 0, today):
		return false
	if own.has("groan") and not NpcMoods._whole(own.groan, 0, own.joked):
		return false
	var heard: Variant = own.get("heard", {})
	var rows: Dictionary = words(id).rows
	if not heard is Dictionary or heard.size() > rows.size():
		return false
	var days: Dictionary = {}
	for key: Variant in heard:
		if not key is String or key not in rows or not NpcMoods._whole(heard[key], 0, own.joked):
			return false
		var day := int(heard[key])
		if day in days or day == own.get("groan", -1):
			return false
		days[day] = true
	return true


static func near(farm: Node, id: String, who: String) -> bool:
	if id not in PEOPLE or who in farm._in_transit or who in farm.robots or who == farm.MANAGER_ID:
		return false
	if farm.npc_reach_problem(id, who) != "" or farm._walkers().is_in_area(who):
		return false
	if NpcRounds.has(id):
		return farm._listener(id, who).is_finite()
	# The story characters' reach checks already measure from their own spots.
	return farm.place_of(who) == ZonePresence.FARM


## A full key includes the teller. Never offer somebody their own material.
static func heard_from(farm: Node, who: String, except: String = "") -> Dictionary:
	var found: Dictionary = {}
	for id: String in PEOPLE:
		if id == except:
			continue
		var rows: Dictionary = words(id).rows
		for key: String in NpcMoods.bond(farm, id, who).get("heard", {}):
			found[id + "/" + key] = rows[key]
	return found


## Oldest first makes a full round even if the player skips days.
static func deal(farm: Node, id: String, who: String, day: int) -> Dictionary:
	var own := NpcMoods.bond(farm, id, who)
	if id not in PEOPLE or own.get("joked", -1) == day:
		return {}
	var draw: int = hash([farm.world_seed, day, id])
	if draw % 2 == 0:
		var all := heard_from(farm, who, id)
		if not all.is_empty():
			var choices: Dictionary = {}
			var keys: Array = all.keys()
			for i: int in mini(4, keys.size()):
				var key: String = keys[posmod((draw >> 1) + i, keys.size())]
				choices[key] = all[key]
			return {"day": day, "tell": choices}
	var rows: Dictionary = words(id).rows
	var heard: Dictionary = own.get("heard", {})
	var keys: Array = rows.keys()
	if keys.is_empty():
		return {}
	var key: String = keys[draw % keys.size()]
	for candidate: String in keys:
		if heard.get(candidate, -1) < heard.get(key, -1):
			key = candidate
	return {"day": day, "key": key, "row": rows[key], "start": (draw >> 1) % 3}


static func swap(farm: Node, id: String, who: String, day: int, key: String, ending: int) -> String:
	if FarmCommands.guest or who not in farm.players_present() or not near(farm, id, who):
		return "Come a little closer to trade jokes."
	if day != GameClock.get_day_index() or not farm.talked_today(id, who):
		return "Say hello again first."
	var page := deal(farm, id, who, day)
	if page.is_empty():
		return "One joke each day. Come back tomorrow."
	if page.has("tell"):
		if ending != TELL or key not in page.tell:
			return "Pick a joke you heard from someone else."
	elif key != page.key or ending < 0 or ending > 2:
		return "That joke has changed. Ask for the new one."
	var own := NpcMoods.bond(farm, id, who, true)
	own.joked = day
	if ending != TELL:
		own.get_or_add("heard", {})[key] = day
	elif page.tell[key][0] in words(id).groans:
		own.groan = day
	NpcMoods.add_friendship(own, 1, day)
	farm.npc_moods_changed.emit()
	return ""
