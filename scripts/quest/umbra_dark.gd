class_name UmbraDark
extends RefCounted
## The farm shares the instrument and lamp. Each reader keeps a place in the scene.

enum { CAP_ON = -3, CAP_OFF, LUX }
enum { UNREAD, CAPPED, OPEN, READ }
enum { BITE = 7, VIEWERS_OFF, BLACK, QUIET = 12, GLOW = 16, COVER = 21, OFFER = 24, REPLY, BLUE, BEAD = 29, END = 31 }


static func line(key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "dark/" + key, ""))


static func available(farm: Node) -> bool:
	if farm.umbra_stage == "dark":
		return QuestEngine.is_done(farm, UmbraQuests.DARK)
	return farm.umbra_stage == "sided" and farm._quest_open(UmbraQuests.DARK) and QuestEngine.is_done(farm, UmbraQuests.WIDEST)


static func valid(state: Dictionary) -> bool:
	if not UmbraCase._int_in(state.lux_step, UNREAD, READ) or not UmbraCase._int_in(state.lamp, 0, 2):
		return false
	if not state.audience is Dictionary or state.audience.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	if not state.watched is bool or not state.lin_due is bool or (state.lin_due and state.stage != "dark"):
		return false
	if state.watched and (state.lamp == 0 or (state.stage == "sided" and state.lux_step == READ)):
		return false
	if state.stage not in ["sided", "dark"]:
		return state.lux_step == UNREAD and state.lamp == 0 and state.audience.is_empty() and not state.watched
	for who: Variant in state.audience:
		if not who is String or who == "" or who.length() > UmbraCase.MAX_ID:
			return false
		if not UmbraCase._int_in(state.audience[who], 1, OFFER if state.lamp == 0 else (END if state.watched else END - 1)):
			return false
	return true


static func ready(at: int, light: Dictionary) -> bool:
	if not light.active or at >= END:
		return false
	if at >= BEAD:
		return light.phase >= 1.0
	if at >= VIEWERS_OFF:
		# "Viewers off. It's safe now" is only true in full darkness.
		return light.dark or (at >= REPLY and light.phase >= 1.0)
	# Once the light is back these wait for another trip.
	return light.phase < 1.0 and (at < BITE or light.before_s <= 10.0)


## A reader who was only part way when somebody else finished gets the whole scene next trip.
static func new_trip(farm: Node, who: String) -> void:
	if farm.umbra_stage == "dark" and farm.umbra_state.audience.get(who, END) < END:
		farm.umbra_state.audience.erase(who)
		farm.umbra_changed.emit()


static func act(farm: Node, who: String, at: int, value: float) -> Dictionary:
	var why := UmbraWidest._guard(farm, who)
	if why != "":
		return UmbraQuests._reply(false, why)
	var walkers: Node = farm._walkers()
	var light := UmbraRing.sample(farm.shuttle_trips.get(who), GameClock.elapsed_days)
	if walkers.is_riding(who) or not walkers._is_in_moon_room(who, UmbraLedge.ROOM) \
			or not walkers.moon_poses(UmbraLedge.ROOM).has(who) or not light.active:
		return UmbraQuests._reply(false, line("away"))
	if not available(farm) or not is_finite(value):
		return UmbraQuests._reply(false, UmbraQuests.words("closed"))
	var state: Dictionary = farm.umbra_state.duplicate(true)
	if at < 0:
		if not light.dark or state.stage == "dark":
			return UmbraQuests._reply(false, line("light"))
		if at == LUX:
			var slip := UmbraCase.judge_dark_lux(value)
			if state.lux_step < OPEN:
				slip = "cap_forgotten"
			if slip != "":
				return UmbraQuests._reply(false, UmbraCase.hint(slip))
		if at != CAP_ON + state.lux_step or (at != LUX and value != 0.0):
			return UmbraQuests._reply(false, UmbraQuests.words("closed"))
		state.lux_step += 1
	else:
		# The line number also makes a late or repeated press harmless.
		if at != state.audience.get(who, 0) or not ready(at, light):
			return UmbraQuests._reply(false, UmbraQuests.words("closed"))
		if at == OFFER and state.lamp == 0:
			if not UmbraCase._int_in(value, 1, 2):
				return UmbraQuests._reply(false, UmbraQuests.words("unknown"))
			state.lamp = int(value)
		elif value != 0.0:
			return UmbraQuests._reply(false, UmbraQuests.words("told"))
		state.audience[who] = at + 1
		if at + 1 == END:
			state.watched = true
	if state.stage == "sided" and state.lux_step == READ and state.lamp != 0 and state.watched:
		state.stage = "dark"
		state.lin_due = true
	var result := UmbraQuests._write(farm, state, "")
	evening(farm)
	return result


static func evening(farm: Node, bedtime: bool = false) -> void:
	if not farm.umbra_state.lin_due or (not bedtime and fmod(GameClock.elapsed_days, 1.0) < 0.5):
		return
	farm.umbra_state.lin_due = false
	farm.umbra_changed.emit()
	farm.post_phone("DR. LIN: " + line("evening"))
