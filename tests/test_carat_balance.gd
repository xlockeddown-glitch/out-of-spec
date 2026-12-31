extends "res://tests/coop_farm.gd"
## The carat balance: the data, the two weighings, writing the weight, prices, saves, co-op, the stand and the screen.

const ME := GameState.HOST_PLAYER_ID
const DOME_SCENE: PackedScene = preload("res://scenes/dome_interior.tscn")
const BuyerPage: GDScript = preload("res://scripts/ui/buyer_page.gd")
const FIGURES: Dictionary = {"ruby": [3.95, 4.10], "star_sapphire": [3.95, 4.10], "emerald": [2.67, 2.78],
	"opal": [1.98, 2.25], "alexandrite": [3.70, 3.78], "cats_eye": [3.70, 3.78], "watermelon_tourmaline": [2.90, 3.20],
	"peridot": [3.28, 3.40], "tidestone": [2.98, 3.04], "dustrose": [2.55, 2.62], "frostlight": [2.30, 2.36],
	"duskglass": [2.42, 2.50], "emberheart": [3.55, 3.62], "ringlight": [2.80, 2.86]}


func _stone(gem: String, carat_tenths: int = 24, clarity: int = 500, day: int = 3) -> Dictionary:
	return {"gem": gem, "carat_tenths": carat_tenths, "clarity": clarity, "place": "mine_crawl", "day": day}


## Runs `body` on a farm of its own that owns the weights, with the host in the dome.
func _with(body: Callable, owned: bool = true) -> String:
	var held: Array = [GameClock.elapsed_days, FarmCommands.guest]
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 8.0)
	FarmCommands.guest = false
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(2026)
	gs.reset_credibility()
	_afford(gs)
	gs.player_places[ME] = [ZonePresence.DOME, 0]
	var problem: String = gs.buy_standard(CaratBalance.WEIGHTS_ID) if owned else ""
	if problem == "":
		if owned:
			gs.calibrate(CaratBalance.ID)
		problem = body.call(gs)
	gs.free()
	GameClock.elapsed_days = held[0]
	FarmCommands.guest = held[1]
	return problem


func _afford(gs: GameStateScript) -> void:
	gs.credits = 5000
	gs.crystal_ore = 50
	gs.tier1_unlocked = true
	gs.lab_xp = gs.xp_for_level(20)


func _hold(gs: GameStateScript, row: Dictionary, who: String = ME) -> Dictionary:
	gs.gem_state[who] = {"stones": [row]}
	return row


## Where a player sets the rider: the closest step.
func _level(gs: GameStateScript, row: Dictionary) -> int:
	return roundi(CaratBalance.stone_level(gs, row) / 5.0) * 5


func _weigh(gs: GameStateScript, row: Dictionary) -> String:
	return gs.weigh_gem(0, Gems.stamp(row), row.carat_tenths, _level(gs, row), ME)


# --- Data and the weighings -------------------------------------------------------

func test_data_is_sound() -> String:
	var gems: Dictionary = Gems.data().gems
	for id: String in gems:
		if [gems[id].density_low, gems[id].density_high] != FIGURES.get(id, []):
			return "%s does not have the checked figures." % id
	# Every weight a stone can have must be possible with the brass in the box.
	var sums: Dictionary = {0: true}
	for tenths: int in CaratBalance.brass():
		for sum: int in sums.keys():
			sums[sum + tenths] = true
	for tenths: int in range(int(Gems.data().carat_tenths_min), int(Gems.data().carat_tenths_max) + 1):
		if not sums.has(tenths):
			return "The brass weights can't make %d tenths." % tenths
	return _with(func(gs: GameStateScript) -> String:
		var unit: DriftingSensor = gs.get_sensor(CaratBalance.ID)
		var days: float = unit.mpe / unit.daily_drift_rate
		if unit.resolution != 0.005 or unit.mpe != 0.010 or days < 8.0 or days > 12.0 or unit.calibrated_by != CaratBalance.WEIGHTS_ID:
			return "The balance's figures are wrong. It lasts %.1f days." % days
		return "")


func test_a_stones_density_is_steady_and_in_range() -> String:
	for gem: String in Gems.data().gems:
		var span: Vector2i = CaratBalance.span(gem)
		var seen: Dictionary = {}
		for clarity: int in range(0, 1001, 5):
			var row: Dictionary = _stone(gem, 8 + clarity % 50, clarity)
			var density: int = CaratBalance.density_of(row)
			if density < span.x or density > span.y or density != CaratBalance.density_of(row.merged({"named": gem, "density": 300})):
				return "%s has a bad density %d." % [gem, density]
			seen[density] = true
		if seen.size() < (span.y - span.x) / 2:
			return "%s has only %d different densities." % [gem, seen.size()]
	return ""


