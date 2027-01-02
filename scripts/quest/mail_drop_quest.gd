class_name MailDropQuest
extends SideRules
## Six Minutes for the Mail (slice 1198). A bag keeps the hopper's speed while it falls, so Winifred has to
## let go early. Somebody gives the signal on the radio while somebody else watches the ring of stones, and
## Philippa does whichever of the two is left over.

const ID := "six_minutes_for_the_mail"
const STAGES: Array[String] = ["asked", "first", "why", "set", "landed", "kept"]
const PICKS: Array[String] = ["ring", "daisy"]
## Numbers that nobody types, so a sentence can never be the answer to the number.
const WIND := -100001.0
const FORWARD := -100002.0
const LATE := -100003.0
## A sandbag that missed is told to the host as this plus its distance. The row keeps the distance in `value`.
const MISSED := -200000.0
const MOST_OFF := 200.0
## The bits of `found`: the first bag has been measured, a player watches, Philippa helps, a wrong answer.
const MEASURED := 0
const PLAYER := 5
const PHILIPPA := 6
const HINT := 128
const RING_AT := QuietCase.CENTER + Vector2(3.6, -2.0)
const REACH_M := 2.4
const LAG_M := 0.5
const GLANCES := 3

## Whoever watches the ring, on the host only. After a load nobody does, and the place is free again.
static var _last_farm: int
static var _last_ms: int
static var _watcher: String
static var _who: String


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "mail_drop")


static func fall_s() -> int:
	return roundi(sqrt(2.0 * tune().height_m / tune().gravity_m_s2))


## How far the bag flies on, and so how far before the ring she has to let go.
static func carry(speed: float) -> int:
	return roundi(speed * fall_s())


static func lead() -> int:
	return carry(tune().fast_m_s)


static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	return words.format({"miss": SP811.integer(carry(tune().slow_m_s)), "slow": SP811.integer(int(tune().slow_m_s)),
		"fast": SP811.integer(int(tune().fast_m_s)), "fall": SP811.integer(fall_s()), "lead": SP811.integer(lead()),
		"days": SP811.integer(int(tune().every_days))})


func stages() -> Array[String]:
	return STAGES


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["landed", "kept"] else ([] as Array[String])


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) and QuestEngine.is_done(farm, WatchesQuest.ID) \
		and not BedsCase.is_night(farm.quiet_state)


## On foot by the stones in front of the Quiet House.
static func at_ring(farm: Node, who: String, slack: float = LAG_M) -> bool:
	if farm.is_camping(who) or farm._in_transit.has(who) or farm.place_of(who) != ZonePresence.FARM:
		return false
	var walkers: Node = farm._walkers()
	if walkers.is_in_area(who) or walkers.is_riding(who):
		return false
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	return foot.is_finite() and foot.distance_to(RING_AT) <= REACH_M + slack


## How far off the last sandbag landed: past the ring above zero, short of it below zero, and 0 when none lies there.
static func sandbag(row: Dictionary) -> int:
	if row.stage == "first":
		return carry(tune().slow_m_s)
	return int(row.value) if row.stage == "set" else 0


static func miss_line(off: int) -> String:
	return line("long" if off > 0 else "short") % SP811.integer(absi(off))


## The distance in an answer that tells of a miss, or 0 for any other answer.
static func miss_in(answer: float) -> int:
	var off := answer - MISSED
	return int(off) if off == roundf(off) and absf(off) <= MOST_OFF else 0


## By Philippa's chair, where her radio is.
static func at_radio(farm: Node, who: String) -> bool:
	if farm.is_camping(who) or farm._in_transit.has(who) or QuietCase.inside_problem(farm, who) != "":
		return false
	var pose: Array = farm._walkers().area_poses(QuietHouse.ID).get(who, [])
	if pose.is_empty():
		return false
	var chair := WalkArea.get_area(QuietHouse.ID).cell_to_world(QuietHouse.CELLS.philippa)
	return CoopWalkers.spot(pose).distance_to(chair) <= WalkArea.REACH_M + LAG_M


