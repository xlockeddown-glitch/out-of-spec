extends RefCounted
## A guest never hears GameClock.day_started. These checks are the screens that
## used to keep yesterday until that signal, plus a list of every other listener.

const PhoneScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const ShoeView := preload("res://scripts/world/horseshoe_view.gd")
const Horseshoe := preload("res://scripts/ui/horseshoe_round.gd")
const VISIT := "netties_two_inventions"
## Files that still connect day_started and must not follow it on a guest.
## GameState and main_farm also listen to guest_time_shown, for a different job.
const MUST_EXPLAIN: Array[String] = ["scripts/autoload/GameState.gd", "scripts/main_farm.gd"]
const REASONS: Dictionary[String, String] = {
	"scripts/autoload/GameState.gd": "Host morning rules. The regrow signal comes through FarmSync.SHOW_THE_DAY.",
	"scripts/autoload/SaveGame.gd": "Host autosave at morning. A guest returns before the write.",
	"scripts/main_farm.gd": "The stall already follows guest_time_shown. The sentinel returns immediately for a guest.",
	"scripts/basalt_tunnels.gd": "The scene rebuilds depth every frame, and that rebuild compares the day.",
	"scripts/world/colony_mine.gd": "The mine rebuilds depth every frame, and that rebuild compares the day.",
	"scripts/world/flooded_aquifer.gd": "The aquifer rebuilds depth every frame, and that rebuild compares the day.",
	"scripts/world/ice_caves.gd": "The ice caves rebuild depth every frame, and that rebuild compares the day.",
	"scripts/world/olympus_hub.gd": "The hub rebuilds depth every frame, and that rebuild compares the day.",
	"scripts/world/polar_hub.gd": "The hub rebuilds depth every frame, and that rebuild compares the day.",
	"scripts/world/valles_hub.gd": "The hub rebuilds depth every frame, and that rebuild compares the day.",
	"scripts/dome/terrarium.gd": "A slow timer in _process compares the skin and the hoard to the clock.",
	"scripts/ui/actions_menu_ui.gd": "It only closes the end-of-day page, and that page already notices the day.",
	"scripts/ui/barrel_ui.gd": "The same refresh listens to marmalade_changed, which a guest hears on the new day.",
	"scripts/world/buying_meter.gd": "The same refresh listens to marmalade_changed, which a guest hears on the new day.",
	"scripts/ui/short_ui.gd": "The same refresh listens to marmalade_changed, which a guest hears on the new day.",
	"scripts/ui/line_ui.gd": "The same refresh listens to line_changed, which a guest hears on the new day.",
	"scripts/ui/long_recal_ui.gd": "The same refresh listens to recal_changed and drift_exposure_changed, both in FarmSync.SHOW_THE_DAY.",
	"scripts/ui/quest_guide.gd": "The same refresh listens to drift_exposure_changed, which a guest hears on the new day.",
	"scripts/ui/rod_bench_ui.gd": "The same refresh listens to drift_exposure_changed, which a guest hears on the new day.",
	"scripts/ui/vote_ui.gd": "The same refresh listens to groundfall_changed, which a guest hears on the new day.",
	"scripts/world/b_shift_room.gd": "The room checks the day in _process and also hears sticks_changed from FarmSync.",
	"scripts/world/belt_hub.gd": "_process compares the console day and redraws the hint.",
	"scripts/world/empty_lots.gd": "due() is host-only. A settled house arrives through side_changed.",
	"scripts/world/groundfall_camp.gd": "The same refresh listens to groundfall_changed, which a guest hears on the new day.",
	"scripts/world/landing_dressing.gd": "The larder picture also refreshes from larder_changed, which a guest hears on the new day.",
	"scripts/world/moon_cave.gd": "_process rebuilds the finds when the day differs.",
	"scripts/world/station_plazas.gd": "_process compares the market day and redraws.",
	"scripts/world/survey_nails_view.gd": "The same refresh listens to nails_changed, which a guest hears on the new day.",
	"scripts/ui/skipping_round.gd": "A throw checks the day every frame, and the stones follow skipping_changed.",
	"scripts/world/waterside.gd": "_process compares the day and the night. Left as it is.",
}