func test_a_fresh_calibration_fits_every_gem_at_both_ends() -> String:
	return _with(func(gs: GameStateScript) -> String:
		for gem: String in Gems.data().gems:
			for tenths: int in [int(Gems.data().carat_tenths_min), int(Gems.data().carat_tenths_max)]:
				for clarity: int in range(0, 1001, 50):
					var row: Dictionary = _hold(gs, _stone(gem, tenths, clarity))
					var loss: int = _level(gs, row)
					if not CaratBalance.fits(gem, tenths, loss):
						return "A %s of %d tenths does not fit itself." % [gem, tenths]
					var said: String = _weigh(gs, row)
					if said != "" or row.get("density") != CaratBalance.measured(tenths, loss):
						return "A %s was not weighed: '%s'" % [gem, said]
		return "")


func test_drift_misleads_on_a_small_stone_only_and_calibrating_fixes_it() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var unit: DriftingSensor = gs.get_sensor(CaratBalance.ID)
		var small: Dictionary = _stone("tidestone", 8)
		var large: Dictionary = _stone("tidestone", 60)
		unit.error = 0.025
		unit.reference_offset = 0.0
		var found: Array = CaratBalance.matches("tidestone", 8, _level(gs, small))
		if found != ["emerald"]:
			return "The small stone fits %s." % [found]
		var fits: Array = CaratBalance.matches("tidestone", 60, _level(gs, large))
		if fits != ["tidestone"]:
			return "The large stone fits %s." % [fits]
		gs.calibrate(CaratBalance.ID)
		if absf(unit.observed_error) > unit.mpe or not "tidestone" in CaratBalance.matches("tidestone", 8, _level(gs, small)) \
				or CaratBalance.matches("tidestone", 60, _level(gs, large)) != (["tidestone"] as Array[String]):
			return "Calibrating did not fix the reading."
		# The reading uses what the farm can know, never the true error.
		unit.error = 0.02
		unit.reference_offset = 0.01
		return "" if is_equal_approx(CaratBalance.level_at(gs, 1000.0), 1010.0) else "The reading shows the true error.")


func test_the_verdict_never_tells_the_gem() -> String:
	var row: Dictionary = _stone("tidestone", 60)
	var loss: int = roundi(CaratBalance.lost(60, 301))
	if CaratBalance.verdict(row, 60, loss) != "" or CaratBalance.verdict(row, 60, 5) != CaratBalance.NO_MATCH:
		return "The plain readings got the wrong words."
	if CaratBalance.verdict(row.merged({"named": "peridot"}), 60, loss) != "This doesn't fit a peridot. Measure it again on the refractometer.":
		return "A wrong name was not questioned."
	loss = roundi(CaratBalance.lost(8, 288))
	return "" if CaratBalance.matches("tidestone", 8, loss).size() > 1 and CaratBalance.verdict(row, 8, loss) == CaratBalance.SMALL else "A small stone got no warning."


# --- Writing the weight -----------------------------------------------------------

func test_each_refusal_changes_nothing() -> String:
	var problem: String = _with(func(gs: GameStateScript) -> String:
		var row: Dictionary = _hold(gs, _stone("tidestone"))
		return "" if _weigh(gs, row) == CaratBalance.NOT_OWNED and not row.has("density") else "It worked before it was bought.", false)
	if problem != "":
		return problem
	return _with(func(gs: GameStateScript) -> String:
		var row: Dictionary = _hold(gs, _stone("tidestone"))
		var card: String = Gems.stamp(row)
		var at: float = CaratBalance.stone_level(gs, row)
		var before: Dictionary = gs.gem_state.duplicate(true)
		for ask: Array in [[0, "x", 24, roundi(at), Gems.STALE_TEXT], [1, card, 24, roundi(at), Gems.STALE_TEXT], [-1, card, 24, roundi(at), Gems.STALE_TEXT],
				[0, card, 23, roundi(at), CaratBalance.NOT_MATCHED], [0, card, 25, roundi(at), CaratBalance.NOT_MATCHED],
				[0, card, 24, ceili(at) + 11, CaratBalance.NOT_LEVEL], [0, card, 24, floori(at) - 11, CaratBalance.NOT_LEVEL]]:
			var said: String = gs.weigh_gem(ask[0], ask[1], ask[2], ask[3], ME)
			if said != ask[4] or gs.gem_state != before:
				return "%s was answered '%s'." % [ask, said]
		gs.player_places[ME] = ["farm", 0]
		if _weigh(gs, row) != CaratBalance.NOT_HERE:
			return "It worked from outside the dome."
		gs.player_places[ME] = [ZonePresence.DOME, 0]
		if gs.set_tag_out(CaratBalance.ID, true) != "" or _weigh(gs, row) == "":
			return "A tagged balance was used."
		return "" if gs.gem_state == before else "A refusal changed the pouch.")


