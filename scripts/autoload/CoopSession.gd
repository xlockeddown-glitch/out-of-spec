extends Node
## Co-op over the internet: one player hosts, friends join by IP address.
## Autoloaded as `CoopSession`. Nothing is opened until host() or join().
##
## It sends its own messages, [kind, ...] as plain data, straight through the
## peer. There are no RPCs, so nothing in the game can be called from outside
## except FarmCommands' actions. Nobody at the other end is trusted.

## The host's answer to a press nobody waits for any more (its timeout passed): the action, its arguments and the answer.
signal late_answer(action: StringName, arguments: Array, answer: Variant)
## Host and guests: someone else is in, or out.
signal player_joined(player_id: String)
signal player_left(player_id: String)
## Host: a guest's command is done and its answer goes next.
signal command_done(player_id: String)
## Guest: the host let us in as `player_id`.
signal joined(player_id: String)
## Guest: we never got in.
signal refused(reason: String)
## Guest: we were in and the connection ended. The copy of the farm stays locked
## until leave().
signal lost
## Guest: what the host gave send_state(). Plain data, but unchecked otherwise.
signal state_received(data: Dictionary)
## Host: a part of the farm did not fit this guest's copy. See CoopSync.
signal farm_wanted(player_id: String)
## Host: a guest drives a rover. Guest: the host says who does, or "". See CoopRovers.
signal rover_driven(player_id: String, rover_id: String, pose: Array)
signal rover_told(rover_id: String, driver_id: String, pose: Array)
## Host: a guest walks. Guest: the host says who is out of the rover, and where
## (player -> pose). See CoopWalkers.
signal walked(player_id: String, pose: Array)
signal walkers_told(poses: Dictionary)
signal sip_ready(player_id: String)
signal sip_told(player_id: String)
signal pet_told(who: String, species: String, phase: String, mode: int, rich: bool, elapsed_ms: int)
signal pick_told(who: String, room: String, deposit: String, phase: String, mode: int)
signal line_told(who: String, phase: String, water: Vector3)
signal session_closed
## Guest: passengers and borrowers of farm rovers (each player -> rover_id).
## See CoopWalkers.
signal crew_told(riders: Dictionary, loans: Dictionary)
## Host: a guest's mini-game meter or grade. Guest: the host says who is playing
## what (player -> entry). See CoopWatch.
signal watched(player_id: String, entry: Array)
signal watchers_told(entries: Dictionary)
## Guest: the host says the 02:00 recall is warning this player or carrying them out
## ("warn" or "rescue", see TunnelRecall). Said to the one player it is about.
signal recalled(step: String)
## Host: a guest signals (a spot, help, wait, a wave). Guest: the host says who
## signalled, and where. See CoopPing.
signal pinged(player_id: String, entry: Array)
signal ping_told(player_id: String, told: Array)

## Raise it whenever two versions could disagree about the farm or the messages.
const PROTOCOL: int = 269
const DEFAULT_PORT: int = 24711
const MAX_PLAYERS: int = 4

enum { HELLO, COMMAND, WELCOME, REFUSED, JOINED, LEFT, ANSWER, STATE, DRIVE, ROVER, WALK, WALKERS, RECALL, WATCH, WATCHERS, CREW, PING, PING_TOLD, FARM_WANTED, BURROW_SIT, SIP_READY, SIP_TOLD, LINE_TOLD, PICK_TOLD, PET_TOLD, NPC_CALL }

const REASONS: Dictionary = {
	"full": "The farm is full.",
	"here": "You are already in this farm. If your connection was lost, try again in a few seconds.",
	"version": "The host has another version of the game.",
}
const NO_HOST: String = "The host did not answer."
const NO_STEAM: String = "Steam unavailable."

## Connections beyond the players, so a full farm can still say so.
const SPARE_CONNECTIONS: int = 4
const MAX_GUEST_BYTES: int = 2048
## A hello is bigger: it brings the guest's record (CoopProfile.record()), which
## is never more than CoopProfile.MAX_RECORD_BYTES, so it always fits [PLACEHOLDER].
const MAX_HELLO_BYTES: int = 98304
const MAX_HOST_BYTES: int = 4 * 1024 * 1024
const MAX_ARGUMENTS: int = 8
const MAX_TEXT: int = 64
## Cut-stone stamps include both gem names, their measurements and where they were found.
const MAX_GEM_TEXT: int = 128
## Where each command carries a stone's stamp. Only that argument may be MAX_GEM_TEXT long.
const GEM_STAMP_AT: Dictionary[String, int] = {
	"sell_gem": 2, "fill_gem_order": 2, "name_gem": 1, "weigh_gem": 1, "clean_gem": 1, "cut_gem": 1,
	"gem_case_put": 0, "gem_case_take": 1, "set_gem": 1,
}
const MAX_DEPTH: int = 32
## What a list may say it holds. TYPE_NIL is a list that doesn't say.
const LIST_TYPES: Array[int] = [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR3I,
	TYPE_DICTIONARY, TYPE_ARRAY, TYPE_PACKED_BYTE_ARRAY]
## A guest's messages: this many at once, then this many each second.
const BURST: int = 20
const RATE: float = 10.0
## And its rover poses, which come on their own, maybe late, bunched or not at all.
const DRIVE_BURST: int = 100
const DRIVE_RATE: float = 40.0
## Host: a guest's link has gone quiet when nothing has come from its game for this
## long [PLACEHOLDER]. Its own game coming back may then take its place at once,
## where ENet may take up to 30 s to give the old link up. A link's pulse can stand
## still for PULSE_MS on a good link, so this must be well over that.
const QUIET_MS: int = 8000
## Guest: the host has gone quiet, and the connection counts as lost [PLACEHOLDER].
## The host sends the clock three times a second, but a guest who only listens can
## take ENet over 30 s to give up. Longer than QUIET_MS, so that the host is ready to
## let this guest back in at the first try.
const HOST_QUIET_MS: int = 10000
## Guest: after a gap ENet waits about as long again before it sends what was lost once more, and hands
## over nothing newer first. So a press made in a gap, or just after one, was answered 1.4 to 20 s after
## the line was back, where leaving and coming in again takes 3 to 5. A gap this long counts, and a press
## is stuck once the line went quiet STUCK_MS ago and the press has had STUCK_WAIT_MS with the line back
## [PLACEHOLDER, all three]. See is_press_stuck().
const GAP_MS: int = 3000
const STUCK_MS: int = 8000
const STUCK_WAIT_MS: int = 1000
## ENet notes an answer in PEER_PACKET_THROTTLE_EPOCH no more often than this (5 s, if it isn't told),
## and asks an idle link for one every 0.5 s.
const ENET_THROTTLE_MS: int = 500
const PULSE_MS: int = 1500
## Host: a link that has been quiet for this long gets no farm and no clock until it is heard again
## [PLACEHOLDER]. ENet goes on sending each piece, less and less often, and hands over nothing until the
## oldest is there. Twenty-five clocks sent into a gap of 8 s held the friend up for 10 s more.
const HOLD_BACK_MS: int = 1500
## How long after the invitation to the first talk a step without the mark may still be older than it. [PLACEHOLDER]
const BURROW_SIT_GRACE_MS: int = 2000
## ENet takes answers that come later than the last ones for a full line, and holds back: it throws
## poses away before they are sent and lets one packet of the rest out at a time. On Wi-Fi that is only
## uneven, or after a farm that took a moment to load, it did so for many seconds, and a walker
## was put back in the rover. So it never holds back (OPEN_UP a step up, NEVER_DOWN down).
## What may be sent has limits of its own: the rates here, FARM_MS and BYTES_PER_SECOND in CoopSync.
const OPEN_UP: int = 32
const NEVER_DOWN: int = 0
## ENet gives a link up when a lost piece, sent again five times, has been away this long. Each time it
## waits twice as long as before, so after a gap of 9 s the next try may be 10 s off. At its own 5 s it
## hung up on a friend whose line had been back for seconds, and the friend played on alone until their
## own game noticed. Now that last try is waited for [PLACEHOLDER]. A line that stays dead is given up
## after about 20 s, where it was 10 to 15; a friend who comes back sooner has their place at QUIET_MS.
const ENET_TRIES: int = 32
const GIVE_UP_MS: int = 20000
const GIVE_UP_AT_LAST_MS: int = 30000
## ENet sends what was lost again after the trip it reckons with and four times its spread. A game that
## stood still for a moment (a farm loading) takes that for the trip, and for 10 to 15 s after a lost
## press went again only after 5 to 9 s. Over RESEND_MS [PLACEHOLDER] it is asked for the trip anew, with
## a ping of its own every LOOK_MS, and knows better within a few seconds.
const RESEND_MS: int = 1000
const LOOK_MS: int = 100
## And a quiet link this often, so that it is heard as soon as it is back.
const QUIET_LOOK_MS: int = 500
## One poll adds no more silence than this: a game that stood still itself (a farm
## loading) has not been listening, and must not blame the other end.
const QUIET_STEP_MS: int = 100
## A guest's refused position or command is logged this often [PLACEHOLDER].
const NOTE_MS: int = 5000

