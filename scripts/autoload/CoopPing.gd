extends Node
## Co-op signals with no voice call: Here (a spot on the farm's ground), Help, Wait and
## a wave. A player asks, the host judges it and tells everyone, and each screen shows it
## for a few seconds and forgets it. One for each player: a new one takes its place.
## Only the friendship from a returned wave goes into the farm book. Autoloaded as `CoopPing`.
## PingMarkers draws them.
##
## An entry, what a guest says, is [kind, x, z]: the spot for Here, else 0.0 and 0.0.
## What the host tells is [kind, place, depth, x, z]: the place is the host's word
## (GameState.player_places). A returned wave adds the speaker, yaw and mood.
## Only the host may send these three fields.

const HERE: String = "here"
const HELP: String = "help"
const WAIT: String = "wait"
const WAVE: String = "wave"
const KINDS: Array[String] = [HERE, HELP, WAIT, WAVE]
## The named action of each. Middle mouse is Here's; all four are rows in the actions menu.
const ACTIONS: Dictionary[StringName, String] = {
	&"ping_here": HERE, &"ping_help": HELP, &"ping_wait": WAIT, &"ping_wave": WAVE }
## [PLACEHOLDER] What the label says, with the player's name (CoopUI.player_name).
const WORDS: Dictionary[String, String] = {
	HERE: "%s: look here", HELP: "%s: help!", WAIT: "%s: wait", WAVE: "%s waves" }
## How long one shows, and the last part of that, which it fades in [PLACEHOLDER].
const SHOW_MS: int = 6000
const FADE_MS: int = 1000
## A player signals this often at most [PLACEHOLDER]. The host allows a little less
## between two, as the second may come faster than the first did.
const GAP_MS: int = 1000
const HOST_GAP_MS: int = 700

## Player -> { kind, place, depth, x, z, made (ms, this screen's clock) }.
var marks: Dictionary = {}
## Only tests set others.
var session: Node
var farm: Node
var walkers: Node

const REPLY_MS := 2500
const REST_MS := 20000
const HELLO := {
	"bram": {"steady": "Hey, Doc!", "cheerful": "Kettle's on, Doc!", "grumpy": "Greasy glove, Doc."},
	"lin": {"steady": "Wave noted.", "pleased": "A fine specimen!", "frazzled": "One free hand!"},
	"kestrel": {"steady": "Clear sky.", "upbeat": "Two waves for one.", "wary": "Keep low."},
}
var replies: Dictionary[String, Dictionary] = {}

var _calling: String = ""
var _asked_at: int = -GAP_MS
## Host: player -> when their last signal was taken.
var _taken_at: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	start(CoopSession, GameState, CoopWalkers)


func start(with_session: Node, with_farm: Node, with_walkers: Node) -> void:
	session = with_session
	farm = with_farm
	walkers = with_walkers
	session.pinged.connect(_on_pinged)
	session.ping_told.connect(_on_told)
	session.player_left.connect(drop)
	session.joined.connect(forget.unbind(1))
	farm.farm_loaded.connect(forget)


func _process(_delta: float) -> void:
	tick(Time.get_ticks_msec())
	if session.is_guest():
		var screen: Node = (Engine.get_main_loop() as SceneTree).get_first_node_in_group(ConversationUI.GROUP)
		var id: String = screen.npc_id if screen != null and NpcRounds.has(screen.npc_id) else ""
		if id != _calling and session.tell_call(id):
			_calling = id


## True while someone else is in to see a signal.
func together() -> bool:
	return session.players.size() > 1


## What the sender must get right, or be dropped: the types, nothing more.
static func is_shape(entry: Variant) -> bool:
	if not entry is Array or entry.size() != 3:
		return false
	return typeof(entry[0]) == TYPE_STRING and typeof(entry[1]) == TYPE_FLOAT and typeof(entry[2]) == TYPE_FLOAT


