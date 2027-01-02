extends RefCounted
## Measure real meshes in the scene, including every transform above the joints.

const Passenger := preload("res://scripts/walker/tractor_passenger.gd")
const Seats := preload("res://tests/test_safe_seats.gd")
const ADULTS: Array[String] = ["bram", "lin", "kestrel", "ondine", "bunting", "fizz", "pru", "odile", "merritt", "aurelia", "leopold"]


func test_adult_height() -> String:
	var stage := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	var heights: Array[float] = []
	var widest_head: float = 0.0
	var widths: Array[float] = []
	for id: String in ADULTS:
		var adult := NpcFigure.make(id)
		stage.add_child(adult)
		# Props such as the top hat are siblings of the head mesh.
		var head: AABB = _bounds(adult.get_node("Body/Upper/Head/Head"))
		heights.append(head.end.y)
		widest_head = maxf(widest_head, head.size.x)
		widths.append(_bounds(adult.get_node("Body/Upper/Torso")).size.x)
		adult.free()
	heights.sort()
	var middle: float = heights[heights.size() / 2]
	var problem: String = ""
	for id: String in HeroBody.ids():
		var player := WalkerModel.new("", id)
		stage.add_child(player)
		player._hero.settle()
		problem = _outfits(player, middle * 0.97, heights[-1] * 1.03)
		var width: float = _bounds(player._hero.torso).size.x
		if problem == "" and (width < widths.min() or width > widths.max() or _bounds(player._head.get_node("Head")).size.x > widest_head * 1.03):
			problem = "Check torso and head widths against the adults."
		if problem != "":
			problem = "%s: %s" % [id, problem]
			break
	stage.free()
	return problem


## The top of the head with its hair or ears, which belong to how tall one looks.
func _outfits(player: WalkerModel, lowest: float, highest: float) -> String:
	for suit: Color in [WalkerModel.SUIT] + WalkerModel.GUEST_SUITS:
		player.set_suit(suit)
		for finish: String in FinishLook.ids_of(FinishLook.SUIT):
			player.set_suit_finish(finish)
			for upper: Dictionary in Loadout.parts_of(Loadout.UPPER):
				for lower: Dictionary in Loadout.parts_of(Loadout.LOWER):
					player.set_loadout({Loadout.UPPER: upper.id, Loadout.LOWER: lower.id})
					var top: float = _bounds(player._head).end.y
					if top < lowest or top > highest:
						return "%s %s %s head %.3f m, adults %.3f to %.3f m." % [finish, upper.id, lower.id, top, lowest, highest]
	return ""


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var meshes: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mesh: MeshInstance3D in meshes:
		if mesh.is_visible_in_tree() and mesh.mesh != null:
			var world: AABB = mesh.global_transform * mesh.get_aabb()
			box = box.merge(world) if box.has_volume() else world
	return box


func _lowest(mesh: MeshInstance3D) -> float:
	var low: float = INF
	for corner: Vector3 in mesh.mesh.get_faces():
		low = minf(low, (mesh.global_transform * corner).y)
	return low


func test_friend_matches_local_walker() -> String:
	var before: Dictionary = GameState.player_loadouts
	var problem: String = ""
	for id: String in HeroBody.ids():
		GameState.player_loadouts = { GameState.local_player_id: { "hero": id }, "player_2": { "hero": id } }
		var farm := FarmWalkers.new()
		var local := Walker.new()
		farm.add_child(local)
		(Engine.get_main_loop() as SceneTree).root.add_child(farm)
		farm._show_friend("player_2", [2.0, 0.0, 0.0, 0.0, 0.0], 0.1)
		var friend: WalkerModel = farm._friends["player_2"]
		var here: AABB = _bounds(local.model._head)
		var there: AABB = _bounds(friend._head)
		if local.model.body() != id or friend.body() != id:
			problem = "Both chose %s, not %s and %s." % [id, local.model.body(), friend.body()]
		elif not here.size.is_equal_approx(there.size) or not is_equal_approx(here.end.y, there.end.y):
			problem = "Friend's head %s does not match local head %s." % [there, here]
		farm.free()
	GameState.player_loadouts = before
	return problem


## Nobody floats or sinks. A planted foot that slides is caught in test_hero_bodies.
func test_boot_contact() -> String:
	var problem: String = ""
	for id: String in HeroBody.ids():
		var model := WalkerModel.new("", id)
		(Engine.get_main_loop() as SceneTree).root.add_child(model)
		for speed: float in [0.0, Walker.SPEED_MPS * Terrain.WATER_SPEED, Walker.SPEED_MPS, Walker.SPEED_MPS * Walker.RUN_MULTIPLIER]:
			model.speed_mps = speed
			model._process(1.0)
			# There is a moment in the air in every stride, longer in a run.
			var air: float = 0.01 if speed == 0.0 else 0.035 if speed <= Walker.SPEED_MPS else 0.085
			var landed: Array[int] = [0, 0]
			for frame: int in 90:
				model._process(1.0 / 60.0)
				model._hero.settle()
				var soles: Array[float] = []
				for side: int in 2:
					soles.append(_lowest(model._hero.feet[side].get_child(0)))
					landed[side] += int(soles[side] < 0.01)
				if soles.min() < -0.01 or soles.min() > air or (speed == 0.0 and soles.max() > 0.01):
					problem = "%s: soles at %s m at %.2f m/s on frame %d." % [id, soles, speed, frame]
			if landed.min() < 10:
				problem = "%s: too few grounded frames at %.2f m/s: %s." % [id, speed, landed]
		model.free()
	return problem