func test_weighing_again_is_free_and_the_spot_pays_once() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var spot: String = ""
		for i: int in 400:
			if not Gems.roll(gs.world_seed, "mine_crawl", "spot%d" % i, 5).is_empty():
				spot = "spot%d" % i
				break
		Gems.find(gs, "mine_crawl", spot, ME)
		var row: Dictionary = Gems.pouch(gs, ME)[0]
		var credits: int = gs.credits
		row["density"] = 999
		for turn: int in 2:
			var said: String = _weigh(gs, row)
			if said != "" or gs.credits != credits or row.density == 999:
				return "Weighing %d failed: '%s'" % [turn, said]
		Gems.find(gs, "mine_crawl", spot, ME)
		return "" if Gems.pouch(gs, ME).size() == 1 else "The same spot paid a second stone after weighing.")


func test_weight_words() -> String:
	var weighed: Dictionary = _stone("ruby", 27).merged({"density": 400})
	for case: Array in [[[_stone("ruby", 27)], "about 3 carats"], [[_stone("ruby", 8)], "about 1 carat"], [[weighed], "2.7 carats"],
			[[weighed, weighed], "5.4 carats"], [[weighed, _stone("ruby", 8)], "about 4 carats"]]:
		if Gems.carats_of(case[0]) != case[1]:
			return "%s reads '%s'." % [case[1], Gems.carats_of(case[0])]
	return ""


func test_prices_and_a_stale_card_and_a_wrong_name() -> String:
	return _with(func(gs: GameStateScript) -> String:
		for named: Dictionary in [{}, {"named": "tidestone"}]:
			var row: Dictionary = _hold(gs, _stone("tidestone").merged(named))
			var each: float = Gems.data().gems.tidestone.named_per_carat if row.has("named") else Gems.data().price_per_carat
			var worth: float = float(Gems.data().price_base) + 2.4 * each
			var card: String = Gems.stamp(row)
			if Gems.price(row) != roundi(worth):
				return "An unweighed stone's price changed."
			var said: String = _weigh(gs, row)
			if said != "" or Gems.price(row) != roundi(worth * 1.15):
				return "A weighed stone pays %d: '%s'" % [Gems.price(row), said]
			if Gems.sell(gs, ME, 0, card).reason != Gems.STALE_TEXT:
				return "A card from before the weighing still sold."
			var credits: int = gs.credits
			if named.is_empty():
				row["named"] = "peridot"
				if Gems.sell(gs, ME, 0, Gems.stamp(row)).ok or row.has("named") or not row.has("density"):
					return "Taking a wrong name off must keep the weight."
			var sale: Dictionary = Gems.sell(gs, ME, 0, Gems.stamp(row))
			if not sale.ok or gs.credits != credits + roundi(worth * 1.15):
				return "The sale paid %s." % [sale]
		return "")


func test_saves_keep_weights_and_refuse_bad_ones() -> String:
	return _with(func(gs: GameStateScript) -> String:
		_hold(gs, _stone("tidestone").merged({"named": "peridot", "density": 301}))
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var problem: String = ""
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		if other.farm_from_dict(saved.duplicate(true)) != "" or other.gem_state != gs.gem_state:
			problem = "A save lost the weight."
		for bad: Variant in ["301", 3.01, INF, NAN, null, 99, 1001, -5]:
			var data: Dictionary = saved.duplicate(true)
			data.gem_state[ME].stones[0]["density"] = bad
			if other.farm_from_dict(data) == "":
				problem = "A save with the density '%s' loaded." % [bad]
		var old: Dictionary = saved.duplicate(true)
		old.gem_state[ME].stones[0].erase("density")
		old.sensors.erase(CaratBalance.ID)
		old.sensors.erase(CaratBalance.WEIGHTS_ID)
		old.owned_standards.erase(CaratBalance.WEIGHTS_ID)
		if other.farm_from_dict(old) != "" or other.is_in_service(CaratBalance.ID) or Gems.weighed(Gems.pouch(other, ME)[0]):
			problem = "An older save did not load."
		other.free()
		return problem)


