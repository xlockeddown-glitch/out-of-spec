class_name CatchStickQuest
extends FieldDay
## "Catch the Stick" (slice 1264): how far a stick falls before it is caught tells how long that took, and the
## marks for equal times are farther and farther apart. One player can hold the stick for the other.

const ID := "catch_the_stick"
const PICKS: Array[String] = ["snail", "steward", "hands"]
## The stick was caught after this many centimeters: CATCH less those. The whole stick means it was missed.
const CATCH := -1000.0
## The last mark was put at this many centimeters: MARK less those.
const MARK := -2000.0
const HOLD := -31.0
const LET_GO := -32.0
const PUT_DOWN := -33.0
## Who has the stick once the board is up, in `found`, with the last catch in centimeters times PHASES.
enum {FREE, HELD, DROPPED}
const PHASES := 4
const SLIP_PAST := 1
const SLIP_BEFORE := 2


func stages() -> Array[String]:
	return ["asked", "marks", "told", "chosen"]


func picks(at_stage: String) -> Array[String]:
	return PICKS if at_stage in ["told", "chosen"] else ([] as Array[String])


func costs(value: float) -> bool:
	return value >= 0.0 or value < MARK


static func line(key: String, with: Dictionary = {}) -> String:
	return words_of(ID, key, with)


static func offered(farm: Node) -> bool:
	return is_offered(farm, ID)


static func open_daily(farm: Node) -> bool:
	return is_open_daily(farm, ID)


static func stick_cm() -> int:
	return tune().stick_cm


## How far the stick has dropped after `time` seconds, in centimeters, and the other way round.
static func fallen(time: float) -> float:
	return 50.0 * float(tune().gravity) * time * time


static func time_for(cm: float) -> float:
	return sqrt(cm / (50.0 * float(tune().gravity)))


static func phase(row: Dictionary) -> int:
	return row.found % PHASES if row.stage == "chosen" else FREE


## The same, but a stick whose holder has left the game or Tamsin's side is free again.
static func phase_now(farm: Node, row: Dictionary) -> int:
	var there: bool = row.by in farm.players_present() and HillQuests.is_at(farm, row.by, GIVERS[ID])
	return phase(row) if there else FREE


static func last_cm(row: Dictionary) -> int:
	return row.found / PHASES if row.stage == "chosen" else 0


## The one from the camp to beat today, and where that one caught it.
static func rival(farm: Node) -> String:
	return ["posy", "dov", "tamsin"][SideCase.seeded(farm, ID, today() * 2).randi_range(0, 2)]


static func theirs(farm: Node) -> int:
	return SideCase.seeded(farm, ID, today() * 2 + 1).randi_range(tune().catch_least, tune().catch_most)


static func seconds(cm: float) -> String:
	return SP811.number(time_for(cm), 2)


# --- The rules ------------------------------------------------------------------------

func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not can_act(farm, who, ID):
		return no
	var row: Dictionary = farm.side_state[ID]
	match at_stage:
		"": return "" if act == "step" and arg == "talk" else no
		"told": return "" if act == "choose" and arg in PICKS else no
	if act != "answer" or arg != roundf(arg):
		return no
	var caught: int = int(CATCH - arg)
	match at_stage:
		"asked": return "" if caught >= tune().catch_fewest and caught < stick_cm() else no
		"marks":
			var at: int = int(MARK - arg)
			if at <= 0 or at >= stick_cm():
				return no
			return _hint(at) if row.found and at == int(row.value) else ""
		"chosen":
			var now: int = phase_now(farm, row)
			match arg:
				HOLD: return "" if now != HELD or row.by != who else no
				LET_GO: return "" if now == HELD and row.by == who else no
				PUT_DOWN: return "" if now != FREE else no
			if caught < tune().catch_fewest or caught > stick_cm() or now == HELD or (now == DROPPED and row.by == who):
				return no
			# A friend is waiting to see every catch. Alone, only a better one changes anything.
			if now == FREE and caught >= best_of(row, stick_cm()):
				return line("missed") if caught == stick_cm() else line("slower", {"cm": n(caught), "best": n(best_of(row, 0))})
			return ""
	return no