var players: Array[String] = []
var protocol: int = PROTOCOL
## A page may still be open at the invitation, so who is in the first talk goes along with the
## normal walking updates, as one yes or no. Never a replay, a step or an answer.
var burrow_reading: bool = false
## Host: the players in it.
var burrow_readers: Array[String] = []
## Guest: somebody is, by the host's last word.
var burrow_talk_on: bool = false
## Host: who sat down first, and until when a walking update without the mark is taken as older
## than the invitation. A friend with a page open must not lose the talk to it.
var _burrow_sitter: String = ""
var _burrow_sat_until: int = 0
## Host: peer's player -> when a refusal of it was last logged.
var _noted_at: Dictionary = {}
## A connection gets this long to be let in, and a command to be answered.
var join_timeout_ms: int = 10000
var answer_timeout_ms: int = 10000
## See QUIET_MS and HOST_QUIET_MS.
var quiet_ms: int = QUIET_MS
var host_quiet_ms: int = HOST_QUIET_MS
## Only tests set others.
var commands: Node
var profile: Node

var _peer: MultiplayerPeer
## Host: the port, set when the peer is made.
var _port: int = 0
var _hosting: bool = false
## Guest: let in, and not cut off since.
var _accepted: bool = false
var _hello_sent: bool = false
var _join_by: int = 0
## Guest: who this player was before joining, until leave().
var _own_id: String = ""
## Host: peer -> { player ("" until let in), join_by, tokens, drive_tokens, at, gone (hung up),
## key (a hash, once let in), pulse, quiet (ms with nothing heard), last_number, last_answer }.
var _links: Dictionary = {}
## Guest: the link to the host: { quiet, pulse }, as in _links, and after a gap { went_at, back_at }: when
## the line went quiet and when it was heard again. `word`: something that comes in order has come since.
var _host_link: Dictionary = {}
## When the links were last listened to.
var _listened_at: int = 0
## Host: [peer, came or went], in order, noted while polling.
var _events: Array = []
## Guest: request number -> Ask.
var _asks: Dictionary = {}
var _last_number: int = 0
## Guest: the newest press the host hasn't answered yet, also once nobody waits for it: its number (0:
## none) and [action, arguments]. See _ask().
var _pressed: int = 0
var _pressed_what: Array = []
var _pressed_at: int = 0
## Guest: every press that is not repeatable and has no answer yet, by number (the newest few). A press that
## timed out stays here, so its real answer can still be told, even after something else was pressed.
var _unanswered: Dictionary[int, Array] = {}
const UNANSWERED_KEPT: int = 8


class Ask extends RefCounted:
	signal answered(answer: Variant)
	var sent_at: int = 0
	var answer_by: int = 0


func _ready() -> void:
	# A paused game must still answer.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func _process(_delta: float) -> void:
	poll()


func _exit_tree() -> void:
	leave()


## Opens the farm to guests. Returns "" or why not.
func host(listen_port: int = DEFAULT_PORT, bind_ip: String = "*", transport: String = "enet") -> String:
	var problem: String = _start_problem(transport)
	if problem != "":
		return problem
	var made: Variant = _make_host_peer(listen_port, bind_ip)
	if made is String:
		return made
	var peer: MultiplayerPeer = made
	peer.peer_connected.connect(func(id: int) -> void: _events.append([id, true]))
	peer.peer_disconnected.connect(_peer_gone)
	_open(peer)
	_hosting = true
	players = [_local_id()]
	_forget_places()
	return ""


## Asks to join the host at `address`. Returns "" or why not; then joined or
## refused follows. From the title menu: a guest has no farm of its own open,
## so nothing autosaves the host's farm over it.
func join(address: String, host_port: int = DEFAULT_PORT, transport: String = "enet") -> String:
	var problem: String = _start_problem(transport)
	if problem != "":
		return problem
	if SaveGame.farm_open:
		return "Close your own farm first."
	var made: Variant = _make_guest_peer(address, host_port)
	if made is String:
		return made
	_open(made)
	_hello_sent = false
	_join_by = Time.get_ticks_msec() + join_timeout_ms
	return ""


## Ends hosting, joining or being a guest. A guest's copy of the farm is then
## unlocked, so whoever calls this must leave that farm too.
func leave() -> void:
	_close()
	if _own_id != "":
		_farm_commands().guest = false
		_farm_commands()._farm().local_player_id = _own_id
		_own_id = ""
		_forget_places()


## Guest: ends the connection, as if the host had. `lost` follows.
func hang_up() -> void:
	if _accepted:
		_end(NO_HOST)


func is_hosting() -> bool:
	return _hosting


## Host: a connection is still joining (it has no player yet). A silent or
## refused one is dropped after join_timeout_ms, so this never holds for long.
func someone_joining() -> bool:
	for id: int in _links:
		if id > 1 and _links[id]["player"] == "" and not _links[id].get("gone", false):
			return true
	return false


## Let in by a host, and still connected.
func is_guest() -> bool:
	return _accepted


## The port hosted on, or 0.
func port() -> int:
	return _port


## Host: sends `data`, for CoopSync, to one guest or ("") to all.
## It arrives in order with answers. False if it can't be sent, or the link is quiet (HOLD_BACK_MS).
func send_state(data: Dictionary, player_id: String = "") -> bool:
	if not _hosting or not is_plain([STATE, data]):
		return false
	var message: PackedByteArray = var_to_bytes([STATE, data])
	if message.size() > MAX_HOST_BYTES:
		return false
	var sent: bool = false
	for id: int in _links:
		var to: String = _links[id]["player"]
		if to != "" and not _links[id].get("gone", false) and player_id in ["", to] and _links[id]["quiet"] < HOLD_BACK_MS:
			sent = _put(id, message) or sent
	return sent


## Guest: asks for the whole farm, for CoopSync.
func want_farm() -> void:
	if _accepted:
		_send(1, [FARM_WANTED])


