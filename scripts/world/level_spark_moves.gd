class_name LevelSparkMoves
extends RefCounted
## How the little things in a level-up firework move. `u` runs from 0 to 1 over the time they
## show. Everything is in metres round the middle of the burst, x right and y up on the screen.
## Nothing here is random: a small one's own numbers come from `luck` (0 to 1 each), which the
## firework draws from its seeded generator.


static func _out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


## From 0 up past 1 and back to it.
static func _spring(x: float) -> float:
	var t: float = clampf(x, 0.0, 1.0)
	return 1.0 + 2.4 * pow(t - 1.0, 3.0) + 1.4 * pow(t - 1.0, 2.0)


## Grows at the start, stays, and shrinks away at the end.
static func show(u: float, grow: float = 0.14, shrink: float = 0.16) -> float:
	if u <= 0.0 or u >= 1.0:
		return 0.0
	return _spring(u / grow) * clampf((1.0 - u) / shrink, 0.0, 1.0)


static func _place(at: Vector3, angle: float, size: float, stretch: Vector3 = Vector3.ONE) -> Transform3D:
	# Never quite nothing: a flat basis cannot be turned round.
	return Transform3D(Basis(Vector3.BACK, angle).scaled_local(stretch * maxf(size, 0.0001)), at)


static func _spun(at: Vector3, turn: Vector3, size: float) -> Transform3D:
	return Transform3D(Basis.from_euler(turn).scaled_local(Vector3.ONE * maxf(size, 0.0001)), at)


## Dies away: a swing that starts at 1 and comes to rest.
static func _settle(u: float, times: float, calm: float = 4.0) -> float:
	return cos(u * TAU * times) * exp(-u * calm)


