class_name ChapterWatch
extends Node
## Waits for a quiet moment on the farm or in the dome, then opens the latest
## unseen open story chapter card and marks unseen open chapters seen.

const QUIET_S: float = 2.0
const SEEN_S: float = 1.0
const MOVE_LIMIT_M: float = 0.05

## Never opens cards on its own in headless runs, captures or --playtest.
static var by_itself: bool = _default_by_itself()

## Test seam to exercise dome input-reset rules without loading the dome scene.
var force_dome: bool = false

var _quiet_s: float = 0.0
var _quiet_spot: Vector3 = Vector3.INF
var _last_player_id: String = ""
var _card: ChapterCard
var _pending_ids: Array[String] = []
var _card_s: float = 0.0
var _marked_current: bool = false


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
	_last_player_id = GameState.local_player_id
	GameState.farm_loaded.connect(_on_farm_changed)
	GameState.world_seed_changed.connect(_on_farm_changed)


func _on_farm_changed() -> void:
	_reset_quiet()
	QuestSeen.reset()


func _reset_quiet() -> void:
	_quiet_s = 0.0
	_quiet_spot = Vector3.INF


func _in_dome() -> bool:
	if force_dome:
		return true
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	return scene != null and scene.scene_file_path == SceneSwitcher.DOME_SCENE


func _input(event: InputEvent) -> void:
	if not _in_dome() or _card != null:
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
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
	step(delta)


func step(delta: float) -> void:
	if _card != null:
		_card_s += maxf(delta, 0.0)
		if not _marked_current and _card_s >= SEEN_S:
			QuestSeen.mark_chapters(_pending_ids)
			_marked_current = true
		return
	if not by_itself:
		_reset_quiet()
		return
	if GameState.local_player_id != _last_player_id:
		_last_player_id = GameState.local_player_id
		_reset_quiet()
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
	_pending_ids = unseen
	_card_s = 0.0
	_marked_current = false
	card.closed.connect(_on_card_closed)


func _on_card_closed() -> void:
	var card: ChapterCard = _card
	var ids: Array[String] = _pending_ids
	var already: bool = _marked_current
	var held_s: float = _card_s
	_card = null
	_pending_ids = []
	_card_s = 0.0
	_marked_current = false
	_reset_quiet()
	if not already and card != null and (card.closed_by_player or held_s >= SEEN_S):
		QuestSeen.mark_chapters(ids)
