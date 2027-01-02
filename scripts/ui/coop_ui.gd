class_name CoopUI
extends Control
## Co-op on the farm and in the dome: a line saying who is in, and a panel to
## host, stop hosting or leave. F7 opens and closes the panel.

## The line at the top stands over the world, not on the page.
const STRIP_INK: Color = ScopeTheme.TEAL
const TEXT: Color = PaperTheme.INK
const STRIP_TOP: float = 8.0
const STRIP_WORDS: int = 18
## On a small window a page may ask for words of at least this many pixels of the screen.
const SMALL_WORDS: float = 12.0
const PANEL_WIDTH: float = 1040.0
## The title screen's button for joining a friend; the title menu uses these words too.
const JOIN_BUTTON: String = "JOIN A FRIEND"
## [PLACEHOLDER] The one outside lookup: HTTPS, a plain GET carrying no game data.
const PUBLIC_IP_URL: String = "https://api.ipify.org"
const PUBLIC_IP_TIMEOUT_S: float = 4.0
const MAX_ADDRESS_LINES: int = 4
const SHARED_CREDITS_LINE: String = "Everyone here spends the same shared credits."
## [PLACEHOLDER] The bed button's second press, alone. The actions menu has the same verb (EndDayPage).
const BED_AGAIN: String = "PRESS AGAIN TO END THE DAY"
## [PLACEHOLDER] Said when the public address could not be looked up.
const PUBLIC_HOW_TO: String = "search \"what is my IP\""
## [PLACEHOLDER] Said to a host or a player on their own: the title screen is reached by quitting.
const JOIN_LINE: String = "To join a friend's farm instead, use SAVE AND QUIT, then start the game again and choose %s on the title screen."

## Set before it is added: the line at the top is made readable on a small window.
var readable_when_small: bool = false

var _strip: Label
var _panel: Control
## What hosting or being a guest means now, with the addresses while hosting.
var _about: Label
## Who is on the farm, in a card that shows only in co-op.
var _who: Label
## What the bed button does, and what it last said.
var _night: Label
## In the header: alone, hosting, a guest, or no farm open.
var _state_chip: PanelContainer
var _action: Button
var _bed: Button
## Only while the game is played together on this PC (TwoScreens).
var _swap: Button
var _close_button: Button
var _addresses: PackedStringArray = []
var _problem: String = ""
## The host's public address, looked up once after HOST THIS FARM and shown only in
## this panel: never logged, saved or sent to a peer. "" until found or on failure.
var _public_ip: String = ""
## Bumped when hosting stops, so a lookup still running then is ignored.
var _lookup_id: int = 0
## Returns the public address as text ("" on any failure). Tests swap it for a stub.
var public_ip_fetcher: Callable = Callable()
## What the bed button last said, shown as its own line.
var _bed_note: String = ""
## Alone the bed button ends the day at once, so it is pressed twice: true after the first.
var _bed_armed: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip = ScopeTheme.label("", STRIP_INK, STRIP_WORDS)
	if readable_when_small:
		_strip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_strip.offset_top = STRIP_TOP
	_strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_strip)
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	## Only the panel counts as a modal, not the always-shown strip.
	_panel.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(_panel)
	var shell: FieldPanel = FieldPanel.build(_panel, "CO-OP", PANEL_WIDTH, false, &"heart", PaperTheme.PEACH)
	_state_chip = FieldPanel.chip()
	_state_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shell.header.add_child(_state_chip)
	_about = ScopeTheme.label("", TEXT, FieldPanel.BODY)
	var about: VBoxContainer = FieldPanel.card(shell.body)
	PaperTheme.paint(about, PaperTheme.BLUE)
	about.add_child(_about)
	var below: HBoxContainer = FieldPanel.side_by_side(shell.body)
	var here: VBoxContainer = FieldPanel.card(below)
	PaperTheme.paint(here, PaperTheme.PEACH)
	here.add_child(PaperTheme.heading("WHO IS HERE", &"hand", PaperTheme.PEACH)) # [PLACEHOLDER]
	_who = ScopeTheme.label("", TEXT, FieldPanel.BODY)
	here.add_child(_who)
	(here.get_parent() as Control).size_flags_stretch_ratio = 1.4
	var bed: VBoxContainer = FieldPanel.card(below)
	PaperTheme.paint(bed, PaperTheme.LILAC)
	bed.add_child(PaperTheme.heading("THE NIGHT", &"moon", PaperTheme.LILAC)) # [PLACEHOLDER]
	_night = ScopeTheme.label("", TEXT, FieldPanel.BODY)
	bed.add_child(_night)
	_bed = shell.key("", _on_bed)
	_bed.focus_exited.connect(func() -> void: _bed_armed = false)
	_swap = shell.key(TwoScreens.SWAP_BUTTON, _on_swap)
	_action = shell.key("", _on_action)
	_close_button = shell.close_key("CLOSE  (%s or %s)" % [Controls.key_label(&"open_coop"), Controls.key_label(&"ui_cancel")], _panel.hide)
	_panel.hide()