## Guest: tells the host where the rover it drives is. It may not arrive, and
## comes in order only with others like it.
func drive(rover_id: String, pose: Array) -> void:
	if _accepted:
		_put(1, var_to_bytes([DRIVE, rover_id, pose]), false)


## Host: tells every guest who drives a rover and where it is, as drive() does.
func tell_rover(rover_id: String, driver_id: String, pose: Array) -> void:
	var message: PackedByteArray = var_to_bytes([ROVER, rover_id, driver_id, pose])
	for id: int in _links:
		if _links[id]["player"] != "" and not _links[id].get("gone", false):
			_put(id, message, false)


## The host takes attendance at the press. A snapshot, including a late join, cannot invite.
func invite_burrow(inside: Array, sitter: String) -> void:
	burrow_readers.assign([sitter])
	_burrow_sitter = sitter
	_burrow_sat_until = Time.get_ticks_msec() + BURROW_SIT_GRACE_MS
	for id: int in _links:
		if _links[id]["player"] != "" and not _links[id].get("gone", false):
			_send(id, [BURROW_SIT, _links[id]["player"] in inside, _links[id]["player"] == sitter])
	_burrow_notice(_local_id() in inside)


## Is anybody but this player still in the first talk?
func burrow_talk_goes_on() -> bool:
	if _accepted:
		return burrow_talk_on
	return burrow_readers.any(func(who: String) -> bool: return who != _local_id() and who in players)


func _burrow_notice(inside: bool) -> void:
	var farm: Node = _farm_commands()._farm()
	if inside:
		farm.burrow_invited.emit()
	else:
		farm.phone_message.emit(BurrowCase.line("visit/phone"))


## Guest: tells the host where this player walks, as drive() does.
func walk(pose: Array) -> void:
	if _accepted:
		_put(1, var_to_bytes([WALK, pose, true] if burrow_reading else [WALK, pose]), false)


## The buyer can only say that their own screen closed. Both messages travel once, reliably.
func ready_to_sip() -> void:
	if _accepted:
		_send(1, [SIP_READY])


func tell_sip(player_id: String) -> void:
	if _hosting:
		_tell_guests([SIP_TOLD, player_id])


func tell_pet(who: String, species: String, phase: String, mode: int, rich: bool, only: String = "", elapsed_ms: int = 0) -> void:
	if _hosting:
		var message := [PET_TOLD, who, species, phase, mode, rich]
		if elapsed_ms > 0:
			message.append(elapsed_ms)
		_tell_guests(message, only)


func tell_pick(who: String, room: String, deposit: String, phase: String, mode: int, only: String = "") -> void:
	if _hosting:
		_tell_guests([PICK_TOLD, who, room, deposit, phase, mode], only)
	elif _accepted and room == "shovel" and who == _local_id():
		_send(1, [PICK_TOLD, who, room, deposit, phase, mode])


func _valid_shovel(message: Array) -> bool:
	return message[2] == "shovel" and FarmShovel.valid_cell(message[3]) and message[4] in ["", "hold", "dig", "fill"] and message[5] == 0


## Only the host sends fishing poses. No species or score goes with them.
func tell_line(who: String, phase: String, water: Vector3, only: String = "") -> void:
	if _hosting:
		_tell_guests([LINE_TOLD, who, phase, water.x, water.y, water.z], only)


## Host: tells every guest who is out of the rover, and where.
func tell_walkers(poses: Dictionary) -> void:
	var reading: Array[String] = []
	for who: Variant in poses:
		var pose: Array = poses[who]
		if who is String and pose.size() == 6 and pose[5] == BurrowEnd.ID and (burrow_reading if who == _local_id() else who in burrow_readers):
			reading.append(who)
	burrow_readers = reading
	var quiet: PackedByteArray = var_to_bytes([WALKERS, poses])
	var marked: PackedByteArray = quiet if reading.is_empty() else var_to_bytes([WALKERS, poses, true])
	for id: int in _links:
		if _links[id]["player"] != "" and not _links[id].get("gone", false):
			# Nobody is told of their own reading: they would wait for themselves.
			var others: bool = reading.any(func(who: String) -> bool: return who != _links[id]["player"])
			_put(id, marked if others else quiet, false)


## Host: tell every guest who rides and who drives a borrowed tractor.
func tell_crew(riders: Dictionary, loans: Dictionary, reliable: bool = true) -> void:
	var message: PackedByteArray = var_to_bytes([CREW, riders, loans])
	for id: int in _links:
		if _links[id]["player"] != "" and not _links[id].get("gone", false):
			_put(id, message, reliable)


## Guest: tells the host what this player plays and how it goes (a CoopWatch entry).
## A meter goes unreliable, as walk() does; a grade or a clear goes reliable.
func watch(entry: Array, reliable: bool = false) -> void:
	if _accepted:
		_put(1, var_to_bytes([WATCH, entry]), reliable)


## Host: tells every guest who is playing what (player -> entry).
func tell_watchers(entries: Dictionary, reliable: bool = false) -> void:
	var message: PackedByteArray = var_to_bytes([WATCHERS, entries])
	for id: int in _links:
		if _links[id]["player"] != "" and not _links[id].get("gone", false):
			_put(id, message, reliable)


## A phone call keeps a character busy for waves without stopping their walk.
## The reliable open and close belong to this connection and go away with it.
func tell_call(id: String) -> bool:
	return _accepted and _send(1, [NPC_CALL, id])


func on_call(id: String) -> bool:
	for link: Dictionary in _links.values():
		if link.get("call", "") == id and not link.get("gone", false):
			return true
	return false


## Guest: tells the host this player's signal (a CoopPing entry). Once each, reliably.
func ping(entry: Array) -> void:
	if _accepted:
		_send(1, [PING, entry])


## Host: tells every guest who signalled, the one who did too.
func tell_ping(player_id: String, told: Array) -> void:
	_tell_guests([PING_TOLD, player_id, told])


## Host: tells one guest the recall is warning them or carrying them out (`step` is
## one of TunnelRecall.STEPS). The words are the guest's own (data/economy.json), so
## only the step goes. False if it can't be sent.
func tell_recall(player_id: String, step: String) -> bool:
	if not _hosting or not step in TunnelRecall.STEPS:
		return false
	var message: PackedByteArray = var_to_bytes([RECALL, step])
	var sent: bool = false
	for id: int in _links:
		if _links[id]["player"] == player_id and player_id != "" and not _links[id].get("gone", false):
			sent = _put(id, message) or sent
	return sent


## Only these kinds of data: nothing that is, holds or calls an object.
static func is_plain(value: Variant, depth: int = 0) -> bool:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3I, TYPE_PACKED_BYTE_ARRAY:
			return true
		TYPE_STRING, TYPE_STRING_NAME:
			# Godot drops a byte order mark when it reads text.
			return not str(value).begins_with(String.chr(0xFEFF))
		TYPE_ARRAY:
			if depth >= MAX_DEPTH or not value.get_typed_builtin() in LIST_TYPES:
				return false
			for item: Variant in value:
				if not is_plain(item, depth + 1):
					return false
		TYPE_DICTIONARY:
			if depth >= MAX_DEPTH or not value.get_typed_key_builtin() in LIST_TYPES or not value.get_typed_value_builtin() in LIST_TYPES:
				return false
			for key: Variant in value:
				if not is_plain(key, depth + 1) or not is_plain(value[key], depth + 1):
					return false
		_:
			return false
	return true