func test_a_guest_weighs_only_their_own() -> String:
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var friend: String = copy.local_player_id
		_afford(gs)
		var bought: String = gs.buy_standard(CaratBalance.WEIGHTS_ID)
		if bought != "":
			return "The weights were not sold: " + bought
		gs.calibrate(CaratBalance.ID)
		var mine: Dictionary = _hold(gs, _stone("ruby"))
		var theirs: Dictionary = _hold(gs, _stone("tidestone", 31), friend)
		var ask: Array = [0, Gems.stamp(theirs), 31, _level(gs, theirs)]
		gs.player_places[friend] = ["farm", 0]
		if _works(guest, &"weigh_gem", ask) != CaratBalance.NOT_HERE or theirs.has("density"):
			return "A guest weighed a stone from outside the dome."
		gs.player_places[friend] = [ZonePresence.DOME, 0]
		if _works(guest, &"weigh_gem", [0, Gems.stamp(mine), 24, _level(gs, mine)]) != Gems.STALE_TEXT or mine.has("density"):
			return "A guest weighed the host's stone."
		var said: String = _works(guest, &"weigh_gem", ask)
		if said != "" or not theirs.has("density") or mine.has("density"):
			return "The guest's weighing failed: '%s'" % said
		_now += 1000000
		_host_sync.tick(_now)
		return "" if _both(func() -> bool: return copy.gem_state == gs.gem_state) else "The weight did not reach the guest.")


func test_a_farm_without_it_has_no_new_chore() -> String:
	return _with(func(gs: GameStateScript) -> String:
		while GameClock.get_day_index() < 60:
			GameClock.elapsed_days += 1.0
			gs._on_time_advanced(1.0)
		if gs.is_in_service(CaratBalance.ID) or CaratBalance.WEIGHTS_ID in gs.standard_ids():
			return "It came into service by itself."
		gs.audit_grace_used = true
		gs._run_audit(60)
		for line: Dictionary in gs.audit_log[-1]["lines"]:
			if line["instrument_id"] in [CaratBalance.ID, CaratBalance.WEIGHTS_ID]:
				return "The audit looked at %s." % line["instrument_id"]
		for line: String in gs.phone_log:
			if line.containsn("carat balance") or line.containsn("carat weights"):
				return "The phone said: " + line
		return "", false)


# --- The stand --------------------------------------------------------------------

## The meshes under `node` that are drawn now, each as a box in the room. Names are left out.
func _meshes(node: Node) -> Array[Array]:
	var out: Array[Array] = []
	for part: Node in node.find_children("*", "GeometryInstance3D", true, false):
		var drawn := part as GeometryInstance3D
		if not drawn is Label3D and drawn.is_visible_in_tree():
			out.append([drawn, drawn.global_transform * drawn.get_aabb()])
	return out


