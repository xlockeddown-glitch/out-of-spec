class_name EndDayPage
extends VBoxContainer
## The actions menu's END THE DAY page: what going to bed does now, what is left
## undone today, and the second press that does it. The focus starts on NOT YET, so
## one press too many never ends the day. It asks through FarmCommands like the CO-OP
## panel's button, and says CoopBeds.here_refusal() where there is no bed.
## The words are [PLACEHOLDER].

## The player is done with the page.
signal finished

const TITLE: String = "END THE DAY"
const GO: String = "GO TO BED"
const GET_UP: String = "GET UP"
const NOT_YET: String = "NOT YET"
const STAY: String = "STAY IN BED"
const ALONE: String = "You sleep, and the next day starts at 06:00. The farm saves in the morning."
const CAMP: String = "A night at the camp uses one night of supplies."
const IN_BED: String = "You are in bed."
const STILL_UP: String = "Still up: %s."
const UNDONE: String = "Not done today: %s."
## How often the undone line is counted again while the page is up.
const RECOUNT_S: float = 1.0

var _what: Label
var _undone: Label
var _note: Label
var _back: Button
var _go: Button
var _asking: bool = false
## The day the page asks about.
var _day: int = 0
var _recount_in: float = RECOUNT_S


func _ready() -> void:
	add_theme_constant_override(&"separation", 12)
	_what = PlanBoardUI._label("", PaperTheme.INK, 22)
	add_child(_what)
	_undone = PlanBoardUI._label("", PaperTheme.INK, 22)
	add_child(_undone)
	_note = PlanBoardUI._label("", ScopeTheme.CARD_WARN, 20)
	add_child(_note)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 12)
	add_child(buttons)
	_back = PlanBoardUI._button(NOT_YET)
	_back.pressed.connect(finished.emit)
	buttons.add_child(_back)
	_go = PlanBoardUI._button(GO)
	PaperTheme.tint(_go, PaperTheme.LILAC)
	_go.pressed.connect(_on_go)
	buttons.add_child(_go)
	hide()


## Friends get in and out of bed, crops ripen and the clock can stop while the page is up.
## A guest never gets day_started, so a new day is noticed here.
func _process(delta: float) -> void:
	if not is_visible_in_tree() or _asking:
		return
	if GameClock.get_day_index() != _day:
		finished.emit()
		return
	_recount_in -= delta
	if _recount_in <= 0.0:
		_recount_in = RECOUNT_S
		_undone.text = undone_text()
	_refresh()


func open() -> void:
	_note.text = ""
	_day = GameClock.get_day_index()
	_recount_in = RECOUNT_S
	_undone.text = undone_text()
	_refresh()
	show()
	_back.grab_focus()


static func asleep() -> bool:
	return GameState.local_player_id in CoopBeds.in_bed


func _refresh() -> void:
	var here: String = CoopBeds.here_refusal()
	var down: bool = asleep()
	_what.text = what_text(down, here)
	_undone.visible = _undone.text != "" and here == "" and not down
	_note.visible = _note.text != ""
	_back.text = STAY if down else NOT_YET
	_go.text = GET_UP if down else GO
	_go.disabled = here != "" and not down


## What happens next, or why it can't (`refusal`, from CoopBeds).
static func what_text(down: bool, refusal: String) -> String:
	if refusal != "" and not down:
		return refusal
	var together: bool = FarmCommands.guest or CoopBeds.together()
	var lines: PackedStringArray = []
	if down:
		lines.append(IN_BED)
	if together or CoopSession.is_hosting():
		lines.append(CoopUI.bed_text(together, CoopSession.is_hosting()))
	elif not down:
		lines.append(ALONE)
	if together:
		var up: PackedStringArray = []
		for player_id: String in CoopSession.players:
			if player_id != GameState.local_player_id and not player_id in CoopBeds.in_bed:
				up.append(CoopUI.player_name(player_id))
		if not up.is_empty():
			lines.append(STILL_UP % ", ".join(up))
	if not down and not GameState.player_places.get(GameState.local_player_id, [ZonePresence.FARM])[0] in [ZonePresence.FARM, ZonePresence.DOME]:
		lines.append(CAMP)
	return " ".join(lines)


## One line on what the farm knows is waiting today, or "": crops ripe in the ground,
## and instruments here that reach (or are past) their due day, or whose metres another day's
## driving would use up. A standard away at OIRM
## or held by the relay is not the player's to do tonight.
static func undone_text(farm: Node = GameState, today: int = GameClock.get_day_index()) -> String:
	var ripe: int = 0
	for cell: Variant in farm.plantings:
		if farm.is_crop_ready(cell):
			ripe += 1
	var due: Array[String] = []
	for id: String in farm.unit_ids() + farm.standard_ids():
		var sensor: DriftingSensor = farm.get_sensor(id)
		if sensor != null and sensor.runs_out_today(today) and not farm.at_oirm.has(id) and not sensor.relay_disciplined:
			due.append(farm.instrument_name(id))
	var parts: PackedStringArray = []
	if ripe > 0:
		parts.append("%s ripe crop%s" % [SP811.integer(ripe), "" if ripe == 1 else "s"])
	if due.size() == 1:
		parts.append("the %s calibration" % due[0])
	elif due.size() > 1:
		parts.append("%s calibrations" % SP811.integer(due.size()))
	return "" if parts.is_empty() else UNDONE % " and ".join(parts)


func _on_go() -> void:
	if _asking:
		return
	_asking = true
	_go.disabled = true
	var answer: String = str(await FarmCommands.request(&"get_up" if asleep() else &"go_to_bed"))
	_asking = false
	if not is_inside_tree() or not is_visible_in_tree():
		return  # Alone, the new day has already closed the menu.
	_note.text = answer
	_refresh()
	_back.grab_focus()