## True while the player who said they would watch is still standing at the ring.
static func is_watched(farm: Node) -> bool:
	return _watcher != "" and _last_farm == farm.get_instance_id() and farm.players_present().has(_watcher) and at_ring(farm, _watcher)


## On the host, all the time. The place at the ring is free again when whoever watched has walked off or gone
## home, or when the save is from a moment when somebody watched.
static func clear_watch(farm: Node) -> void:
	var row: Dictionary = farm.side_state[ID]
	if row.stage not in ["asked", "set"] or not row.found & (1 << PLAYER) or is_watched(farm):
		return
	farm.side_state[ID] = row.merged({"found": row.found & ~(1 << PLAYER)}, true)
	_watcher = ""
	farm.side_changed.emit()


static func is_alone(farm: Node) -> bool:
	return farm.players_present().size() <= 1


## What is still missing, for a player at the radio or at the ring.
static func need(farm: Node, inside: bool) -> String:
	if is_alone(farm):
		return line("need_eyes_alone" if inside else "need_radio_alone")
	return line("need_eyes" if inside else "need_radio")


## The mail comes again every few days, counted from the day the stones were painted.
static func mail_in_ring(row: Dictionary, day: int) -> bool:
	if row.stage == "landed":
		return true
	return row.stage == "kept" and posmod(day - int(row.wait_until), int(tune().every_days)) == 0


static func mail_line(row: Dictionary, day: int) -> String:
	if not mail_in_ring(row, day):
		return line("no_mail")
	var visit: int = (day - int(row.wait_until)) / int(tune().every_days)
	return line("mail_%d" % posmod(visit, GLANCES))


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm):
		return no
	if WatchesQuest.philippa_in_garden(farm):
		return WatchesQuest.line("away")
	var inside := at_radio(farm, who)
	if not inside and (stage == "" or not at_ring(farm, who)):
		return no
	_who = who
	var found: int = farm.side_state[ID].found
	var helped := found & (1 << PHILIPPA) != 0
	match act:
		"step":
			if stage == "":
				return "" if arg == "talk" else no
			if stage == "first":
				return "" if arg == "play" and not found & (1 << MEASURED) else no
			if stage not in ["asked", "set"]:
				return no
			match arg:
				"play": return line("has_it") if helped else ""
				"serve":
					if inside:
						return no
					if helped:
						return line("has_it")
					return line("friend_there") if is_watched(farm) and _watcher != who else ""
				"open": return signal_problem(farm, inside)
		"read":
			return "" if stage == "first" and arg == MEASURED and not inside else no
		"answer":
			if stage == "why" and arg == FORWARD:
				return line("lesson")  # A friend answered a moment earlier.
			if stage == "set" and arg == float(lead()):
				return line("set")
			if stage == "set" and miss_in(arg) != 0:
				return signal_problem(farm, inside)
			if stage == "first" and found & (1 << MEASURED) and arg in [WIND, FORWARD, LATE] or stage == "why" and arg not in [WIND, LATE]:
				return hint(stage, arg) if found & HINT and farm.side_state[ID].value == arg else ""
		"choose":
			return "" if stage == "landed" else no
	return no


## Why nobody can give the signal, or "" when one is at the radio and another at the ring.
static func signal_problem(farm: Node, inside: bool) -> String:
	var found: int = farm.side_state[ID].found
	if found & (1 << PHILIPPA):
		return ""
	if not inside:
		return need(farm, false)
	if is_watched(farm):
		return ""
	return line("unwatched") if found & (1 << PLAYER) and not is_alone(farm) else need(farm, true)


func costs(value: float) -> bool:
	return miss_in(value) == 0