func test_the_stand_fits_and_a_walker_reaches_it() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var kept: Array = [GameState.owned_standards.duplicate(true), GameState.player_places.duplicate(true), RoverController.input_blocked]
	GameState.owned_standards.erase(CaratBalance.WEIGHTS_ID)
	GameState.owned_standards[Refractometer.GLASS_ID] = GameClock.get_day_index()
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
	RoverController.input_blocked = false
	var dome: Node = DOME_SCENE.instantiate()
	tree.root.add_child(dome)
	var stand: CaratBalanceStand = dome.get_node("CaratBalanceStand")
	var problem: String = "It shows before it is bought." if stand.visible or stand.click.enabled else ""
	GameState.owned_standards[CaratBalance.WEIGHTS_ID] = GameClock.get_day_index()
	GameState.upgrades_changed.emit()
	for frame: int in 4:
		await tree.physics_frame
	await tree.process_frame
	if not stand.visible or not stand.click.enabled or stand.click.verb == "":
		problem = "It does not show once it is bought."
	var size: Vector3 = CaratBalanceStand.TABLE_SIZE
	var own := Rect2(stand.position.x - size.x / 2.0, stand.position.z - size.z / 2.0, size.x, size.z)
	for other: Node in dome.find_children("*", "Clickable", true, false):
		if stand.is_ancestor_of(other):
			continue
		for shape: CollisionShape3D in other.find_children("*", "CollisionShape3D", true, false):
			if shape.shape is BoxShape3D:
				var at: Vector3 = shape.global_position
				var half: Vector3 = shape.shape.size / 2.0
				if own.intersects(Rect2(at.x - half.x, at.z - half.z, half.x * 2.0, half.z * 2.0)):
					problem = "It stands in %s." % dome.get_path_to(other)
	var boxes: Array[Array] = _meshes(stand)
	if boxes.is_empty():
		problem = "The stand has no mesh."
	for mine: Array in boxes:
		var box: AABB = mine[1]
		# The room's inner walls stand at 6.85 to each side.
		if box.position.x < -6.85 or box.end.x > 6.85 or box.position.y < -0.01:
			problem = "It goes through the wall or floor: %s" % [box]
		for other: Array in _meshes(dome):
			var theirs: AABB = other[1]
			# The floor, and the dome's own shell and glass, which wrap the whole room.
			if stand.is_ancestor_of(other[0]) or theirs.end.y <= 0.02 or theirs.size.x > 10.0:
				continue
			if box.intersects(theirs):
				problem = "It goes into %s." % dome.get_path_to(other[0])
	for click: Clickable in [stand.click, (dome.get_node("RefractometerStand") as RefractometerStand).click]:
		if not _walks_to(dome.get_node("DomeWalk"), click):
			problem = "No walker can get to %s." % dome.get_path_to(click)
	stand.click.clicked.emit()
	var page: Node = tree.get_first_node_in_group(CaratBalanceUI.GROUP)
	if page == null:
		problem = "Using it opens nothing."
	else:
		page.free()
	dome.free()
	Clickable.hovered = null
	GameState.owned_standards.assign(kept[0])
	GameState.player_places = kept[1]
	RoverController.input_blocked = kept[2]
	GameState.upgrades_changed.emit()
	for id: String in NpcRounds.ids():
		var route: Array = NpcRounds.route_points(id)
		for i: int in route.size():
			var next: Dictionary = route[(i + 1) % route.size()]
			if route[i]["zone"] != NpcRounds.DOME or next["zone"] != NpcRounds.DOME:
				continue
			for step: int in 21:
				if own.grow(NpcDetours.BODY_M).has_point((route[i]["at"] as Vector2).lerp(next["at"], step / 20.0)):
					problem = "%s walks through it." % id
	return problem


func _walks_to(walk: Node, click: Clickable) -> bool:
	var start := Vector2(walk.position.x, walk.position.z)
	var at: Vector3 = walk.point(click)
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var seen: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	for cell: Vector2i in queue:
		var here: Vector2 = start + Vector2(cell) * 0.1
		var to := Vector2(at.x, at.z) - here
		if to.length() <= WalkArea.REACH_M and walk.nearest(here, Vector2.from_angle(snappedf(to.angle(), PI / 4.0))) == click:
			return true
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if not seen.has(next) and walk.clear_at(start + Vector2(next) * 0.1):
				queue.append(next)
			seen[next] = true
	return false


# --- The screen -------------------------------------------------------------------

## Runs `body(root, who, device)` at both sizes with each device, on the real farm, and puts it all back.
func _screens(body: Callable) -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var who: String = GameState.local_player_id
	var unit: DriftingSensor = GameState.get_sensor(CaratBalance.ID)
	var kept: Array = [root.size, root.content_scale_size, GameState.gem_state.duplicate(true), GameState._gem_seen,
		GameState.owned_standards.duplicate(true), GameState.player_places.duplicate(true), unit.to_dict(),
		CoopWalkers.out.duplicate(true), RoverController.input_blocked, GameState.at_oirm.duplicate(true)]
	GameState.owned_standards[CaratBalance.WEIGHTS_ID] = GameClock.get_day_index()
	GameState.player_places[who] = [ZonePresence.DOME, 0]
	var problem: String = ""
	for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		for device: String in ["keyboard", "controller"]:
			if problem == "":
				root.size = dim
				root.content_scale_size = GameSettings.units_for(dim)
				unit.error = 0.0
				unit.reference_offset = 0.0
				problem = await body.call(root, who, device)
				if problem != "":
					problem = "%s at %s: %s" % [device, dim, problem]
	root.size = kept[0]
	root.content_scale_size = kept[1]
	GameState.gem_state = kept[2]
	GameState._gem_seen = kept[3]
	GameState.owned_standards.assign(kept[4])
	GameState.player_places = kept[5]
	unit.apply_dict(kept[6])
	CoopWalkers.out.assign(kept[7])
	RoverController.input_blocked = kept[8]
	GameState.at_oirm = kept[9]
	return problem


