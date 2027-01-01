extends "res://tests/test_burrow_coop.gd"
## Visits to small labs over a real connection: each player writes half, the host decides, both see
## the same list, and it is paid once.

const Rules: GDScript = preload("res://tests/test_lab_visits.gd")


# Burrow End's own tests run in their own file.
func test_a_guest_buries_and_the_host_reads() -> String:
	return ""


func test_the_same_wrong_bed_twice_at_once_costs_one_hour() -> String:
	return ""


func test_a_friends_bury_not_seen_yet_is_not_moved() -> String:
	return ""


func test_two_guests_on_one_lead_at_once() -> String:
	return ""


func test_everybody_hears_one_trowel_for_one_push() -> String:
	return ""


func test_two_friends_and_a_sale_never_count_a_sling_twice() -> String:
	return ""


func test_a_guest_starts_a_walk_and_a_late_guest_sees_it_halfway() -> String:
	return ""


func test_a_guest_in_the_wrong_place_is_refused() -> String:
	return ""


func test_a_late_guest_has_it_all_and_can_finish() -> String:
	return ""


func test_the_book_and_the_letter_reach_every_guest() -> String:
	return ""


func test_the_lamp_and_door_work_over_the_wire() -> String:
	return ""


func test_two_guests_fill_one_card_and_count_two_bays_over_the_wire() -> String:
	return ""


func test_two_guests_sign_at_once_and_it_is_written_once() -> String:
	return ""


func test_an_order_and_kestrel_sell_only_the_rack_in_either_order() -> String:
	return ""


func test_compliance_sign_over_the_wire() -> String:
	return ""


func test_a_crop_picked_under_the_sign_keeps_its_mark_over_the_wire() -> String:
	return ""


## Both players at the back room's door, with a request open.
func _ready_room(farm: GameStateScript, guest: Node) -> String:
	Rules.pass_audit(farm, 1)
	farm.burrow_end_state = SoilTest.new()._book("met")
	farm.lab_visits = LabVisits.begin(1)
	LabVisits.dawn(farm, GameClock.get_day_index())
	if not _enter(guest):
		return "Setup: the guest must get in."
	_go(guest, "back_room")
	Rules.at_door(farm, _id(_host_end))
	return "" if _same_list(guest) else "The guest doesn't see the request: %s" % [(guest.commands.state as GameStateScript).lab_visits]


func _same_list(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.lab_visits == farm.lab_visits and copy.credits == farm.credits and copy.lab_xp == farm.lab_xp)


func _step(end: Node, job: String, unit: int = 0, pick: String = "", n: int = 1) -> Dictionary:
	var got: Variant = _ask(end, &"lab_visit_step", [job, n, unit, pick])
	return got if got is Dictionary else { "ok": false, "line": "No answer: %s" % [got] }


func _half(end: Node, side: int) -> String:
	var farm: GameStateScript = _host_end.commands.state
	var marks: Array[String] = Rules.best(farm)
	for i: int in range(side * LabVisits.HALF, (side + 1) * LabVisits.HALF):
		var said: Dictionary = _step(end, "mark", i, marks[i])
		if not said.ok:
			return "Mark %d: %s" % [i, said]
	return ""


