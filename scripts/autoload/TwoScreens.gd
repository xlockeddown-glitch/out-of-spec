extends Node
## Play together on this PC (slice 700): the first copy of the game hosts its farm for this PC
## alone and starts a second copy on another monitor, with a controller and files of its own.
##
## It is the first autoload, because the second copy must know that its files are its own
## before anything else in the game runs. Which controller a copy hears is up to Pads.
##
## The two copies talk over a small line of their own on this PC, beside the co-op session. It
## says who has which controller and when to close; nothing about the farm goes over it. The
## same controller has a different number in each copy, and two of a kind cannot be told apart.
## So the second copy says which button was pressed and when, and the first copy, which saw all
## the presses too, says whose controller that was. It alone decides, and in doubt it says no.

## The first copy's player picked how they play (see choose()).
signal chosen

enum Step { OFF, CHOOSING, FARM, STARTING, TOGETHER }

const HOME: String = "127.0.0.1"
## The second copy's files, inside the first copy's user folder. The same one every time, so
## player 2 keeps their settings and stays the same player on the farm.
const FOLDER: String = "user://second_player"
## Windows' folders for a program's files. The game's user folder is in the first.
const FOLDER_VARIABLES: Array[String] = ["APPDATA", "LOCALAPPDATA"]
const FOLDER_ARG: String = "--second-player="
const PORT_ARG: String = "--farm-port="
const LINE_ARG: String = "--line-port="
const WORD_ARG: String = "--line-word="

## For the second copy to start up. Once it is on the line it has CoopSession.join_timeout_ms to join.
const START_WAIT_MS: int = 45000
## A copy that was told to close, and has not after this long, is stopped.
const CLOSE_WAIT_MS: int = 6000
const STOP_AGAIN_MS: int = 1000
## For the second copy to say that it let go of its controller. It may be loading a place.
const ANSWER_WAIT_MS: int = 20000
## Two copies see the same press at most this far apart, s.
const MATCH_S: float = 0.4
## The answer waits this long, in case this copy is a little behind, s.
const ANSWER_AFTER_S: float = 0.25

const BUTTON: String = "PLAY TOGETHER ON THIS PC"
const NEED_SCREEN: String = "Playing together on this PC needs a second monitor."
const NEED_PAD: String = "Playing together on this PC needs a controller."
const NEED_BOTH: String = "Playing together on this PC needs a second monitor and a controller."
const STILL_CLOSING: String = "Player 2's game is still closing."
const CHOOSE_LINE: String = "Player 1: press a button on the controller you want to use, or choose the keyboard and mouse. Another controller and the other monitor are for player 2."
const CHOOSE_KEYS_LINE: String = "There is one controller, and it is for player 2. Player 1 uses the keyboard and mouse."
const KEYS_BUTTON: String = "USE KEYBOARD AND MOUSE"
const STARTING_LINE: String = "Starting player 2's game on the other monitor."
const HERE_LINE: String = "Player 2 is here."
const FOCUS_LINE: String = "Player 2 is here. If your keyboard does nothing, click once on this monitor."
const LEFT_LINE: String = "Player 2 has left. You can go on playing."
const SILENT_LINE: String = "Player 2's game stopped answering and was closed. You can go on playing."
const STUCK_LINE: String = "Player 2's game stopped answering and could not be closed. Please close its window. You can go on playing."
const NOT_STARTED_LINE: String = "Player 2's game did not start. You can go on alone."
const NOT_JOINED_LINE: String = "Player 2's game started but did not join. You can go on alone."
const REFUSED_LINE: String = "Player 2 could not join: %s You can go on alone."
const NO_HOSTING_LINE: String = "The farm could not be opened for player 2: %s You can go on alone."
const ASK_FIRST: String = "Player 1: press a button on your controller, or press Enter to use the keyboard."
const ASK_SECOND: String = "Player 2: press a button on your controller."
const WAIT_SECOND: String = "Player 2: wait until player 1 has a controller."
const NOT_YOURS_LINE: String = "That controller belongs to player 2."
const AGAIN_LINE: String = "Press it once more. Player 1 should not press anything now."
const ONE_PAD_LINE: String = "There is only one controller."
const SWAPPED_LINE: String = "The controllers are swapped."
const SWAP_BUTTON: String = "SWAP CONTROLLERS"
const ABOUT_FIRST: String = "Player 2 plays on this PC, on the other monitor. Only this PC can join. If you stop hosting, player 2's game closes."
const ABOUT_SECOND: String = "You are on player 1's farm, on the same PC. If you leave, this game closes and player 1 goes on."
const JOINING_LINE: String = "Joining player 1's farm."
const WRONG_FOLDER_LINE: String = "Player 2's game must keep its files apart from player 1's, but it was not given a folder of its own. It closes now. Nothing was changed."