## How far down the line at the top reaches. 0 while it says nothing.
func strip_bottom() -> float:
	return 0.0 if _strip.text == "" else STRIP_TOP + _strip.get_combined_minimum_size().y


## The rover this screen is with: in the tunnels, the one below (a console's field rover too).
func _rover_here() -> String:
	var scene: Node = get_tree().current_scene
	if scene != null and SceneSwitcher.is_zone_scene(scene.scene_file_path):
		return GameState.TUNNEL_ROVER
	return GameState.rover_here(GameState.local_player_id)


func _process(_delta: float) -> void:
	_strip.text = strip_text(CoopSession.players, GameState.local_player_id, CoopSession.is_hosting(), CoopSync.is_too_big(), CoopBeds.in_bed, CoopRovers.driver(_rover_here()))
	if readable_when_small:
		var points: int = ceili(SMALL_WORDS / PhoneZoom.pixels()) if PhoneZoom.is_small() else STRIP_WORDS
		_strip.add_theme_font_size_override(&"font_size", points)
	if _panel.visible:
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var toggled: bool = event.is_action_pressed(&"open_coop")
	if not _panel.visible:
		# Not over another panel (the controls guide, a minigame, ...).
		if toggled and not QuestsUI.other_panel_open(get_tree(), _panel):
			get_viewport().set_input_as_handled()
			open()
		return
	if toggled or event.is_action_pressed(&"ui_cancel"):
		_panel.hide()
	# As in SkillsUI: no key press reaches the farm behind the panel.
	if key != null or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	_problem = ""
	_bed_note = ""
	_bed_armed = false
	_addresses = local_addresses()
	_refresh()
	_panel.show()
	_close_button.grab_focus()


func _refresh() -> void:
	var about: String = ""
	if FarmCommands.guest:
		_action.text = "LEAVE THIS FARM"
		about = "You are on a friend's farm. It is saved on the host's PC, not on this one."
		FieldPanel.set_chip(_state_chip, "GUEST", PaperTheme.BLUE) # [PLACEHOLDER], as the other three
	elif CoopSession.is_hosting():
		_action.text = "STOP HOSTING"
		about = host_text(CoopSession.port(), _addresses, _public_ip)
		FieldPanel.set_chip(_state_chip, "HOSTING", PaperTheme.GREEN)
	else:
		_action.text = "HOST THIS FARM"
		about = _problem if _problem != "" else "Hosting lets friends join this farm while you play. Anyone who knows your address can join, so share it only with friends."
		FieldPanel.set_chip(_state_chip, "ON YOUR OWN" if SaveGame.farm_open else "NO FARM OPEN", NotebookPaper.PAPER_EDGE)
	_swap.visible = TwoScreens.is_on()
	if TwoScreens.is_on():
		about = TwoScreens.ABOUT_SECOND if TwoScreens.second else TwoScreens.ABOUT_FIRST
		if _problem != "":
			about += "\n\n" + _problem
	elif not FarmCommands.guest:
		about += "\n\n" + JOIN_LINE % JOIN_BUTTON
	_say(_about, about)
	var together: bool = FarmCommands.guest or CoopSession.is_hosting()
	(_who.get_parent().get_parent() as Control).visible = together
	if together:
		_say(_who, players_text(CoopSession.players, GameState.local_player_id, GameState.player_places, true, GameState, _rover_here())
			+ "\n" + SHARED_CREDITS_LINE)
	_bed.text = "GET UP" if GameState.local_player_id in CoopBeds.in_bed else (BED_AGAIN if _bed_armed else "GO TO BED")
	var here: String = CoopBeds.here_refusal()
	_bed.disabled = here != "" and not GameState.local_player_id in CoopBeds.in_bed
	var night: String = bed_text(FarmCommands.guest or CoopBeds.together(), CoopSession.is_hosting())
	if _bed.disabled:
		night += " " + here
	if _bed_note != "":
		night += "\n\n" + _bed_note
	_say(_night, night)
	# Hosting is what an only player comes here for. Stopping and leaving are not to be urged.
	FieldPanel.set_primary(_action, not together)
	# A farm run on its own, not from the title menu, is nobody's to share.
	_action.disabled = not FarmCommands.guest and not SaveGame.farm_open


## The panel looks again every frame: only new words are set.
static func _say(label: Label, words: String) -> void:
	if label.text != words:
		label.text = words