## The big one's own move, by name.
static func big(move: String, u: float) -> Transform3D:
	var s: float = show(u)
	match move:
		"settle":
			return _place(Vector3.ZERO, 0.32 * _settle(u, 3.0), s)
		"tumble":
			var roll: float = _out(u * 1.5)
			return _spun(Vector3(-0.9 * (1.0 - roll), 0.35 * absf(cos(u * 7.0)) * (1.0 - roll), 0), Vector3(0.45 + TAU * 1.0 * (1.0 - roll), -0.55 - TAU * (1.0 - roll), 0), s)
		"nod":
			var beat: float = floorf(u * 8.0)
			return _place(Vector3(0, 0.1 * fmod(beat, 2.0), 0), [0.0, 0.16, 0.0, -0.16][int(beat) % 4], s)
		"open":
			var wide: float = _spring(u / 0.35)
			return Transform3D(Basis.from_scale(Vector3(maxf(wide, 0.05), 1, 1) * maxf(s, 0.0001)), Vector3(0, 0.1 * sin(u * 6.0), 0))
		"wiggle":
			return _place(Vector3(0.1 * sin(u * 22.0), 0.07 * absf(sin(u * 22.0)), 0), 0.12 * sin(u * 22.0), s)
		"grow":
			var up: float = _spring(u / 0.4)
			return _place(Vector3(0, -0.5 * (1.0 - up), 0), 0.05 * sin(u * 12.0), clampf((1.0 - u) / 0.16, 0.0, 1.0), Vector3(lerpf(0.6, 1.0, up), maxf(up, 0.02), lerpf(0.6, 1.0, up)))
		"jelly":
			var squash: float = 0.24 * _settle(u, 4.0, 3.0)
			return _place(Vector3(0, -squash * 0.4, 0), 0.0, s, Vector3(1.0 + squash, 1.0 - squash, 1.0))
		"stamp":
			var down: float = _out(u / 0.18)
			return _place(Vector3(0, 0.06 * sin(u * 9.0), 0), -0.2 + 0.08 * sin(u * 9.0), lerpf(1.9, 1.0, down) * clampf(u / 0.05, 0.0, 1.0) * clampf((1.0 - u) / 0.16, 0.0, 1.0))
		"toss":
			return _place(Vector3(0, 0.12 * sin(u * TAU * 2.0), 0), 0.26 * maxf(0.0, sin(u * TAU * 2.0)), s)
		"leap":
			var along: float = smoothstep(0.0, 1.0, u)
			return _place(Vector3(lerpf(-0.95, 0.95, along), 1.5 * sin(along * PI) - 0.8, 0), lerpf(0.95, -0.95, along) + 0.12 * sin(u * 30.0), s)
		"wave":
			return Transform3D(Basis(Vector3.BACK, 0.1 * sin(u * 14.0)) * Basis(Vector3.UP, 0.5 * sin(u * 14.0)) * Basis.from_scale(Vector3.ONE * maxf(s, 0.0001)), Vector3(0, 0.5 * (1.0 - _out(u / 0.2)), 0))
		"scoop":
			var dig: float = sin(clampf(u / 0.7, 0.0, 1.0) * TAU * 1.5)
			return _place(Vector3(-0.16 * dig, -0.16 * absf(dig), 0), 0.5 * dig, s)
		"roll":
			var far: float = lerpf(-1.1, 1.1, smoothstep(0.0, 1.0, u))
			return _place(Vector3(far, 0.16 * absf(sin(u * 9.0)) - 0.1, 0), -far / 0.56, s)
		"loop":
			var way: float = -PI * 0.5 + TAU * smoothstep(0.0, 0.92, u)
			return _place(loop_at(way), way + PI * 0.5, s * 0.8)
		"glint":
			return _spun(Vector3(0.16 * sin(u * TAU), 0.12 * sin(u * TAU * 2.0), 0), Vector3(0, 0.75 * sin(u * TAU * 1.5), 0), s)
		"chop":
			var hit: float = fmod(u * 3.0, 1.0)
			return _place(Vector3(0.1, 0, 0), lerpf(-0.55, 0.75, pow(hit, 2.0)) if hit < 0.6 else lerpf(-0.08, -0.55, (hit - 0.6) / 0.4), s)
		"land":
			var fall: float = clampf(u / 0.25, 0.0, 1.0)
			var bounce: float = 0.2 * _settle(clampf((u - 0.25) / 0.5, 0.0, 1.0), 2.0) if u > 0.25 else 0.0
			return _place(Vector3(0, 1.3 * (1.0 - fall * fall) - bounce * 0.3, 0), 0.0, s, Vector3(1.0 + bounce, 1.0 - bounce, 1.0 + bounce))
		"look":
			return _spun(Vector3.ZERO, Vector3(0.12, 0.85 * sin(u * TAU * 1.5), 0), s)
		"swing":
			var lean: float = 0.6 * sin(u * TAU * 1.75) * (1.0 - u * 0.4)
			return _place(Vector3(0.9 * sin(lean), 0.9 * (1.0 - cos(lean)), 0), lean, s)
		"steady":
			return _place(Vector3(0, 0.05 * sin(u * 8.0), 0), 0.1 * sin(u * 5.0), s)
		"float":
			return _spun(Vector3(0.12 * sin(u * 5.0), 0.16 * sin(u * 8.0), 0), Vector3(0, 0.4 * sin(u * 6.0), 0.14 * sin(u * 7.0)), s)
		"rattle":
			var shake: float = sin(u * 60.0) if u < 0.42 else 0.0
			return _place(Vector3(0.07 * shake, 0.14 * _settle((u - 0.42) * 2.0, 1.5) - 0.14 if u >= 0.42 else 0.0, 0), 0.09 * shake, s)
		"blink":
			var on: float = 1.0 if u > 0.34 or int(u * 24.0) % 2 == 0 else 0.84
			return _place(Vector3.ZERO, 0.07 * sin(u * 18.0), s * on * (1.0 + 0.06 * sin(u * 28.0)))
		"hop":
			var jump: float = absf(sin(u * PI * 3.0))
			return _place(Vector3(0, 0.34 * jump - 0.08, 0), 0.1 * sin(u * PI * 3.0), s, Vector3(1.08 - 0.12 * jump, 0.9 + 0.14 * jump, 1.0))
		"dust":
			return _spun(Vector3(0, 0.05 * sin(u * 6.0), 0), Vector3(0.1, TAU * 1.25 * _out(u), 0.05 * sin(u * 10.0)), s)
		"run":
			var step: float = u * TAU * 3.0
			return _place(Vector3(0.2 * cos(step), 0.2 * maxf(0.0, sin(step)), 0), 0.28 * sin(step + 0.6), s)
		"wrench":
			var turn: float = floorf(u * 3.0) + _out(fmod(u * 3.0, 1.0) * 1.6)
			return _place(Vector3.ZERO, -turn * PI / 3.0 * 0.9 + 0.9, s)
		"print":
			return _place(Vector3(0, 0.02 * sin(u * 50.0), 0), 0.0, s, Vector3(1.0, 1.0, 1.0))
		"strike":
			var ring: float = fmod(u * 3.0, 1.0)
			return _place(Vector3(0, -0.16 - 0.05 * exp(-absf(ring - 0.62) * 26.0), 0), 0.0, s)
		"flip":
			return _spun(Vector3(0, 0.75 * sin(u * PI) - 0.3, 0), Vector3(-TAU * 2.0 * u, 0, 0.12), s)
		"beat":
			var thump: float = exp(-fmod(u * 4.0, 1.0) * 4.0)
			return _place(Vector3.ZERO, 0.06 * sin(u * 9.0), s * (1.0 + 0.2 * thump))
		"paint":
			return _place(Vector3(0.55 * sin(u * TAU * 1.5), 0.2 * cos(u * TAU * 3.0), 0), 0.3 * cos(u * TAU * 1.5), s)
	return _place(Vector3.ZERO, 0.0, s)