func step(farm: Node, row: Dictionary, job: String) -> Dictionary:
	if row.stage == "":
		row.stage = "asked"
		return {"row": row, "line": line("asked")}
	match job:
		"serve":
			row.found |= 1 << PLAYER
			_watcher = _who
			_last_farm = farm.get_instance_id()
			return {"row": row, "line": line("watching")}
		"play":
			if row.stage == "first":
				row.found |= 1 << MEASURED
				return {"row": row, "line": line("she_measured")}
			row.found = (row.found | 1 << PHILIPPA) & ~(1 << PLAYER)
			_watcher = ""
			return {"row": row, "line": line("she_watches" if at_radio(farm, _who) else "she_calls")}
	var first: bool = row.stage == "asked"
	var helped: bool = row.found & (1 << PHILIPPA) != 0
	_watcher = ""
	row.stage = "first" if first else "landed"
	# Philippa goes on helping until the mail is down.
	row.found = 1 << PHILIPPA | 1 << MEASURED if first and helped else 0
	return {"row": row, "line": line("hit" if not first else "she_measured" if helped else "down")}


func read(_farm: Node, row: Dictionary, _thing: int) -> Dictionary:
	return {"row": row, "line": line("measured")}


static func hint(stage: String, value: float) -> String:
	if stage == "first":
		return line("hint_wind" if value == WIND else "hint_late")
	if value == carry(tune().slow_m_s):
		return line("hint_slow")
	return line("hint_one" if value == tune().fast_m_s else "hint_number")


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "set":
		return {"right": true, "stage": "set", "value": float(miss_in(value)), "line": miss_line(miss_in(value))}
	var why: bool = row.stage == "first"
	if value != (FORWARD if why else float(lead())):
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": "why" if why else "set", "found": row.found & 1 << PHILIPPA, "value": 0.0, "line": line("lesson" if why else "set")}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "kept"
	return {"row": row, "line": line("end_" + pick)}