func _on_bed() -> void:
	if GameState.local_player_id in CoopBeds.in_bed:
		_bed_note = str(await FarmCommands.request(&"get_up"))
	elif not _bed_armed and not FarmCommands.guest and not CoopBeds.together():
		_bed_armed = true
	else:
		_bed_armed = false
		_bed_note = str(await FarmCommands.request(&"go_to_bed"))
	if _panel.visible:
		_refresh()


func _on_swap() -> void:
	_problem = TwoScreens.swap()
	_refresh()


func _on_action() -> void:
	_problem = ""
	if FarmCommands.guest:
		_panel.hide()
		CoopScenes.leave_farm()
		return
	if CoopSession.is_hosting():
		CoopSession.leave()
		_public_ip = ""
		_lookup_id += 1
	else:
		_problem = CoopSession.host()
		if _problem == "" and CoopSession.is_hosting():
			_lookup_id += 1
			_look_up_public_ip(_lookup_id)
	_refresh()


## One plain HTTPS GET, only now that the host chose to host; the answer is shown in this panel only.
func _look_up_public_ip(lookup_id: int) -> void:
	var fetch: Callable = public_ip_fetcher if public_ip_fetcher.is_valid() else _fetch_public_ip
	var found: String = parse_public_ip(str(await fetch.call()))
	if _accept_public_ip(found, lookup_id, CoopSession.is_hosting()) and is_inside_tree():
		_refresh()


## Keeps the answer only while hosting, and only for the lookup that is still current.
func _accept_public_ip(found: String, lookup_id: int, hosting: bool) -> bool:
	if found == "" or not hosting or lookup_id != _lookup_id:
		return false
	_public_ip = found
	return true


func _fetch_public_ip() -> String:
	var request := HTTPRequest.new()
	request.timeout = PUBLIC_IP_TIMEOUT_S
	request.max_redirects = 0
	request.body_size_limit = 64
	request.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(request)
	if request.request(PUBLIC_IP_URL) != OK:
		request.queue_free()
		return ""
	var done: Array = await request.request_completed
	request.queue_free()
	if int(done[0]) != HTTPRequest.RESULT_SUCCESS or int(done[1]) != 200:
		return ""
	return (done[3] as PackedByteArray).get_string_from_utf8()


## What to call a player: the name on their character screen (GameState.player_loadouts,
## which the farm already keeps and sends), or PLAYER 2 while they have none. It is only
## ever for show: everything else goes by the id. It was typed by someone else, so it is
## cleaned again here, and callers pass it to a format as a value, never as the format.
static func player_name(player_id: String, farm: Node = GameState) -> String:
	var number: String = player_id.replace("_", " ").to_upper()
	var chosen: String = _chosen_name(player_id, farm)
	# "Player 1" typed by player 3 would point at someone else.
	if chosen == "" or (chosen.to_upper().begins_with("PLAYER") and chosen.substr(6).replace("_", " ").strip_edges().is_valid_int()):
		return number
	for other: String in CoopSession.players:
		if other != player_id and _chosen_name(other, farm).nocasecmp_to(chosen) == 0:
			return "%s (%s)" % [chosen, player_id.get_slice("_", 1)]
	return chosen


static func _chosen_name(player_id: String, farm: Node) -> String:
	var kept: Variant = farm.player_loadouts.get(player_id)
	return Loadout.clean_name(kept.get("name", "")) if kept is Dictionary else ""


## The line at the top of the screen; "" when playing alone.
static func strip_text(players: Array[String], own_id: String, hosting: bool, too_big: bool, in_bed: Array[String] = [], driver: String = "") -> String:
	if players.is_empty():
		return ""
	if hosting and too_big and in_bed.is_empty():
		return "CO-OP  THIS FARM IS TOO BIG TO SEND, SO YOUR FRIEND CAN'T PLAY ON IT"
	if players.size() == 1:
		return "CO-OP  WAITING FOR FRIENDS  (%s)" % Controls.prompt(&"open_coop")
	if not in_bed.is_empty():
		var up: PackedStringArray = []
		for player_id: String in players:
			if not player_id in in_bed:
				up.append(player_name(player_id).to_upper())
		return "CO-OP  %d OF %d IN BED, STILL UP: %s  (%s)" % [players.size() - up.size(), players.size(), ", ".join(up), Controls.prompt(&"open_coop")]
	var driving: String = ", %s IS DRIVING" % player_name(driver).to_upper() if driver in players and driver != own_id else ""
	return "CO-OP  %d PLAYERS, YOU ARE %s%s  (%s)" % [players.size(), player_name(own_id).to_upper(), driving, Controls.prompt(&"open_coop")]