## Reads and acts on what has come in. Each frame while open.
func poll() -> void:
	if _peer == null:
		return
	_peer.poll()
	if _hosting:
		_poll_host()
	else:
		_poll_guest()


func _peer_gone(id: int) -> void:
	_events.append([id, false])
	if _links.has(id):
		_links[id]["gone"] = true


func _poll_host() -> void:
	var now: int = Time.get_ticks_msec()
	while not _events.is_empty():
		var event: Array = _events.pop_front()
		var id: int = event[0]
		_drop(id, true)
		if _peer == null:
			return
		if event[1]:
			# The other end picks its peer id. One Godot wouldn't pick is never let in.
			_links[id] = { "player": "", "join_by": now + (join_timeout_ms if id > 1 else -1), "tokens": float(BURST), "drive_tokens": float(DRIVE_BURST), "at": now, "quiet": 0 }
			_keep_open(id)
	for id: int in _links.keys():
		if _links.has(id) and _links[id]["player"] == "" and now > _links[id]["join_by"]:
			_drop(id)
	_listen(now)
	while _peer != null and _peer.get_available_packet_count() > 0:
		var from: int = _peer.get_packet_peer()
		var reliable: bool = _peer.get_packet_mode() == MultiplayerPeer.TRANSFER_MODE_RELIABLE
		var packet: PackedByteArray = _peer.get_packet()
		if _links.has(from) and not _host_read(from, packet, now, reliable):
			_drop(from)


## ENet doesn't hold back on this link and is not too quick to give it up. Both ends say so.
func _keep_open(id: int) -> void:
	var enet := _peer as ENetMultiplayerPeer
	var end: ENetPacketPeer = enet.get_peer(id) if enet != null else null
	if end != null:
		end.throttle_configure(ENET_THROTTLE_MS, OPEN_UP, NEVER_DOWN)
		end.set_timeout(ENET_TRIES, GIVE_UP_MS, GIVE_UP_AT_LAST_MS)


## Host: nothing has come from this guest's game for a while, not even what ENet answers by itself.
func is_quiet(player_id: String, for_ms: int) -> bool:
	for id: int in _links:
		if _links[id]["player"] == player_id and player_id != "":
			return _links[id]["quiet"] >= for_ms
	return false


## Guest: how many ms nothing has come from the host's game. 0 with the first word, and for anyone else.
func host_quiet_for() -> int:
	return _host_link.get("quiet", 0) if _accepted else 0


## Guest: a press still waits because of a gap that is over (STUCK_MS). Leaving and coming in again is then
## faster than waiting on, as a rule. Never while the line is quiet: nobody would answer at the door.
func is_press_stuck(now: int = Time.get_ticks_msec()) -> bool:
	if not _accepted or not _host_link.has("back_at") or _host_link["quiet"] > ENET_THROTTLE_MS or now - _host_link["went_at"] < STUCK_MS:
		return false
	var back_at: int = _host_link["back_at"]
	for sent_at: int in _waiting_since():
		# With the host's word here again, only what went into the gap can be held up.
		if (sent_at < back_at or not _host_link["word"]) and now - maxi(sent_at, back_at) >= STUCK_WAIT_MS:
			return true
	return false


## Guest: when each press the host hasn't answered was made.
func _waiting_since() -> Array[int]:
	var out: Array[int] = []
	for ask: Ask in _asks.values():
		out.append(ask.sent_at)
	if _pressed != 0:
		out.append(_pressed_at)
	return out


## Guest: `was_quiet` for so long before this poll. Notes a gap that is over, and forgets it when nothing
## that went into it is waited for any more.
func _look_for_a_gap(was_quiet: int, now: int) -> void:
	if _host_link.get("quiet", 0) > 0:
		return
	if was_quiet >= GAP_MS:
		_host_link["went_at"] = now - was_quiet
		_host_link["back_at"] = now
		_host_link["word"] = false
	elif _host_link.get("word", false) and _host_link.has("back_at") and _waiting_since().all(func(sent_at: int) -> bool: return sent_at >= _host_link["back_at"]):
		_host_link.erase("back_at")


## Host: how long nothing has been heard on each link. It is the transport that is
## listened to, not the player: the game of a guest who stands still, reads a menu or
## is away from the keys still answers the host's pings.
func _listen(now: int) -> void:
	var step: int = _step(now)
	for id: int in _links:
		if _links[id]["player"] != "" and not _links[id].get("gone", false):
			_listen_to(id, _links[id], step)


## How long it is since the last poll, as far as it counts.
func _step(now: int) -> int:
	var step: int = clampi(now - _listened_at, 0, QUIET_STEP_MS)
	_listened_at = now
	return step


func _listen_to(id: int, link: Dictionary, step: int) -> void:
	var pulse: Array = _pulse(id)
	var is_quiet_now: bool = link.get("quiet", 0) >= HOLD_BACK_MS
	if not pulse.is_empty() and (is_quiet_now or pulse[1] + 4.0 * pulse[2] > RESEND_MS):
		var every: int = QUIET_LOOK_MS if is_quiet_now else LOOK_MS
		if _listened_at - link.get("looked_at", -every) >= every:
			link["looked_at"] = _listened_at
			(_peer as ENetMultiplayerPeer).get_peer(id).ping()
	if pulse.is_empty() or pulse != link.get("pulse"):
		link["pulse"] = pulse
		link["quiet"] = 0
	else:
		link["quiet"] += step


## What changes only when the other end answers. [] if the transport can't say:
## then its links are never called quiet, and only the transport ends them.
func _pulse(id: int) -> Array:
	var enet := _peer as ENetMultiplayerPeer
	if enet == null:
		return []
	var end: ENetPacketPeer = enet.get_peer(id)
	if end == null:
		return []
	return [end.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE_EPOCH), end.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME),
		end.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE)]


## Host: the link of the guest whose key has this hash, or 0.
func _link_with(key_hash: String) -> int:
	for id: int in _links:
		if _links[id]["player"] != "" and _links[id].get("key", "") == key_hash:
			return id
	return 0


## True if a guest's command `arguments` are plain: a few booleans, numbers (finite),
## short texts and grid cells, or a short list of short texts (a shuttle party's
## player ids, at most `longest`; typed Array[String] or not). Nothing nested deeper.
static func plain_arguments(arguments: Array, longest: int = MAX_PLAYERS, action: String = "") -> bool:
	if arguments.size() > MAX_ARGUMENTS or arguments.is_typed():
		return false
	for index: int in arguments.size():
		var argument: Variant = arguments[index]
		if argument is Array:
			var list: Array = argument
			if (list.is_typed() and list.get_typed_builtin() != TYPE_STRING) or list.size() > longest:
				return false
			for item: Variant in argument:
				if not item is String or (item as String).length() > MAX_TEXT:
					return false
			continue
		if not typeof(argument) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR3I]:
			return false
		if argument is float and not is_finite(argument):
			return false
		if argument is String or argument is StringName:
			var limit: int = MAX_TEXT
			var gem_gift: bool = action == "npc_gift" and index == 1 and str(argument).begins_with(GemGifts.MARK)
			if gem_gift or GEM_STAMP_AT.get(action, -1) == index:
				limit = MAX_GEM_TEXT
			if str(argument).length() > limit:
				return false
	return true


