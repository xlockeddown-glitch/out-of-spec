extends RefCounted

const Q := BertramBeansQuest
const Setup := preload("res://tests/test_rick_level.gd").MeasurementSetup
const HOST := GameState.HOST_PLAYER_ID


static func _at_bertram(farm: Node, who: String) -> void:
	var at := WalkArea.get_area(QuietHouse.ID).cell_to_world(QuietHouse.CELLS[Q.NPC])
	farm._walkers().enter_area(who, QuietHouse.ID, [at.x, at.y, at.z, 0.0, 0.0])


static func _weighed(farm: Node, count: int) -> bool:
	if not farm.side_step(Q.ID, "talk").ok:
		return false
	for i: int in count:
		if not farm.side_read(Q.ID, i).ok:
			return false
	return true


func test_the_rounded_samples_and_jar() -> String:
	var data := Q.tune()
	if [Q.mass(0), Q.mass(1), Q.mass(2), Q.mass(3)] != [4, 42, 1240, 400]:
		return "The scale windows give other readings."
	if not is_equal_approx(Q.each(), data.bean_g) or Q.counts() != [2000, 2100, 2950]:
		return "The answers disagree with the two samples or the jar."
	return "" if Q.mass(2) - Q.mass(3) == 840 and Q.figures().plates == "20" \
		and Q.figures().short_small == "1" and Q.figures().short_full == "9" else "The plate counts are wrong."


func test_counting_from_the_samples_and_the_wrong_answers() -> String:
	return Setup.solo(Setup.Offers._before_bertram_beans, func(farm: Node) -> String:
		if farm.side_step(Q.ID, "talk").ok:
			return "Bertram accepted a player outside the Quiet House."
		_at_bertram(farm, HOST)
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		if not _weighed(farm, 4):
			return "Couldn't weigh both samples and both jars."
		for wrong: float in [2100.0, 2950.0]:
			if not Setup.miss(farm, Q.ID, wrong, Q.feedback(wrong)):
				return "A wrong count charged the wrong time or gave the wrong hint."
		if not farm.side_answer(Q.ID, 2000.0).ok or farm.side_answer(Q.ID, 2000.0).ok:
			return "The right count failed or could be repeated."
		return "" if farm.lab_xp == xp + 80 and farm.credits == credits and QuestEngine.is_done(farm, Q.ID) else "Wrong reward.")


func test_samples_survive_a_save() -> String:
	return Setup.solo(Setup.Offers._before_bertram_beans, func(farm: Node) -> String:
		_at_bertram(farm, HOST)
		if not _weighed(farm, 2):
			return "Couldn't weigh the samples."
		return Setup.reload(farm, Q.ID, func(loaded: Node) -> bool:
			_at_bertram(loaded, HOST)
			return loaded.side_read(Q.ID, 2).ok and loaded.side_read(Q.ID, 3).ok))


func test_a_guest_can_do_the_weighing_and_count() -> String:
	var net := Setup.Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		Setup.Offers._before_bertram_beans(farm)
		farm.side_quests()
		_at_bertram(farm, net._id(guest))
		return Setup.guest_steps(net, farm, guest, Q.ID, [
			[&"side_step", "talk"], [&"side_read", 0], [&"side_read", 1], [&"side_read", 2],
			[&"side_read", 3], [&"side_answer", 2000.0]]))
