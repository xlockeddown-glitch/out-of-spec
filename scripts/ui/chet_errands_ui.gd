class_name ChetErrandsUI
extends CertaintyUI
## Chet's crates (ChetErrands), behind the dome's radio: the newest one beside the crate scale, and
## the log. It only shows the shared state, so a guest reads the same.


static func open_for(from: Node) -> bool:
	if GameState.errands_stage == "":
		return false
	if not is_instance_valid(from) or not from.is_inside_tree():
		return true
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) == null and not QuestsUI.other_panel_open(tree):
		var scene: Node = tree.current_scene if tree.current_scene != null else from
		scene.add_child(ChetErrandsUI.new())
	return true


func _title() -> String:
	return ChetErrands.line("ui_title")


func _footer_keys() -> Array[String]:
	return ["radio", "close"]


func _build_page(_stage: String) -> void:
	var state: Dictionary = ChetErrands.state_of(GameState)
	var crates: Array = state.get("log", [])
	if crates.is_empty():
		var none: VBoxContainer = _card(_page, ChetErrands.line("ui_log"))
		_text(none, ChetErrands.line("ui_none"), BODY)
		_text(none, ChetErrands.line("ui_none_note"), BODY)
		_build_away(none, state)
		return
	_build_crate(crates[-1])
	var log: VBoxContainer = _card(_page, ChetErrands.line("ui_log"))
	_text(log, ChetErrands.line("ui_count", { "in": SP811.integer(ChetErrands.inside(GameState)), "all": SP811.integer(crates.size()) }), BODY)
	for i: int in range(crates.size() - 1, -1, -1):
		_text(log, ChetErrands.log_line(crates[i]))
	_build_away(log, state)


func _build_crate(row: Dictionary) -> void:
	var card: VBoxContainer = _card(_page, ChetErrands.line("ui_card", { "no": SP811.integer(row.no), "what": GameState.instrument_name(row.id), "day": SP811.integer(row.day) }))
	_text(card, ChetErrands.line("ui_guess"))
	_text(card, ChetErrands.statement(row), 28)
	_text(card, ChetErrands.line("ui_scale"))
	_text(card, ChetErrands.line("ui_scale_value", { "scale": ChetErrands.scale_text(row) }), 28)
	_text(card, ChetErrands.verdict(row), BODY)
	_text(card, ChetErrands.note(row))
	if row.no == ChetErrands.LAST_CRATE:
		_text(card, ChetErrands.line("sora"))


func _build_away(card: VBoxContainer, state: Dictionary) -> void:
	if state.get("out", "") != "":
		_text(card, ChetErrands.line("ui_away", { "what": GameState.instrument_name(state.out), "day": SP811.integer(ChetErrands.back_day(GameState)) }))