## False if the peer must go.
func _host_read(from: int, packet: PackedByteArray, now: int, reliable: bool) -> bool:
	var link: Dictionary = _links[from]
	link["tokens"] = minf(BURST, link["tokens"] + (now - link["at"]) * RATE / 1000.0)
	link["drive_tokens"] = minf(DRIVE_BURST, link["drive_tokens"] + (now - link["at"]) * DRIVE_RATE / 1000.0)
	link["at"] = now
	link["quiet"] = 0
	link["tokens" if reliable else "drive_tokens"] -= 1.0
	if link["tokens"] < 0.0 or link["drive_tokens"] < 0.0 or packet.size() > (MAX_HELLO_BYTES if link["player"] == "" else MAX_GUEST_BYTES):
		return false
	var message: Array = _unpack(packet)
	if link["player"] == "":
		if not reliable or not _is_shape(message.slice(0, 2), [HELLO, TYPE_INT]):
			return false
		# Another version may say hello in another way.
		if message[1] != protocol:
			_send(from, [REFUSED, "version"])
			return true
		if not _is_shape(message, [HELLO, TYPE_INT, TYPE_STRING, TYPE_DICTIONARY, TYPE_DICTIONARY]):
			return false
		if not CoopProfile.is_key(message[2]) or not CoopProfile.are_skills(message[3]) or not CoopProfile.is_record(message[4]):
			return false
		_let_in(from, message[2], message[3], message[4])
		return true
	if not message.is_empty() and message[0] is int and message[0] == SIP_READY:
		if reliable and message.size() == 1:
			sip_ready.emit(link["player"])
		return true
	if _is_shape(message, [WATCH, TYPE_ARRAY]):
		# Reliable or not: a grade may go either way. Which player it is is the link's.
		if not CoopWatch.is_shape(message[1]):
			return false
		watched.emit(link["player"], message[1])
		return true
	if reliable and _is_shape(message, [NPC_CALL, TYPE_STRING]):
		if message[1] != "" and not NpcRounds.has(message[1]):
			return false
		link["call"] = message[1]
		return true
	if reliable and _is_shape(message, [PICK_TOLD, TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_INT]):
		if message[1] != link.player or not _valid_shovel(message):
			return false
		# A swing can overtake the last step. Drop a stale pose without dropping the peer.
		if message[4] != "":
			var commands_here := _farm_commands()
			var cell := Vector3i(message[3].get_slice(",", 0).to_int(), 0, message[3].get_slice(",", 1).to_int())
			if commands_here._walkers().shovel_problem(link.player) != "" \
					or (message[4] != "hold" and not commands_here.is_within_reach(&"dig", [cell], link.player)):
				return true
		pick_told.emit(link.player, "shovel", message[3], message[4], 0)
		_tell_guests(message)
		return true
	if reliable and _is_shape(message, [PING, TYPE_ARRAY]):
		# Only the types are the sender's to get right: what it says is judged by CoopPing.
		if not CoopPing.is_shape(message[1]):
			return false
		pinged.emit(link["player"], message[1])
		return true
	if reliable and _is_shape(message, [FARM_WANTED]):
		farm_wanted.emit(link["player"])
		return true
	if not reliable and (_is_shape(message, [WALK, TYPE_ARRAY]) or _is_shape(message, [WALK, TYPE_ARRAY, TYPE_BOOL])):
		# The shape is the sender's to get right; where it says it is, is judged later.
		if not CoopWalkers.is_shape(message[1]):
			return false
		if message.size() == 3 and message[2] and message[1].size() == 6 and message[1][5] == BurrowEnd.ID:
			if not link["player"] in burrow_readers:
				burrow_readers.append(link["player"])
			if link["player"] == _burrow_sitter:
				_burrow_sitter = ""  # They have the invitation: from here on, no mark means done.
		elif link["player"] != _burrow_sitter or now > _burrow_sat_until:
			burrow_readers.erase(link["player"])
		walked.emit(link["player"], message[1])
		return true
	if not reliable:
		if not _is_shape(message, [DRIVE, TYPE_STRING, TYPE_ARRAY]) or message[1].length() > MAX_TEXT or not CoopRovers.is_shape(message[2]):
			return false
		rover_driven.emit(link["player"], message[1], message[2])
		return true
	if not _is_shape(message, [COMMAND, TYPE_INT, TYPE_STRING, TYPE_ARRAY]):
		return false
	var action: String = message[2]
	var arguments: Array = message[3]
	var longest: int = Cooking.MAX_PICKS if action == "experiment_dish" else MAX_PLAYERS
	if action.length() > MAX_TEXT or not plain_arguments(arguments, longest, action):
		return false
	# Reliable commands arrive in order. A repeated request gets the same
	# answer without doing the work again. Older numbers are already settled.
	var number: int = message[1]
	if link.has("last_number") and number <= link.last_number:
		if number == link.last_number:
			_send(from, [ANSWER, number, link.last_answer])
		return true
	var answer: Variant = _farm_commands().execute(link["player"], StringName(action), arguments)
	link.last_number = number
	link.last_answer = answer if is_plain([answer]) else null
	# What the command changed must reach the guest before the answer does.
	if _links.has(from) and action != "npc_prompt":
		command_done.emit(link["player"])
	# What the command set off may have ended the session.
	if _links.has(from):
		_send(from, [ANSWER, number, link.last_answer])
	return true


func _let_in(id: int, key: String, skills: Dictionary, record: Dictionary) -> void:
	# The same guest again? Whoever has the key may be a second game, so a link that
	# still answers stays, however idle its player is. Only one that has gone quiet
	# makes way. Asked before "full": a guest's own old place is not someone else's.
	var key_hash: String = key.sha256_text()
	var old: int = _link_with(key_hash)
	if old != 0:
		if _links[old]["quiet"] < quiet_ms:
			_send(id, [REFUSED, "here"])
			return
		_drop(old)
		# Who heard of it may have ended the session.
		if not _links.has(id):
			return
	var reason: String = "full" if players.size() >= MAX_PLAYERS else ""
	var player_id: String = ""
	if reason == "":
		player_id = _farm_commands()._farm().let_in_guest(key, skills, players, record)
		if player_id == "":
			reason = "here" if _farm_commands()._farm().guest_ids.has(key_hash) else "full"
	if reason != "":
		# The guest hangs up, or is dropped when its time is up.
		_send(id, [REFUSED, reason])
		return
	_send(id, [WELCOME, player_id, players])
	_tell_guests([JOINED, player_id])
	_links[id]["player"] = player_id
	_links[id]["key"] = key_hash
	players.append(player_id)
	player_joined.emit(player_id)


## Host: forgets a peer, and hangs up unless it already has.
func _drop(id: int, gone: bool = false) -> void:
	if not _links.has(id):
		return
	var player_id: String = _links[id]["player"]
	_links.erase(id)
	if not gone:
		_peer.disconnect_peer(id, true)
	if player_id != "":
		players.erase(player_id)
		_noted_at.erase(player_id)
		_tell_guests([LEFT, player_id])
		player_left.emit(player_id)


func _tell_guests(message: Array, only: String = "") -> void:
	for id: int in _links:
		if only != "" and _links[id].player != only:
			continue
		if _links[id]["player"] != "" and not _links[id].get("gone", false):
			_send(id, message)


