extends RefCounted
## EnScore: the one rule for whether two results agree.


func test_known_pairs() -> String:
	# |x1 - x2| over the root of the summed squares: 3-4-5 triangles, so the sums are exact.
	for row: Array in [[10.0, 0.3, 10.0, 0.4, 0.0], [10.0, 0.3, 10.5, 0.4, 1.0], [10.5, 0.4, 10.0, 0.3, 1.0], [-1.0, 3.0, 1.0, 4.0, 0.4], [0.0, 0.3, 1.0, 0.4, 2.0]]:
		var en: float = EnScore.score(row[0], row[1], row[2], row[3])
		if not is_equal_approx(en, row[4]):
			return "%s gives %s." % [row, en]
	return ""


func test_up_to_one_passes() -> String:
	if not EnScore.passes(0.0) or not EnScore.passes(1.0) or EnScore.passes(1.0001) or EnScore.passes(EnScore.REFUSED) or EnScore.passes(NAN) or EnScore.passes(INF):
		return "0 to 1 passes, and nothing else."
	return ""


func test_what_cannot_be_compared_is_refused() -> String:
	for row: Array in [[1.0, 0.0, 1.0, 1.0], [1.0, 1.0, 1.0, 0.0], [1.0, -1.0, 1.0, 1.0], [NAN, 1.0, 1.0, 1.0], [1.0, NAN, 1.0, 1.0], [1.0, 1.0, INF, 1.0], [1.0, 1.0, 1.0, INF]]:
		if EnScore.score(row[0], row[1], row[2], row[3]) != EnScore.REFUSED:
			return "%s should be refused." % [row]
	return ""


func test_a_fail_never_reads_as_a_pass() -> String:
	for row: Array in [[1.01, "1.1"], [1.0, "1.0"], [0.99, "0.9"], [0.4, "0.4"], [2.3, "2.3"]]:
		if EnScore.text(row[0]) != row[1]:
			return "%s reads %s." % [row[0], EnScore.text(row[0])]
	return ""