func test_carried_gear_meets_the_gloves() -> String:
	var before: Dictionary = GameState.fuel_in_hand
	GameState.fuel_in_hand = {"carrier": 3.0}
	var model := WalkerModel.new("carrier")
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	model.show_finder(true)
	model.speed_mps = Walker.SPEED_MPS
	var problem: String = ""
	for frame: int in 30:
		model._process(1.0 / 60.0)
		if not _bounds(model._fuel_can).grow(0.05).has_point(model._hands[1].global_position):
			problem = "Fuel can away from glove on frame %d." % frame
		if not _bounds(model._finder).grow(0.05).has_point(model._hands[0].global_position):
			problem = "Finder away from glove on frame %d." % frame
	model.show_finder(false)
	model.show_meter(true)
	if not _bounds(model._meter).grow(0.05).has_point(model._hands[0].global_position):
		problem = "Meter away from glove."
	model.free()
	GameState.fuel_in_hand = before
	return problem


func test_jump_seats() -> String:
	var stage := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	var rover := RoverController.new()
	rover.satellite_relay = SatelliteRelay.new()
	stage.add_child(rover.satellite_relay)
	var visual := ModelSlot.new()
	visual.name = &"VisualRoot"
	visual.model_path = "res://assets/voxels/tractor.glb"
	visual.model_scale = 0.1
	rover.add_child(visual)
	stage.add_child(rover)
	rover.set_physics_process(false)
	var rider := Passenger.new()
	stage.add_child(rider)
	rider.set_name_tag("Pat")
	var problem: String = ""
	for path: String in [visual.model_path, rover.wide_tread_model_path]:
		if not visual.swap_model(path):
			problem = "Missing tractor %s." % path
			break
		for slot: int in CoopWalkers.CREW_SEATS:
			rider.follow(rover, slot)
			rider._hero.settle()
			var hips: String = Seats.hips_on(rider.seat, rider)
			if hips != "":
				problem = "%s seat %d: %s" % [path, slot, hips]
			# All three seats are outside the cab. Check the whole cab, roof included.
			for hat: Dictionary in Loadout.parts_of(Loadout.HEAD):
				rider.set_loadout({Loadout.HEAD: hat.id})
				var head: AABB = _bounds(rider._head)
				if head.end.y >= rider._name_tag.global_position.y - rider._name_tag.pixel_size * rider._name_tag.font_size * 0.5:
					problem = "Name covered by %s." % hat.id
				for mesh: MeshInstance3D in visual._model.find_children("*", "MeshInstance3D", true, false):
					if mesh.is_visible_in_tree() and head.intersects(mesh.global_transform * mesh.get_aabb()):
						problem = "Head through %s in %s seat %d." % [mesh.name, path, slot]
	stage.free()
	return problem


func test_tags_clear_moving_hats() -> String:
	var problem: String = ""
	for close: bool in [false, true]:
		var player := WalkerModel.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(player)
		player.set_name_tag("Pat", close)
		var tag: NameTag = player._name_tag
		for hat: Dictionary in Loadout.parts_of(Loadout.HEAD):
			player.set_loadout({Loadout.HEAD: hat.id})
			for seated: bool in [false, true]:
				player.set_seated(seated)
				player.speed_mps = Walker.SPEED_MPS
				for frame: int in 30:
					player._process(1.0 / 60.0)
					var top: float = _bounds(player._head).end.y
					if top >= tag.global_position.y - tag.pixel_size * tag.font_size * 0.5:
						problem = "%s at %.3f m reaches the tag at %.3f m." % [hat.id, top, tag.global_position.y]
			player.set_seated(false)
		player.free()
	return problem


func test_dyed_coat_stays_on_the_body() -> String:
	var problem: String = ""
	var player := WalkerModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(player)
	player.set_coat_color("teal")
	for seated: bool in [false, true]:
		player.set_seated(seated)
		player.speed_mps = 0.0 if seated else Walker.SPEED_MPS
		for frame: int in 30:
			player._process(1.0 / 60.0)
			if not player._coat_root.global_transform.is_equal_approx(player._upper.global_transform):
				problem = "The dyed coat left the body %s." % ("seated" if seated else "walking")
	player.free()
	return problem
