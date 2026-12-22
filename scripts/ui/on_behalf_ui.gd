class_name OnBehalfUI
extends CertaintyUI
## The colony's own instruments (OnBehalfCase): Dot Plimsoll and her biscuit tin, or the step that is
## open at one of the three. It shows only the shared state, so a guest sees the same page.

## Dot's page, or one of OnBehalfCase.STOPS.
var _id: String = "dot"
## How many steps of the stop this page shows as done; the host turns away an answer to another one.
var _step: int = 0


## True if a page is open now for `id`; false if it has nothing to do there, or nobody is near.
static func open_for_id(from: Node, id: String) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree() or not OnBehalfCase.props_shown(GameState):
		return false
	if OnBehalfCase.STOPS.has(id) and OnBehalfCase.stop_done(GameState, id):
		return false
	if OnBehalfCase.reach_problem(GameState, GameState.local_player_id, id) != "":
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) == null and not QuestsUI.other_panel_open(tree):
		var screen := OnBehalfUI.new()
		screen._id = id
		(tree.current_scene if tree.current_scene != null else from).add_child(screen)
	return true


func _said(key: String) -> String:
	return OnBehalfCase.line(GameState, key)


func _title() -> String:
	return _said("ui_title")


func _footer_keys() -> Array[String]:
	return ["close"]


func _build_page(_stage: String) -> void:
	if OnBehalfCase.STOPS.has(_id):
		_build_stop()
	else:
		_build_dot()


func _build_dot() -> void:
	var stage: String = OnBehalfCase.stage_of(GameState)
	var state: Dictionary = OnBehalfCase.state_of(GameState)
	var said: VBoxContainer = _card(_page, _said("ui_dot"))
	if stage in ["", "tidied"]:
		_text(said, _said("not_now"), BODY)
		return
	var choosing: bool = OnBehalfCase.ref_open(GameState)
	var key: String = "talk_" + ("done" if stage == "done" else "label" if stage == "worked" else "offered" if stage == "offered" else "ref" if choosing else "heard")
	if choosing and state.ref == "sent":
		_text(said, _said("talk_sent"), BODY)
	else:
		for part: String in OnBehalfCase.lines(GameState, key, { "label": _said("labels/" + state.label) if stage == "done" else "" }):
			_text(said, part, BODY)
	if choosing:
		_text(said, _said("ui_tin"), 26)
		for part: String in OnBehalfCase.lines(GameState, "certificate"):
			_text(said, part)
	if stage == "done":
		return
	var todo: VBoxContainer = _card(_page, _said("ui_last" if stage == "worked" else "ui_what" if stage == "offered" or choosing else "ui_list"))
	if stage == "worked":
		for id: String in OnBehalfCase.LABELS:
			_button(todo, id, _said("labels/" + id))
	elif stage == "offered":
		_button(todo, "hear", _said("ui_hear"))
	elif choosing:
		for id: String in OnBehalfCase.REF_PICKS if state.ref != "sent" else ["lab"]:
			_button(todo, id, _said("ref/" + id))
	if stage in ["heard", "referenced"]:
		_build_list(todo, state)


## Dot's list: the reference and the three stops, and how far each is.
func _build_list(card: VBoxContainer, state: Dictionary) -> void:
	var names: Array[String] = OnBehalfCase.lines(GameState, "list")
	var how: Array[String] = ["list_away" if state.ref == "sent" else "list_open" if OnBehalfCase.ref_open(GameState) else "list_done"]
	for id: String in OnBehalfCase.STOPS:
		how.append("list_done" if OnBehalfCase.stop_done(GameState, id) else "list_begun" if state[id] > 0 else "list_open")
	for i: int in mini(names.size(), how.size()):
		_text(card, OnBehalfCase.line(GameState, "list_row", { "name": names[i], "how": _said(how[i]) }))


func _build_stop() -> void:
	_step = int(OnBehalfCase.state_of(GameState).get(_id, 0))
	var now: Dictionary = OnBehalfCase.step_now(GameState, _id)
	var card: VBoxContainer = _card(_page, _said("stops/%s/name" % _id))
	if now.is_empty():
		_text(card, _said("ui_stop_done"), BODY)
		_text(card, _said("stops/%s/done" % _id), BODY)
		return
	var ref: String = OnBehalfCase.state_of(GameState).ref
	_text(card, str(now.say).format(OnBehalfCase.words(GameState)), BODY)
	_text(card, _said("against/" + ref))
	var todo: VBoxContainer = _card(_page, _said("ui_what"))
	var why: String = _said("wait_tin") if ref == "sent" else OnBehalfCase.lab_problem(GameState) if ref == "lab" else ""
	if why != "":
		_text(todo, why, BODY)
		return
	for pick: String in now.options:
		_button(todo, pick, str(now.options[pick].caption).format(OnBehalfCase.words(GameState)))


func _request(key: String) -> Variant:
	var job: String = _id if OnBehalfCase.STOPS.has(_id) else "hear" if key == "hear" else "label" if key in OnBehalfCase.LABELS else "ref"
	return await FarmCommands.request(&"on_behalf_step", [job, _step, "" if key == "hear" else key])