## Where the shuttle is on its loop.
static func loop_at(way: float) -> Vector3:
	return Vector3(cos(way) * 1.15, sin(way) * 0.72, 0)


## The part that moves by itself, seen from the big one.
static func part(move: String, u: float) -> Transform3D:
	match move:
		"settle":  # the needle swings and comes to rest on the mark
			return _place(Vector3(0, 0.05, 0.14), 1.9 * _settle(u, 3.5, 4.5), 1.0)
		"steady":  # the needle goes round and finds north
			return _place(Vector3(0, -0.05, 0.14), 7.0 * (1.0 - _out(u * 1.3)) * cos(u * 4.0) + 0.5 * _settle(u, 4.0, 2.5), 1.0)
		"toss":  # the egg goes up, turns over and comes back
			var up: float = maxf(0.0, sin((u - 0.12) * TAU * 1.25)) if u > 0.12 and u < 0.92 else 0.0
			return Transform3D(Basis(Vector3.RIGHT, -0.5 - TAU * clampf((u - 0.12) / 0.4, 0.0, 1.0)), Vector3(-0.12, 0.06 + 0.62 * up, 0.16))
		"rattle":  # the shackle springs open
			var open: float = _spring((u - 0.42) / 0.16) if u > 0.42 else 0.0
			return Transform3D(Basis(Vector3.BACK, -0.45 * open), Vector3(0.26, 0.12 + 0.16 * open, 0))
		"strike":  # the hammer comes down three times
			var hit: float = fmod(u * 3.0, 1.0)
			var lift: float = 1.05 * (_out(hit / 0.45) if hit < 0.45 else 1.0 - pow(clampf((hit - 0.45) / 0.17, 0.0, 1.0), 2.0))
			return _place(Vector3(0.74, 0.22, 0.1), -lift, 1.0)
	return Transform3D.IDENTITY


