extends Node
## Opens the farm when a guest's copy of it comes, and the title menu when the
## guest is out. Autoloaded as `CoopScenes`.

const ENDED: String = "The host closed the farm or the connection was lost."
## [PLACEHOLDER] Said on the way back in after a gap in the line.
const GOING_BACK_IN: String = "The connection dropped for a moment. Joining again."
## Said on everyone's screen, the newcomer's own apart [PLACEHOLDER].
const JOINED_LINE: String = "%s joined."
const LEFT_LINE: String = "%s left."
## How long the join line waits for the newcomer's name [PLACEHOLDER].
const JOIN_NAME_WAIT_S: float = 2.0

## Join lines waiting for a name: player -> what says it now.
var _joining: Dictionary = {}
var _note: String = ""
## On the way to the title menu.
var _leaving: bool = false
## Guest: where the farm this player is on is hosted, and, once cut off from it, the
## way back. Kept only while the game runs.
var _farm_address: String = ""
var _way_back: String = ""


## A guest's report of its place is tried again this many times when the host
## gave no answer, 0.3 s apart [PLACEHOLDER].
const REPORT_TRIES: int = 5
const REPORT_WAIT_S: float = 0.3

## Only tests set others.
var session: Node
var farm: Node
## Tests can stand in for a swap, the current scene and opening the farm.
var switcher: Node = SceneSwitcher
var scene_at: Callable = Callable()
var go_to_farm: Callable = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	CoopSync.farm_ready.connect(func() -> void: SceneSwitcher.go_to(SceneSwitcher.FARM_SCENE))
	CoopSync.stopped.connect(func(text: String) -> void: _note = text)
	CoopSession.lost.connect(_on_lost)
	SceneSwitcher.scene_swapped.connect(report_scene)
	start(CoopSession, GameState)
	add_child(HostWaitSign.new(CoopSession))


func start(with_session: Node, with_farm: Node) -> void:
	session = with_session
	farm = with_farm
	# The host forgets a player who leaves or drops (zones doc section 12.3).
	session.player_left.connect(farm.forget_place)
	session.player_joined.connect(_say_joined)
	session.player_left.connect(_say_left)
	# Guest: the host's 02:00 recall of this player (zones doc section 6.1).
	session.recalled.connect(_on_recalled)


## Who came or went, as a line on this screen only.
func _say(player_id: String, line: String) -> void:
	farm.phone_message.emit(line % CoopUI.player_name(player_id, farm))


## Says who joined. A newcomer's name reaches the farm a moment after they do, so when it
## is not known yet this waits for it (JOIN_NAME_WAIT_S at most) and says PLAYER n only then.
func _say_joined(player_id: String) -> void:
	if _name_known(player_id):
		_say(player_id, JOINED_LINE)
		return
	var held: Array = [true, Callable()]  # still waiting, and the listener to drop
	var say: Callable = func(leaving: bool) -> void:
		if not held[0]:
			return
		held[0] = false
		_joining.erase(player_id)
		if farm.loadouts_changed.is_connected(held[1]):
			farm.loadouts_changed.disconnect(held[1])
		if leaving or session.players.has(player_id):  # co-op may have closed meanwhile
			_say(player_id, JOINED_LINE)
	held[1] = func() -> void:
		if _name_known(player_id):
			say.call(false)
	farm.loadouts_changed.connect(held[1])
	_joining[player_id] = say
	if is_inside_tree():
		get_tree().create_timer(JOIN_NAME_WAIT_S).timeout.connect(say.bind(false))


## Says who left; a join still waiting for its name is said first, so the two lines keep their order.
func _say_left(player_id: String) -> void:
	if _joining.has(player_id):
		(_joining[player_id] as Callable).call(true)
	_say(player_id, LEFT_LINE)


## True once the player has picked a name that is shown (not the PLAYER n stand-in).
func _name_known(player_id: String) -> bool:
	return CoopUI.player_name(player_id, farm) != player_id.replace("_", " ").to_upper()


## This screen's player is in the place `path` is (nothing is said for a menu).
## On the host it is set at once; a guest tells the host, which checks it.
func report_scene(path: String) -> void:
	await ZonePresence.report_scene(path, get_tree(), REPORT_TRIES, REPORT_WAIT_S)


## Cancel a crossing even if the host acknowledged the source before it started.
func confirm_source(path: String) -> void:
	if not ZonePresence._sending:
		ZonePresence.forget_acknowledged()
	report_scene(path)