## Music and background sounds: the first copy plays them for both players.
const BACKGROUND: Array[String] = [
	"burrow_room", "burrow_stove", "cave_hum", "dome_air", "dome_rain", "farm_drips", "farm_river",
	"house_fan", "house_music", "house_storm", "place_draught", "place_hum", "place_ice",
	"place_rumble", "place_snow", "place_suit", "place_timber", "place_wind", "pucker_drum",
	"pucker_lap", "pucker_radio", "pucker_reeds", "pucker_trickle",
	"radio_day", "radio_night", "radio_cave", "radio_moon", "radio_inside",
]
## These go on and on too, but they answer something the player does or has to find.
const LASTING_EFFECTS: Array[String] = [
	"door_hiss", "farm_motor", "drive_battery", "drive_solar", "drive_silk",
	"roll_road", "roll_dust", "roll_stone", "roll_soil", "roll_ice", "roll_wet", "roll_metal",
]
const SILENT_BUS: StringName = &"SecondCopyBackground"

var step: Step = Step.OFF
## Whether this is the second copy.
var second: bool = false
## Whether this copy's player has to press a button to get a controller.
var asking: bool = false
## The second copy's process, as long as it may still run.
var pid: int = -1

var _ui: TwoScreensUI
var _line: Line
## Second copy: the line is not through yet.
var _line_new: bool = false
## First copy: somebody on the line who has not given the word yet.
var _calling: Line
var _server: TCPServer
var _word: String = ""
var _deadline: int = 0
var _joined: bool = false
var _farm_port: int = 0
var _line_port: int = 0
var _was_at_title: bool = false
var _closing: bool = false
## First copy: player 2's controller in this copy's numbers, or Pads.NOBODY.
var _other: int = Pads.NOBODY
## First copy: how often the second was told to give its controller up and has not said that it
## did. Until when it can answer each, oldest first. It answers all of them, in that order. As
## long as there is one, nobody else may get the controller it had.
var _unanswered: Array[int] = []
## First copy: the press the second copy asks about (button, at, due), or {}.
var _claim: Dictionary = {}
## First copy: the controller this one takes when the second has let go of it, and the one it gave.
var _swap_to: int = Pads.NOBODY
var _swap_from: int = Pads.NOBODY
## Second copy: player 1 has to press first, or one could get the other's controller.
var _waiting: bool = false
## Second copy: the controller it asked for.
var _hoped: int = Pads.NOBODY

## Only tests set others.
var session: Node
var screen_count: Callable = DisplayServer.get_screen_count
var this_screen: Callable = func() -> int: return get_window().current_screen
var start_process: Callable = func(path: String, args: PackedStringArray) -> int: return OS.create_process(path, args)
var is_running: Callable = OS.is_process_running
var stop_process: Callable = OS.kill
var ticks: Callable = Time.get_ticks_msec
var farm_is_open: Callable = _farm_is_open
var quit: Callable = func() -> void: get_tree().quit()
## Says why and ends this copy on the spot: the rest of the game must not even start.
var refuse: Callable = func(why: String) -> void:
	OS.alert(why, "Out of Spec")
	OS.kill(OS.get_process_id())