func _poll_guest() -> void:
	var now: int = Time.get_ticks_msec()
	# Anything read now came after we stopped waiting.
	if not _accepted and now > _join_by:
		_end(NO_HOST)
		return
	_expire(now)
	var step: int = _step(now)
	var was_quiet: int = host_quiet_for()
	if _accepted and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_listen_to(1, _host_link, step)
	_look_for_a_gap(was_quiet, now)
	while _peer != null and _peer.get_available_packet_count() > 0:
		was_quiet = host_quiet_for()
		_host_link["quiet"] = 0
		_look_for_a_gap(was_quiet, now)
		if _peer.get_packet_mode() == MultiplayerPeer.TRANSFER_MODE_RELIABLE:
			_host_link["word"] = true
		if not _guest_read(_peer.get_packet()):
			_end(NO_HOST)
	if _peer == null:
		return
	var status: MultiplayerPeer.ConnectionStatus = _peer.get_connection_status()
	if status == MultiplayerPeer.CONNECTION_DISCONNECTED or (_accepted and _host_link.get("quiet", 0) >= host_quiet_ms):
		_end(NO_HOST)
		return
	if not _hello_sent and status == MultiplayerPeer.CONNECTION_CONNECTED:
		_hello_sent = true
		_keep_open(1)
		var mine: Node = profile if profile != null else CoopProfile
		_send(1, hello(mine.card(), mine.record()))


## A guest's first message: who they are and what they bring. A record too big
## gives up progress in the player's own quests, never points or certificates
## (CoopProfile.fitted).
func hello(card: Dictionary, record: Dictionary) -> Array:
	var message: Array = [HELLO, protocol, card["key"], card["skills"], CoopProfile.fitted(record)]
	if var_to_bytes(message).size() > MAX_HELLO_BYTES:
		# Only a record that is not one (CoopProfile.is_record) gets here.
		push_warning("CoopSession: the guest's record does not fit in a hello; joining without it.")
		message[4] = CoopProfile.no_record()
	return message


func _expire(now: int) -> void:
	for number: int in _asks.keys():
		if _asks.has(number) and now > _asks[number].answer_by:
			_answer(number, null)


## False if the host makes no sense.
func _guest_read(packet: PackedByteArray) -> bool:
	if packet.size() > MAX_HOST_BYTES:
		return false
	var message: Array = _unpack(packet)
	if _is_shape(message, [ROVER, TYPE_STRING, TYPE_STRING, TYPE_ARRAY]):
		if message[2].length() > MAX_TEXT or not CoopRovers.is_pose(message[3]):
			return false
		# It may overtake the welcome.
		if _accepted:
			rover_told.emit(message[1], message[2], message[3])
		return true
	if _is_shape(message, [WALKERS, TYPE_DICTIONARY]) or _is_shape(message, [WALKERS, TYPE_DICTIONARY, TYPE_BOOL]):
		var poses: Dictionary = message[1]
		if poses.size() > MAX_PLAYERS or not poses.keys().all(_is_player_id) or not poses.values().all(CoopWalkers.is_pose):
			return false
		if _accepted:
			burrow_talk_on = message.size() == 3 and message[2]
			walkers_told.emit(poses)
		return true
	if _is_shape(message, [CREW, TYPE_DICTIONARY, TYPE_DICTIONARY]):
		var riders: Dictionary = message[1]
		var loans: Dictionary = message[2]
		if riders.size() + loans.size() > MAX_PLAYERS:
			return false
		for seats: Dictionary in [riders, loans]:
			if not seats.keys().all(_is_player_id) or not seats.values().all(CoopWalkers.is_rider_rover):
				return false
		var tractors := loans.values()
		for who: String in loans:
			if riders.has(who) or tractors.count(loans[who]) > 1:
				return false
		if _accepted:
			crew_told.emit(riders, loans)
		return true
	if _is_shape(message, [WATCHERS, TYPE_DICTIONARY]):
		var entries: Dictionary = message[1]
		if entries.size() > MAX_PLAYERS or not entries.keys().all(_is_player_id) or not entries.values().all(CoopWatch.is_told):
			return false
		if _accepted:
			watchers_told.emit(entries)
		return true
	if not _accepted:
		if _is_shape(message, [REFUSED, TYPE_STRING]):
			_end(REASONS.get(message[1], NO_HOST))
			return true
		if not _is_shape(message, [WELCOME, TYPE_STRING, TYPE_ARRAY]) or not _is_player_id(message[1]):
			return false
		var others: Array = message[2]
		if others.size() >= MAX_PLAYERS or not others.all(_is_player_id) or message[1] in others:
			return false
		_accepted = true
		players.assign(others)
		players.append(message[1])
		_own_id = _local_id()
		_farm_commands()._farm().local_player_id = message[1]
		_farm_commands().remote = _ask
		_farm_commands().guest = true
		joined.emit(message[1])
		return true
	if _is_shape(message, [BURROW_SIT, TYPE_BOOL, TYPE_BOOL]):
		if _accepted:
			burrow_talk_on = not message[2]  # The one who sat down has the chair.
			_burrow_notice(message[1])
		return true
	if _is_shape(message, [RECALL, TYPE_STRING]):
		# Only from the host that has taken this guest in: no welcome yet, no recall.
		if not message[1] in TunnelRecall.STEPS:
			return false
		recalled.emit(message[1])
		return true
	if _is_shape(message, [PET_TOLD, TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_BOOL]) \
			or _is_shape(message, [PET_TOLD, TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_BOOL, TYPE_INT]):
		var elapsed_ms: int = message[6] if message.size() == 7 else 0
		if elapsed_ms < 0 or elapsed_ms > PetMoment.MAX_MS:
			return false
		if Pets.species(message[2]).is_empty() or message[3] not in PetMoment.PHASES or message[4] not in MinigameSettings.Mode.values():
			return false
		if message[1] in players:
			pet_told.emit(message[1], message[2], message[3], message[4], message[5], elapsed_ms)
		return true
	if _is_shape(message, [PICK_TOLD, TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_INT]):
		if message[5] not in MinigameSettings.Mode.values():
			return false
		if message[2] == "shovel":
			if message[1] not in players or not _valid_shovel(message):
				return false
			if message[1] == _local_id():
				return true
		elif message[2] == "digger":
			if message[3] != "" or message[4] not in ["dig", "fill"] or message[5] != 0:
				return false
		elif message[2] == "knock":
			if message[3] != str(clampi(message[3].to_int(), 0, Forage.WIDTH * Forage.WIDTH * 10 - 1)) or message[4] not in ["", "tap", "cheer"]:
				return false
		elif message[2] == "core":
			var code: int = message[3].to_int()
			if message[3] != str(clampi(code, 0, Forage.WIDTH * Forage.WIDTH * 10 - 1)) or message[4] not in ["", "turn", "cheer"] \
					or code % 10 >= (MugCall.TIERS.size() if message[4] == "cheer" else 1):
				return false
		elif message[2] == "frost":
			if not FrostZippers.valid_pose(message[3]) or message[4] not in ["", "peel", "cheer"]:
				return false
		elif message[2] == "asterisk":
			if message[3] != str(clampi(message[3].to_int(), 0, Forage.WIDTH * Forage.WIDTH - 1)) or message[4] not in ["", "copy", "cheer"]:
				return false
		elif message[2] == "display":
			if not LinsDisplay.valid_pose(message[3]) or message[4] not in ["", "pick", "cheer"]:
				return false
		elif message[2] == "grit":
			var piece: int = message[3].to_int()
			if message[3] != str(clampi(piece, 0, Forage.WIDTH * Forage.WIDTH * 10 - 1)) or message[4] not in ["", "rock", "cheer"] \
					or piece % 10 > (3 if message[4] == "cheer" else 0):
				return false
		elif message[2] == "radio":
			var cell := clampi(message[3].to_int() / 10, 0, Forage.WIDTH * Forage.WIDTH - 1)
			if message[3] != str(cell * 10) or message[4] not in ["", "tune", "cheer"]:
				return false
		elif message[2] == "rabbit":
			if message[3] != str(clampi(message[3].to_int(), 0, Forage.WIDTH * Forage.WIDTH - 1)) or message[4] not in ["", "flip", "cheer"]:
				return false
		elif message[2] == "tortoise":
			if message[3] != str(clampi(message[3].to_int(), 0, Forage.WIDTH * Forage.WIDTH - 1)) or message[4] not in ["", "aim", "cheer"] or message[5] == MinigameSettings.Mode.OFF:
				return false
		elif message[2] == "dew":
			if message[3] != str(clampi(message[3].to_int(), 0, Forage.WIDTH * Forage.WIDTH - 1)) or message[4] not in ["", "tilt", "cheer"]:
				return false
		elif message[2] == "pollen":
			if not PollenPuffs.valid_pose(message[3]) or message[4] not in ["", "paddle", "carry", "cheer"]:
				return false
		elif message[2] == "bath":
			if message[3] != str(clampi(message[3].to_int(), 0, BotBath.CLEAN)) or message[4] not in ["", "rub", "cheer"]:
				return false
		elif message[2] == "wash":
			if message[3].length() > MAX_TEXT or not WashLine.valid_pose(message[3], message[4]):
				return false
		elif message[2] == "wobble":
			if message[4] not in ["", "stack", "hand", "cheer"] or WobbleStack.decode(message[3]).is_empty():
				return false
		elif message[2] == "puff":
			if not PuffBoat.valid_pose(message[3]) or message[4] not in ["", "sail", "cheer"]:
				return false
		elif message[2] == "egg":
			if message[3] != str(clampi(message[3].to_int(), 0, EggRuns.COUNT * 3 - 1)) or message[4] not in ["", "turn", "cheer"]:
				return false
		elif message[2] == "mug":
			if not MugTrays.valid_pose(message[3]) or message[4] not in ["", "pick", "cheer"]:
				return false
		elif message[2] == "shape":
			if message[3] != str(clampi(message[3].to_int(), 0, 35)) or message[4] not in ["", "brush", "pick", "cheer"]:
				return false
		elif message[2] == "forage":
			var id: String = message[3]
			var kind: String = id.get_slice("_", 0)
			var slot: int = id.get_slice("_", 1).to_int()
			if not Forage.KINDS.has(kind) or slot < 0 or slot >= Forage.KINDS[kind].spots or id != "%s_%d" % [kind, slot]:
				return false
			if message[4] not in ["", "pick", "cheer"] and not ForageBar.BEATS.has(message[4]):
				return false
		elif message[3] == DripMarbles.ID and message[2] in DripMarbles.AREAS:
			if message[4] not in ["", "roll"] or message[5] == MinigameSettings.Mode.OFF:
				return false
		elif CaveJobs.valid_pick(message):
			pass
		elif not HandMining.NODES.has(message[2]) or (message[4] not in ["", "hit", "split"] and message[4] not in MiningBar.STYLES) \
				or WalkArea.get_area(message[2]).node_in(message[3]).is_empty():
			return false
		if message[1] in players:
			pick_told.emit(message[1], message[2], message[3], message[4], message[5])
		return true
	if _is_shape(message, [LINE_TOLD, TYPE_STRING, TYPE_STRING, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT]):
		var water := Vector3(message[3], message[4], message[5])
		if not water.is_finite() or water.length() > Terrain.HALF_M * 2.0 or message[2] not in ["snow", "rise", "", "cast", "strike", "reel", "catch", "prize", "hot_cast", "hot_strike", "hot_catch", "hot_reel", "hot_prize"]:
			return false
		if message[1] in players:
			line_told.emit(message[1], message[2], water)
		return true
	if not message.is_empty() and message[0] is int and message[0] == SIP_TOLD:
		if _is_shape(message, [SIP_TOLD, TYPE_STRING]) and message[1] in players:
			sip_told.emit(message[1])
		return true
	if _is_shape(message, [PING_TOLD, TYPE_STRING, TYPE_ARRAY]):
		if not _is_player_id(message[1]) or not CoopPing.is_told(message[2]):
			return false
		ping_told.emit(message[1], message[2])
		return true
	if _is_shape(message, [ANSWER, TYPE_INT, TYPE_MAX]):
		var what: Array = _unanswered.get(message[1], [])
		if what.size() == 2 and not _asks.has(message[1]):
			late_answer.emit(what[0], what[1], message[2])
		_unanswered.erase(message[1])
		if message[1] == _pressed:
			_pressed = 0
		_answer(message[1], message[2])
	elif _is_shape(message, [STATE, TYPE_DICTIONARY]):
		state_received.emit(message[1])
	elif _is_shape(message, [JOINED, TYPE_STRING]) and _is_player_id(message[1]) and players.size() < MAX_PLAYERS and not message[1] in players:
		players.append(message[1])
		player_joined.emit(message[1])
	elif _is_shape(message, [LEFT, TYPE_STRING]) and message[1] in players and message[1] != _local_id():
		players.erase(message[1])
		player_left.emit(message[1])
	else:
		return false
	return true


