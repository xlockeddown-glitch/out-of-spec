class_name ChapterWatch
extends Node
## Waits for a quiet moment on the farm or in the dome, then opens the latest
## unseen open story chapter card and marks unseen open chapters seen.

const QUIET_S: float = 2.0
const SEEN_S: float = 1.0
const MOVE_LIMIT_M: float = 0.05

## Never opens cards on its own in headless runs, captures or --playtest.
## Asked at the first use, when the main loop and SaveGame are there; a test sets it.
static var by_itself: bool:
	get:
		if not _by_itself_known:
			by_itself = _default_by_itself()
			_by_itself_known = true
		return by_itself
	set(value):
		_by_itself_known = true
		by_itself = value
static var _by_itself_known: bool = false

var _quiet_s: float = 0.0
var _quiet_spot: Vector3 = Vector3.INF
var _card: ChapterCard
var _pending_ids: Array[String] = []
var _card_s: float = 0.0
var _marked_current: bool = false
## The farm and player the open card is for, as QuestSeen keys them.
var _whose: String = ""
## Another panel opened over the card and closes after it: that one remembers input_blocked as the
## card had it, so nobody would give it back.
var _owes_input: bool = false


static func _default_by_itself() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var loop: MainLoop = Engine.get_main_loop()
	if loop != null and loop.get_script() != null:
		return false
	if SaveGame != null and SaveGame.playtest():
		return false
	return true


func _ready() -> void:
	_whose = QuestSeen.chapter_key("")
	GameState.farm_loaded.connect(_on_farm_changed)
	GameState.world_seed_changed.connect(_on_farm_changed)


func _exit_tree() -> void:
	if _owes_input:
		RoverController.input_blocked = false


func _on_farm_changed() -> void:
	_reset_quiet()
	QuestSeen.forget()


func _reset_quiet() -> void:
	_quiet_s = 0.0
	_quiet_spot = Vector3.INF


func _in_dome() -> bool:
	return SceneSwitcher._scene_path_now() == SceneSwitcher.DOME_SCENE


func _input(event: InputEvent) -> void:
	if is_instance_valid(_card) or not _in_dome():
		return
	if event is InputEventJoypadMotion:
		# The left stick walks the pointer; under this it is only at rest.
		if absf((event as InputEventJoypadMotion).axis_value) >= DomePadPointer.STICK_REST:
			_reset_quiet()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		if event.is_pressed() and not event.is_echo():
			_reset_quiet()


## Returns the name of the first thing blocking a chapter card, or "" when clear.
func blocker() -> String:
	if not is_inside_tree():
		return "not_in_tree"
	if GameState.sensors.is_empty():
		return "no_farm"
	if FarmCommands.guest and not CoopSync.has_farm():
		return "guest_sync"
	if SceneSwitcher.swap_pending():
		return "swap_pending"
	if get_tree().paused:
		return "paused"
	if RoverController.input_blocked:
		return "input_blocked"
	if QuestsUI.other_panel_open(get_tree()):
		return "panel_open"
	if PlaytestNotes.is_typing():
		return "typing_note"
	if GameState.local_player_id in CoopBeds.in_bed:
		return "in_bed"
	var hour: float = GameClock.get_hour()
	if hour >= 1.0 and hour < 6.0:
		return "late_hour"
	if not _in_dome():
		# The export rocket is a show of its own, and it opens the last chapter.
		var pad := get_tree().get_first_node_in_group(PadShuttle.GROUP) as PadShuttle
		if pad != null and pad.is_launching():
			return "launching"
		var pose: Array = CoopWalkers.pose_of(GameState.local_player_id)
		if pose.is_empty():
			return "in_rover"
		if absf(float(pose[4])) >= CoopWalkers.STOPPED_MPS:
			return "walking"
		var spot := Vector3(float(pose[0]), float(pose[1]), float(pose[2]))
		if _quiet_spot.is_finite() and spot.distance_to(_quiet_spot) > MOVE_LIMIT_M:
			return "moved"
	return ""


func _process(delta: float) -> void:
	# As the card counts: one long frame is not a quiet moment, nor a card that was looked at.
	step(minf(delta, ChapterCard.MAX_FRAME_S))


func step(delta: float) -> void:
	if _owes_input:
		_owes_input = QuestsUI.other_panel_open(get_tree())
		RoverController.input_blocked = _owes_input
	var whose: String = QuestSeen.chapter_key("")
	if is_instance_valid(_card):
		if whose != _whose:
			_card.close()
			return
		_card_s += maxf(delta, 0.0)
		if not _marked_current and _card_s >= SEEN_S:
			QuestSeen.mark_chapters(_pending_ids)
			_marked_current = true
		return
	if whose != _whose:
		_whose = whose
		_reset_quiet()
	if not by_itself:
		_reset_quiet()
		return
	if blocker() != "":
		_reset_quiet()
		return
	if _quiet_s == 0.0 and not _in_dome():
		var pose: Array = CoopWalkers.pose_of(GameState.local_player_id)
		_quiet_spot = Vector3(float(pose[0]), float(pose[1]), float(pose[2]))
	_quiet_s += maxf(delta, 0.0)
	if _quiet_s < QUIET_S:
		return
	var unseen: Array[String] = []
	for id: String in StoryChapters.open_ids(GameState):
		if not QuestSeen.chapter_seen(id):
			unseen.append(id)
	if unseen.is_empty():
		return
	var show_id: String = unseen[unseen.size() - 1]
	var card: ChapterCard = ChapterCard.open_for(self, show_id)
	if card == null:
		_reset_quiet()
		return
	_card = card
	_reset_quiet()
	_pending_ids = unseen
	_card_s = 0.0
	_marked_current = false
	card.closed.connect(_on_card_closed)


func _on_card_closed() -> void:
	if _card.closed_by_player and not _marked_current and QuestSeen.chapter_key("") == _whose:
		QuestSeen.mark_chapters(_pending_ids)
	_owes_input = QuestsUI.other_panel_open(get_tree(), _card.shade())
	_card = null
	_reset_quiet()
