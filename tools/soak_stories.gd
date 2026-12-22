extends RefCounted
## The stories in the order they are meant to be played, for the farmer that knows them. Wrong answers are
## left to the random farmer. Numbers a player reads off a dial are read from the farm here.

## First word of the commands -> what to say, in order. Each line is asked for until it is refused.
const SAID: Dictionary[String, Array] = {
	"claim_": [["scoop"], ["hook", "empty"], ["hook", "tin"], ["weigh", 0], ["weigh", 1], ["weigh", 2], ["weigh", 3]],
	"river_": [["power", true], ["speed", 15], ["listen"], ["test", "before", 100], ["trim", "before"], ["test", "before", 100], ["test", "after", 100], ["trim", "after"], ["test", "after", 100], ["prove", 0.0], ["set_meter"], ["prove", 0.0]],
	"downstream_": [["talk", "fish"], ["talk", "smell"], ["talk", "panel"], ["talk", "tap"], ["talk", "gauge"], ["talk", "pump_told"], ["talk", "meter_told"], ["talk", "range_told"], ["water", "farm"], ["water", "colony"], ["talk", "old_one"], ["old_one", "release"], ["old_one", "keep"]],
	"plant_": [["filter_check"], ["filter_service"], ["filter_check"], ["feed", 4], ["feed", 8], ["feed", 12], ["feed", 16], ["feed", 20], ["set_range", 0], ["feed", 4], ["feed", 8], ["feed", 12], ["feed", 16], ["feed", 20], ["dip"], ["zero_level"], ["dip"], ["balance"], ["deliver", "farm", 200], ["deliver", "colony", 200]],
	"short_": [["hear"], ["weigh", "own", "check"], ["weigh", "own", "half"], ["weigh", "own", "full"], ["weigh", "bnh", "check"], ["weigh", "bnh", "half"], ["weigh", "bnh", "full"], ["read"], ["name", "percent"], ["name", "fixed"], ["name", "step"], ["name", "scale"], ["name", "sticker"], ["settle", "quiet"]],
	"groundfall_": [["step", "meet"], ["step", "shelter"], ["step", "zero"], ["step", "span"], ["answer", "fit", "gain", 3990], ["answer", "fit", "gain", 4000], ["step", "here"], ["step", "card"], ["answer", "why", "pressure"], ["step", "sign"]],
	"ring_": [["step", "answer"], ["step", "swap"], ["answer", "sort", "room_unit"], ["step", "span"], ["answer", "days", "", 100, 4], ["answer", "scrub", "", 180], ["answer", "places", "", 170], ["step", "tell"]],
	"vote_": [["step", "quade"], ["step", "dov"], ["choose", "stay"], ["step", "meet"]],
	"sticks_": [["step", "enter"], ["step", "knock"], ["step", "wipe"], ["step", "meet"], ["step", "read"], ["step", "say_who"], ["step", "say_long"], ["step", "say_lunch"]],
	"bridge_": [["step", "look"], ["step", "gap"], ["step", "gap"], ["step", "gap"], ["step", "match"], ["step", "temps"], ["answer", "cause", "temperature"], ["answer", "span", "", 24000], ["step", "hear_b"], ["step", "hear_s"], ["choose", "bar"], ["step", "sign"]],
	"quiet_": [["step", "enter"], ["step", "look"], ["step", "meet"], ["step", "eat"], ["step", "count"], ["step", "ask"], ["step", "watch"], ["step", "m4"], ["step", "m2"], ["step", "m1"], ["answer", "dead", 200], ["answer", "most", 5000], ["answer", "alarm", 4000], 
		["step", "beds"], ["answer", "places", 34], ["step", "hear_philippa"], ["step", "hear_bertram"], ["step", "hear_hush"], ["step", "plan_one"], ["step", "ready"],
		["step", "next"], ["step", "next"], ["step", "next"], ["step", "next"], ["step", "next"], ["step", "hand_out"]],
	"door_": [["hold", 1.0], ["hold", 2.0], ["grease"], ["hold", 1.0], ["hold", 2.0], ["wipe"]],
	"hygro_": [["open"], ["clue", "lin"], ["clue", "paper"], ["check", "30"], ["check", "50"], ["check", "75"], ["tie", "seal"], ["tie", "door"], ["fix", "add"], ["fix", "leave"], ["fix", "off"], ["cause", "spiders"], ["cause", "date"], ["cause", "high"], ["cause", "kestrel"], ["catch", "dry"]],
	"old_std_": [["hear"], ["run", "mass", "a"], ["run", "mass", "b"], ["call", "mass", "worn"], ["call", "mass", "within"], ["run", "block", "a"], ["run", "block", "b"], ["call", "block", "worn"], ["call", "block", "within"], ["run", "thermometer", "a"], ["run", "thermometer", "b"], ["call", "thermometer", "worn"], ["call", "thermometer", "within"], ["effect", "heavy"], ["effect", "light"], ["file"]],
	"chet_": [["hear"], ["guess", "can"], ["guess", "kettle"], ["guess", "bucket"], ["name", "times"], ["use", "liters"], ["judge", "unsure"], ["measure"], ["notch"], ["judge", "yes"], ["lever"]],
	"certainty_": [["step", "hear"], ["step", "subscribe"]],
	"recal_": [["start", []], ["send"], ["ask"]],
	"transfer_": [["sign"], ["read", "ice"], ["read", "gallium"], ["call", "in"], ["call", "unsure"], ["call", "out"], ["kettle"]],
	"maybe_": [["tea"], ["hold_bench", true]],
}