func test_two_halves_become_one_list_and_pay_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var wrong: String = _ready_room(farm, guest)
		if wrong != "":
			return wrong
		if copy.world_seed != farm.world_seed:
			return "The guest would see another room."
		if not _step(_host_end, "take", 0, "left").ok or _step(guest, "take", 0, "left").line != LabVisits.line("board_taken") or not _step(guest, "take", 0, "right").ok:
			return "One clipboard each: %s" % farm.lab_visits
		if _step(guest, "mark", 0, "ok").line != LabVisits.line("not_your_half") or _step(guest, "pair", 0, LabVisits.NONE).line != LabVisits.line("not_all"):
			return "Each writes their own half first."
		for row: Array in [[_host_end, 0], [guest, 1]]:
			wrong = _half(row[0], row[1])
			if wrong != "":
				return wrong
		if not _step(guest, "pair", 0, Rules.best_pair(farm)).ok or not _same_list(guest):
			return "Both see the whole list: %s" % copy.lab_visits
		var credits: int = farm.credits
		var xp: int = farm.lab_xp
		var rev: int = copy.lab_visits.open.rev
		var first: Dictionary = _step(guest, "sign", rev)
		if not first.ok or first.done or farm.credits != credits or _step(guest, "sign", rev).done:
			return "One name is not enough with two in the room: %s" % first
		if not _step(_host_end, "sign", rev).done or not _same_list(guest):
			return "Two names finish it: %s" % farm.lab_visits
		var late: Dictionary = _step(guest, "sign", rev)
		if not late.ok or farm.credits != credits + 400 or copy.credits != farm.credits or farm.lab_xp - xp != copy.lab_visits.last.xp:
			return "Paid once, and a late press is harmless: %s, %d CR" % [late, farm.credits - credits]
		if var_to_bytes(LabVisits.answer(copy.world_seed, copy.lab_visits.last)) != var_to_bytes(LabVisits.answer(farm.world_seed, farm.lab_visits.last)):
			return "Both read the same answer."
		return "")


func test_signing_at_the_same_moment_pays_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var wrong: String = _ready_room(farm, guest)
		if wrong != "":
			return wrong
		_step(_host_end, "take", 0, "left")
		_step(guest, "take", 0, "right")
		for row: Array in [[_host_end, 0], [guest, 1]]:
			wrong = _half(row[0], row[1])
			if wrong != "":
				return wrong
		_step(guest, "pair", 0, LabVisits.NONE)
		_same_list(guest)
		var credits: int = farm.credits
		var rev: int = farm.lab_visits.open.rev
		FarmCommands.guest = true
		var one: Array = _send(guest, &"lab_visit_step", ["sign", 1, rev, ""])
		var two: Array = _send(guest, &"lab_visit_step", ["sign", 1, rev, ""])
		FarmCommands.guest = false
		var three: Array = _send(_host_end, &"lab_visit_step", ["sign", 1, rev, ""])
		if not _both(func() -> bool: return not one.is_empty() and not two.is_empty() and not three.is_empty()):
			return "No answer."
		# A second press while the first is on its way never reaches the host.
		if not one[0].ok or not three[0].ok or not _same_list(guest) or farm.credits - credits != farm.lab_visits.last.paid:
			return "%s, %s, %s: %d CR" % [one, two, three, farm.credits - credits]
		# And one more, when everything is signed and paid.
		FarmCommands.guest = true
		var late: Array = _send(guest, &"lab_visit_step", ["sign", 1, rev, ""])
		FarmCommands.guest = false
		if not _both(func() -> bool: return not late.is_empty()) or not late[0].ok or farm.credits - credits != farm.lab_visits.last.paid:
			return "The late press: %s, %d CR" % [late, farm.credits - credits]
		return "")


func test_a_player_who_leaves_holds_nobody_up() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var wrong: String = _ready_room(farm, guest)
		if wrong != "":
			return wrong
		_step(_host_end, "take", 0, "left")
		_step(guest, "take", 0, "right")
		wrong = _half(_host_end, 0)
		if wrong == "":
			wrong = _step(guest, "mark", 4, "sticker").get("line") if not _step(guest, "mark", 4, "sticker").ok else ""
		if wrong != "":
			return wrong
		# The guest walks off to the bench, clipboard and all.
		_go(guest, "bench")
		if not _step(_host_end, "take", 0, "right").ok or farm.lab_visits.open.marks[4] != "sticker":
			return "The other half is free, and its marks stay: %s" % farm.lab_visits
		_go(guest, "back_room")
		if not _step(guest, "take", 0, "right").ok:
			return "Back at the door, the guest may take one of two again."
		if not _step(guest, "leave").ok or farm.lab_visits.open.hold.right != "":
			return "Leaving puts it down."
		_step(_host_end, "take", 0, "right")
		wrong = _half(_host_end, 1)
		if wrong != "":
			return wrong
		_step(_host_end, "pair", 0, LabVisits.NONE)
		# This time the guest walks off with a clipboard in hand, and the other half is not taken over.
		if not _step(guest, "take", 0, "right").ok:
			return "The guest may take one of two."
		_go(guest, "bench")
		return "" if _step(_host_end, "sign", farm.lab_visits.open.rev).done else "One player can finish what two began.")


