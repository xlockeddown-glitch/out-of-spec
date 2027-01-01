extends Control
## Keep the warning and the host's reply on one card. Closing before play costs nothing.

const ZERO: PackedScene = preload("res://ui/minigames/set_the_zero.tscn")
const TORQUE: PackedScene = preload("res://ui/minigames/torque_to_spec.tscn")
## What Esc/Skip does in the round, shown under it.
const FIRST_SKIP: String = "Esc/Skip gives Standard."
const PAID_SKIP: String = "Esc/Skip keeps your grade and uses up the try."

var rover_id: String
var robot_id: String
var play: Callable
var game: Control
var line: Label
var proceed: Button
var close: Button
var busy: bool = false
var _buying: bool = false
var _hold_until: int = 0
var _blocked_before: bool
## What the page showed last (snapshot), so a change made by another player shows.
var seen: Array = []


func _ready() -> void:
	_blocked_before = RoverController.input_blocked
	var joints: bool = robot_id != ""
	name = "RobotSetup" if joints else "TractorSetup"
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell: FieldPanel = FieldPanel.build(self, "JOINT SETUP" if joints else "WHEEL SETUP", 780.0, true,
		&"wrench" if joints else &"wheel", PaperTheme.LILAC if joints else PaperTheme.GREEN)
	PaperTheme.paint(shell.body, PaperTheme.LILAC if joints else PaperTheme.GREEN)
	line = ScopeTheme.label("First setup grades your %s. Skip for Standard. Below the top grade you can pay for one retry." % ("robot" if joints else "tractor"), PaperTheme.INK, 26)
	shell.body.add_child(line)
	proceed = shell.key("SET UP", _start)
	var record: Dictionary = GameState.robots.get(robot_id, {}) if joints else GameState.rover_grades.get(rover_id, {})
	if record.get("overhaul") == "pending":
		_paid()
	elif record.has("first_grade"):
		_buying = true
		line.text = "%s. One more setup? You keep the better grade." % record.first_grade
		proceed.text = "PAY %s CR" % SP811.integer(DriftingSensor.overhaul_cost())
	elif MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		proceed.text = "SKIP FOR STANDARD"
	close = shell.close_key("CLOSE", _leave)
	close.grab_focus()
	seen = snapshot()
	GameState.farm_loaded.connect(queue_free)


## The grade and overhaul state this page is built on.
func snapshot() -> Array:
	var record: Dictionary = GameState.robots.get(robot_id, {}) if robot_id != "" else GameState.rover_grades.get(rover_id, {})
	return [record.get("first_grade", ""), record.get("overhaul", "")]


func _exit_tree() -> void:
	# Loading a book can tear down a round before its finished signal.
	if busy:
		RoverController.input_blocked = _blocked_before


func _unhandled_input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel"):
		_leave()


func _leave() -> void:
	if not busy and Time.get_ticks_msec() >= _hold_until:
		queue_free()


func _paid() -> void:
	_buying = false
	if MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		line.text = "Skip uses your only retry. Close and turn games on to try for a better grade."
		proceed.text = "Use up retry and keep grade"
	else:
		line.text = "Overhaul paid. Your next setup keeps the better grade."
		proceed.text = "SET UP"


func _start() -> void:
	if busy or is_queued_for_deletion() or not proceed.visible or Time.get_ticks_msec() < _hold_until:
		return
	busy = true
	proceed.hide()
	close.disabled = true
	if _buying:
		var problem: String
		if robot_id != "":
			problem = await FarmCommands.request(&"overhaul_robot", [robot_id])
		else:
			problem = await FarmCommands.request(&"overhaul_tractor", [rover_id])
		if not is_inside_tree() or is_queued_for_deletion():
			return
		if problem.is_empty():
			_paid()
			proceed.show()
		else:
			line.text = problem
		_done()
		return
	var args: Array = [robot_id if robot_id != "" else rover_id]
	var record: Dictionary = GameState.robots.get(robot_id, {}) if robot_id != "" else GameState.rover_grades.get(rover_id, {})
	var paid: bool = record.get("overhaul") == "pending"
	if MinigameSettings.mode() != MinigameSettings.Mode.OFF:
		game = (TORQUE if robot_id != "" else ZERO).instantiate()
		game.set(&"setup_hint", PAID_SKIP if paid else FIRST_SKIP)
		add_child(game)
		var result: Array = await play.call(game)
		if not is_inside_tree() or is_queued_for_deletion():
			return
		if result.is_empty():
			queue_free()
			return
		args.append_array(result)
	var answer: Dictionary
	if robot_id != "":
		answer = await FarmCommands.request(&"setup_robot", args)
	else:
		answer = await FarmCommands.request(&"setup_tractor", args)
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if answer.get("ok", false):
		line.add_theme_color_override(&"font_color", PaperTheme.ink_of(MinigameScore.grade_color(answer.unit_grade)))
		line.text = MinigameScore.reveal(answer, "No more squeaks!" if robot_id != "" else "Ready to roll!")
	else:
		line.text = answer.reason
	_done()


func _done() -> void:
	busy = false
	_hold_until = Time.get_ticks_msec() + ElevatorChoiceUI.HOLD_MS
	close.disabled = false
	close.grab_focus()
	seen = snapshot()