func test_a_guest_sees_the_visitor_leave() -> String:
	var days: float = GameClock.elapsed_days
	var had: bool = GameState.gem_state.has(ShownFirst.KEY)
	var saved: Variant = GameState.gem_state.get(ShownFirst.KEY, {}).duplicate(true)
	GameState.gem_state[ShownFirst.KEY] = _visit(GameClock.get_day_index())
	var visitor := GameVisitor.new()
	_root().add_child(visitor)
	var why := ""
	if visitor.now.get("who", "") != "nettie":
		why = "Today's visitor never stood up."
	elif _same_day_keeps(func() -> bool: return visitor.now.get("who", "") == "nettie"):
		why = "The same morning must leave the visitor where they are."
	else:
		var deal: Dictionary = (GameState.gem_state[ShownFirst.KEY] as Dictionary).duplicate(true)
		_guest_clock(float(GameClock.get_day_index()))
		if not visitor.now.is_empty():
			why = "A guest still sees yesterday's visitor."
		elif GameState.gem_state[ShownFirst.KEY] != deal:
			why = "A guest morning changed the game deal."
	_drop(visitor)
	GameClock.elapsed_days = days
	if had:
		GameState.gem_state[ShownFirst.KEY] = saved
	else:
		GameState.gem_state.erase(ShownFirst.KEY)
	return why


func test_a_guest_sees_nettie_come_back() -> String:
	var days: float = GameClock.elapsed_days
	var had: bool = GameState.gem_state.has(ShownFirst.KEY)
	var saved: Variant = GameState.gem_state.get(ShownFirst.KEY, {}).duplicate(true)
	GameState.gem_state[ShownFirst.KEY] = _visit(GameClock.get_day_index())
	var corner := TryoutCornerProps.new()
	_root().add_child(corner)
	var why := ""
	if corner._stand.visible:
		why = "Nettie should be away while she shows a game."
	elif _same_day_keeps(func() -> bool: return not corner._stand.visible):
		why = "The same morning must leave Nettie where she is."
	else:
		_guest_clock(float(GameClock.get_day_index()))
		if not corner._stand.visible:
			why = "A guest still sees Nettie away on the new day."
	_drop(corner)
	GameClock.elapsed_days = days
	if had:
		GameState.gem_state[ShownFirst.KEY] = saved
	else:
		GameState.gem_state.erase(ShownFirst.KEY)
	return why


func test_a_guest_drops_yesterdays_shoe() -> String:
	var days: float = GameClock.elapsed_days
	var waiting: bool = FarmCommands._waiting
	var wait_id: int = FarmCommands._waiting_id
	var round: Control = Horseshoe.new()
	_root().add_child(round)
	round.waiting = true
	round.show()
	var generation: int = round.generation
	var why := ""
	if not round.visible or not round.waiting:
		why = "The shoe round did not open."
	elif _same_day_keeps(func() -> bool: return round.visible and round.waiting and round.generation == generation):
		why = "The same morning must leave the shoe round open."
	else:
		_guest_clock(float(GameClock.get_day_index()))
		if round.visible or round.waiting or round.generation == generation:
			why = "A guest can still finish yesterday's shoe throw."
		elif FarmCommands._waiting_id == wait_id:
			why = "A guest morning did not drop the local wait."
	_drop(round)
	GameClock.elapsed_days = days
	FarmCommands._waiting = waiting
	FarmCommands._waiting_id = wait_id
	return why