func test_leaving_before_the_answer_still_puts_the_clipboard_down() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var wrong: String = _ready_room(farm, guest)
		if wrong != "":
			return wrong
		var held: bool = FarmCommands.guest
		FarmCommands.guest = true
		var took: Array = _send(guest, &"lab_visit_step", ["take", 1, 0, "left"])
		var left: Array = _send(guest, &"lab_visit_step", ["leave", 1, 0, ""])
		FarmCommands.guest = held
		if not took.is_empty() or not left.is_empty():
			return "Setup: both are on their way: %s, %s" % [took, left]
		if not _both(func() -> bool: return not took.is_empty() and not left.is_empty()):
			return "No answer: %s, %s" % [took, left]
		return "" if took[0].ok and left[0].ok and farm.lab_visits.open.hold.left == "" else "The clipboard is free again: %s, %s, %s" % [took, left, farm.lab_visits.open.hold])


func test_a_partner_who_leaves_after_one_name_ends_the_wait() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var wrong: String = _ready_room(farm, guest)
		if wrong != "":
			return wrong
		_step(_host_end, "take", 0, "left")
		_step(guest, "take", 0, "right")
		for row: Array in [[_host_end, 0], [guest, 1]]:
			wrong = _half(row[0], row[1])
			if wrong != "":
				return wrong
		_step(_host_end, "pair", 0, LabVisits.NONE)
		if _step(_host_end, "sign", farm.lab_visits.open.rev).done:
			return "The guest is still here."
		_step(guest, "leave")
		return "" if farm.lab_visits.open.is_empty() and farm.lab_visits.last.paid > 0 else "The first name was enough then: %s" % farm.lab_visits)


func test_a_guest_sees_the_room_on_phobos() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _id(guest)
		Rules.pass_audit(farm, 1)
		farm.shuttle_licensed = true
		farm.lab_visits = LabVisits.begin(1)
		LabVisits.dawn(farm, GameClock.get_day_index())
		if farm.lab_visits.open.get("place") != "phobos":
			return "Only Phobos can be reached: %s" % farm.lab_visits
		if _step(guest, "take", 0, "left").line != LabVisits.line("too_far"):
			return "Phobos is a shuttle trip away."
		farm.player_places[who] = [Shuttle.PHOBOS, 0]
		farm.shuttle_trips[who] = { "moon": Shuttle.PHOBOS, "ends_at": GameClock.elapsed_days + 1.0 }
		var spot: Array = LabVisits.place("phobos").spot
		_host_walkers().on_moon[who] = { "moon": Shuttle.PHOBOS, "pose": [spot[0], 0.0, spot[1] + 2.0, 0.0, 0.0] }
		for side: String in LabVisits.SIDES:
			var said: Dictionary = _step(guest, "take", 0, side)
			if not said.ok:
				return "A guest alone takes both: %s, %s" % [said, farm.lab_visits]
		for side: int in 2:
			var wrong: String = _half(guest, side)
			if wrong != "":
				return wrong
		_step(guest, "pair", 0, Rules.best_pair(farm))
		return "" if _step(guest, "sign", farm.lab_visits.open.rev).done and _same_list(guest) else "The guest finishes it: %s" % farm.lab_visits)