## The host is first. With `show_places`, each line also says where that player is
## (`places`: player -> [place, depth], GameState.player_places), in the same
## capitals; a player not in it is on the farm.
static func players_text(players: Array[String], own_id: String, places: Dictionary = {}, show_places: bool = false, farm: Node = GameState, own_rover: String = "") -> String:
	var lines: PackedStringArray = []
	for index: int in players.size():
		var line: String = player_name(players[index], farm if farm != null else GameState).to_upper()
		if farm != null:
			var title: String = Cosmetics.player_title(farm, players[index])
			if title != "":
				line += "  " + title.to_upper()
		if index == 0:
			line += "  HOST"
		if players[index] == own_id:
			line += "  YOU"
			if own_rover != "":
				line += "  " + player_name(own_rover)
		if show_places:
			var at: Array = places.get(players[index], [ZonePresence.DEFAULT_PLACE, 0])
			line += "  " + ZonePresence.label(str(at[0]), int(at[1])).to_upper()
		lines.append(line)
	return "\n".join(lines)


static func host_text(port: int, addresses: PackedStringArray, public_ip: String = "") -> String:
	var lines: PackedStringArray = []
	if addresses.is_empty():
		lines.append("Hosting on UDP port %d. This PC is on no network that friends could join." % port)
	else:
		lines.append("Hosting on UDP port %d. Friends on your network join one of these, best first:" % port)
		var ordered: Array[String] = []
		ordered.assign(addresses)
		ordered.sort_custom(func(a: String, b: String) -> bool: return address_rank(a) < address_rank(b) or (address_rank(a) == address_rank(b) and a < b))
		for address: String in ordered.slice(0, MAX_ADDRESS_LINES):
			lines.append("    %s  (%s)" % [address, address_label(address)])
		if ordered.size() > MAX_ADDRESS_LINES:
			lines.append("    and %d more" % (ordered.size() - MAX_ADDRESS_LINES))
	if public_ip != "":
		lines.append("Internet friends join %s, with port %d forwarded on your router." % [public_ip, port])
	else:
		lines.append("Internet friends: your public address (%s), port %d forwarded." % [PUBLIC_HOW_TO, port])
	return "\n".join(lines)


## What kind of network an address belongs to, by its range: a home or office LAN,
## a VPN (Tailscale and the like), or a virtual adapter (VM, WSL, Docker) no friend can reach.
static func address_label(address: String) -> String:
	var parts: PackedStringArray = address.split(".")
	if parts.size() != 4:
		return "other"
	var a: int = int(parts[0])
	var b: int = int(parts[1])
	if a == 100 and b >= 64 and b <= 127:
		return "VPN, only for friends on the same VPN"
	if (a == 172 and b >= 16 and b <= 31) or (a == 192 and b == 168 and (int(parts[2]) == 56 or int(parts[2]) == 99)):
		return "probably a virtual adapter (VM, WSL, Docker)"
	if a == 10 or (a == 192 and b == 168):
		return "local network"
	return "other"


## Lower is listed first: the local network, then everything else, virtual adapters last.
static func address_rank(address: String) -> int:
	var label: String = address_label(address)
	if label == "local network":
		return 0
	return 2 if "virtual" in label else 1


## What the bed button does. Before anyone joins the rule is not in force yet, but it will be.
static func bed_text(together: bool, hosting: bool) -> String:
	if together:
		return "The day ends when everyone is in bed, and waits at 06:00 for anyone still up."
	if hosting:
		return "GO TO BED ends the day now. Once friends join, it waits for everyone to be in bed."
	return "GO TO BED ends the day. In co-op the day ends when everyone is in bed."


## The address in a lookup answer, or "" if the text is anything else.
static func parse_public_ip(body: String) -> String:
	var text: String = body.strip_edges()
	var parts: PackedStringArray = text.split(".")
	if parts.size() != 4 or not text.is_valid_ip_address():
		return ""
	for part: String in parts:
		if not part.is_valid_int() or part.length() > 3:
			return ""
	var a: int = int(parts[0])
	var b: int = int(parts[1])
	var c: int = int(parts[2])
	if address_label(text) != "other" or a == 0 or a == 127 or a >= 224 or (a == 169 and b == 254):
		return ""
	if (a == 198 and (b == 18 or b == 19)) or (a == 192 and ((b == 0 and (c == 0 or c == 2)) or (b == 88 and c == 99))):
		return ""
	if (a == 198 and b == 51 and c == 100) or (a == 203 and b == 0 and c == 113):
		return ""
	return text


## This PC's addresses on its own networks.
static func local_addresses() -> PackedStringArray:
	var found: PackedStringArray = []
	for address: String in IP.get_local_addresses():
		if not ":" in address and not address.begins_with("127.") and not address.begins_with("169.254."):
			found.append(address)
	return found