## What the two copies say to each other: one JSON object a line.
class Line extends RefCounted:
	const LONGEST: int = 4096
	## So much may wait for a copy that is not reading just now.
	const MOST_UNSENT: int = 65536
	var peer: StreamPeerTCP
	var _rest: String = ""
	## Something could not be written. What comes after it would make no sense to the other copy.
	var _broken: bool = false
	var _unsent := PackedByteArray()

	func _init(on: StreamPeerTCP) -> void:
		peer = on
		# Send each short message at once. Linux otherwise holds it until the last one is acknowledged.
		if peer.get_status() in [StreamPeerTCP.STATUS_CONNECTED, StreamPeerTCP.STATUS_CONNECTING]:
			peer.set_no_delay(true)

	func is_open() -> bool:
		peer.poll()
		_send()
		return not _broken and peer.get_status() in [StreamPeerTCP.STATUS_CONNECTED, StreamPeerTCP.STATUS_CONNECTING]

	func is_through() -> bool:
		peer.poll()
		return peer.get_status() == StreamPeerTCP.STATUS_CONNECTED

	func tell(message: Dictionary) -> void:
		if _broken or not is_through():
			return
		_unsent.append_array((JSON.stringify(message) + "\n").to_utf8_buffer())
		_send()
		_broken = _broken or _unsent.size() > MOST_UNSENT

	## What does not fit now goes out later, in order.
	func _send() -> void:
		if _broken or _unsent.is_empty() or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return
		# put_data() would wait, and this copy with it, for another that does not read.
		var sent: Array = peer.put_partial_data(_unsent)
		_broken = sent[0] != OK
		_unsent = _unsent.slice(int(sent[1]))

	func told() -> Array[Dictionary]:
		var messages: Array[Dictionary] = []
		if not is_through() or peer.get_available_bytes() <= 0:
			return messages
		_rest += peer.get_utf8_string(peer.get_available_bytes())
		var lines: PackedStringArray = _rest.split("\n")
		_rest = lines[-1].right(LONGEST)
		for line: String in lines.slice(0, -1):
			var message: Variant = JSON.parse_string(line)
			if message is Dictionary:
				messages.append(message)
		return messages

	func close() -> void:
		peer.disconnect_from_host()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_begin(OS.get_cmdline_user_args(), OS.get_user_data_dir())


## Finds out whether this is the second copy, and ends it if its files are not its own.
func _begin(args: PackedStringArray, user_dir: String) -> void:
	if not Array(args).any(func(arg: String) -> bool: return arg.begins_with(FOLDER_ARG)):
		return
	second = true
	if not has_own_folder(value_of(args, FOLDER_ARG), user_dir):
		refuse.call(WRONG_FOLDER_LINE)
		return
	_farm_port = value_of(args, PORT_ARG).to_int()
	_line_port = value_of(args, LINE_ARG).to_int()
	_word = value_of(args, WORD_ARG)


static func value_of(args: PackedStringArray, called: String) -> String:
	for arg: String in args:
		if arg.begins_with(called):
			return arg.substr(called.length())
	return ""


## Whether `user_dir` is inside `folder`, the one the first copy made for the second. That one
## is itself inside the first copy's own, so then the two can never be the same.
static func has_own_folder(folder: String, user_dir: String) -> bool:
	var given: String = _plain(folder)
	return given.is_absolute_path() and given.ends_with("/" + FOLDER.get_file()) and _plain(user_dir).begins_with(given + "/")


static func _plain(path: String) -> String:
	return path.replace("\\", "/").simplify_path().trim_suffix("/").to_lower()


func _enter_tree() -> void:
	if second:
		_silence_background()


func _ready() -> void:
	if session == null:
		session = CoopSession  # not there yet when this autoload is made
	session.player_joined.connect(_on_player_joined)
	session.refused.connect(_on_refused)
	Input.joy_connection_changed.connect(_on_pad_changed)
	if second:
		Pads.turn_on(false)
		Pads.heard = _on_press
		Controls.last_device = Controls.Device.PAD
		_ask(true)
		_deadline = int(ticks.call()) + CLOSE_WAIT_MS
		var peer := StreamPeerTCP.new()
		peer.connect_to_host(HOME, _line_port)
		_line = Line.new(peer)
		_line_new = true