func step(farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": card_of(farm, row).lines[0]}


static func _hint(at: int) -> String:
	return line("wrong_past" if at < fallen(tune().last_mark_s) else "wrong_before")


func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	var next: Dictionary = row.duplicate()
	next.found = 0
	match row.stage:
		"chosen": return _play(farm, row, value)
		"asked":
			next.stage = "marks"
			next.value = 0.0
			return {"right": true, "stage": "marks", "found": 0, "value": 0.0, "line": line("caught", {"cm": n(CATCH - value), "time": seconds(CATCH - value)})}
		"marks":
			var at: int = int(MARK - value)
			if absf(at - fallen(tune().last_mark_s)) > tune().mark_near:
				return {"right": false, "line": "", "hint": _hint(at), "hint_bit": SLIP_PAST if at < fallen(tune().last_mark_s) else SLIP_BEFORE, "value": float(at)}
			next.stage = "told"
			next.value = 0.0
	return {"right": true, "stage": next.stage, "found": 0, "value": 0.0, "line": card_of(farm, next).lines[0]}


func _play(farm: Node, row: Dictionary, value: float) -> Dictionary:
	var out := {"right": true, "stage": "chosen", "value": row.value, "found": last_cm(row) * PHASES}
	match value:
		HOLD:
			out.found += HELD
			out.line = line("holding")
		LET_GO:
			out.found += DROPPED
			out.line = line("dropped")
		PUT_DOWN: out.line = line("put_away")
		_:
			var cm: int = int(CATCH - value)
			out.found = cm * PHASES
			if cm == stick_cm():
				out.line = line("missed")
				return out
			out.line = line("caught_at", {"cm": n(cm), "time": seconds(cm)})
			if cm < best_of(row, stick_cm()):
				out.value = kept(cm)
				if cm < theirs(farm) and best_of(row, stick_cm()) >= theirs(farm):
					out.lab_xp = int(tune().win_xp)
	return out


func choose(farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	row.found = 0
	row.value = 0.0
	return {"row": row, "line": line(by_quade(farm, "end_" + pick))}


# --- The page ---------------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	return card_of(GameState, row, GameState.local_player_id)


## `who` is looking at the page.
static func card_of(farm: Node, row: Dictionary, who: String = "") -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_answer", "cost": false}
	match row.stage:
		"":
			page.action = &"side_step"
			page.lines = [line("intro"), line("list")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("ready"), line("try_again")]
		"marks":
			page.cost = true
			page.lines = [line("filmed", {"a": n(fallen(0.1), 1), "b": n(fallen(0.2), 1), "c": n(fallen(0.3), 1)}), line("last_mark")]
			if row.found:
				page.explanation = _hint(int(row.value))
				page.lines.append(page.explanation)
		"told":
			page.action = &"side_choose"
			page.lines = [line("works"), line("old_mark", {"cm": n(tune().quade_cm), "time": seconds(tune().quade_cm)}), line(by_quade(farm, "mine")), line(by_quade(farm, "won_once"))]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			_board(farm, row, who, page)
	return page


static func _board(farm: Node, row: Dictionary, who: String, page: Dictionary) -> void:
	var best: int = best_of(row, 0)
	var now: int = phase_now(farm, row)
	match now:
		HELD: page.lines = [line("holding" if row.by == who else "friend_holds")]
		DROPPED: page.lines = [line("dropped")]
		_:
			page.lines = [line("today", {"who": GroundfallCase.line("people/" + rival(farm)), "cm": n(theirs(farm))})]
			if row.value == 0.0 and row.found == 0:
				page.lines.push_front(line(by_quade(farm, "end_" + row.pick)))
	var last: int = last_cm(row)
	if last > 0 and now == FREE:
		page.lines.append(line("missed") if last == stick_cm() else line("last", {"cm": n(last), "time": seconds(last)}))
	if best > 0 and best != last:
		page.lines.append(line("best", {"cm": n(best)}))
	if now == HELD and row.by == who:
		page.choices[LET_GO] = line("let_go")
	else:
		page.choices[HOLD] = line("hold")
	if now != FREE:
		page.choices[PUT_DOWN] = line("put_down")