func test_a_guest_refreshes_pinned_ideas() -> String:
	var days: float = GameClock.elapsed_days
	var choice: Dictionary = GameState._idea_choice
	var phone: FieldPhoneHUD = PhoneScene.instantiate()
	_root().add_child(phone)
	var why := ""
	var button: Button = phone._idea_buttons[0]
	if phone._idea_hint == null or phone._idea_day != GameClock.get_day_index():
		why = "The phone did not read today's ideas."
	else:
		button.text = "Yesterday's job"
		var day: int = phone._idea_day
		if _same_day_keeps(func() -> bool: return button.text == "Yesterday's job" and phone._idea_day == day):
			why = "The same morning must not redraw the ideas."
		else:
			_guest_clock(float(GameClock.get_day_index()))
			why = _ideas_followed(phone, button, "A guest still reads yesterday's ideas.")
	_drop(phone)
	GameClock.elapsed_days = days
	GameState._idea_choice = choice
	return why


func test_a_guest_sees_the_shoe_back_on_the_rack() -> String:
	var days: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
	var runs: Dictionary = GameState.pitch_runs
	var gems: Dictionary = GameState.gem_state
	var who: String = GameState.local_player_id
	GameState.gem_state = gems.merged({KeptSpots.KEY: {"world": GameState.world_seed,
		"last": {KeptSpots.PIT: Horseshoe.Rules.SITES[0]}, "day": GameClock.get_day_index(), "today": {}}}, true)
	var pit := ShoeView.new()
	_root().add_child(pit)
	var run := {"day": GameClock.get_day_index(), "at": pit.center, "held": true, "number": 1,
		"line": 0, "shots": PackedVector3Array(), "age": 0.0}
	GameState.pitch_runs = {who: run}
	FarmCommands.guest = true
	pit._process(0.0)
	var before: bool = pit.sets.has(who) and not pit.rack[0].visible
	_guest_clock(float(GameClock.get_day_index()))
	pit._process(0.0)
	var after: bool = not pit.sets.has(who) and pit.rack[0].visible
	_drop(pit)
	GameState.gem_state = gems
	GameState.pitch_runs = runs
	FarmCommands.guest = guest
	GameClock.elapsed_days = days
	if not before:
		return "The pit did not show the guest's held shoe."
	return "" if after else "Yesterday's shoe stayed out while the round packet was late."


func test_a_guest_sees_the_gift_finished() -> String:
	var days: float = GameClock.elapsed_days
	var gifts: Dictionary = GameState.station_gifts
	var id := "market_clock"
	GameState.station_gifts = {id: {"day": GameClock.get_day_index(), "by": GameState.local_player_id, "farm": ""}}
	var page := LongListGifts.new()
	_root().add_child(page)
	page.pick(id)
	var where: String = StationGifts.place(id)
	var before: bool = page._state.text.contains(StationGifts.word("building") % where)
	_guest_clock(float(GameClock.get_day_index()))
	var after: bool = page._state.text.contains(StationGifts.word("standing") % where)
	_drop(page)
	GameState.station_gifts = gifts
	GameClock.elapsed_days = days
	if not before:
		return "The clock was already finished on the day it was given."
	return "" if after else "The gifts page still says the clock is being built."


func test_a_guest_hears_nanas_new_line() -> String:
	var days: float = GameClock.elapsed_days
	var saved: Dictionary = GameState.second_state
	var book: Dictionary = EchoCase.clean()
	book.merge({"entered": true, "found": 0, "round": 0, "met": true, "home": true}, true)
	GameState.second_state = saved.merged({EchoCase.KEY: book}, true)
	var page := EchoUI.new()
	page.mode = "home"
	_root().add_child(page)
	var before: bool = _has_words(page, EchoCase.said_today(GameClock.get_day_index()))
	_guest_clock(float(GameClock.get_day_index()))
	var after: bool = _has_words(page, EchoCase.said_today(GameClock.get_day_index()))
	_drop(page)
	GameState.second_state = saved
	GameClock.elapsed_days = days
	if not before:
		return "The card did not show Nana Bea's first line."
	return "" if after else "Nana Bea's card still has yesterday's line."