func _process(_delta: float) -> void:
	if second:
		_follow()
		return
	_close_late()
	if step == Step.FARM and farm_is_open.call():
		_start()
	elif step >= Step.STARTING:
		_watch()


## Not one of the farm's own hosts and guests: Play Together is on, in either copy.
func is_on() -> bool:
	return second or step >= Step.STARTING


func _show() -> TwoScreensUI:
	if _ui == null:
		_ui = TwoScreensUI.new()
		add_child(_ui)
	return _ui


func _ask(on: bool) -> void:
	asking = on
	if step == Step.CHOOSING:
		return
	if not second:
		_tell_wait()
	if on or _ui != null:
		_show().ask("" if not on else ((WAIT_SECOND if _waiting else ASK_SECOND) if second else ASK_FIRST))


func _tell_wait() -> void:
	if _line != null:
		_line.tell({ "say": "wait", "on": asking })


# --- Before: the title screen -------------------------------------------------------------------

## Why it cannot be used now, or "".
func refusal() -> String:
	var screens: bool = int(screen_count.call()) >= 2
	var pads: bool = not (Pads.list.call() as Array).is_empty()
	if not screens or not pads:
		return NEED_BOTH if not screens and not pads else (NEED_PAD if screens else NEED_SCREEN)
	return STILL_CLOSING if pid > 0 else ""


## Player 1 picks a controller by pressing a button on it, or the keyboard (keep_keys()).
## With one controller there is nothing to pick. `chosen` says when it is done.
func choose() -> void:
	step = Step.CHOOSING
	Pads.turn_on(true)
	Pads.heard = _on_press
	asking = (Pads.list.call() as Array).size() >= 2


func keep_keys() -> void:
	_picked(Pads.NOBODY)


func cancel() -> void:
	if step == Step.CHOOSING or step == Step.FARM:
		_end("")


func _picked(device: int) -> void:
	Pads.claim(device)
	if step == Step.CHOOSING:
		step = Step.FARM
		_ask(false)
		chosen.emit()
	else:
		_ask(false)


## The title screen has opened. True in the second copy, which has nothing to choose there:
## the first time it joins, and after that player 2 has left the farm.
func at_title() -> bool:
	if not second:
		if step != Step.OFF:
			_end("")
		return false
	if _was_at_title:
		_leave()
		return true
	_was_at_title = true
	GameSettings.screen.show_full(true)  # whatever player 2's settings say: only this time
	var problem: String = session.join(HOME, _farm_port)
	if problem != "":
		_on_refused(problem)
	return true


# --- The first copy -----------------------------------------------------------------------------

func _farm_is_open() -> bool:
	var scene: Node = get_tree().current_scene
	return SaveGame.farm_open and not SceneSwitcher.is_busy() and scene != null and scene.scene_file_path != SceneSwitcher.TITLE_SCENE


func _start() -> void:
	_joined = false
	_claim = {}
	_other = Pads.NOBODY
	_unanswered.clear()
	step = Step.STARTING
	var problem: String = session.host(0, HOME)
	if problem != "":
		_end(NO_HOSTING_LINE % problem)
		return
	_server = TCPServer.new()
	if _server.listen(0, HOME) != OK:
		_end(NOT_STARTED_LINE)
		return
	GameSettings.screen.show_full(true)
	_word = Crypto.new().generate_random_bytes(16).hex_encode()
	var folder: String = ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(folder.path_join("logs"))
	_deadline = int(ticks.call()) + START_WAIT_MS
	pid = _launch(second_args(folder), folder)
	if pid <= 0:
		pid = -1
		_end(NOT_STARTED_LINE)
		return
	_show().say(STARTING_LINE)