## The small one number `i` of `n`, by the name of its move.
static func small(move: String, i: int, n: int, u: float, luck: Vector3) -> Transform3D:
	var f: float = (i + 0.5) / n
	var side: float = f * 2.0 - 1.0
	var way: float = TAU * f
	var round_it := Vector3(sin(way), cos(way), 0)
	var flip: float = 1.0 if i % 2 == 0 else -1.0
	match move:
		"line_up":  # one after another into a row, small to large
			var v: float = clampf((u - f * 0.3) / 0.3, 0.0, 1.0)
			var at := Vector3(side * 1.3, -0.92 + 0.7 * (1.0 - _spring(v)), 0.2)
			return _place(at, 0.0, show(u, 0.3 + f * 0.3) * lerpf(0.65, 1.35, f))
		"close_in":  # shaky and far apart, then sure
			var spread: float = lerpf(1.55, 0.95, _out(u))
			var shaky: float = (1.0 - u) * 0.26
			return _place(round_it * spread + Vector3(sin(u * 31.0 + luck.x * 9.0), cos(u * 27.0 + luck.y * 9.0), 0) * shaky, sin(u * 24.0 + luck.z * 9.0) * shaky * 2.0, show(u))
		"march":  # past in single file, step by step
			var pace: float = floorf(u * 12.0) + _out(fmod(u * 12.0, 1.0) * 1.8)
			var x: float = -1.75 + fposmod(f * 3.5 + pace * 0.13, 3.5)
			return _place(Vector3(x, -0.85 + 0.14 * absf(sin(pace * PI)), 0.25), 0.16 * (1.0 if int(pace) % 2 == 0 else -1.0), show(u) * clampf((1.75 - absf(x)) * 4.0, 0.0, 1.0) * 1.1)
		"flutter":  # pages up out of the book
			var v: float = fmod(u * 0.75 + f, 1.0)
			return _spun(Vector3(side * 0.45 + side * v * 1.2 + 0.2 * sin(v * 9.0 + luck.x * 6.0), -0.05 + v * 1.5, 0.15), Vector3(0.4 * sin(v * 8.0), 1.0 * sin(v * 11.0 + luck.y * 6.0), 0.4 * sin(v * 7.0)), show(u) * show(v, 0.2, 0.25))
		"bounce":  # eggs hop away over a floor that isn't there
			var hops: float = absf(sin(PI * (u * 2.6 + luck.x * 0.25)))
			return _place(Vector3(side * (0.75 + _out(u) * 0.95), -1.1 + hops * (0.6 - u * 0.3), 0.25), -side * u * 5.0, show(u))
		"sprout":  # pulled up in a row
			var v: float = _spring((u - f * 0.3) / 0.22) if u > f * 0.3 else 0.0
			return _place(Vector3(side * 1.45, -0.95 + 0.4 * v - 0.12 * absf(side), 0.2), 0.16 * sin(u * 16.0 + i), clampf((1.0 - u) / 0.16, 0.0, 1.0) * 1.15, Vector3(1.0, maxf(v, 0.02), 1.0))
		"fountain":  # up the middle and over both sides
			var v: float = fmod(u * 1.5 + f, 1.0)
			return _place(Vector3(flip * (0.1 + v * (0.9 + luck.x * 0.5)), 0.45 + 2.6 * v - 3.7 * v * v, 0.1), -flip * v * 1.6, show(u) * show(v, 0.15, 0.2))
		"steps":  # paw prints over the top, left and right, and they stay a while
			var v: float = clampf((u - f * 0.6) / 0.1, 0.0, 1.0)
			var arc: float = lerpf(1.35, -1.35, f)
			return _place(Vector3(-sin(arc), cos(arc), 0) * (1.28 + 0.15 * flip) + Vector3(0, -0.15, 0), arc - PI * 0.5, _spring(v) * clampf((1.0 - u) / 0.14, 0.0, 1.0) * (1.0 if v > 0.0 else 0.0))
		"curl":  # steam, in lazy curves
			var v: float = fmod(u * 0.9 + f, 1.0)
			return _place(Vector3(-0.12 + side * 0.55 + 0.18 * sin(v * 8.0 + i), 0.2 + v * 1.35, -0.1), 0.3 * cos(v * 8.0 + i), show(u) * show(v, 0.3, 0.4) * 1.1, Vector3(1.0, 0.8 + 0.5 * v, 1.0))
		"school":  # small fish leap after the big one
			var v: float = clampf((u - 0.14 - f * 0.3) / 0.56, 0.0, 1.0)
			return _place(Vector3(lerpf(-1.55, 1.5, v), (0.95 + luck.x * 0.4) * sin(v * PI) - 1.15, -0.25), lerpf(0.9, -0.9, v), show(v, 0.15, 0.15))
		"plant":  # pegs drop and stand
			var v: float = clampf((u - f * 0.35) / 0.18, 0.0, 1.0)
			return _place(Vector3(side * 1.5, -0.5 - 0.45 * cos(side * 1.3) + 1.1 * (1.0 - v * v), 0.2), 0.3 * _settle(clampf((u - f * 0.35 - 0.18) * 2.0, 0.0, 1.0), 2.5, 5.0) if v >= 1.0 else 0.0, clampf(v * 6.0, 0.0, 1.0) * clampf((1.0 - u) / 0.14, 0.0, 1.0) * 1.15)
		"toss":  # dirt over the shoulder
			var v: float = fmod(u * 1.6 + f, 1.0)
			return _spun(Vector3(0.05 + v * (1.35 + luck.x * 0.7), -0.35 + (3.0 + luck.y * 1.6) * v - 3.9 * v * v, -0.25), Vector3(v * 5.0, 0, v * 7.0), show(u) * show(v, 0.12, 0.2) * (0.75 + 0.5 * luck.z))
		"trail":  # dust behind the wheel
			var from: float = f * 0.8
			var v: float = clampf((u - from) / 0.34, 0.0, 1.0)
			return _place(Vector3(lerpf(-1.1, 1.1, smoothstep(0.0, 1.0, from)) - 0.35 - v * 0.25, -0.6 + v * (0.35 + luck.x * 0.3), 0.1), luck.y * 2.0, sin(v * PI) * (0.9 + v * 0.6))
		"wake":  # clouds left along the loop
			var from: float = f * 0.9
			var at: Vector3 = loop_at(-PI * 0.5 + TAU * smoothstep(0.0, 0.92, from))
			var v: float = clampf((u - from - 0.05) / 0.12, 0.0, 1.0)
			return _place(at + Vector3(0, 0, -0.3), 0.0, _spring(v) * (1.0 if v > 0.0 else 0.0) * clampf((1.0 - u) / 0.14, 0.0, 1.0) * (0.7 + luck.x * 0.4))
		"twinkle":  # found one by one, where they lie
			var v: float = fmod(u * 1.7 + luck.z, 1.0)
			return _spun(round_it * (1.05 + 0.38 * luck.x), Vector3(0, v * PI, 0.25 * flip), show(u) * (0.35 + 0.95 * pow(sin(v * PI), 2.0)))
		"shatter":  # bits fly at each of the blows
			var from: float = (0.2 + floorf(f * 3.0)) / 3.0 * 0.98
			var v: float = clampf((u - from) / 0.42, 0.0, 1.0)
			var fling: float = lerpf(-1.1, 0.3, luck.x)
			return _spun(Vector3(-0.8 + fling * v * 1.3, 0.1 + (1.5 + luck.y * 1.2) * v - 3.1 * v * v, -0.2), Vector3(v * 9.0, v * 4.0, v * 7.0 * flip), show(v, 0.1, 0.2) * (0.8 + 0.6 * luck.z))
		"stack":  # bricks fly in and make two little walls
			var row: int = (i / 2) % 4
			var v: float = clampf((u - f * 0.45) / 0.2, 0.0, 1.0)
			var at := Vector3(flip * (1.02 + 0.1 * (row % 2)), -0.72 + 0.23 * row, 0.15)
			return _place(at + Vector3(flip * 1.0, 0.9, 0) * (1.0 - _out(v)), flip * 2.0 * (1.0 - _out(v)), clampf(v * 5.0, 0.0, 1.0) * clampf((1.0 - u) / 0.14, 0.0, 1.0))
		"flap":  # bats, out and up
			var far: float = 0.35 + _out(u) * (1.15 + 0.35 * luck.x)
			var at := Vector3(sin(side * 1.5), cos(side * 1.5) * 0.95, 0) * far + Vector3(0.1 * sin(u * 14.0 + i), 0.08 * sin(u * 26.0 + i), 0.15)
			return _place(at, 0.2 * sin(u * 9.0 + i * 2.0), show(u) * 1.15, Vector3(0.66 + 0.34 * sin(u * 44.0 + i), 1, 1))
		"climb":  # up two sides, hold by hold
			var steps: float = u * 5.0 + luck.x * 0.3
			var up: float = (floorf(steps) + _out(fmod(steps, 1.0) * 2.0)) / 5.0
			var y: float = fposmod(f * 2.5 + up * 2.0, 2.5)
			return _place(Vector3(flip * 1.05 + 0.13 * (1.0 if int(steps) % 2 == 0 else -1.0), -1.0 + y, 0.1), 0.25 * sin(u * 15.0 + i), show(u) * clampf(minf(y, 2.5 - y) * 4.0, 0.0, 1.0))
		"point":  # arrows out to every side
			var beat: float = 0.16 * absf(sin(u * PI * 3.0))
			return _place(round_it * (0.75 + 0.4 * _out(u * 2.5) + beat), -way, show(u) * 1.1)
		"bubble":  # up with a wobble
			var v: float = fmod(u * 0.8 + f, 1.0)
			return _place(Vector3(side * 1.15 + 0.16 * sin(v * 10.0 + luck.x * 6.0), -0.7 + v * 1.95, 0.1 * flip), 0.0, show(u) * show(v, 0.25, 0.08) * (0.5 + 0.7 * luck.y), Vector3(1.0 + 0.1 * sin(v * 24.0), 1.0 - 0.1 * sin(v * 24.0), 1.0))
		"try_keys":  # keys go in, turn, and come out again
			var near: float = 0.95 + 0.45 * absf(cos(u * PI * 1.5))
			return Transform3D(Basis(Vector3.BACK, PI - way) * Basis(Vector3.UP, PI * 2.0 * smoothstep(0.25, 0.5, u)) * Basis.from_scale(Vector3.ONE * maxf(show(u) * 1.15, 0.0001)), round_it * near)
		"zap":  # bolts jump from place to place
			var jump: int = int(u * 9.0)
			var at: float = way + jump * 2.4
			var on: float = 1.0 if (jump + i) % 3 != 0 else 0.0
			return _place(Vector3(sin(at), cos(at), 0) * (0.98 + 0.3 * fmod(luck.x * 7.0 + jump * 0.37, 1.0)), 0.3 * flip, show(u) * on * (1.3 - 0.5 * fmod(u * 9.0, 1.0)))
		"pop_out":  # nuts jump out of the box, high and low
			var v: float = fmod(u * 1.3 + luck.x * 0.4 + f * 0.6, 1.0)
			return _spun(Vector3(side * 1.25 * v, 0.1 + (2.2 + luck.y * 1.3) * v - (2.7 + luck.y) * v * v, -0.1), Vector3(0, v * 9.0, flip * v * 2.0), show(u) * show(v, 0.12, 0.14))
		"gather":  # the pieces come home
			var v: float = smoothstep(0.1, 0.72, u - luck.x * 0.1)
			return _place(round_it.rotated(Vector3.BACK, (1.0 - v) * 1.5) * lerpf(1.6, 0.35, v), way + (1.0 - v) * 5.0, show(u / 0.86, 0.14, 0.14) if u < 0.86 else 0.0)
		"whoosh":  # wind goes by
			var v: float = fmod(u * 2.0 + f, 1.0)
			return _place(Vector3(1.6 - v * 3.3, lerpf(-0.75, 0.85, fmod(f * 2.618, 1.0)), 0.2 * flip), 0.0, show(u) * show(v, 0.15, 0.2), Vector3(1.0 + v * 0.7, 1.0, 1.0))
		"mesh":  # a ring of wheels that turn each other
			var turned: float = flip * u * 9.0
			return _place(round_it * 1.14 * _out(u * 5.0), turned, show(u) * 1.05)
		"spiral":  # laid down layer by layer, round and up
			var v: float = clampf((u - f * 0.55) / 0.1, 0.0, 1.0)
			var turn: float = f * TAU * 2.0 + u * 2.2
			return _place(Vector3(cos(turn) * 1.12, -0.8 + f * 1.75, sin(turn) * 0.7), 0.0, _spring(v) * (1.0 if v > 0.0 else 0.0) * clampf((1.0 - u) / 0.14, 0.0, 1.0))
		"spray":  # hot sparks at each strike
			var hit: int = i % 3
			var from: float = (hit + 0.6) / 3.0
			var v: float = clampf((u - from) / 0.3, 0.0, 1.0)
			var aim: float = lerpf(-1.25, 1.25, fmod(f * 4.236, 1.0))
			var speed := Vector2(sin(aim), cos(aim)) * (1.5 + luck.y * 0.5)
			return _place(Vector3(speed.x * v, -0.2 + speed.y * v * 1.05 - 1.3 * v * v, 0.25), -atan2(speed.x, speed.y * 1.05 - 2.6 * v), show(v, 0.08, 0.35) * 1.3, Vector3(0.55, 1.15, 0.55))
		"rain":  # coins come down and pile up
			var v: float = clampf((u - luck.x * 0.25) / 0.45, 0.0, 1.0)
			var floor_y: float = -0.86 + 0.13 * (i % 3)
			return _place(Vector3(side * 1.45, maxf(floor_y, floor_y + 2.2 - 2.4 * v * v) + 0.14 * absf(sin(clampf((v - 0.95) / 0.05, 0.0, 1.0) * PI)), 0.25), 0.5 * flip * (1.0 - v), show(u, 0.1))
		"float_off":  # hearts sway up and grow
			var v: float = fmod(u * 0.85 + f * 0.9, 1.0)
			return _place(Vector3(flip * (0.55 + luck.x * 0.6) + 0.16 * sin(v * 7.0 + i), -0.45 + v * 1.75, 0.1), 0.3 * sin(v * 7.0 + i), show(u) * show(v, 0.2, 0.2) * (0.7 + 0.7 * v))
		"splat":  # dabs land and run a little
			var from: float = f * 0.55
			var v: float = clampf((u - from) / 0.09, 0.0, 1.0)
			var run: float = clampf((u - from - 0.1) / 0.5, 0.0, 1.0)
			var at := Vector3(sin(f * 15.0) * (0.75 + 0.55 * luck.x), cos(f * 15.0) * (0.7 + 0.35 * luck.y), -0.2)
			return _place(at + Vector3(0, -0.14 * run, 0), luck.z * 0.6, (1.0 if v > 0.0 else 0.0) * lerpf(1.9, 1.15, _out(v)) * clampf((1.0 - u) / 0.12, 0.0, 1.0), Vector3(1.0, 1.0 + 0.35 * run, 1.0))
	return _place(round_it * _out(u), 0.0, show(u))


## The names `big` and `small` know, for the check of the data.
static func known(kind: String) -> Array[String]:
	var big_ones: Array[String] = ["settle", "tumble", "nod", "open", "wiggle", "grow", "jelly", "stamp", "toss", "leap", "wave", "scoop", "roll", "loop", "glint", "chop", "land", "look", "swing",
		"steady", "float", "rattle", "blink", "hop", "dust", "run", "wrench", "print", "strike", "flip", "beat", "paint"]
	var small_ones: Array[String] = ["line_up", "close_in", "march", "flutter", "bounce", "sprout", "fountain", "steps", "curl", "school", "plant", "toss", "trail", "wake", "twinkle", "shatter",
		"stack", "flap", "climb", "point", "bubble", "try_keys", "zap", "pop_out", "gather", "whoosh", "mesh", "spiral", "spray", "rain", "float_off", "splat"]
	return big_ones if kind == "big" else small_ones