func _wait(frames: int = 4) -> void:
	for frame: int in frames:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _send(view: Viewport, key: int, pad: int, device: String) -> void:
	for down: bool in [true, false]:
		var event: InputEvent = InputEventKey.new() if device == "keyboard" else InputEventJoypadButton.new()
		if event is InputEventKey:
			event.keycode = key
		else:
			event.button_index = pad
		event.pressed = down
		view.push_input(event)


## Moves the focus with the arrow keys or the direction pad, one press at a time.
func _reach(view: Viewport, to: Control, device: String) -> bool:
	for step: int in 24:
		var on: Control = view.gui_get_focus_owner()
		if on == to:
			return true
		var gap: Vector2 = to.get_global_rect().get_center() - on.get_global_rect().get_center()
		var across: Array = [KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT] if gap.x > 0.0 else [KEY_LEFT, JOY_BUTTON_DPAD_LEFT]
		var along: Array = [KEY_DOWN, JOY_BUTTON_DPAD_DOWN] if gap.y > 0.0 else [KEY_UP, JOY_BUTTON_DPAD_UP]
		var first: Array = across if absf(gap.x) > absf(gap.y) and not on is CaratBeam else along
		for push: Array in [first, along if first == across else across]:
			_send(view, push[0], push[1], device)
			await _wait(1)
			if view.gui_get_focus_owner() != on:
				break
	return false


func _press(root: Window, to: Button, device: String) -> bool:
	if not await _reach(root, to, device):
		return false
	_send(root, KEY_ENTER, JOY_BUTTON_A, device)
	await _wait(2)
	return true


func _words(page: Node) -> String:
	var out: String = ""
	for part: Node in page.find_children("*", "Label", true, false) + page.find_children("*", "Button", true, false):
		if part.is_visible_in_tree():
			out += part.text.replace(char(0xa0), " ") + "\n"
	return out


func _open() -> CaratBalanceUI:
	var tree := Engine.get_main_loop() as SceneTree
	if not CaratBalanceUI.open_for(tree.root.get_child(0)):
		return null
	return tree.get_first_node_in_group(CaratBalanceUI.GROUP)


func _layout_problem(root: Window, page: CaratBalanceUI) -> String:
	var need: Vector2 = page._panel.get_combined_minimum_size()
	if need.x > CaratBalanceUI.SHEET.x or need.y > CaratBalanceUI.SHEET.y:
		return "The sheet needs %s." % need
	var sheet := Rect2(page._panel.position, page._panel.size * page._panel.scale)
	var pixels: float = page._panel.scale.y * root.get_stretch_transform().get_scale().y
	if not root.get_visible_rect().encloses(sheet) or 20.0 * pixels < 12.0 or (root.size.y < 400 and CaratBalanceUI.KEY_H * pixels < 47.5):
		return "The sheet is outside the window or too small: %s, %.2f" % [sheet, pixels]
	for stop: Control in page._stops():
		if not sheet.grow(1.0).encloses(stop.get_global_transform() * Rect2(Vector2.ZERO, stop.size)):
			return "%s leaves the sheet." % stop.get_meta(&"station_key", "The beam")
	return ""


func test_the_screen_weighs_a_stone_by_keyboard_and_controller_at_both_sizes() -> String:
	return await _screens(func(root: Window, who: String, device: String) -> String:
		var row: Dictionary = _stone("tidestone", 27)
		GameState.gem_state = {who: {"stones": [_stone("ruby", 11), row]}}
		var page: CaratBalanceUI = _open()
		if page == null:
			return "The screen did not open."
		await _wait()
		var problem: String = await _weigh_by_hand(root, page, row, device)
		if is_instance_valid(page) and not page.is_queued_for_deletion():
			page.free()
		await _wait(1)
		return problem)


