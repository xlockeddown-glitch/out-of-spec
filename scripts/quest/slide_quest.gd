class_name SlideQuest
extends FieldDay
## "Nobody Slides" (slice 1264): when a thing starts to slide depends on what it stands on, and not on how
## heavy it is. The player tilts a board until each thing lets go, and then chooses what Posy should sit on.
## The little stone that never slides is a snail. Afterwards the slide can be set and ridden as often as wanted.

const ID := "nobody_slides"
const PICKS: Array[String] = ["cushions", "sheets", "straw"]
const SEATS: Array[String] = ["tray", "blanket", "mat"]
## A thing has slid off the board: the crate empty and full, a seat (SLID less its place in SEATS), the stone.
const EMPTY := -11.0
const FULL := -12.0
const SLID := -13.0
const STONE := -16.0
## Posy, and later the player, sits on a seat: this less its place in SEATS.
const SIT := -21.0
const RIDE := -33.0
const STEEPER := -31.0
const LOWER := -32.0


func stages() -> Array[String]:
	return ["asked", "seats", "ride", "snail", "told", "chosen"]


func picks(at_stage: String) -> Array[String]:
	return PICKS if at_stage in ["told", "chosen"] else ([] as Array[String])


func costs(value: float) -> bool:
	return value >= 0.0 or (value <= SIT and value > SIT - SEATS.size())


static func line(key: String, with: Dictionary = {}) -> String:
	return words_of(ID, key, with)


static func offered(farm: Node) -> bool:
	return is_offered(farm, ID)


static func open_daily(farm: Node) -> bool:
	return is_open_daily(farm, ID)


## How steep it has to be before this slides, in degrees.
static func lets_go(thing: String) -> int:
	return int(tune().lets_go[thing])


## What lies on the board now, or "" when the board isn't in use.
static func on_board(row: Dictionary) -> String:
	match row.stage:
		"asked": return "full" if row.found else "empty"
		"seats": return SEATS[mini(row.found, SEATS.size() - 1)]
		"snail": return "stone"
	return ""


## How long the ride takes at `deg` degrees on this seat, or 0 when nothing moves.
static func ride_s(deg: float, seat: String) -> float:
	var hold: float = lets_go(seat)
	if deg <= hold:
		return 0.0
	var faster: float = tune().gravity * (sin(deg_to_rad(deg)) - tan(deg_to_rad(hold)) * cos(deg_to_rad(deg)))
	return sqrt(2.0 * tune().slide_m / faster)


## How steep the slide stands.
static func slope(row: Dictionary) -> int:
	return int(row.value) if row.stage == "chosen" else int(tune().slope)


## `found` once the slide is open: the seat of the last ride, counted from 1, and a part that changes with every
## ride, so that the same ride twice is seen twice.
static func seat_of(row: Dictionary) -> String:
	var seat: int = row.found % 4
	return SEATS[seat - 1] if row.stage == "chosen" and seat > 0 else ""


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
	match at_stage:
		"asked": return "" if arg == (FULL if row.found else EMPTY) else no
		"seats": return "" if arg == SLID - row.found else no
		"snail": return "" if arg == STONE else no
		"ride":
			var seat: int = int(SIT - arg)
			if seat < 0 or seat >= SEATS.size():
				return no
			return _hint(seat) if row.found & (1 << seat) else ""
		"chosen":
			if arg == STEEPER:
				return "" if row.value < tune().steepest else line("steepest")
			if arg == LOWER:
				return "" if row.value > tune().slope else line("lowest")
			return "" if arg <= RIDE and arg > RIDE - SEATS.size() else no
	return no


static func _hint(seat: int) -> String:
	return line("wrong_mat" if SEATS[seat] == "mat" else "wrong_blanket")


func mended(row: Dictionary) -> void:
	super(row)
	match row.stage:
		"seats": row.found = mini(row.found, SEATS.size() - 1)
		"ride":
			# Only a seat that stays put can have been a wrong answer.
			for seat: int in SEATS.size():
				if ride_s(slope(row), SEATS[seat]) > 0.0:
					row.found &= ~(1 << seat)


func step(farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": card_of(farm, row).lines[0]}


func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	var next: Dictionary = row.duplicate()
	match row.stage:
		"asked":
			next.found = 0 if row.found else 1
			next.stage = "seats" if row.found else "asked"
		"seats":
			next.found = row.found + 1
			if next.found == SEATS.size():
				next.stage = "ride"
				next.found = 0
		"ride":
			var seat: int = int(SIT - value)
			if ride_s(slope(row), SEATS[seat]) == 0.0:
				return {"right": false, "line": "", "hint": _hint(seat), "hint_bit": 1 << seat, "value": float(seat)}
			next.stage = "snail"
			next.found = 0
		"snail": next.stage = "told"
		"chosen":
			if value in [STEEPER, LOWER]:
				next.value = clampf(row.value + tune().slope_step * (1 if value == STEEPER else -1), tune().slope, tune().steepest)
				next.found = (row.found / 4) * 4
			else:
				next.found = int(RIDE - value) + 1 + (0 if row.found >= 4 else 4)
			return {"right": true, "stage": "chosen", "found": next.found, "value": next.value, "line": _ride_line(next)}
	return {"right": true, "stage": next.stage, "found": next.found, "value": 0.0, "line": card_of(farm, next).lines[0]}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	row.found = 0
	row.value = float(tune().slope)
	return {"row": row, "line": line("end_" + pick)}


static func _ride_line(row: Dictionary) -> String:
	var seat := seat_of(row)
	if seat == "":
		return line("stands", {"deg": n(slope(row))})
	var time: float = ride_s(slope(row), seat)
	var with := {"time": SP811.number(time, 1), "seat": line("sit_" + seat)}
	return line("rode", with) if time > 0.0 else line("stayed", with)


# --- The page ---------------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	return card_of(GameState, row)


static func card_of(_farm: Node, row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_answer", "cost": false}
	var with := {"kg": n(tune().peas_kg), "deg": n(lets_go("empty")), "slope": n(tune().slope),
		"tray": n(lets_go("tray")), "blanket": n(lets_go("blanket")), "mat": n(lets_go("mat"))}
	match row.stage:
		"":
			page.action = &"side_step"
			page.lines = [line("intro"), line("list")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("empty_slid", with), line("full", with)] if row.found else [line("idea"), line("how")]
		"seats":
			match int(row.found):
				0: page.lines = [line("same", with), line("seats")]
				1: page.lines = [line("slid_tray", with), line("try_blanket")]
				_: page.lines = [line("slid_blanket", with), line("try_mat")]
		"ride":
			page.cost = true
			page.lines = [line("slid_mat", with), line("list_of_seats", with), line("ride", with)]
			for seat: int in SEATS.size():
				if row.found & (1 << seat):
					if seat == int(row.value) or not page.has("explanation"):
						page.explanation = _hint(seat)
				else:
					page.choices[SIT - seat] = line("sit_" + SEATS[seat])
			if page.has("explanation"):
				page.lines = [page.lines[1], page.lines[2], page.explanation]
		"snail":
			page.lines = [line("works"), line("stone")]
		"told":
			page.action = &"side_choose"
			page.lines = [line("eyes"), line("landing")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.lines = [line("end_" + row.pick)] if row.found == 0 and slope(row) == int(tune().slope) else [_ride_line(row)]
			page.lines.append(line("today"))
			for seat: int in SEATS.size():
				page.choices[RIDE - seat] = line("sit_" + SEATS[seat])
	return page
