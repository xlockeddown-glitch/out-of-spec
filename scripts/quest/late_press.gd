class_name LatePress
extends RefCounted
## Presses that mean something else once the other player has moved the work on (slice 1161). A guest's carries a
## short key for the page it was pressed on, and the host does it only while its own page has the same key: the
## second of two presses on one page is refused, not done to the next one. The key comes from the synced state,
## so it changes with the page. Presses that do no harm twice, or that say themselves what they saw, are not here.

## Each such action and how many arguments it has before the key.
const TAKES: Dictionary[StringName, int] = {
	&"chet_judge": 1, &"nana_listen": 0, &"nana_fix": 0, &"nana_aim": 2, &"maybe_read": 1, &"maybe_tea": 0,
	&"barrel_wait": 0, &"turn_walk_valve": 2, &"use_walk_piece": 3, &"lay_substrate": 2, &"line_measure": 2,
	&"well_check": 0, &"well_trim": 0, &"well_listen": 1, &"well_reset": 3,
	&"river_listen": 0, &"river_test": 2, &"river_trim": 1, &"river_prove": 1, &"river_set_meter": 0,
	&"plant_filter_check": 0, &"plant_filter_service": 0, &"plant_feed": 1, &"plant_set_range": 1, &"plant_dip": 0,
	&"plant_zero_level": 0, &"plant_balance": 0, &"marmalade_check": 2, &"marmalade_trim": 2, &"marmalade_listen": 2,
}


static func words() -> String:
	return str(DataManager.get_value(&"late_press", "changed"))


static func has_key(action: StringName, arguments: Array) -> bool:
	return TAKES.has(action) and arguments.size() == TAKES[action] + 1


## What the page for `action` shows now, as far as the press depends on it.
static func key(farm: Node, action: StringName, arguments: Array) -> String:
	var seen: Array = []
	match action:
		&"chet_judge":  # Whether the fuel has been measured and the lever notched changes the right answer.
			var chet: Dictionary = farm.chet_state
			seen = [chet.measured > 0.0, chet.notch]
		&"nana_listen", &"nana_fix", &"nana_aim":  # Each place she drives to has its own question.
			var nana: Dictionary = NanaCase.of(farm.second_state)
			seen = [nana.road, nana.fixes, nana.row]
			# Both may listen to one row, as long as that can't run past its end and send her off.
			if action == &"nana_listen":
				seen.append(maxi(nana.reads.size(), NanaCase.ROW_MIN - NanaCase.STITCH_PINGS))
			else:  # A wrong answer costs time and leaves the question as it was.
				seen.append(int(nana.tries))
		&"maybe_read":  # Not the readings: two players may take different ones at once.
			seen = [farm.maybe_state.open, farm.maybe_state.case.get("stage", "")]
		&"maybe_tea":  # The button names the part of the day that the tea lasts to.
			seen = [GameClock.get_day_index(), MaybeCase.day_part(GameClock.get_hour())]
		&"barrel_wait":  # Not the dial: it climbs by itself while the pump runs.
			seen = [snappedf(float(farm.barrel_state.get("hours", 0.0)), 0.001), farm.barrel_state.get("pumping", false)]
		&"turn_walk_valve", &"use_walk_piece":
			var area: WalkAreaState = farm.walk_area_state(arguments[0])
			if area != null:
				seen = [area.turned(arguments[1])]
		&"lay_substrate":
			seen = [farm.tank_substrates.get(arguments[0], "")]
		&"line_measure":
			seen = [SpiderLine.card(farm.line_state, arguments[0]).get("n", 0)]
		_:  # A job that takes time: the hours worked there so far, which every such job adds to.
			var work: Dictionary = { "well": farm.well_state, "marmalade": farm.barrel_state }.get(action.get_slice("_", 0), farm.river_state)
			seen = [snappedf(float(work.get("hours", 0.0)), 0.001)]
	return str(seen)
