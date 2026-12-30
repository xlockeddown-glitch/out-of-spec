class_name TodayNotes
extends Node
## Read the stands already on screen. No ground search while walking.

const NEAR_M := 6.0
const PAUSE := 5.0
const READ_SECONDS := 2.0

var _farm: Node
var _hud: FieldPhoneHUD
var _stands: Dictionary[String, Node]
var _wait := 0.0
var _shown := ""
var _player := ""
var _pending := ""
var _shown_for := 0.0


func _init(farm: Node) -> void:
	name = "TodayNotes"
	_farm = farm
	_hud = farm._hud
	_stands = {
		"dew_trays": farm._dew, "knock_stones": farm._knocks, "puff_boats": farm._boats,
		"wash_lines": farm._wash, "frost_zippers": farm._frost, "core_halves": farm._cores,
		"grit_sieve": farm._grit, "rabbit_crossings": farm._rabbits, "mug_trays": farm._mugs,
		"lins_display": farm._display, "asterisk_says": farm._asterisk, "say_again_chet": farm._radios,
		"pollen_puffs": farm._pollen, "egg_runs": farm._eggs,
	}
	# Let the gnats speak first, even on the same frame.
	farm._gnats.line.connect(_give_way.unbind(1))
	process_priority = 1


func _give_way() -> void:
	if _shown != "" and _farm._hover_hint.text == _shown:
		_farm._inspect_left = 0.0
		_farm._hover_hint.text = ""
	_shown = ""
	_wait = PAUSE


func _quiet(who: String) -> bool:
	if who == "" or not CoopWalkers.on_farm(who) or who in CoopWalkers.driving or who in CoopWalkers.rolling:
		return false
	if who in CoopBeds.in_bed or CoopWalkers.hands_busy(who) or RoverController.input_blocked:
		return false
	if SceneSwitcher.swap_pending() or PlaytestNotes.is_typing() or VerbPrompt.screen_held(get_tree()):
		return false
	if not _hud.is_visible_in_tree() or not _farm._hover_hint.is_visible_in_tree() or _hud.has_keys():
		return false
	if not _hud.put_away and (_hud.is_bay_open() or _hud.current_page() != FieldPhoneHUD.Page.DRIVE):
		return false
	if not _hud._alerts.is_empty() or _hud._warning_banner.visible:
		return false
	return not _hud.put_away or _hud.strip._lines.is_empty()


func _process(delta: float) -> void:
	var who := GameState.local_player_id
	if _shown != "":
		if _farm._hover_hint.text != _shown:
			_shown = ""
		elif _player != who or not _quiet(who):
			_give_way()
		elif _pending != "":
			_shown_for += delta
			if _shown_for >= READ_SECONDS:
				HazardHints.first_time(_pending)
				_pending = ""
	_wait -= delta
	if _wait > 0:
		return
	_wait = 0.2
	if _farm._inspect_left > 0 or not _quiet(who):
		return
	var words := _first_near(who, ClaimCase.foot_of(GameState, who))
	if words != "":
		_player = who
		_shown = words
		_farm._show_inspect(words)
		_wait = PAUSE


func _first_near(who: String, foot: Vector2) -> String:
	var near: Array[Dictionary] = []
	for book: String in _stands:
		var stand: Node = _stands[book]
		if stand.day != GameClock.get_day_index():
			continue
		var best := INF
		for at: Vector2 in stand.left.values():
			best = minf(best, foot.distance_squared_to(at))
		if best <= NEAR_M * NEAR_M:
			near.append({"book": book, "gap": best})
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gap < b.gap)
	for item: Dictionary in near:
		var key := "today|%s|%s" % [who, item.book]
		if not HazardHints.seen_key(key):
			_pending = key
			_shown_for = 0.0
			return TodaySpots.GAMES[item.book][2]
	return ""