## `mine`: whether the player who reads this is the one watching the ring.
static func card(row: Dictionary, inside: bool = true, mine: bool = true) -> Dictionary:
	var page := {"title": line("title" if inside else "ring_title"), "lines": [], "choices": {}, "cost": false}
	if row.stage != "kept" and WatchesQuest.philippa_in_garden(GameState):
		page.lines = [WatchesQuest.line("away"), line("back_soon")]
		return page
	var found: int = row.found
	match row.stage:
		"":
			page.lines = [line("intro"), line("walk")]
			page.action = &"side_step"
			page.choices["talk"] = line("help")
		"asked", "set":
			page.action = &"side_step"
			page.lines = [line("hello" if row.stage == "asked" else "set")]
			if found & (1 << PHILIPPA):
				page.lines.append(line("she_watches" if inside else "she_calls"))
				page.choices["open"] = line("now")
			elif found & (1 << PLAYER):
				if inside:
					page.lines.append(line("friend_watches"))
				elif mine:
					page.lines.append(need(GameState, false) if is_alone(GameState) else line("watching"))
				else:
					page.lines.append(line("friend_there"))
				if inside:
					page.choices["open"] = line("now")
				page.choices["play"] = line("ask_eyes" if inside else "ask_radio")
			else:
				page.lines.append(need(GameState, inside))
				if not inside and not is_alone(GameState):
					page.choices["serve"] = line("watch")
				page.choices["play"] = line("ask_eyes" if inside else "ask_radio")
			if not inside and row.stage == "set" and sandbag(row) != 0:
				# Where to say "now" is only for whoever gives the signal, and there is room for two lines.
				page.lines[1 if found & (1 << PHILIPPA) else 0] = miss_line(sandbag(row))
		"first":
			if found & (1 << MEASURED):
				page.lines = [line("measured"), line("question")]
				page.action = &"side_answer"
				page.choices = {WIND: line("wind"), FORWARD: line("forward"), LATE: line("late")}
			else:
				page.lines = [line("down"), line("go_measure" if inside else "tape")]
				page.action = &"side_step" if inside else &"side_read"
				page.choices["play" if inside else MEASURED] = line("ask_measure" if inside else "measure")
		"why":
			page.lines = [line("lesson"), line("faster"), line("how_far")]
			page.unit = "m"
		"landed":
			page.lines = [line("happy"), line("paint")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"kept":
			page.lines = [line("end_" + row.pick)]
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	if found & HINT:
		page.explanation = hint(row.stage, row.value)
		if row.stage == "first":
			page.lines[0] = page.explanation
		else:
			# The numbers are still needed, in one line, so that the page does not scroll.
			page.lines = [page.explanation, line("numbers"), line("how_far")]
	return page


## The hopper over the field, the flags that show how far it is to the ring, and the falling bag.
class Flight extends Control:
	signal landed(off: int)
	const LOW := -110.0
	const HIGH := 66.0
	const GROUND := 26.0  # The strip at the bottom with the numbers, in pixels.
	const EDGE := 6  # How far the rounded frame reaches outside the picture.
	var stage: String
	var flying := false
	var at := LOW
	var fell := -1.0  # Seconds since she let go. Below zero the bag is still on board.
	var let_go := 0.0
	var _ended := NAN  # Where the last sandbag came down.

	func _ready() -> void:
		custom_minimum_size.y = 124
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_stage(next: String, ready: bool) -> void:
		if next != stage:
			fell = -1.0
			at = LOW
			_ended = NAN
		stage = next
		if flying != (next == "set" and ready):
			flying = not flying
			set_process(flying)
		if not flying:
			fell = -1.0
		queue_redraw()

	static func window() -> float:
		return MailDropQuest.tune().window_m * MinigameSettings.sweet_factor(MinigameSettings.mode())

	## Where the hopper is drawn, and so where a press counts.
	func shown() -> float:
		return snappedf(at, 10.0) if GameSettings.reduced_effects() else at

	func say_now() -> void:
		if not flying or fell >= 0.0:
			return
		_ended = NAN
		let_go = -float(MailDropQuest.lead()) if MinigameSettings.mode() == MinigameSettings.Mode.OFF else shown()
		at = let_go
		fell = 0.0

	func _process(delta: float) -> void:
		var pace: float = 1.0 if fell >= 0.0 else MinigameSettings.speed_factor(MinigameSettings.mode())
		at += MailDropQuest.tune().fast_m_s * pace * delta
		if fell >= 0.0:
			fell += delta
			if fell >= MailDropQuest.fall_s():
				fell = -1.0
				_ended = let_go + MailDropQuest.lead()
				landed.emit(roundi(_ended))
		if at > HIGH + 30.0:
			at = LOW
		queue_redraw()

	func _spot(meters: float, high: float) -> Vector2:
		return Vector2(remap(meters, LOW, HIGH, 0, size.x), lerpf(size.y - GROUND - 6, 17, high))

	func _bag(mid: Vector2, tint: Color) -> void:
		draw_circle(mid, 7, tint, true, -1, true)
		draw_circle(mid + Vector2(0, -8), 3, tint, true, -1, true)

	func _path(from: float, speed: float) -> void:
		var last := Vector2.ZERO
		for i: int in 13:
			var part := i / 12.0
			var spot := _spot(from + speed * MailDropQuest.fall_s() * part, 1.0 - part * part)
			if i % 2 == 1:
				draw_line(last, spot, MailRing.CREAM, 2.5, true)
			last = spot

	func _draw() -> void:
		var tune := MailDropQuest.tune()
		var font := ScopeTheme.body_font()
		var low := size.y - GROUND
		draw_rect(Rect2(Vector2.ZERO, size), MailRing.SKY)
		draw_circle(Vector2(size.x * 0.56, size.y * 0.3), 30, MailRing.SKY.lightened(0.3), true, -1, true)
		draw_circle(Vector2(size.x * 0.56, size.y * 0.3), 13, MailRing.CREAM, true, -1, true)
		for hill: Array in [[-70.0, 60.0], [10.0, 84.0], [60.0, 52.0]]:
			var mid := Vector2(_spot(hill[0], 0).x, low + hill[1] * 0.72)
			draw_circle(mid, hill[1], MailRing.HILL, true, -1, true)
			draw_circle(mid + Vector2(-hill[1] * 0.1, hill[1] * 0.1), hill[1] * 0.88, MailRing.HILL.lightened(0.16), true, -1, true)
		draw_rect(Rect2(0, low, size.x, GROUND), MailRing.DUST)
		for pebble: int in 9:
			draw_circle(Vector2(size.x * (pebble + 0.5) / 9.0, low + 3 + 3 * (pebble % 2)), 2.5, MailRing.HILL, true, -1, true)
		for flag: int in range(20, 101, 20):
			var foot := _spot(-flag, 0) + Vector2(0, 6)
			draw_line(foot, foot + Vector2(0, -19), MailRing.INK, 2.5, true)
			draw_colored_polygon(PackedVector2Array([foot + Vector2(1, -20), foot + Vector2(15, -15), foot + Vector2(1, -10)]), MailRing.RED)
			draw_string(font, foot + Vector2(-30, 21), "%d m" % flag, HORIZONTAL_ALIGNMENT_CENTER, 60, 17, MailRing.INK)
		# The ring of stones, seen from the side.
		var ring := _spot(0, 0) + Vector2(0, 8)
		draw_set_transform(ring, 0, Vector2(1, 0.3))
		draw_arc(Vector2.ZERO, 23, 0, TAU, 32, MailRing.STONE, 8, true)
		draw_set_transform(Vector2.ZERO)
		var hopper := at
		match stage:
			"asked": hopper = -86.0
			"first":
				hopper = 30.0
				_path(0.0, tune.slow_m_s)
				_bag(_spot(MailDropQuest.carry(tune.slow_m_s), 0) + Vector2(0, 3), MailRing.SACK)
			"why": hopper = -86.0
			"landed":
				hopper = 52.0
				_path(-MailDropQuest.lead(), tune.fast_m_s)
				_bag(ring, MailRing.MAIL)
			"set":
				hopper = shown() if flying else -100.0
				if not is_nan(_ended):
					_bag(_spot(_ended, 0) + Vector2(0, 3), MailRing.SACK)
				if fell >= 0.0:
					var part: float = fell / MailDropQuest.fall_s()
					_bag(_spot(let_go + MailDropQuest.lead() * part, 1.0 - part * part), MailRing.SACK)
		_hopper(_spot(hopper, 1.0))
		var frame := StyleBoxFlat.new()
		frame.draw_center = false
		frame.border_color = NotebookPaper.PAPER.lightened(0.6)
		frame.set_border_width_all(EDGE)
		frame.set_expand_margin_all(EDGE)
		frame.set_corner_radius_all(18)
		draw_style_box(frame, Rect2(Vector2.ZERO, size))

	func _hopper(mid: Vector2) -> void:
		for side: float in [-1.0, 1.0]:
			draw_line(mid + Vector2(side * 9, 5), mid + Vector2(side * 15, 15), MailRing.INK, 3, true)
			draw_circle(mid + Vector2(side * 20, 2), 6, MailRing.BRASS, true, -1, true)
		draw_set_transform(mid, 0, Vector2(1.35, 1))
		draw_circle(Vector2.ZERO, 12, MailRing.BLUE, true, -1, true)
		draw_set_transform(Vector2.ZERO)
		draw_circle(mid + Vector2(-5, -5), 4, MailRing.BLUE.lightened(0.35), true, -1, true)
		draw_circle(mid + Vector2(8, -2), 6, MailRing.CREAM, true, -1, true)
		draw_circle(mid + Vector2(9, -2), 3.5, MailRing.INK, true, -1, true)


class Page extends SideCardUI:
	var inside := true
	var others: Callable
	var flight: Flight
	var ring: MailRing
	var _other_key: Button
	var _asking := false
	var _seen: Array

	func _ready() -> void:
		_seen = _around()
		super()
		var timer := Timer.new()
		timer.wait_time = 0.5
		timer.autostart = true
		timer.timeout.connect(_look_around)
		add_child(timer)

	## What changes the words without any news from the quest: Philippa's hour in the garden and who is here.
	func _around() -> Array:
		return [WatchesQuest.philippa_in_garden(GameState), MailDropQuest.is_alone(GameState)]

	func _look_around() -> void:
		if _seen != _around():
			_seen = _around()
			_refresh()

	func words(row: Dictionary) -> Dictionary:
		return MailDropQuest.card(row, inside, _asking or (ring != null and ring.watching))

	func _refresh() -> void:
		super()
		var row: Dictionary = GameState.side_state[quest]
		if others.is_valid():
			if not _other_key:
				_other_key = _shell.key(MailDropQuest.line("older"), RulerQuest.switch.bind(self, others))
				_shell.footer.move_child(_close, -1)
				_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
			if _other_key not in _stops:
				_stops.append(_other_key)
			_other_key.custom_minimum_size.y = 62
		if not flight:
			flight = Flight.new()
			# The picture stands above the words, and the keys have the other column to themselves.
			var column: Node = _lines.get_parent()
			var left := FieldPanel.stack(column, 8)
			column.move_child(left, 0)
			left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			left.add_child(flight)
			_lines.reparent(left)
			flight.landed.connect(_on_landed)
		var away: bool = WatchesQuest.philippa_in_garden(GameState)
		var in_air := flight.fell >= 0.0
		flight.visible = row.stage not in ["", "kept"] and not away
		# Whoever watches outside sees the ring itself.
		flight.show_stage(row.stage, not away and (row.found & (1 << PHILIPPA) != 0 or (inside and row.found & (1 << PLAYER) != 0)))
		if in_air and flight.fell < 0.0:
			_shell.note.text = ""
		if _shell.note.text in _said:
			_shell.note.text = ""
		_fit()

	## A short screen gets a lower picture, so that the words below it stay in view.
	func _fit() -> void:
		super()
		if flight:
			flight.custom_minimum_size.y = 124 if _scroll.custom_minimum_size.y >= 310 else 88

	func _send(action: StringName, arg: Variant) -> void:
		if arg is String and arg == "open" and flight.flying:
			if not _busy and Time.get_ticks_msec() >= _hold_until and flight.fell < 0.0:
				_shell.note.text = MailDropQuest.line("falling")
				flight.say_now()
			return
		if not _busy:
			_asking = not inside and arg is String and arg == "serve"
		await super(action, arg)
		if not is_inside_tree() or _busy:
			return
		_asking = false
		_refresh()

	func _on_landed(off: int) -> void:
		var hit := absf(off) <= Flight.window()
		if not hit:
			_shell.note.text = MailDropQuest.miss_line(off)
		# The answer to another press can still be on its way, and then the host's news of this bag waits for it.
		var action := &"side_step" if hit else &"side_answer"
		var arg: Variant = "open" if hit else MailDropQuest.MISSED + off  # A miss is for whoever watches the ring.
		while _busy or FarmCommands.local_refusal(action, [quest, arg]) == FarmCommands.WAITING_TEXT:
			await get_tree().process_frame
			if not is_inside_tree() or is_queued_for_deletion():
				return
		if GameState.side_state[quest].stage != "set":
			return
		if hit:
			_hold_until = 0  # News from a friend must not swallow the bag that just landed.
			await super._send(action, arg)
			if is_inside_tree() and _shell.note.text in _said:
				_shell.note.text = ""
		else:
			FarmCommands.request(action, [quest, arg])


## `others` opens whatever else Philippa has to talk about.
static func open(from: Node, inside: bool, others: Callable = Callable()) -> bool:
	if not offered(GameState) or QuestsUI.other_panel_open(from.get_tree()):
		return false
	var page := Page.new()
	page.inside = inside
	page.others = others
	page.quest = ID
	page.describe = page.words
	page.ring = from.find_child("MailRing", true, false)
	from.add_child(page)
	return true