## An entry the host may take: a known kind, and a spot on the land for Here and none
## for the others.
static func is_sane(entry: Variant) -> bool:
	return is_shape(entry) and entry[0] in KINDS and _is_spot(entry[0], entry[1], entry[2])


## What the host may tell: a sane entry with a real place in it, the farm for Here.
static func is_told(told: Variant) -> bool:
	if not told is Array or told.size() not in [5, 8] or typeof(told[1]) != TYPE_STRING or typeof(told[2]) != TYPE_INT:
		return false
	if not is_sane([told[0], told[3], told[4]]) or ZonePresence.place_problem(told[1], told[2]) != "":
		return false
	if told.size() == 8:
		return told[0] == WAVE and told[1] in [ZonePresence.FARM, ZonePresence.DOME] and told[5] is String and HELLO.has(told[5]) \
			and told[6] is float and is_finite(told[6]) and told[7] is String and HELLO[told[5]].has(told[7])
	return told[0] != HERE or told[1] == ZonePresence.FARM


static func _is_spot(kind: String, x: float, z: float) -> bool:
	if kind != HERE:
		return x == 0.0 and z == 0.0
	return is_finite(x) and is_finite(z) and absf(x) <= Terrain.HALF_M and absf(z) <= Terrain.HALF_M


static func text(kind: String, player_name: String) -> String:
	return WORDS[kind] % player_name


## 1 while it shows, down to 0 as it fades.
static func strength(mark: Dictionary, now: int) -> float:
	return clampf(float(int(mark["made"]) + SHOW_MS - now) / FADE_MS, 0.0, 1.0)


## This screen's player signals. False for other signals alone, too soon after the
## last, or not a signal. A solo wave stays here. It shows here once the host has taken it, as for everyone.
func ping(kind: String, at: Vector2 = Vector2.ZERO, now: int = Time.get_ticks_msec()) -> bool:
	var entry: Array = [kind, at.x, at.y]
	if (not together() and kind != WAVE) or now - _asked_at < GAP_MS or not is_sane(entry):
		return false
	_asked_at = now
	if _is_guest():
		session.ping(entry)
		return true
	return _take(farm.local_player_id, entry, now) == ""


## Host: a guest signals. Whose it is, is the link's and never in the message. One that
## can't be is dropped, and the guest stays.
func _on_pinged(player_id: String, entry: Array, now: int = Time.get_ticks_msec()) -> void:
	if _is_guest():
		return
	var problem: String = "nobody else may signal for the host" if player_id == farm.local_player_id else _take(player_id, entry, now)
	if problem != "":
		session.note_refusal(player_id, "refused a signal: %s" % problem, now)


## Host: judges a signal, shows it and tells everyone. "" or why not.
func _take(player_id: String, entry: Array, now: int) -> String:
	if player_id not in session.players and player_id != farm.local_player_id:
		return "not a player here"
	if not is_sane(entry):
		return "not a signal"
	if now - int(_taken_at.get(player_id, now - HOST_GAP_MS)) < HOST_GAP_MS:
		return "too soon"
	if walkers.is_in_area(player_id):
		return "in an on-foot area"
	var place: String = farm.place_of(player_id)
	if entry[0] == HERE and place != ZonePresence.FARM:
		return "not on the farm"
	_taken_at[player_id] = now
	var told: Array = [entry[0], place, farm.depth_of(player_id), entry[1], entry[2]]
	if entry[0] == WAVE and place in [ZonePresence.FARM, ZonePresence.DOME]:
		_answer(player_id, told, now)
	_keep(player_id, told, now)
	if together():
		session.tell_ping(player_id, told)
	return ""


