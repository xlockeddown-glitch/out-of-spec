extends RefCounted
## Slice 1248: the young from the pairing tank stand on a shelf of small homes, as many of each kind
## as the save holds, and the shelf is gone with the last of them.

const CURLY: String = "curlyhair"
const SENTINEL: String = "cobalt_sentinel"
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")

var G := preload("res://tests/test_guest_tanks.gd").new()


## Species -> how many young of it the shelf shows.
func _shown(shelf: BabyShelf) -> Dictionary:
	var out: Dictionary = {}
	for batch: MultiMeshInstance3D in shelf.find_children("*", "MultiMeshInstance3D", true, false):
		if not batch.is_queued_for_deletion():
			out[String(batch.name).to_snake_case()] = batch.multimesh.instance_count
	return out


func _slings(slings: Dictionary) -> void:
	GameState.pairing_state["slings"] = slings
	GameState.pairing_changed.emit()


func test_the_homes_hold_what_the_save_holds_and_every_kind_gets_a_turn() -> String:
	for row: Array in [[{}, {}], [{ CURLY: 1 }, { CURLY: 1 }], [{ CURLY: 6, SENTINEL: 4 }, { CURLY: 6, SENTINEL: 4 }],
			[{ CURLY: 28, SENTINEL: 2 }, { CURLY: 10, SENTINEL: 2 }], [{ "cobalt_sentinel+curlyhair": 5 }, { SENTINEL: 3, CURLY: 2 }]]:
		var homes: Array[String] = BabyShelf.homes_for(row[0])
		var got: Dictionary = {}
		for species: String in homes:
			got[species] = int(got.get(species, 0)) + 1
		if got != row[1]:
			return "%s shows as %s, not %s." % [row[0], got, row[1]]
	return ""


func test_the_shelf_follows_the_save_and_goes_with_the_last_young() -> String:
	return await G._dome(func(dome: Node) -> String:
		var tank: PairingTank = dome.get_node("PairingTank")
		var held: Dictionary = GameState.pairing_state.duplicate(true)
		var problem: String = ""
		for slings: Dictionary in [{}, { CURLY: 6 }, { CURLY: 6, "pinktoe": 3 }, {}]:
			_slings(slings)
			await G._frame()
			if tank._shelf.visible == slings.is_empty() or _shown(tank._shelf) != slings:
				problem = "%s in the save, %s on the shelf." % [slings, _shown(tank._shelf)]
			if tank._shelf_box.disabled != slings.is_empty():
				problem = "The shelf's click box must be there only with the shelf."
			if tank.click.hint.contains("shelf") == slings.is_empty():
				problem = "The hint is: %s" % tank.click.hint
		_slings({ CURLY: 1 })
		if not tank.click.hint.ends_with("There is 1 baby on the shelf."):
			problem = "One baby: %s" % tank.click.hint
		GameState.pairing_state = held
		GameState.pairing_changed.emit()
		return problem)


func test_each_young_one_is_inside_her_own_small_home() -> String:
	var homes: Array[String] = BabyShelf.homes_for({ CURLY: 4, SENTINEL: 4, "pinktoe": 4 })
	if homes.size() != BabyShelf.HOMES:
		return "%d homes for twelve young." % homes.size()
	for i: int in homes.size():
		var made: PlushLooks.Build = PlushLooks.build(homes[i], PlushLooks.Form.YOUNG, PlushSpider.material())
		var box: AABB = BabyShelf.seat(i, made) * made.mesh.get_aabb()
		@warning_ignore("integer_division")
		var home := Vector2(i % BabyShelf.COLS - (BabyShelf.COLS - 1) / 2.0, BabyShelf.ROWS - 1 - i / BabyShelf.COLS) * BabyShelf.STEP
		var floor_y: float = BabyShelf.FLOOR_Y + home.y
		if absf(box.get_center().x - home.x) + box.size.x / 2.0 > 0.149 or box.position.y < floor_y or box.end.y > floor_y + 0.274 \
				or box.end.z > 0.13 or box.position.z < -0.13:
			return "%s %d at %s does not fit her home at %s." % [homes[i], i, box, home]
	return ""


func test_a_guest_sees_the_hosts_young() -> String:
	return await G._dome(func(dome: Node) -> String:
		var tank: PairingTank = dome.get_node("PairingTank")
		var held: Dictionary = GameState.farm_to_dict()
		var host: GameStateScript = GameStateScript.new()
		host.build_registry()
		host.farm_from_dict(bytes_to_var(var_to_bytes(held)))
		host.pairing_state["slings"] = { CURLY: 5 }
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(host), GameState)
		GameState.pairing_changed.emit()
		var seen: Dictionary = _shown(tank._shelf)
		FarmCommands.guest = false
		GameState.farm_from_dict(held)
		host.free()
		return problem if problem != "" or seen == { CURLY: 5 } else "The guest sees %s." % [seen])
