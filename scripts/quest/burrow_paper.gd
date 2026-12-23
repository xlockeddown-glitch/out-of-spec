class_name BurrowPaper
extends RefCounted
## The Dealer Agreement on Taddy's board (slice 514): signed once, by anyone, for the whole farm. It
## earns a frame on the certificate wall and nothing else. Only the host writes it. The words are in
## data/burrow_end.json; the numbers are [PLACEHOLDER].

## [PLACEHOLDER] What the paper asks. BAND is the one place the standing is named: host, page and tests read it.
const KINDS: int = 5
const SOLD: int = 40
const BAND: String = "Trusted"
const NUMBERS: Array[String] = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]


static func line(key: String) -> String:
	return BurrowCase.line("paper/" + key)


## What the paper asks, each with have and need: [{ line, met }].
static func terms(farm: Node) -> Array[Dictionary]:
	# The book also holds kinds past the fifth; the paper never says six of five.
	var kinds: int = mini((farm.burrow_end_state["hatched"] as Array).size(), KINDS)
	var sold: int = farm.burrow_end_state["sold"]
	return [
		{ "line": line("kind" if kinds == 1 else "kinds") % [_number(kinds), _number(KINDS).to_lower()], "met": kinds >= KINDS },
		{ "line": line("sold") % [SP811.integer(sold), SP811.integer(SOLD)], "met": sold >= SOLD },
		{ "line": line("band") % [farm.credibility_band(), BAND], "met": farm.credibility_band_index() >= farm._band_index_named(BAND) },
	]


static func _number(count: int) -> String:
	return NUMBERS[count] if count < NUMBERS.size() else SP811.integer(count)


## A line for every condition still missing. The command and the page both ask this.
static func missing(farm: Node) -> Array[String]:
	var out: Array[String] = []
	for term: Dictionary in terms(farm):
		if not term["met"]:
			out.append(term["line"])
	return out


## Host: `people` is how many names the page showed, so that nobody is signed for unseen.
static func put_name(farm: Node, who: String, people: int) -> Dictionary:
	var why: String = BurrowSoil._guard(farm, who, "cards")
	if why == "" and BurrowCase.ORDER.find(farm.burrow_end_stage) < BurrowCase.ORDER.find("walkout"):
		why = line("before")
	if why != "":
		return BurrowSoil._reply(false, why)
	if farm.burrow_end_state["signed"] != 0:
		return BurrowSoil._reply(true, line("already"))
	var gaps: Array[String] = missing(farm)
	if not gaps.is_empty():
		return BurrowSoil._reply(false, " ".join(gaps))
	if people != farm.players_present().size():
		return BurrowSoil._reply(false, line("people"))
	# A clock far past any day a book may hold must not make the save unloadable.
	farm.burrow_end_state["signed"] = mini(GameClock.get_day_index(), BurrowCase.MAX_DAY)
	farm.burrow_end_changed.emit()
	return BurrowSoil._reply(true, line("done"))


## The frame on the certificate wall, or {} while unsigned.
static func wall(farm: Node) -> Dictionary:
	var day: int = farm.burrow_end_state["signed"]
	return {} if day == 0 else { "title": line("frame") % day, "day": day }


## Kinds and sales aren't held against it: what the paper asks may change, and must never refuse a save.
static func problem(state: Dictionary) -> String:
	if not BurrowSoil._whole(state["signed"], 0, BurrowCase.MAX_DAY) \
			or (state["signed"] != 0 and BurrowCase.ORDER.find(state["stage"]) < BurrowCase.ORDER.find("walkout")):
		return "'burrow_end_state' has a bad signing day."
	return ""


## A clock can move behind the paper.
static func mend(state: Dictionary, today: int) -> bool:
	if state["signed"] <= today:
		return false
	state["signed"] = today
	return true