## Use the host's last pose. A passenger faces along with the driver.
func _answer(who: String, told: Array, now: int) -> void:
	if who in CoopBeds.in_bed or who in farm._in_transit or who in farm.robots or who == farm.MANAGER_ID:
		return
	# Before the first step arrives use the same listener as a conversation.
	var dome: bool = told[1] == ZonePresence.DOME
	var at: Variant = Vector3(GameState.DOME_LISTENER.x, 0, GameState.DOME_LISTENER.y) if dome else farm.standing_at(who)
	if not at is Vector3:
		return
	var yaw: float = 0.0
	if dome and walkers.in_dome.has(who):
		var pose: Array = walkers.in_dome[who].pose
		at = walkers.spot(pose)
		yaw = pose[3]
	elif not dome and walkers.is_out_on_farm(who):
		yaw = walkers.out[who][3]
	elif not dome:
		var rid: String = walkers.riding_rover(who) if walkers.is_riding(who) else farm.rover_for(who)
		var ride: Variant = walkers.vehicle(rid).at if rid.begins_with("cart_") else farm._rover_transform_now(rid)
		if not ride is Transform3D:
			return
		yaw = ride.basis.get_euler().y
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var closest: float = 8.0
	var speaker: String = ""
	var busy: Dictionary = farm._talk_targets()
	var tree := Engine.get_main_loop() as SceneTree
	var lake: Node = tree.get_first_node_in_group(PuckerLake.GROUP)
	if lake != null and lake.opening() != null:
		return
	for screen: Node in tree.get_nodes_in_group(ConversationUI.GROUP):
		busy[screen.npc_id] = true
	for id: String in NpcRounds.ids():
		var pose: Dictionary = farm.npc_pose(id)
		if pose.get("zone") != told[1] or id in busy or session.on_call(id):
			continue
		# Someone with their hand still up lets the next nearest person answer.
		if replies.has(id) and now - int(replies[id].made) < REST_MS:
			continue
		if id != "kestrel" and (GameClock.get_hour() >= 21 or GameClock.get_hour() < 6):
			continue
		var way: Vector2 = pose.at - Vector2(at.x, at.z)
		if way.dot(forward) > 0 and way.length() <= closest:
			speaker = id
			closest = way.length()
			yaw = atan2(-way.x, -way.y)
	if speaker == "":
		return
	# The answer is shared. Only a wave that gets one counts.
	told.append_array([speaker, yaw, farm.npc_mood(speaker).mood])
	var day := GameClock.get_day_index()
	var own := NpcMoods.bond(farm, speaker, who, true)
	if own.get("waved", -1) != day:
		own.waved = day
		NpcMoods.add_friendship(own, 1, day)
		farm.npc_moods_changed.emit()


## Guest: the host says who signalled. The time it shows is counted from now, here.
func _on_told(player_id: String, told: Array, now: int = Time.get_ticks_msec()) -> void:
	if _is_guest() and player_id in session.players:
		_keep(player_id, told, now)


func _keep(player_id: String, told: Array, now: int) -> void:
	marks[player_id] = { "kind": told[0], "place": told[1], "depth": told[2], "x": told[3], "z": told[4], "made": now }
	if told.size() == 8:
		marks[player_id]["answer"] = told[5]
		replies[told[5]] = {"made": now, "zone": told[1], "yaw": told[6], "line": HELLO[told[5]][told[7]]}


func answering(id: String) -> bool:
	return replies.has(id) and Time.get_ticks_msec() - replies[id].made < REPLY_MS


## Drops what has shown long enough, and everyone's once the session is over.
func tick(now: int) -> void:
	for player_id: String in marks.keys():
		if now - int(marks[player_id]["made"]) >= SHOW_MS or (player_id != farm.local_player_id and player_id not in session.players):
			marks.erase(player_id)


## A player left.
func drop(player_id: String) -> void:
	marks.erase(player_id)
	_taken_at.erase(player_id)


func forget() -> void:
	if _calling != "":
		session.tell_call("")
		_calling = ""
	replies.clear()
	marks.clear()
	_taken_at.clear()
	_asked_at = -GAP_MS


func _is_guest() -> bool:
	return session._farm_commands().guest
