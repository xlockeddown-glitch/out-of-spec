extends RefCounted

const P := SuitPatches
const HOST: String = "player_1"
const State := preload("res://scripts/autoload/GameState.gd")


# Plain enumeration in tray order, including unused patches. No hole index.
func _possible(left: int, taken: int, start: int, budget: int, choices: Array[Array]) -> bool:
	if left == 0:
		return true
	if budget == 0:
		return false
	var need: int = 0
	for i: int in 36:
		need += (left >> i) & 1
	if need > 4 * budget:
		return false
	for i: int in range(start, 5):
		for mask: int in choices[i]:
			if mask & left and not (mask & taken) and _possible(left & ~mask, taken | mask, i + 1, budget - 1, choices):
				return true
	return false


func test_two_hundred_days() -> String:
	var elapsed: int = 0
	var prev: Array[int] = [0, 0]
	var choices: Array[Array] = [[], [], [], [], []]
	P.panel(1, 0, 0)
	for code: String in P.moves:
		choices[int(code[0])].append(P.moves[code])
	for day: int in 200:
		for slot: int in 2:
			var start: int = Time.get_ticks_usec()
			var panel := P.panel(750, day, slot)
			elapsed += Time.get_ticks_usec() - start
			if not is_same(panel, P.panel(750, day, slot)) or panel.holes == prev[slot]:
				return "Daily draw or cache changed."
			prev[slot] = panel.holes
			var count: int = 0
			for bit: int in 36:
				count += (panel.holes >> bit) & 1
			if count < 6 or count > 10 or P.covered(panel.solution) & panel.holes != panel.holes:
				return "Broken holes or solution."
			var fewest: int = 1
			while fewest <= 5 and not _possible(panel.holes, 0, 0, fewest, choices):
				fewest += 1
			if fewest != panel.fewest or fewest != slot + 2:
				return "Wrong minimum on day %d." % day
	print("Suit draw and search averaged %.3f ms." % (elapsed / 400000.0))
	return ""


func test_collars_and_grades() -> String:
	var seen: Array[String] = []
	for i: int in 12:
		var line := P.tag(123, i)
		if line in seen or line.length() > 90 or line != P.tag(123, i + 12):
			return "Broken collar order."
		seen.append(line)
	return "" if [P.grade(0), P.grade(1), P.grade(2), P.grade(3)] == ["neat", "sound", "patched", "patched"] else "Grade edges."