## FarmCommands' way to the host. Null when no answer comes in time.
## The host's answer still comes later, as long as the link holds. So the same press again, with nothing
## else pressed in between, waits on for that answer and is not sent: the host would buy or pay twice.
func _ask(action: StringName, arguments: Array) -> Variant:
	# The host takes only a list that names no type.
	var plain: Array = []
	plain.append_array(arguments)
	if _pressed != 0 and _pressed_what == [action, plain]:
		# Reopening the kitchen can release the command wait while the first request
		# still listens. Two listeners would announce the same meal twice.
		if action == &"eat_dish" and _asks.has(_pressed):
			return FarmCommands.WAITING_TEXT
		if not _asks.has(_pressed):
			_asks[_pressed] = Ask.new()
			_asks[_pressed].sent_at = _pressed_at
		_asks[_pressed].answer_by = Time.get_ticks_msec() + answer_timeout_ms
		return await _asks[_pressed].answered
	_last_number += 1
	if not _send(1, [COMMAND, _last_number, String(action), plain]):
		return null
	var ask := Ask.new()
	ask.sent_at = Time.get_ticks_msec()
	ask.answer_by = ask.sent_at + answer_timeout_ms
	_asks[_last_number] = ask
	if not FarmCommands.asks_again(action):
		_pressed = _last_number
		_pressed_what = [action, plain]
		_pressed_at = ask.sent_at
		_unanswered[_last_number] = [action, plain]
		while _unanswered.size() > UNANSWERED_KEPT:
			_unanswered.erase(_unanswered.keys()[0])
	return await ask.answered


## A number nobody waits for any more is ignored.
func _answer(number: int, answer: Variant) -> void:
	if _asks.has(number):
		var ask: Ask = _asks[number]
		_asks.erase(number)
		ask.answered.emit(answer)


## Guest: it is over, and the host or the connection ended it.
func _end(reason: String) -> void:
	var was_in: bool = _accepted
	_close()
	if was_in:
		lost.emit()
	else:
		refused.emit(reason)


func _start_problem(transport: String) -> String:
	if _peer != null or _own_id != "":
		return "Leave the co-op farm first."
	match transport:
		"enet":
			return ""
		"steam":
			return NO_STEAM
	return "'%s' is not a way to connect." % transport