## [action, arguments] rows for one story, the numbers filled from the action's own defaults.
static func lines(prefix: String, commands: Node, words: RefCounted) -> Array:
	var out: Array = []
	for row: Array in SAID.get(prefix, []):
		var action := StringName(prefix + str(row[0]))
		if action in commands.ACTIONS:
			if row == ["prove", 0.0]:  # long enough to fill most of the tank, as the meter tells a player
				var liters_per_s: float = maxf(RiverPump.true_flow_lpm_state(GameState.river_state) / 60.0, 0.01)
				row = ["prove", clampf(RiverPump.num("TANK_L") * 0.85 / liters_per_s, 1.0, RiverPump.num("PROVE_MAX_S"))]
			elif row == ["set_range", 0]:  # what the flow meter's own plate says
				row = ["set_range", int(WaterPlant.num("RANGE_HI_LPM"))]
			var fitted: Variant = words.fit(commands, action, row.slice(1))
			if fitted is Array:
				out.append([action, fitted])
	return out


## Orin's pins: a sight from each cross, a look at each foot, the moved pin left out, then the hole.
static func survey(farmer: RefCounted) -> int:
	var done: int = 0
	for use: Dictionary in SurveyCase._uses(GameState.survey_state):
		await farmer.on_foot(use["at"])
		if use["survey"] == "sight":
			done += int(await farmer.act(&"survey_sight"))
		elif use["survey"] == "foot":
			done += int(await farmer.act(&"survey_look"))
	for use: Dictionary in SurveyCase._uses(GameState.survey_state):
		if use["survey"] != "board":
			continue
		await farmer.on_foot(use["at"])
		await farmer.act(&"survey_leave_out", [SurveyCase.ROZ_PIN, true])
		if await farmer.act(&"survey_answer", [SurveyCase.RIGHT_KIND]):
			done += 1
			await farmer.on_foot(SurveyCase._v(GameState.survey_state.answer.at))
			done += int(await farmer.act(&"survey_dig"))
			break
	return done


## Roz's rig, from the pad to the last pipe: it stands at the stake and minds the line's true pressure.
static func well(farmer: RefCounted) -> void:
	if not ClaimCase.is_good(GameState.claim_state):
		return
	await farmer.on_foot(WellRig.seam_of(GameState))
	await farmer.act(&"well_setup")
	var state: Dictionary = GameState.well_state
	if not WellRig.has_rig(state) or str(state.stage) == "done":
		return
	await farmer.on_foot(WellRig._v(state.site))
	await farmer.act(&"well_bolt")
	await farmer.act(&"well_check")
	await farmer.act(&"well_trim")
	for i: int in 40:
		state = GameState.well_state
		if str(state.stage) == "done":
			break
		var middle: float = (WellRig.band_lo() + WellRig.band_hi()) / 2.0
		var notch: int = roundi((middle - WellRig.num("BASE_KPA") - int(state.pipes) * WellRig.num("PIPE_KPA")) / WellRig.num("STEP_KPA"))
		await farmer.act(&"well_valve", [notch])
		await farmer.act(&"well_listen", [false])
		if not await farmer.act(&"well_pipe") and not await farmer.act(&"well_push", [-1, -1, -1, false]):
			break