## A daily ask is new again each day, so the board's marker is looked at again.
func test_a_guest_sees_the_board_marker_again() -> String:
	var days: float = GameClock.elapsed_days
	var marker := QuestBoardMarker.new()
	_root().add_child(marker)
	var want: bool = marker.has_unseen()
	marker.visible = not want
	var why := ""
	if _same_day_keeps(func() -> bool: return marker.visible != want):
		why = "The same morning must leave the marker as it is."
	else:
		_guest_clock(float(GameClock.get_day_index()))
		if marker.visible != marker.has_unseen():
			why = "A guest still sees yesterday's marker on the quest board."
	_drop(marker)
	GameClock.elapsed_days = days
	return why


## Every day_started listener is explained here, or it also handles a guest.
func test_every_morning_listener_handles_a_guest() -> String:
	var heard: Dictionary[String, bool] = {}
	var missing: PackedStringArray = []
	for path: String in _scripts("res://scripts"):
		var source := FileAccess.get_file_as_string(path)
		var rel := path.trim_prefix("res://")
		var listens := false
		var guest_path := false
		for line: String in source.split("\n"):
			var code: String = line.get_slice("#", 0)
			if (code.contains("GameClock.day_started") and not (code.contains("day_started.is_connected") or code.contains("day_started.disconnect"))) \
				or code.contains('connect("day_started"') or code.contains('connect(&"day_started"'):
				listens = true
			if code.contains("GameClock.guest_time_shown.connect(") or code.contains("GuestMorning.watch("):
				guest_path = true
		if not listens:
			continue
		heard[rel] = true
		if REASONS.has(rel):
			if REASONS[rel].is_empty():
				missing.append(rel + " (empty reason)")
		elif rel in MUST_EXPLAIN or not guest_path:
			missing.append(rel)
	for rel: String in REASONS:
		if not heard.has(rel):
			missing.append(rel + " (stale reason)")
	for rel: String in MUST_EXPLAIN:
		if not REASONS.has(rel):
			missing.append(rel + " (must be explained)")
	var phone := FileAccess.get_file_as_string("res://scripts/ui/field_phone_hud.gd")
	if not phone.contains("GuestMorning.watch(self, _refresh_pinned)"):
		missing.append("scripts/ui/field_phone_hud.gd pinned ideas")
	return "" if missing.is_empty() else "These listen to day_started and do not handle a guest: " + ", ".join(missing)


func _has_words(root: Node, words: String) -> bool:
	var expected: String = PlayerText.glue(words)
	for label: Label in root.find_children("*", "Label", true, false):
		if label.text == expected:
			return true
	return false


func _ideas_followed(phone: FieldPhoneHUD, button: Button, problem: String) -> String:
	var row: Control = button.get_parent()
	if phone._idea_day != GameClock.get_day_index():
		return problem
	if row.visible and button.text == "Yesterday's job":
		return problem
	if phone._ideas.is_empty() and row.visible:
		return problem
	return ""


func _visit(day: int) -> Dictionary:
	return {"known": {}, "last": {}, "open": {VISIT: day}, "next": day + 1, "from": day, "day": day,
		"out": {"egg_runs": [0], "rabbit_crossings": [0]}}


## True when a guest tick on the same day already changed what was showing.
func _same_day_keeps(still: Callable) -> bool:
	_guest_clock(GameClock.elapsed_days)
	return not still.call()


func _guest_clock(host_days: float) -> void:
	var guest: bool = FarmCommands.guest
	var previous_host: float = GameClock._host_days
	var previous_limit: float = GameClock._host_limit
	FarmCommands.guest = true
	GameClock.follow(host_days, GameClock.seconds_per_day, true)
	GameClock._process(0.0)
	GameClock._host_days = previous_host
	GameClock._host_limit = previous_limit
	FarmCommands.guest = guest


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _drop(node: Node) -> void:
	if is_instance_valid(node):
		node.free()


func _scripts(root: String) -> Array[String]:
	var found: Array[String] = []
	var pending: Array[String] = [root]
	while not pending.is_empty():
		var here: String = pending.pop_back()
		var dir := DirAccess.open(here)
		if dir == null:
			continue
		for name: String in dir.get_files():
			if name.ends_with(".gd"):
				found.append(here.path_join(name))
		for name: String in dir.get_directories():
			pending.append(here.path_join(name))
	return found