## The walk scene is shared by farm rooms and crawlspaces. A hatch back into a rover zone puts
## this screen below for the recall, and so does a room behind such a crawl, as the brick town is.
func below_for_recall() -> bool:
	var path: String = _scene_path()
	if path == WalkAreaScene.SCENE_PATH:
		var area: WalkArea = WalkArea.get_area(WalkAreaScene.area_id)
		if area == null:
			return false
		return SceneSwitcher.is_zone_scene(area.exit_scene) or ElevatorRooms.has(area.id) \
				or GameState._is_zone_place(SideRooms.place_of(area.id))
	return SceneSwitcher.is_zone_scene(path)


## The rescue replaces the trip back through the hatch.
func clear_recall_return() -> void:
	if _scene_path() == WalkAreaScene.SCENE_PATH:
		ZoneDepth.arrive_pending = false
		ZoneDepth.arrive_from = ""


## Guest: the host says the recall warns this player, or carries them out. The words
## and the cost are the host's; this screen only shows the warning and leaves the zone
## for the farm, where the host already has them in bed (the clock says so).
func _on_recalled(step: String) -> void:
	if step == TunnelRecall.WARN:
		await _swap_done()
		if below_for_recall():
			farm.phone_message.emit(TunnelRecall.text("warn_text"))
	elif step == TunnelRecall.RESCUE:
		_carry_out_here()


## A swap in progress may be on its way into the zone, so it is waited for first.
func _carry_out_here() -> void:
	await _swap_done()
	if below_for_recall():
		clear_recall_return()
		if go_to_farm.is_valid():
			go_to_farm.call()
		else:
			SceneSwitcher.go_to(SceneSwitcher.FARM_SCENE)


func _swap_done() -> void:
	while switcher.is_busy():
		await switcher.swap_finished


func _scene_path() -> String:
	if scene_at.is_valid():
		return str(scene_at.call())
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	return scene.scene_file_path if scene != null else ""


func _process(_delta: float) -> void:
	if session.is_press_stuck() and _can_go_back_in():
		go_back_in()


## Guest: leaves and asks to be let in again at once, by the title menu's way back. The press that waits
## gets no answer, and nobody presses it again: the host may have done it.
func go_back_in() -> void:
	_note = GOING_BACK_IN
	_way_back = _farm_address
	session.hang_up()


## Only where leaving costs next to nothing: on the farm or in the dome. The host forgets where a player
## was who leaves (GameState.forget_place), so from a cave or a moon they would lose the trip, from their
## bed the night, with the sealed drum aboard the haul, and a passenger would be put out, them or their own.
func _can_go_back_in() -> bool:
	var me: String = farm.local_player_id
	var rover: String = farm.rover_for(me)
	if _leaving or _farm_address == "" or SceneSwitcher.is_busy() or me in CoopBeds.in_bed or farm.shuttle_trips.has(me):
		return false
	if farm.marmalade_state.get("drum_at", "") == rover or not CoopWalkers.passengers_of(rover).is_empty() or CoopWalkers.is_riding(me):
		return false
	match _scene_path():
		SceneSwitcher.FARM_SCENE:
			return farm.place_of(me) == ZonePresence.FARM
		SceneSwitcher.DOME_SCENE:
			# With the rover out on a trip, this player may be on it still.
			return farm.place_of(me) == ZonePresence.DOME and farm.rover_zone == ""
	return false


func _on_lost() -> void:
	_note_lost()
	leave_farm()


func _note_lost() -> void:
	if _note == "" and not _leaving:
		_note = ENDED
		# Not after leaving, nor when the farm could not be shown: it would not be now.
		_way_back = _farm_address


## Guest: out of the host's farm. The title menu ends the session, so the copy
## stays locked until its scene is gone.
func leave_farm() -> void:
	if _leaving:
		return
	_leaving = true
	SceneSwitcher.go_to(SceneSwitcher.TITLE_SCENE)


## Guest: the host at `address` let this player in.
func joined_at(address: String) -> void:
	_farm_address = address


## The address of the farm this player was cut off from, once; "" after leaving it.
func take_way_back() -> String:
	var address: String = _way_back
	_way_back = ""
	_farm_address = ""
	return address


## Why the last farm was left, once; "" when the player chose to.
func take_note() -> String:
	var note: String = _note
	_note = ""
	_leaving = false
	return note