func _weigh_by_hand(root: Window, page: CaratBalanceUI, row: Dictionary, device: String) -> String:
	var problem: String = _layout_problem(root, page)
	if problem != "":
		return problem
	if not await _press(root, page._stones[1], device) or page._index != 1:
		return "The second stone can't be picked."
	if not await _press(root, page._next, device) or page._water or not _words(page).contains(CaratBalanceUI.AIR_FIRST):
		return "It went in the water before the beam was level."
	# 5 is too heavy for 2.7 carats. Then 2, 0.5 and 0.2 are level.
	if not await _press(root, page._brass[0], device) or page._state.text != "Too heavy" or page._view.lean >= 0.0:
		return "5 carats reads '%s'." % page._state.text
	for i: int in [0, 1, 4, 5]:
		if page._state.text == "Level" or _words(page).contains("weighs 2.7"):
			return "It was level too soon."
		if not await _press(root, page._brass[i], device):
			return "Weight %d can't be reached." % i
		if i == 0 and page._state.text != "Too light":
			return "An empty pan reads '%s'." % page._state.text
	if page._state.text != "Level" or page._view.lean != 0.0 or not _words(page).contains("weighs 2.7 carats"):
		return "The right weights read '%s'." % page._state.text
	if not await _press(root, page._next, device) or not page._water or root.gui_get_focus_owner() != page._view:
		return "The stone did not go in the water."
	if page._state.text != "Too light" or _words(page).contains("Fits"):
		return "The beam did not tip in the water, or the chart spoke too soon."
	var loss: int = _level(GameState, row)
	page._view.set_rider(loss - 50)
	for step: int in 10:
		_send(root, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT, device)
	await _wait()
	if page._view.rider != loss or page._state.text != "Level":
		return "The rider is at %d, not %d: %s" % [page._view.rider, loss, page._state.text]
	var density: String = CaratBalance.said(CaratBalance.measured(27, loss))
	if not _words(page).contains("Density: " + density) or not page._gems["tidestone"].text.contains("   Fits") or not page._gems["peridot"].text.contains("Doesn't fit"):
		return "The chart is wrong: " + _words(page)
	problem = _layout_problem(root, page)
	if problem != "":
		return "In water: " + problem
	if not await _press(root, page._write, device) or row.get("density") != CaratBalance.measured(27, loss):
		return "The weight was not written: " + page._message.text
	if not page._stones[1].text.contains("2.7 carats") or not page._message.text.replace(char(0xa0), " ").contains("is on the stone's card"):
		return "The screen does not show the new weight: " + _words(page)
	if not await _press(root, page._back, device) or page._water:
		return "It can't be weighed in air again."
	if not await _press(root, page._tabs[1], device) or not page._check:
		return "The second page can't be reached."
	GameState.get_sensor(CaratBalance.ID).error = 0.02
	page._view.set_rider(1020)
	await _wait()
	if not _words(page).contains("0.02 ct too high") and not _words(page).contains("0.020 ct too high") or not _words(page).contains("Calibrate it"):
		return "The second page does not say how far off it is: " + _words(page)
	problem = _layout_problem(root, page)
	if problem != "":
		return "Checking: " + problem
	GameState.at_oirm[CaratBalance.WEIGHTS_ID] = 9
	await _wait()
	if not _words(page).contains("away for calibration until day 9") or _words(page).contains("Rider at"):
		return "It does not say the weights are away: " + _words(page)
	GameState.at_oirm.erase(CaratBalance.WEIGHTS_ID)
	_send(root, KEY_ESCAPE, JOY_BUTTON_B, device)
	return "" if page.is_queued_for_deletion() else "Back did not close it."


func test_the_rider_moves_by_stick_and_drag_and_a_bad_reading_says_so() -> String:
	return await _screens(func(root: Window, who: String, _device: String) -> String:
		var row: Dictionary = _stone("tidestone", 30).merged({"density": 301})
		GameState.gem_state = {who: {"stones": [row]}}
		var page: CaratBalanceUI = _open()
		await _wait()
		# A weighed stone has its brass weights on already.
		page._next.pressed.emit()
		var from: int = page._view.rider
		for push: float in [1.0, 0.0, 1.0, 0.0]:
			var stick := InputEventJoypadMotion.new()
			stick.axis = JOY_AXIS_LEFT_X
			stick.axis_value = push
			root.push_input(stick)
		var problem: String = "" if page._water and page._view.rider == from + 10 else "Two stick pushes moved the rider by %d." % (page._view.rider - from)
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = Vector2(page._view.x_of(1500), 40)
		page._view._gui_input(press)
		var drag := InputEventMouseMotion.new()
		drag.position = Vector2(page._view.x_of(2500), 40)
		if absi(page._view.rider - 1500) > 5:
			problem = "A press put the rider at %d." % page._view.rider
		page._view._gui_input(drag)
		if absi(page._view.rider - 2500) > 5:
			problem = "A drag put the rider at %d." % page._view.rider
		GameState.get_sensor(CaratBalance.ID).error = 0.4
		page._view.set_rider(_level(GameState, row))
		await _wait()
		if not _words(page).contains(CaratBalance.NO_MATCH):
			problem = "A reading that fits nothing got: " + page._message.text
		page.free()
		return problem)


