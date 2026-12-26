extends RefCounted

const Slab := PracticeSlab

func _slow(r: PracticeSlab) -> int:
	var seen: Dictionary = {Slab.START: true}
	var layer: Array[Vector3i] = [Slab.START]
	var depth: int = 0
	while not layer.is_empty():
		depth += 1
		var more: Array[Vector3i] = []
		for s: Vector3i in layer:
			for h: int in 2:
				for t: int in r.points.size():
					if s.z == 1 - h or t in [s.x, s.y] or r.points[t].distance_to(r.points[s[1 - h]]) > r.reach:
						continue
					var pair: Array[int] = [r.kinds[t], r.kinds[s[1 - h]]]
					if Slab.SLOPER in pair and Slab.JUG not in pair:
						continue
					if t == Slab.BELL:
						return depth
					var next: Vector3i = s
					next[h] = t
					next.z = 1 - h if pair[1] == Slab.EDGE else -1
					if not seen.has(next):
						seen[next] = true
						more.append(next)
		layer = more
	return -1

func test_shortest_over_two_hundred_days() -> String:
	var usec: int = 0
	for day: int in 200:
		for which: int in 2:
			var start: int = Time.get_ticks_usec()
			var r := Slab.route(773 * day, day, which)
			usec += Time.get_ticks_usec() - start
			var n: int = r.shortest.length()
			if n == 0 or n != _slow(r) or r.replay(Slab.pack(r.shortest)) != 2:
				return "No shortest climb on day %d route %d." % [day, which]
			if r != Slab.route(773 * day, day, which) or r.points == Slab.route(773 * day, day + 1, which).points:
				return "The routes did not change with the day."
			if [r.grade(n + 2), r.grade(n + 3), r.grade(n + 6), r.grade(n + 7)] != [2, 1, 1, 0]:
				return "Wrong grade boundaries."
	print("Slab generation including search averaged %d us" % (usec / 400))
	return ""

func test_edges_slopers_and_jugs() -> String:
	var r := Slab.new(2, 1, 0)
	r.kinds[4] = Slab.EDGE
	r.kinds[5] = Slab.JUG
	var ledge := r.step(Slab.START, 0, 4)
	var rested := r.step(ledge, 1, 5)
	if r.reason(Slab.START, 0, 2) != "" or r.reason(ledge, 1, 2) == "" or r.reason(ledge, 1, 5) != "":
		return "A sloper must have a jug."
	if r.reason(rested, 1, 1) == "" or r.reason(rested, 0, 1) != "":
		return "An edge can rest through just one move."
	return ""