## A peer listening for guests, or why not. Its own id must be 1.
func _make_host_peer(listen_port: int, bind_ip: String) -> Variant:
	# Godot would report a bad address, then listen on all of them.
	if bind_ip != "*" and not bind_ip.is_valid_ip_address():
		return "'%s' is not an address." % bind_ip
	if listen_port < 0 or listen_port > 65535:
		return "%d is not a port." % listen_port
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_ip)
	if peer.create_server(listen_port, MAX_PLAYERS - 1 + SPARE_CONNECTIONS) != OK:
		return "Could not open port %d." % listen_port
	_port = peer.host.get_local_port()
	return peer


## A peer on its way to the host, or why not.
func _make_guest_peer(address: String, host_port: int) -> Variant:
	if not address.is_valid_ip_address():
		return "That is not an IP address."
	if host_port < 1 or host_port > 65535:
		return "That is not a port."
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, host_port) != OK:
		return "Could not connect."
	return peer


func _open(peer: MultiplayerPeer) -> void:
	_peer = peer
	set_process(true)


## Hangs up. A guest stays a guest, now with no way to the host.
func _close() -> void:
	session_closed.emit()
	set_process(false)
	if _peer != null:
		_peer.close()
		_peer = null
	_hosting = false
	_port = 0
	_accepted = false
	_pressed = 0
	_unanswered.clear()
	_links.clear()
	_host_link.clear()
	_events.clear()
	players.clear()
	burrow_readers.clear()
	burrow_reading = false
	burrow_talk_on = false
	_burrow_sitter = ""
	_forget_places()
	if _own_id != "":
		_farm_commands().remote = Callable()
	for number: int in _asks.keys():
		_answer(number, null)


func _send(to: int, message: Array) -> bool:
	return _put(to, var_to_bytes(message))


func _put(to: int, bytes: PackedByteArray, reliable: bool = true) -> bool:
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	_peer.set_target_peer(to)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	return _peer.put_packet(bytes) == OK


func _unpack(packet: PackedByteArray) -> Array:
	# Godot reports an error for bytes it can't read, so it gets only good ones.
	if _end_of(packet, 0) != packet.size():
		return []
	var message: Variant = bytes_to_var(packet)
	return message if message is Array and is_plain(message) else []


## Where the value at `at` ends, or -1 if it isn't a whole value is_plain() allows,
## as var_to_bytes() writes it. A header is a type and its flags; text and bytes
## have a length and fill whole words; a list has a count.
static func _end_of(bytes: PackedByteArray, at: int, depth: int = 0) -> int:
	if at < 0 or at + 4 > bytes.size():
		return -1
	var header: int = bytes.decode_u32(at)
	var type: int = header & 0xff
	var flags: int = header >> 16
	at += 4
	if header & 0xff00 != 0 or (flags != 0 and not type in [TYPE_INT, TYPE_FLOAT, TYPE_ARRAY, TYPE_DICTIONARY]):
		return -1
	match type:
		TYPE_NIL:
			return at
		TYPE_BOOL:
			return at + 4 if at + 4 <= bytes.size() and bytes.decode_u32(at) <= 1 else -1
		TYPE_INT, TYPE_FLOAT:
			at += 8 if flags == 1 else 4
			return at if flags <= 1 and at <= bytes.size() else -1
		TYPE_VECTOR3I:
			return at + 12 if at + 12 <= bytes.size() else -1
		TYPE_STRING, TYPE_STRING_NAME, TYPE_PACKED_BYTE_ARRAY:
			if at + 4 > bytes.size():
				return -1
			var length: int = bytes.decode_u32(at)
			at += 4
			var end: int = at + length + (4 - length % 4) % 4
			if end > bytes.size() or (type != TYPE_PACKED_BYTE_ARRAY and not _is_text(bytes, at, at + length)):
				return -1
			return end
		TYPE_ARRAY, TYPE_DICTIONARY:
			return _end_of_list(bytes, at, type, flags, depth)
	return -1


## Two bits of `flags` for a list's items, or for a dictionary's keys and then its
## values: 1 is a built-in type, named next and kept to; a script or class isn't
## allowed.
static func _end_of_list(bytes: PackedByteArray, at: int, type: int, flags: int, depth: int) -> int:
	var kinds: Array = [flags & 3] if type == TYPE_ARRAY else [flags & 3, flags >> 2 & 3]
	if depth >= MAX_DEPTH or flags >> (2 * kinds.size()) != 0:
		return -1
	var types: PackedInt32Array = []
	for kind: int in kinds:
		if kind > 1 or (kind == 1 and at + 4 > bytes.size()):
			return -1
		types.append(bytes.decode_u32(at) if kind == 1 else TYPE_NIL)
		at += 4 * kind
		if kind == 1 and (types[-1] == TYPE_NIL or not types[-1] in LIST_TYPES):
			return -1
	if at + 4 > bytes.size() or bytes.decode_u32(at) > bytes.size():
		return -1
	var count: int = bytes.decode_u32(at) * types.size()
	at += 4
	for i: int in count:
		var want: int = types[i % types.size()]
		if at + 4 > bytes.size() or (want != TYPE_NIL and bytes.decode_u32(at) & 0xff != want):
			return -1
		at = _end_of(bytes, at, depth + 1)
		if at < 0:
			return -1
	return at


## UTF-8, with no NUL and no byte order mark.
static func _is_text(bytes: PackedByteArray, at: int, end: int) -> bool:
	if end - at >= 3 and bytes[at] == 0xef and bytes[at + 1] == 0xbb and bytes[at + 2] == 0xbf:
		return false
	while at < end:
		var lead: int = bytes[at]
		var more: int = 0 if lead < 0x80 else 1 if lead >= 0xc2 and lead < 0xe0 else 2 if lead >= 0xe0 and lead < 0xf0 else 3 if lead >= 0xf0 and lead < 0xf5 else -1
		if lead == 0 or more < 0 or at + more >= end:
			return false
		var code: int = lead if more == 0 else lead & (0x3f >> more)
		for i: int in range(1, more + 1):
			if bytes[at + i] & 0xc0 != 0x80:
				return false
			code = code << 6 | bytes[at + i] & 0x3f
		# Too long a spelling, a half of a pair, or past the last character.
		if code < [0, 0x80, 0x800, 0x10000][more] or (code >= 0xd800 and code < 0xe000) or code > 0x10ffff:
			return false
		at += more + 1
	return true


## `shape` is the kind, then the type of each part (TYPE_MAX: any).
func _is_shape(message: Array, shape: Array) -> bool:
	if message.size() != shape.size() or typeof(message[0]) != TYPE_INT or message[0] != shape[0]:
		return false
	for i: int in range(1, shape.size()):
		if shape[i] != TYPE_MAX and typeof(message[i]) != shape[i]:
			return false
	return true


func _is_player_id(value: Variant) -> bool:
	return value is String and value != "" and value.length() <= MAX_TEXT


func _local_id() -> String:
	return _farm_commands()._farm().local_player_id


## Host: says in the log that a guest's word was not taken, at most once every
## NOTE_MS for each guest.
func note_refusal(player_id: String, what: String, now: int = Time.get_ticks_msec()) -> void:
	if now - _noted_at.get(player_id, -NOTE_MS) < NOTE_MS:
		return
	_noted_at[player_id] = now
	print("Co-op: %s: %s" % [player_id, what])


## No one is known to be anywhere once a session starts or ends, but this
## screen's own player.
func _forget_places() -> void:
	var farm: Node = _farm_commands()._farm()
	if farm.has_method("clear_other_places"):
		farm.clear_other_places()
	# A new host has heard nothing from this screen yet.
	ZonePresence.forget_acknowledged()


func _farm_commands() -> Node:
	return commands if commands != null else FarmCommands