func _tilt(root: Window, push: float) -> void:
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = push
	root.push_input(stick)


func test_holding_speeds_up_and_a_resting_stick_never_stops_it() -> String:
	return await _screens(func(root: Window, who: String, _device: String) -> String:
		GameState.gem_state = {who: {"stones": [_stone("tidestone", 30).merged({"density": 301})]}}
		var page: CaratBalanceUI = _open()
		await _wait()
		page._next.pressed.emit()
		page.set_process(false)
		var step: int = CaratBalance.num("rider_step")
		var from: int = page._view.rider
		page._up.button_down.emit()
		var problem: String = "" if page._view.rider == from + step else "A press did not move the rider one step."
		_tilt(root, 0.08)
		page._process(CaratBalanceUI.HOLD_WAIT - 0.05)
		if page._view.rider != from + step:
			problem = "The rider ran before the wait was over."
		page._process(0.2)
		var slow: int = page._view.rider - from - step
		if slow <= 0:
			problem = "A held button does not run, or a resting stick stopped it."
		page._process(CaratBalanceUI.HOLD_FAST)
		var before: int = page._view.rider
		page._process(0.2)
		if page._view.rider - before < slow * 3:
			problem = "Holding did not speed up: %d, then %d." % [slow, page._view.rider - before]
		page._let_go()
		before = page._view.rider
		page._process(0.5)
		if page._view.rider != before:
			problem = "The rider ran on after the button was let go."
		# A stick that was pushed does stop when it comes back to rest.
		page._view.grab_focus()
		_tilt(root, 1.0)
		_tilt(root, 0.05)
		if page._held != 0:
			problem = "Letting go of the stick did not stop the rider."
		page.free()
		return problem)


func test_the_rider_waits_for_the_host_and_a_refusal_stays() -> String:
	return await _screens(func(_root: Window, who: String, _device: String) -> String:
		GameState.gem_state = {who: {"stones": [_stone("tidestone", 30).merged({"density": 301})]}}
		var page: CaratBalanceUI = _open()
		await _wait()
		page._next.pressed.emit()
		page._busy = true
		page._update()
		var from: int = page._view.rider
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = Vector2(page._view.x_of(1500), 40)
		page._view._gui_input(press)
		var problem: String = "" if page._view.rider == from else "The rider moved while the host was checking."
		page._busy = false
		# The stone changed while the player waited, so the screen starts over. The answer still shows.
		GameState.gem_state = {who: {"stones": [_stone("ruby", 20)]}}
		page._tell(Gems.STALE_TEXT)
		if not _words(page).contains(Gems.STALE_TEXT):
			problem = "The refusal was gone. The screen said: " + page._message.text
		page.free()
		return problem)


func test_no_screen_shows_the_exact_weight_before_weighing() -> String:
	return await _screens(func(root: Window, who: String, device: String) -> String:
		if device != "keyboard":
			return ""
		var row: Dictionary = _stone("tidestone", 27)
		GameState.gem_state = {who: {"stones": [row]}}
		for weighed: bool in [false, true]:
			if weighed:
				row["density"] = 301
			var shown: Dictionary = {}
			var page: CaratBalanceUI = _open()
			await _wait()
			shown["balance"] = _words(page)
			page.free()
			await _wait(1)
			var other := RefractometerUI.new()
			root.add_child(other)
			shown["refractometer"] = _words(other)
			other.free()
			shown["finds"] = str(Notebook.held(GameState, who))
			var buyer: Node = BuyerPage.new()
			buyer.buyer = "diner"
			root.add_child(buyer)
			buyer._turn(false, 0, true)
			await _wait(2)
			shown["buyer"] = _words(buyer)
			buyer.free()
			for place: String in shown:
				if shown[place].contains("2.7 carats") != weighed or shown[place].contains("about 3 carats") == weighed:
					return "The %s shows the wrong weight, weighed %s: %s" % [place, weighed, shown[place]]
			if shown.buyer.contains("weighed stone") != weighed:
				return "The buyer's words about weighing are wrong."
		return "")
