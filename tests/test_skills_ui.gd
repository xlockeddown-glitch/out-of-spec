extends RefCounted
## Headless click tests for SkillsUI (scripts/ui/skills_ui.gd) and XpCertificateUI
## (scripts/ui/xp_certificate_ui.gd), covering what tests/test_xp_certificate.gd misses:
## opening/closing, skill cards & live refresh, multi-certificate switching/cancel/spend,
## refusals (top level, empty, disconnected/wrong-owner), co-op isolation, and text hygiene.

const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _action(name: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event


func _buttons(under: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in under.get_children():
		if child is Button:
			out.append(child as Button)
	return out


func _labels(under: Node) -> Array[Label]:
	var out: Array[Label] = []
	for child: Node in under.get_children():
		if child is Label:
			out.append(child as Label)
	return out


func _row(picker: XpCertificateUI, row: String) -> Button:
	for button: Button in _buttons(picker._rows):
		if str(button.get_meta(&"row", "")) == row:
			return button
	return null


func _focus(view: Control) -> Control:
	return view.get_viewport().gui_get_focus_owner()


func _cards(view: SkillsUI) -> Array[Array]:
	var out: Array[Array] = []
	for child: Node in view._rows.get_children():
		if child is PanelContainer and child.get_child_count() > 0:
			var box: Node = child.get_child(0)
			var texts: Array = []
			for lbl: Label in _labels(box):
				texts.append(lbl.text)
			out.append(texts)
	return out


func _run(body: Callable) -> String:
	var kept: Dictionary = SaveGame.snapshot()
	var saved_local: String = GameState.local_player_id
	var saved_players: Array[String] = CoopSession.players.duplicate()
	var saved_guest: bool = FarmCommands.guest
	var saved_remote: Callable = FarmCommands.remote
	var saved_state: Node = FarmCommands.state
	var view: SkillsUI = SkillsUI.new()
	_tree().root.add_child(view)
	var out: Variant = await body.call(view)
	view.free()
	FarmCommands.guest = saved_guest
	FarmCommands.remote = saved_remote
	FarmCommands.state = saved_state
	CoopSession.players.assign(saved_players)
	GameState.local_player_id = saved_local
	var back: String = SaveGame.restore(kept)
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	return problem if problem != "" else back


# --- Open, close, modal guard ---------------------------------------------------

func test_open_close_and_modal_guard() -> String:
	return await _run(_check_open_close)


func _check_open_close(view: SkillsUI) -> String:
	if view.visible or not view.is_in_group(QuestsUI.MODAL_GROUP):
		return "SkillsUI must start hidden and join MODAL_GROUP."
	# Blocked while another modal panel is visible.
	var other := Control.new()
	other.add_to_group(QuestsUI.MODAL_GROUP)
	other.show()
	_tree().root.add_child(other)
	view._unhandled_input(_action(&"open_skills"))
	var blocked: bool = not view.visible
	other.free()
	if not blocked:
		return "open_skills must not open SkillsUI over another modal panel."
	# open_skills opens SkillsUI and focuses CLOSE; pressing it again closes.
	view._unhandled_input(_action(&"open_skills"))
	if not view.visible or _focus(view) != view._close_button:
		return "open_skills must open SkillsUI and focus CLOSE."
	view._unhandled_input(_action(&"open_skills"))
	if view.visible:
		return "open_skills must close SkillsUI when the picker is hidden."
	# CLOSE button closes SkillsUI.
	view._unhandled_input(_action(&"open_skills"))
	view._close_button.pressed.emit()
	if view.visible:
		return "Pressing CLOSE must hide SkillsUI."
	# open_skills steps back in the picker first: armed -> picker -> SkillsUI.
	var me: String = GameState.local_player_id
	GameState.xp_certificates = { me: { "lump#1": 200 } }
	GameState.xp_certificates_changed.emit()
	view._unhandled_input(_action(&"open_skills"))
	_buttons(view._rows)[0].pressed.emit()
	var picker: XpCertificateUI = view._picker
	_buttons(picker._rows)[0].pressed.emit()
	if not _buttons(picker._rows)[0].text.begins_with("Spend on"):
		return "Setup: first skill click must arm confirmation."
	view._unhandled_input(_action(&"open_skills"))
	if not picker.visible or _buttons(picker._rows)[0].text.begins_with("Spend on"):
		return "open_skills while armed must cancel confirmation and keep picker open."
	view._unhandled_input(_action(&"open_skills"))
	if picker.visible or not view.visible:
		return "Second open_skills must close picker and keep SkillsUI open."
	view._unhandled_input(_action(&"open_skills"))
	if view.visible or GameState.held_xp_certificates(me) != { "lump#1": 200 }:
		return "Third open_skills must close SkillsUI without spending."
	return ""


# --- Skill cards, real levels/XP, live refresh ----------------------------------

func test_skills_view_lists_real_levels_xp_and_refreshes() -> String:
	return await _run(_check_skill_cards)


func _check_skill_cards(view: SkillsUI) -> String:
	var me: String = GameState.local_player_id
	GameState.xp_certificates = {}
	GameState.lab_xp = GameState.xp_for_level(4)
	GameState.give_skill_xp("calibration", GameState.xp_for_level(3), me)
	GameState.give_skill_xp("agronomy", GameState.xp_for_level(2), me)
	view.open()
	if view._total_label.text != SkillsUI.total_level_text():
		return "Total level label must match total_level_text(): %s" % view._total_label.text
	if not _buttons(view._rows).is_empty():
		return "With no certificates held, no spend button should appear."
	var cards: Array[Array] = _cards(view)
	var skills: Array[String] = GameState.skill_ids()
	if cards.size() != 1 + skills.size():
		return "Expected lab card + %d skill cards, got %d." % [skills.size(), cards.size()]
	if cards[0][0] != GameState.lab_text() or cards[0][1] != "    " + GameState.lab_effects_text():
		return "Lab card text mismatch: %s" % [cards[0]]
	for i: int in skills.size():
		var id: String = skills[i]
		if cards[i + 1][0] != GameState.skill_text(id) or cards[i + 1][1] != "    " + GameState.skill_effects_text(id):
			return "Skill card %s mismatch: %s" % [id, cards[i + 1]]
	if not "3" in cards[1][0] or not "2" in cards[skills.find("agronomy") + 1][0]:
		return "Skill cards must show real levels."
	# Live refresh while open when skill XP or lab XP changes.
	GameState.give_skill_xp("calibration", 300, me)
	GameState.lab_xp += 500
	GameState.lab_xp_changed.emit()
	cards = _cards(view)
	if view._total_label.text != SkillsUI.total_level_text():
		return "Total level label must refresh on XP change."
	if cards[0][0] != GameState.lab_text() or cards[1][0] != GameState.skill_text("calibration"):
		return "Cards must refresh live on lab_xp_changed and skill_xp_changed."
	return ""


# --- Multiple certificates, switching, cancel, spend ----------------------------

func test_multiple_certificates_switch_cancel_and_spend() -> String:
	return await _run(_check_multi_certs)


func _check_multi_certs(view: SkillsUI) -> String:
	var me: String = GameState.local_player_id
	GameState.xp_certificates = { me: { "thirsty_probe#1": 200, "lump#2": 50 } }
	GameState.xp_certificates_given = 2
	view.open()
	var open_btns: Array[Button] = _buttons(view._rows)
	if open_btns.size() != 1 or open_btns[0].text != "SPEND AN XP CERTIFICATE  (2 held)":
		return "Spend button must show 2 held: %s" % [open_btns]
	open_btns[0].pressed.emit()
	var picker: XpCertificateUI = view._picker
	var cert1: Button = _row(picker, "certificate thirsty_probe#1")
	var cert2: Button = _row(picker, "certificate lump#2")
	if cert1 == null or cert2 == null or cert1.text != "> The Thirsty Probe (200 XP)" or cert2.text != "lump (50 XP)":
		return "Picker must list both certificates with > on the picked one."
	var cal_before: int = GameState.skill_xp("calibration", me)
	var agr_before: int = GameState.skill_xp("agronomy", me)
	# Arm calibration on cert1, then switch to cert2: must cancel arming without spending.
	_row(picker, "skill calibration").pressed.emit()
	if picker._note.text != "Click again to spend it there. A spent certificate can't be taken back.":
		return "Arming must show confirmation note: %s" % picker._note.text
	_row(picker, "certificate lump#2").pressed.emit()
	if GameState.skill_xp("calibration", me) != cal_before or GameState.held_xp_certificates(me).size() != 2:
		return "Switching certificate while armed must not spend."
	if picker._note.text != "" or _row(picker, "skill calibration").text.begins_with("Spend on"):
		return "Switching certificate must clear confirmation and note."
	if _row(picker, "certificate thirsty_probe#1").text.begins_with("> ") or not _row(picker, "certificate lump#2").text.begins_with("> "):
		return "Selection marker > must move to the newly picked certificate."
	var expected_agr_lvl: int = GameState.level_with_xp("agronomy", 50, me)
	if _row(picker, "skill agronomy").text != "Agronomy: level %d, to level %d" % [GameState.skill_level("agronomy", me), expected_agr_lvl]:
		return "Skill row must reflect the newly picked 50 XP certificate."
	# Spend lump#2 on agronomy with two clicks.
	_row(picker, "skill agronomy").pressed.emit()
	_row(picker, "skill agronomy").pressed.emit()
	if GameState.skill_xp("agronomy", me) != agr_before + 50 or GameState.skill_level("agronomy", me) != expected_agr_lvl:
		return "Second click must add 50 XP to agronomy."
	if GameState.held_xp_certificates(me) != { "thirsty_probe#1": 200 }:
		return "Only lump#2 should be removed: %s" % [GameState.held_xp_certificates(me)]
	if picker._note.text != "Spent.":
		return "Picker must show Spent. after spending."
	# Close picker via BACK: SkillsUI must now show (1 held).
	picker._close_button.pressed.emit()
	open_btns = _buttons(view._rows)
	if open_btns.size() != 1 or open_btns[0].text != "SPEND AN XP CERTIFICATE  (1 held)":
		return "SkillsUI must update to 1 held after spending one: %s" % [open_btns]
	# Arm on remaining certificate, then cancel with Esc: nothing spent.
	open_btns[0].pressed.emit()
	_row(picker, "skill calibration").pressed.emit()
	view._unhandled_input(_action(&"ui_cancel"))
	if GameState.skill_xp("calibration", me) != cal_before or GameState.held_xp_certificates(me) != { "thirsty_probe#1": 200 }:
		return "Esc on armed confirmation must cancel without spending."
	return ""


# --- Refusals: no certificates, top level, disconnected, wrong owner -----------

func test_refusals_top_level_empty_and_wrong_owner() -> String:
	return await _run(_check_refusals)


func _check_refusals(view: SkillsUI) -> String:
	var me: String = GameState.local_player_id
	var picker: XpCertificateUI = view._picker
	# 1. No certificates held: picker shows empty message and no buttons.
	GameState.xp_certificates = {}
	view.open()
	picker.open()
	var empty_labels: Array[Label] = _labels(picker._rows)
	if not _buttons(picker._rows).is_empty() or empty_labels.size() != 1 or empty_labels[0].text != "You hold no XP certificate.":
		return "Empty picker must show 'You hold no XP certificate.' with no buttons."
	picker._close_button.pressed.emit()

	# 2. Skill at top level: button is disabled and says 'top level'.
	GameState.give_skill_xp("calibration", GameState.xp_for_level(GameState.max_skill_level()), me)
	GameState.xp_certificates = { me: { "lump#1": 200 } }
	GameState.xp_certificates_given = 1
	view.open()
	_buttons(view._rows)[0].pressed.emit()
	var top_btn: Button = _row(picker, "skill calibration")
	var agr_btn: Button = _row(picker, "skill agronomy")
	if top_btn == null or not top_btn.disabled or top_btn.text != "Calibration: level %d, top level" % GameState.max_skill_level():
		return "Top-level skill button must be disabled and say top level."
	if agr_btn == null or agr_btn.disabled:
		return "Non-maxed skill button must remain enabled."
	if GameState.held_xp_certificates(me) != { "lump#1": 200 }:
		return "Inspecting top-level skill must leave GameState unchanged."

	# 3. Disconnected guest refusal: FarmCommands.guest = true with invalid remote.
	var agr_before: int = GameState.skill_xp("agronomy", me)
	FarmCommands.guest = true
	FarmCommands.remote = Callable()
	_row(picker, "skill agronomy").pressed.emit()
	_row(picker, "skill agronomy").pressed.emit()
	if picker._note.text != "Not connected to the host." or "lump#1" in picker._spent:
		return "Disconnected guest must show refusal and not mark spent: %s" % picker._note.text
	if GameState.skill_xp("agronomy", me) != agr_before or GameState.held_xp_certificates(me) != { "lump#1": 200 }:
		return "Disconnected refusal must leave GameState unchanged."

	# 4. Wrong owner / host refusal when guest's UI is stale.
	CoopSession.players.assign([HOST, GUEST])
	GameState.local_player_id = GUEST
	GameState.xp_certificates = { HOST: { "hosts#1": 200 }, GUEST: { "stale#2": 50 } }
	GameState.xp_certificates_given = 2
	var commands: Node = CommandsScript.new()
	commands.state = GameState
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant: return commands.execute(GUEST, action, args)
	view.open()
	_buttons(view._rows)[0].pressed.emit()
	var guest_agr_before: int = GameState.skill_xp("agronomy", GUEST)
	# The first click only asks (and rebuilds the rows from live state), so the host
	# removes stale#2 after it, before the guest's second click arrives.
	_row(picker, "skill agronomy").pressed.emit()
	var confirm_btn: Button = _row(picker, "skill agronomy")
	(GameState.xp_certificates[GUEST] as Dictionary).erase("stale#2")
	if confirm_btn == null:
		return "Picker must still offer the skill awaiting its second click."
	confirm_btn.pressed.emit()
	commands.free()
	if picker._note.text == "" or picker._note.text == "Spent." or "stale#2" in picker._spent:
		return "Host refusal must show refusal text and not mark certificate spent: %s" % picker._note.text
	if GameState.skill_xp("agronomy", GUEST) != guest_agr_before or GameState.held_xp_certificates(HOST) != { "hosts#1": 200 }:
		return "Host refusal must leave both guest and host GameState unchanged."
	return ""


# --- Co-op isolation: host vs guest ---------------------------------------------

func test_coop_host_and_guest_isolation() -> String:
	return await _run(_check_coop)


func _check_coop(view: SkillsUI) -> String:
	CoopSession.players.assign([HOST, GUEST])
	GameState.give_skill_xp("agronomy", 100, GUEST)
	GameState.xp_certificates = { HOST: { "hosts#1": 200 }, GUEST: { "guests#2": 120 } }
	GameState.xp_certificates_given = 2

	# Host sees and spends only host's certificate.
	GameState.local_player_id = HOST
	FarmCommands.guest = false
	view.open()
	var open_btns: Array[Button] = _buttons(view._rows)
	if open_btns.size() != 1 or open_btns[0].text != "SPEND AN XP CERTIFICATE  (1 held)":
		return "Host must see only 1 held certificate."
	open_btns[0].pressed.emit()
	var picker: XpCertificateUI = view._picker
	var host_labels: Array[Label] = _labels(picker._rows)
	if host_labels.is_empty() or not "hosts (200 XP)" in host_labels[0].text:
		return "Host picker must show host's certificate."
	_row(picker, "skill calibration").pressed.emit()
	_row(picker, "skill calibration").pressed.emit()
	if GameState.skill_xp("calibration", HOST) != 200 or GameState.skill_xp("calibration", GUEST) != 0:
		return "Host spend must give XP only to host."
	if GameState.held_xp_certificates(HOST).size() != 0 or GameState.held_xp_certificates(GUEST) != { "guests#2": 120 }:
		return "Host spend must leave guest's certificate untouched."

	# Give host another certificate, then switch to Guest: guest sees and spends only guest's.
	GameState.give_xp_certificate(HOST, "hosts", 150)
	GameState.local_player_id = GUEST
	var commands: Node = CommandsScript.new()
	commands.state = GameState
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant: return commands.execute(GUEST, action, args)
	view.open()
	var cards: Array[Array] = _cards(view)
	var agr_idx: int = GameState.skill_ids().find("agronomy") + 1
	if cards[agr_idx][0] != GameState.skill_text("agronomy", GUEST):
		commands.free()
		return "Guest SkillsUI must show guest's own skill text."
	open_btns = _buttons(view._rows)
	if open_btns.size() != 1 or open_btns[0].text != "SPEND AN XP CERTIFICATE  (1 held)":
		commands.free()
		return "Guest must see only 1 held certificate."
	open_btns[0].pressed.emit()
	var guest_labels: Array[Label] = _labels(picker._rows)
	if guest_labels.is_empty() or not "guests (120 XP)" in guest_labels[0].text:
		commands.free()
		return "Guest picker must show guest's certificate."
	_row(picker, "skill agronomy").pressed.emit()
	_row(picker, "skill agronomy").pressed.emit()
	commands.free()
	if picker._note.text != "Spent.":
		return "Guest spend must succeed: %s" % picker._note.text
	if GameState.skill_xp("agronomy", GUEST) != 220 or GameState.skill_xp("agronomy", HOST) != 0:
		return "Guest spend must give XP only to guest."
	if not GameState.held_xp_certificates(GUEST).is_empty() or GameState.held_xp_certificates(HOST) != { "hosts#3": 150 }:
		return "Guest spend must leave host's certificate untouched."
	return ""


# --- Player-facing text hygiene -------------------------------------------------

func test_player_facing_text_has_no_unexpected_key_names() -> String:
	return await _run(_check_text_hygiene)


func _check_text_hygiene(view: SkillsUI) -> String:
	var me: String = GameState.local_player_id
	GameState.xp_certificates = { me: { "thirsty_probe#1": 200, "lump#2": 50 } }
	GameState.xp_certificates_given = 2
	view.open()
	_buttons(view._rows)[0].pressed.emit()
	var picker: XpCertificateUI = view._picker
	_row(picker, "skill calibration").pressed.emit()
	var spot := RegEx.create_from_string("[Pp]ress [A-Z0-9]\\b|\\[(?:E|Y|R|Tab|Space)\\]|\\((?:Esc|K|O|T|F7)\\)|\\bSpace\\b")
	var texts: Array[String] = [view._total_label.text, picker._note.text]
	for card: Array in _cards(view):
		for t: String in card:
			texts.append(t)
	for b: Button in _buttons(view._rows):
		texts.append(b.text)
	for l: Label in _labels(picker._rows):
		texts.append(l.text)
	for b: Button in _buttons(picker._rows):
		texts.append(b.text)
	for t: String in texts:
		if spot.search(t) != null:
			return "Unexpected key name in player-facing text: %s" % t
	return ""
