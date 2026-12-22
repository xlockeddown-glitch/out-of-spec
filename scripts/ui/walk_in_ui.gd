class_name WalkInUI
extends CertaintyUI
## The card of whoever stands at the airlock while the colony is wonky (CollapseCase): what they say,
## what they carry, and take it or not. It shows only the shared state, so a guest sees the same card.


## The day of the person on the card.
var _day: int = 0


## True if the card is open now.
static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree() or CollapseCase.at_door(GameState).is_empty():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) == null and not QuestsUI.other_panel_open(tree):
		var scene: Node = tree.current_scene if tree.current_scene != null else from
		scene.add_child(WalkInUI.new())
	return true


func _title() -> String:
	return line("door_title")


func _footer_keys() -> Array[String]:
	return ["close"]


func _build_page(_stage: String) -> void:
	var here: Dictionary = CollapseCase.at_door(GameState)
	_day = int(here.get("day", 0))
	if here.is_empty():
		_text(_card(_page, line("door_title")), line("door_nobody"), BODY)
		return
	var card: VBoxContainer = _card(_page, here.name)
	_text(card, here.line, BODY)
	var job: Dictionary = here.job
	_text(card, line("door_offer") % [str(job.item).left(1).to_upper() + str(job.item).substr(1), SP811.integer(int(job.pay)),
		SP811.integer(GameClock.get_day_index() + maxi(int(job.due_in_days), 0))], BODY)
	var problem: String = GameState.job_accept_problem(job)
	if problem != "":
		_text(card, line("door_problem") % problem, BODY)
	else:
		_button(card, "take", line("door_take"))
	_button(card, "decline", line("door_decline"))


func _request(key: String) -> Variant:
	return await FarmCommands.request(&"walk_in_step", [key, _day])
