class_name ZoneSign
extends RefCounted
## The farm's voluntary Wildlife Compliance Zone. Only the host writes the book.

const MORNINGS: int = 5 # [PLACEHOLDER]


static func line(key: String) -> String:
	return BurrowCase.line("zone/" + key)


static func is_up(farm: Node) -> bool:
	return int(farm.burrow_end_state.get("sign", 0)) != 0


## Whether a crop in spec sells at its off-spec price: every one while the sign hangs, and one picked
## under it ("zone" in the bin) for good.
static func marks_down(farm: Node, entry: Dictionary) -> bool:
	return entry.get("in_spec", false) and (entry.get("zone", false) or is_up(farm))


## What the phone says of recalled instruments while no audits come: `back` is the day the standard is home, or -1.
static func recall(names: Array, back: int = -1) -> String:
	if back >= 0:
		return line("recall_away") % [names[0], SP811.integer(back)]
	return line("recall" if names.size() == 1 else "recall_many") % ", ".join(names)


static func offered(farm: Node) -> bool:
	return int(farm.burrow_end_state.get("rogue_mornings", 0)) >= MORNINGS


static func dawn(farm: Node) -> void:
	if FarmCommands.guest or is_up(farm):
		return
	var before: int = farm.burrow_end_state.get("rogue_mornings", 0)
	var count: int = mini(before + 1, MORNINGS) if DriftExposure.tier_name(farm.exposure_tier) == "ROGUE" else 0
	if before == count:
		return
	farm.burrow_end_state["rogue_mornings"] = count
	if count == MORNINGS:
		farm.post_phone(line("offer"))
	farm.burrow_end_changed.emit()


static func set_up(farm: Node, who: String, up: bool) -> Dictionary:
	var why: String = RecoveryChain._guard(farm, who)
	if why != "":
		return RecoveryChain._no(why)
	if up == is_up(farm):
		return { "ok": true, "line": line("already_up" if up else "already_down") }
	if not up:
		down(farm)
		return { "ok": true, "line": line("down") }
	if RecoveryChain.is_running(farm):
		return RecoveryChain._no(line("recal"))
	if farm.master_audit.get("status", "") in ["booked", "running"]:
		return RecoveryChain._no(line("master"))
	if farm.audit_held_day != 0:
		return RecoveryChain._no(line("held"))
	if not offered(farm):
		return RecoveryChain._no(line("count") % [farm.burrow_end_state["rogue_mornings"], MORNINGS])
	farm.burrow_end_state["sign"] = mini(GameClock.get_day_index(), BurrowCase.MAX_DAY)
	farm.burrow_end_state["rogue_mornings"] = 0
	farm.burrow_end_changed.emit()
	farm.refresh_job_board(GameClock.get_day_index())
	farm.post_phone(line("phone"))
	return { "ok": true, "line": line("up") }


static func down(farm: Node) -> void:
	if FarmCommands.guest or not is_up(farm):
		return
	farm.burrow_end_state["sign"] = 0
	farm.burrow_end_state["rogue_mornings"] = 0
	farm.burrow_end_changed.emit()
	farm.refresh_job_board(GameClock.get_day_index())
