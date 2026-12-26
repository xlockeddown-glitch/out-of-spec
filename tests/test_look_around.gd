extends RefCounted

const FarmTest: GDScript = preload("res://tests/test_look_closer.gd")

func test_farm_cost() -> String:
	var fixture: RefCounted = FarmTest.new()
	return await fixture._on_farm(func(farm: Node) -> String:
		var at: Vector2 = FarmBoulders.position_of(&"RockA") + Vector2(3, 0)
		fixture._stand(at)
		print("LOOK seed ", GameState.world_seed, " target ", farm.verb_target())
		for trial: int in 3:
			var start: int = Time.get_ticks_usec()
			for i: int in 1000:
				farm.verb_target()
			print("LOOK us ", (Time.get_ticks_usec() - start) / 1000.0)
		return "")

const Scenery: GDScript = preload("res://scripts/world/look_around.gd")
const HOST: String = "player_1"


func test_mesa_edge() -> String:
	var look: Scenery = Scenery.new()
	look.words = {"mesa": {}}
	look.kinds["mesa"] = "mesa"
	var at: Vector2 = RelayArchLandmarks.arch_at()
	var half: Vector2 = RelayArchLandmarks.arch_half()
	look.add(look.fixed, "mesa", at, half)
	var edge: Vector2 = at + Vector2.RIGHT * (half.x + 2.5)
	if look.nearest(edge, 2.5).is_empty() or not look.nearest(edge + Vector2.RIGHT * 0.01, 2.5).is_empty():
		return "The mesa's last step must be measured from its edge."
	return ""


func test_sticky_and_quiet() -> String:
	var look: Scenery = Scenery.new()
	look.words = {"rock": {"name": "Rock", "lines": [{"text": "Rock."}]}}
	look.kinds["rock"] = "rock"
	var a: Dictionary = look.add(look.fixed, "rock", Vector2(-2, 0), Vector2.ONE)
	var b: Dictionary = look.add(look.fixed, "rock", Vector2(2, 0), Vector2.ONE)
	for x: float in [-0.3, 0.15, -0.01, 0.19, 0.25]:
		if not is_same(look.nearest(Vector2(x, 0), 2.5), b if x > 0.2 else a):
			return "The prompt changed at the wrong step, x = %s." % x
	look.inspect(b)
	if not look.nearest(Vector2.ZERO, 2.5).is_empty():
		return "A quick second press would read a neighbour."
	look.nearest(Vector2(8, 0), 2.5)
	if not is_same(look.nearest(b.at, 2.5), b):
		return "No Look on walking back."
	look.inspect(b)
	b.until -= Scenery.AGAIN_MS
	return "" if is_same(look.nearest(b.at, 2.5), b) else "Still quiet after the wait."


func test_missing_words() -> String:
	var look: Scenery = Scenery.new()
	for path: String in ["res://data/missing_look.json", "res://data/props.json", "res://project.godot"]:
		look.read_words(path)
		if not look.words.is_empty():
			return "Bad file accepted: " + path
	return ""