## A tank filled, drained to the mark and sold, then the marmalade rounds that follow it.
static func barrel(farmer: RefCounted) -> void:
	if str(GameState.well_state.get("stage", "")) != "done":
		return
	await farmer.on_foot(WellRig._v(GameState.well_state.site))
	if not BarrelCase.has_barrel(GameState.barrel_state):
		await farmer.act(&"barrel_setup")
	if GameState.marmalade_state.get("phase", "rest") == "rest":
		await farmer.act(&"marmalade_next", [])
	if not BarrelCase.has_barrel(GameState.barrel_state):
		return
	var bare: Array = [-1.0, 0, false, false]
	var marmalade: bool = GameState.marmalade_state.get("phase", "") == "fill"
	if marmalade:
		var middle: float = (WellRig.band_lo() + WellRig.band_hi()) / 2.0
		for notch: int in WellRig.whole("VALVE_MAX") + 1:
			await farmer.act(&"marmalade_valve", [notch, -1, 0])
			if MarmaladeRun.band(GameState) == GaugeRules.band_state(middle, WellRig.band_lo(), WellRig.band_hi()):
				break
		for job: StringName in [&"marmalade_listen", &"marmalade_check", &"marmalade_trim"]:
			await farmer.act(job, [-1, 0])
	await farmer.act(&"barrel_weight", [true] + bare)
	await farmer.act(&"barrel_span", [-int(BarrelCase.ensure_secret(GameState).get("error", 0))] + bare)
	await farmer.act(&"barrel_weight", [false] + bare)
	await farmer.act(&"barrel_pump", [true] + bare)
	for i: int in 14:
		if float(GameState.barrel_secret.get("kg", 0.0)) >= BarrelCase.num("GOOD_LO") + 5.0 or not await farmer.act(&"barrel_wait"):
			break
	await farmer.act(&"barrel_pump", [false] + bare)
	for i: int in 8:
		if float(GameState.barrel_secret.get("kg", 0.0)) <= BarrelCase.num("GOOD_HI") or not await farmer.act(&"barrel_drain", bare):
			break
	if not marmalade:
		await farmer.act(&"barrel_sell", bare)
		return
	if await farmer.act(&"marmalade_seal", [-1] + bare) or str(GameState.marmalade_state.get("drum_at", "")) == "pad":
		await farmer.drive(WellRig._v(GameState.well_state.site) + Vector2(4, 0))
		await farmer.on_foot(WellRig._v(GameState.well_state.site) + Vector2(2, 0))
		await farmer.act(&"marmalade_load", [-1])
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		await farmer.drive(Vector2(bay.x, bay.z))
		await farmer.act(&"marmalade_sell", [-1, ""])


## The farm's end of the Larder: the crate, the harvests and the rocket. The dock's end is in the moon trip.
static func larder(farmer: RefCounted) -> void:
	await farmer.in_rover()
	await farmer.act(&"larder_crate")
	await farmer.drive(Shuttle.TERMINAL_AT + Vector2(0, 2))
	await farmer.act(&"larder_harvest")
	for wax: String in OrangeSeal.WAXES:
		await farmer.act(&"larder_seal", [wax, OrangeSeal.LABELS[0]])
	await farmer.act(&"larder_export")


static func coffee(farmer: RefCounted) -> void:
	var pose: Dictionary = GameState.coffee_truck_pose()
	if not bool(pose.get("serving", false)):
		return
	await farmer.on_foot(pose["hatch"])
	await farmer.act(&"coffee_buy")
	for i: int in 3:
		var ticket: Variant = await farmer.ask(&"coffee_take_order")
		if not farmer.did(ticket):
			return
		if GameState._coffee_tickets.has(ticket["number"]):
			GameState._coffee_tickets[ticket["number"]]["taken_ms"] = -1000000  # its wait is in real seconds
		var order: Dictionary = CoffeeOrders.order(GameState.world_seed, int(ticket["day"]), int(ticket["number"]))
		await farmer.act(&"coffee_serve", [int(ticket["number"]), int(ticket["day"]), CoffeeOrders.pour_text(CoffeeOrders.posy_pour(order))])


## Odd jobs in the dome that no quest asks for: beds, shelves, trays' floor, the clothes on the robot.
static func home(farmer: RefCounted, words: RefCounted) -> void:
	if farmer.money() > farmer.KEEP_CR * 2:
		await farmer.act(&"upgrade_house", [int(GameState.house_state.get("tier", 0)) + 1])
		await farmer.act(&"buy_decor", [farmer._one(words.ids["decor"])])
		await farmer.act(&"buy_substrate", [farmer._one(words.ids["substrates"])])
	for tank: String in ["main"] + GameState.enclosures.keys():
		await farmer.act(&"lay_substrate", [tank, farmer._one(words.ids["substrates"])])
	for i: int in 3:
		var cell := Vector3i(farmer.rng.randi_range(-4, 6), 0, farmer.rng.randi_range(-4, 6))
		for piece: Variant in GameState.decor_found.keys():
			await farmer.act(&"place_decor", [str(piece), cell, farmer.rng.randi_range(0, 3)])
	await farmer.act(&"set_lab_coat_color", [farmer._one(["white", "teal", "navy", "gray"])])
	for certificate: Variant in (GameState.xp_certificates.get(farmer.who, {}) as Dictionary).keys():
		for skill: String in GameState.skill_ids():
			if await farmer.act(&"spend_xp_certificate", [str(certificate), skill]):
				break