## Everything the second copy is started with. What comes after "--" is for the game itself.
func second_args(folder: String) -> PackedStringArray:
	var args: PackedStringArray = []
	if OS.has_feature("editor"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--screen", str(0 if int(this_screen.call()) != 0 else 1), "--fullscreen"])
	# Godot opens its log before the game can look at its folder, so the place is given.
	args.append_array(["--log-file", folder.path_join("logs/second_player.log"), "--"])
	args.append_array([FOLDER_ARG + folder, PORT_ARG + str(session.port()), LINE_ARG + str(_server.get_local_port()), WORD_ARG + _word])
	return args


## A started program gets this one's variables as they are at that moment. So they point to the
## second copy's folder only while it is being started. Its process, or 0 or less if there is none.
func _launch(args: PackedStringArray, folder: String) -> int:
	var before: Dictionary[String, String] = {}
	for variable: String in FOLDER_VARIABLES:
		if OS.has_environment(variable):
			before[variable] = OS.get_environment(variable)
		OS.set_environment(variable, folder.replace("/", "\\") if OS.get_name() == "Windows" else folder)
	var started: int = start_process.call(OS.get_executable_path(), args)
	for variable: String in FOLDER_VARIABLES:
		if before.has(variable):
			OS.set_environment(variable, before[variable])
		else:
			OS.unset_environment(variable)
	return started


func _watch() -> void:
	if not session.is_hosting():
		_end("")
		return
	if _line == null:
		_take_call()
	else:
		var open: bool = _line.is_open()
		for message: Dictionary in _line.told():
			_on_told(message)
			if step == Step.OFF:
				return
		if not open:
			_end(LEFT_LINE if step == Step.TOGETHER else NOT_JOINED_LINE)
			return
	if not is_running.call(pid):
		pid = -1
		_end(LEFT_LINE if step == Step.TOGETHER else NOT_STARTED_LINE)
	elif step == Step.STARTING and int(ticks.call()) > _deadline:
		_end(NOT_STARTED_LINE if _line == null else NOT_JOINED_LINE)
	elif not _unanswered.is_empty() and int(ticks.call()) >= _unanswered[0]:
		_end(SILENT_LINE)
		# It may still listen to a controller that this copy now hears too: no time to close.
		_deadline = 0
		_close_late()
		if pid > 0:
			_show().say(STUCK_LINE)
	else:
		_answer_claim()


## Anything on this PC could call. Only the copy that was given the word is listened to.
func _take_call() -> void:
	if _calling == null:
		if not _server.is_connection_available():
			return
		_calling = Line.new(_server.take_connection())
	var messages: Array[Dictionary] = _calling.told()
	if not messages.is_empty():
		var hello: Dictionary = messages.pop_front()
		if hello.get("say") != "hello" or hello.get("word") != _word:
			_calling.close()
			_calling = null
			return
		_line = _calling
		_calling = null
		_server.stop()
		if asking:
			_tell_wait()
		_deadline = int(ticks.call()) + session.join_timeout_ms
		_settle()
		for message: Dictionary in messages:
			_on_told(message)
		return
	if not _calling.is_open():
		_calling = null


func _on_player_joined(_player_id: String) -> void:
	if not second and step == Step.STARTING:
		_joined = true
		_settle()


## Both the farm and the line are there: the two play.
func _settle() -> void:
	if step != Step.STARTING or not _joined or _line == null:
		return
	step = Step.TOGETHER
	# The new window has taken the focus, and the keyboard goes where the focus is.
	if GameSettings.screen.is_ours():
		DisplayServer.window_move_to_foreground()
	_show().say(HERE_LINE if Pads.claimed != Pads.NOBODY else FOCUS_LINE)


func _on_told(message: Dictionary) -> void:
	match str(message.get("say", "")):
		"press":
			_claim = {
				"button": int(message.get("button", -1)),
				"at": float(message.get("at", 0.0)),
				"due": float(Pads.clock.call()) + ANSWER_AFTER_S,
			}
		"lost":
			_other = Pads.NOBODY
			if message.get("unasked") == true:
				return  # what it was told meanwhile, it still answers
			_unanswered.pop_front()
			if _swap_to != Pads.NOBODY or _swap_from != Pads.NOBODY:
				_swap_to = Pads.NOBODY
				_swap_from = Pads.NOBODY
				_ask(true)
		"swapped":
			_on_swapped()
		"swap":
			var problem: String = swap()
			if problem != "":
				_line.tell({ "say": "note", "text": problem })
		"failed":
			_end(REFUSED_LINE % str(message.get("text", "")).left(200))


## Whose press it was: the one controller, not this copy's own, that had that button pressed at
## that time; NOBODY if there is none, or if it could have been another.
static func whose(seen: Array[Dictionary], own: int, button: int, at: float) -> int:
	var found: int = Pads.NOBODY
	for press: Dictionary in seen:
		var device: int = press["device"]
		if int(press["button"]) != button or absf(float(press["at"]) - at) > MATCH_S or device == found:
			continue
		if device == own or found != Pads.NOBODY:
			return Pads.NOBODY
		found = device
	return found


func _answer_claim() -> void:
	if _claim.is_empty() or float(Pads.clock.call()) < float(_claim["due"]):
		return
	var device: int = whose(Pads.presses, Pads.claimed, int(_claim["button"]), float(_claim["at"]))
	_claim = {}
	# While player 1 has yet to press, a press could be theirs.
	if asking or not _unanswered.is_empty() or _other != Pads.NOBODY or device == Pads.NOBODY or not device in Pads.list.call():
		_line.tell({ "say": "no" })
		return
	_other = device
	_line.tell({ "say": "yours" })


## Player 1's way to the other controller, and player 2's. "" or why not.
func swap() -> String:
	if second:
		_line.tell({ "say": "swap" })
		return ""
	# Until the second copy has answered, the swap or the asking before this one still goes on.
	if step != Step.TOGETHER or not _unanswered.is_empty():
		return ""
	var pads: Array = Pads.list.call()
	if pads.size() < 2:
		return ONE_PAD_LINE
	if pads.size() == 2 and Pads.claimed != Pads.NOBODY and _other != Pads.NOBODY:
		_swap_to = _other
		_swap_from = Pads.claimed
		_other = Pads.NOBODY
		# This copy lets go first and takes the other only once that is free.
		Pads.claim(Pads.NOBODY)
		_tell_to_let_go("swap")
		return ""
	_other = Pads.NOBODY
	Pads.claim(Pads.NOBODY)
	_ask(true)
	_tell_to_let_go("drop")
	return ""


func _tell_to_let_go(how: String) -> void:
	_unanswered.append(int(ticks.call()) + ANSWER_WAIT_MS)
	_line.tell({ "say": how })


func _on_swapped() -> void:
	_unanswered.pop_front()
	var to: int = _swap_to
	_other = _swap_from
	_swap_to = Pads.NOBODY
	_swap_from = Pads.NOBODY
	if to == Pads.NOBODY or _other == Pads.NOBODY:
		_other = Pads.NOBODY
		return  # one was unplugged meanwhile, and "drop" is on its way
	Pads.claim(to)
	_show().say(SWAPPED_LINE)


func _drop_second() -> void:
	_other = Pads.NOBODY
	if _line != null:
		_tell_to_let_go("drop")


## Back to playing alone. The second copy closes when the line does; `why` is for player 1.
func _end(why: String) -> void:
	var was_on: bool = step >= Step.STARTING
	step = Step.OFF
	for line: Line in [_line, _calling]:
		if line != null:
			line.tell({ "say": "bye" })
			line.close()
	_line = null
	_calling = null
	if _server != null:
		_server.stop()
	_server = null
	_claim = {}
	_other = Pads.NOBODY
	_unanswered.clear()
	_swap_to = Pads.NOBODY
	_swap_from = Pads.NOBODY
	_deadline = int(ticks.call()) + CLOSE_WAIT_MS
	_ask(false)
	Pads.turn_off()
	if was_on:
		session.leave()
		if not GameSettings.full_screen():
			GameSettings.screen.show_full(false)
	if why != "":
		_show().say(why)


## Only ever the copy that this one started.
func _close_late() -> void:
	if step != Step.OFF or pid <= 0:
		return
	if not is_running.call(pid):
		pid = -1
	elif int(ticks.call()) > _deadline:
		if int(stop_process.call(pid)) == OK:
			pid = -1
		else:
			_deadline = int(ticks.call()) + STOP_AGAIN_MS


# --- The second copy ----------------------------------------------------------------------------

func _follow() -> void:
	if _closing:
		return
	# On the line it is in time, however late its first frame comes.
	if _line == null or not _line.is_open() or (_line_new and not _line.is_through() and int(ticks.call()) > _deadline):
		_leave()
		return
	if _line_new and _line.is_through():
		_line_new = false
		_line.tell({ "say": "hello", "word": _word })
	for message: Dictionary in _line.told():
		_on_word(message)


func _on_word(message: Dictionary) -> void:
	match str(message.get("say", "")):
		"yours":
			if _hoped != Pads.NOBODY and _hoped in Pads.list.call():
				Pads.claim(_hoped)
				_ask(false)
			else:
				_give_up_pad(true)
			_hoped = Pads.NOBODY
		"no":
			_hoped = Pads.NOBODY
			_show().say(AGAIN_LINE)
		"wait":
			_waiting = message.get("on") == true
			_ask(asking)
		"drop":
			_give_up_pad()
		"swap":
			var others: Array = (Pads.list.call() as Array).filter(func(pad: int) -> bool: return pad != Pads.claimed)
			if Pads.claimed == Pads.NOBODY or others.size() != 1:
				_give_up_pad()
			else:
				Pads.claim(others[0])
				_line.tell({ "say": "swapped" })
				_show().say(SWAPPED_LINE)
		"note":
			_show().say(str(message.get("text", "")))
		"bye":
			_leave()


## `unasked`: the first copy did not tell it to, so it must not take this for an answer.
func _give_up_pad(unasked: bool = false) -> void:
	Pads.claim(Pads.NOBODY)
	_hoped = Pads.NOBODY
	_ask(true)
	_line.tell({ "say": "lost", "unasked": unasked })


func _on_refused(reason: String) -> void:
	if second and not _closing:
		if _line != null:
			_line.tell({ "say": "failed", "text": reason })
		_leave()


func _leave() -> void:
	if _closing:
		return
	_closing = true
	session.leave()
	if _line != null:
		_line.close()
	quit.call()


func _silence_background() -> void:
	if AudioServer.get_bus_index(SILENT_BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(-1 + AudioServer.bus_count, SILENT_BUS)
		AudioServer.set_bus_mute(-1 + AudioServer.bus_count, true)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		_silence(node)
		if not node.is_node_ready():
			node.ready.connect(_silence.bind(node), CONNECT_ONE_SHOT)


static func _silence(player: Node) -> void:
	var stream: AudioStream = player.get(&"stream")
	if stream != null and stream.resource_path.get_file().get_basename() in BACKGROUND:
		player.set(&"bus", SILENT_BUS)


# --- Controllers, in both -----------------------------------------------------------------------

func _on_press(device: int, button: int, at: float) -> void:
	if not asking:
		return
	if second:
		if not _waiting and _hoped == Pads.NOBODY and _line != null and _line.is_through():
			_hoped = device
			_line.tell({ "say": "press", "button": button, "at": at })
	elif device == _other:
		_show().say(NOT_YOURS_LINE)
	elif step == Step.CHOOSING and (Pads.list.call() as Array).size() < 2:
		return  # the only one left is for player 2
	elif _unanswered.is_empty():
		_picked(device)


## A controller that comes back may have another number, or be the other player's. So it is
## always asked for again.
func _on_pad_changed(device: int, connected: bool) -> void:
	if connected or not Pads.active:
		return
	if second:
		if device == Pads.claimed or device == _hoped:
			_give_up_pad(true)
		return
	if device == _swap_to or device == _swap_from:
		_swap_to = Pads.NOBODY
		_swap_from = Pads.NOBODY
		_drop_second()
		_ask(true)
		return
	if device == _other:
		_drop_second()
	if device == Pads.claimed:
		Pads.claim(Pads.NOBODY)
		if step == Step.CHOOSING:
			return
		_ask(true)


## Player 1 can always go on with the keyboard.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if second or not asking or step == Step.CHOOSING or key == null or not key.pressed:
		return
	if key.keycode in [KEY_ENTER, KEY_KP_ENTER] and not key.alt_pressed:
		get_viewport().set_input_as_handled()
		keep_keys()
