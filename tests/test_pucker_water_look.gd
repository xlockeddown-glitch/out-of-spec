extends RefCounted
## Slice 635: the red pools of Pucker Lake (Pickle Cove and the Drip) are red water with an uneven
## outline that thins out, not discs, and the blue inflow starts as wide as the stream and fades
## into the lake. Every expected number here is written out, not read from the look's constants.

const Stages: GDScript = preload("res://tests/test_pucker_stages.gd")
## Where the cove and the stream's mouth are, and the string of floats round the cove.
const COVE_AT := Vector2(83.2, -92.0)
const DRIP_AT := Vector2(84.8, -95.2)
const MOUTH_AT := Vector2(92.0, -100.0)
## Floats sit 1.45 m out and are 0.3 m across, so the water must end before 1.25 m.
const INSIDE_FLOATS_M: float = 1.25
## The stream is about 0.4 m to each side at its mouth; the fan may be a little wider.
const MOUTH_MOST_HALF_M: float = 0.6
## The stream's own light blue.
const STREAM_BLUE := Color(0.55, 0.82, 0.93)
## The glow of a pool at night, as its brightest channel: an ember, not a lamp.
const GLOW_MOST: float = 0.2
## The Drip's radius is 0.9 m, the cove's 1.2 m. The uneven outline may pass the radius by a few cm.
const DRIP_RADIUS_M: float = 0.9
const COVE_RADIUS_M: float = 1.2
const DRIP_REACH_MOST_M: float = 0.92
## The blue must begin within this of the mouth, and be no more than this strong at its first vertices.
const START_WITHIN_M: float = 0.08
const START_MOST: float = 0.5
## Along an open edge of the blue the strength is at most this.
const BORDER_MOST: float = 0.03
const POOL_TRIANGLES_MOST: int = 1000
const FAN_TRIANGLES_MOST: int = 1000
## What each stage shows of the three things, written out (stages 0 to 7).
const BLUE_STAGES: Array[int] = [2, 3, 4, 5, 6, 7]
const COVE_STAGES: Array[int] = [5, 6, 7]


func _on_a_lake(body: Callable) -> String:
	return Stages.new()._on_a_lake(body)


func _view(root: Node3D) -> PuckerLook.View:
	PuckerLook.add_to(root)
	return root.get_node("PuckerView") as PuckerLook.View


func _mesh_of(view: PuckerLook.View, feature: String, called: String) -> MeshInstance3D:
	return (view._features[feature] as Node).get_node(called) as MeshInstance3D


## All a test needs of a pool, taken at once: a later set_stage frees the node it came from.
func _grab(view: PuckerLook.View, feature: String, stage: int, middle: Vector2) -> Dictionary:
	view.set_stage(stage, false, null if feature == "refuge" else [feature])
	var mesh: MeshInstance3D = _mesh_of(view, feature, "RefugePool")
	var arrays: Array = (mesh.mesh as ArrayMesh).surface_get_arrays(0)
	var glow := mesh.material_override as StandardMaterial3D
	return {
		"spots": arrays[Mesh.ARRAY_VERTEX], "colors": arrays[Mesh.ARRAY_COLOR], "at": mesh.position,
		"bottom": mesh.position.y + mesh.mesh.get_aabb().position.y, "surfaces": (mesh.mesh as ArrayMesh).get_surface_count(),
		"emission": glow.emission, "energy": glow.emission_energy_multiplier, "glows": glow.emission_enabled,
		"priority": glow.render_priority, "middle": middle, "material": glow,
		"source": mesh.mesh.surface_get_material(0),
	}


func _cove(view: PuckerLook.View) -> Dictionary:
	return _grab(view, "refuge", 5, COVE_AT)


func _drip(view: PuckerLook.View) -> Dictionary:
	return _grab(view, "refuge_drip", 5, DRIP_AT)


func _redness(color: Color) -> float:
	return color.r - (color.g + color.b) * 0.5


func _blueness(color: Color) -> float:
	return color.b - (color.r + color.g) * 0.5


## The bin of 24 angles a spot lies in, round the pool's middle.
func _bin(off: Vector2) -> int:
	return posmod(roundi(off.angle() / TAU * 24.0), 24)


## The farthest point of the water at each of 24 angles, from the pool's middle, in the world.
func _outline(pool: Dictionary) -> PackedFloat32Array:
	var spots: PackedVector3Array = pool["spots"]
	var out := PackedFloat32Array()
	out.resize(24)
	for spot: Vector3 in spots:
		var off := Vector2(spot.x + pool["at"].x, spot.z + pool["at"].z) - (pool["middle"] as Vector2)
		out[_bin(off)] = maxf(out[_bin(off)], off.length())
	return out


func test_red_water_stays_inside_the_floats_at_every_angle() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		var outline: PackedFloat32Array = _outline(_cove(view))
		for bin: int in 24:
			if outline[bin] <= 0.3:
				return "the red water has a gap in its outline at bin %d." % bin
			if outline[bin] > INSIDE_FLOATS_M:
				return "the red water reaches %.2f m at bin %d, past the floats." % [outline[bin], bin]
		var drip: PackedFloat32Array = _outline(_drip(view))
		for bin: int in 24:
			if drip[bin] > 1.0:
				return "the Drip's water reaches %.2f m at bin %d." % [drip[bin], bin]
			if drip[bin] > DRIP_REACH_MOST_M:
				return "the Drip's water reaches %.2f m at bin %d, past its own %.1f m radius." % [drip[bin], bin, DRIP_RADIUS_M]
			if drip[bin] < 0.5:
				return "the Drip's water has a gap or is stubby at bin %d: %.2f m." % [bin, drip[bin]]
		return "")


func test_the_red_outline_is_not_a_circle() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		for pool: Dictionary in [_cove(view), _drip(view)]:
			var outline: PackedFloat32Array = _outline(pool)
			var most: float = 0.0
			var least: float = INF
			var sum: float = 0.0
			for far: float in outline:
				most = maxf(most, far)
				least = minf(least, far)
				sum += far
			if (most - least) / (sum / 24.0) < 0.12:
				return "the outline of a red pool runs from %.2f to %.2f m: too round." % [least, most]
		return "")


func test_the_middle_is_darker_and_denser_than_the_edge_and_the_edge_fades() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		for pool: Dictionary in [_cove(view), _drip(view)]:
			var spots: PackedVector3Array = pool["spots"]
			var colors: PackedColorArray = pool["colors"]
			var middle := Color(0, 0, 0, 0)
			var rim := Color(0, 0, 0, 0)
			var outer: float = 0.0
			var inner: int = 0
			var out: int = 0
			for i: int in spots.size():
				var off := Vector2(spots[i].x, spots[i].z)
				if off.length() < 0.25:
					middle += colors[i]
					inner += 1
				elif off.length() > 0.8:
					# The outer part of the water: it must be lighter and thinner than the middle.
					rim += colors[i]
					out += 1
					outer = maxf(outer, colors[i].a) if off.length() > 1.05 else outer
			middle /= float(inner)
			rim /= float(out)
			if middle.a < 0.85 * (1.0 if pool["middle"] == COVE_AT else 0.9):
				return "the middle of a pool is only %.2f dense." % middle.a
			if outer > 0.03:
				return "the far edge of a pool is still %.2f dense: it does not fade out." % outer
			if rim.a > middle.a * 0.6:
				return "the rim (%.2f) is nearly as dense as the middle (%.2f)." % [rim.a, middle.a]
			if middle.get_luminance() > 0.2:
				return "the middle of a pool is too light, %.2f." % middle.get_luminance()
		return "")


func test_the_water_has_a_few_lighter_strokes() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		var cove: Dictionary = _cove(view)
		var spots: PackedVector3Array = cove["spots"]
		var colors: PackedColorArray = cove["colors"]
		# Round each ring the color varies where a stroke lies, not smoothly the same all round.
		var rings: Dictionary[int, Array] = {}
		for i: int in spots.size():
			var far: float = Vector2(spots[i].x, spots[i].z).length()
			if far > 0.4 and far < 0.8 and colors[i].a > 0.5:
				var ring: int = roundi(far * 20.0)
				if not rings.has(ring):
					rings[ring] = []
				rings[ring].append(_redness(colors[i]))
		var varied: int = 0
		for ring: int in rings:
			var low: float = INF
			var high: float = -INF
			for value: float in rings[ring]:
				low = minf(low, value)
				high = maxf(high, value)
			if high - low > 0.04:
				varied += 1
		return "" if varied >= 3 else "only %d rings of the pool have strokes in them." % varied)


func test_the_red_is_redder_than_the_lake_by_day_and_glows_little_by_night() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		var cove: Dictionary = _cove(view)
		var colors: PackedColorArray = cove["colors"]
		var best: float = -INF
		for color: Color in colors:
			if color.a > 0.5:
				best = maxf(best, _redness(color))
		for stage: int in [5, 6, 7]:
			for lake: Color in PuckerLook.colors_of(stage):
				if best - _redness(lake) < 0.4:
					return "the red water is only %.2f redder than the lake at stage %d." % [best - _redness(lake), stage]
		for pool: Dictionary in [cove, _drip(view)]:
			var glow: Color = pool["emission"]
			var peak: float = maxf(glow.r, maxf(glow.g, glow.b)) * float(pool["energy"])
			if not pool["glows"] or peak > GLOW_MOST:
				return "a pool glows at %.2f, more than the ember allowed." % peak
			if _redness(glow) < 0.3:
				return "the glow of a pool is not red."
		return "")


func test_the_drip_is_darker_than_the_cove() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		var lights: Array[float] = []
		var glows: Array[float] = []
		for pool: Dictionary in [_cove(view), _drip(view)]:
			var sum: float = 0.0
			var many: int = 0
			for color: Color in (pool["colors"] as PackedColorArray):
				if color.a > 0.5:
					sum += color.get_luminance()
					many += 1
			lights.append(sum / many)
			glows.append(pool["energy"])
		if lights[1] > lights[0] * 0.8:
			return "the Drip (%.3f) is not darker than the cove (%.3f)." % [lights[1], lights[0]]
		return "" if glows[1] < glows[0] else "the Drip glows as much as the cove.")


func _fan() -> Array:
	var arrays: Array = PuckerLook._blue_fan().surface_get_arrays(0)
	return [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_COLOR]]


func test_the_blue_starts_at_the_mouth_as_wide_and_as_pale_as_the_stream() -> String:
	var data: Array = _fan()
	var spots: PackedVector3Array = data[0]
	var colors: PackedColorArray = data[1]
	var near: Color = Color(0, 0, 0, 0)
	var many: int = 0
	var nearest: float = INF
	for i: int in spots.size():
		if colors[i].a > 0.05:
			nearest = minf(nearest, spots[i].z)
			if spots[i].z < 0.8 and absf(spots[i].x) < 0.15:
				near += colors[i]
				many += 1
	if many == 0:
		return "no blue near the mouth."
	if nearest > 1.0:
		return "the blue begins %.2f m away from the mouth." % nearest
	near /= float(many)
	for channel: int in 3:
		if absf(near[channel] - STREAM_BLUE[channel]) > 0.1:
			return "the blue at the mouth is %s, not the stream's %s." % [near.to_html(), STREAM_BLUE.to_html()]
	for i: int in spots.size():
		if colors[i].a > 0.05 and spots[i].z < 0.2 and absf(spots[i].x) > MOUTH_MOST_HALF_M:
			return "the blue is %.2f m wide to a side at the mouth." % absf(spots[i].x)
	# The water begins at the mouth itself, softly, and is as wide as the stream there.
	if nearest > START_WITHIN_M:
		return "the blue first shows %.2f m from the mouth, over %.2f m." % [nearest, START_WITHIN_M]
	var wide: float = 0.0
	var rows_near: Dictionary[int, bool] = {}
	for i: int in spots.size():
		if spots[i].z <= START_WITHIN_M and colors[i].a > START_MOST:
			return "the blue is already %.2f strong %.2f m from the mouth: a hard start." % [colors[i].a, spots[i].z]
		if colors[i].a > 0.05 and spots[i].z < 0.2:
			wide = maxf(wide, absf(spots[i].x))
			rows_near[roundi(spots[i].z * 1000.0)] = true
	if wide < 0.25:
		return "the blue is only %.2f m to a side near the mouth, the stream is about 0.4." % wide
	if rows_near.size() < 2:
		return "only %d rows of the blue lie in the first 0.2 m." % rows_near.size()
	return ""


func test_the_blue_spreads_into_fingers_and_thins_out() -> String:
	var data: Array = _fan()
	var spots: PackedVector3Array = data[0]
	var colors: PackedColorArray = data[1]
	var wide_at: Dictionary[int, float] = {}
	var rows: Dictionary[int, Array] = {}
	var strength: Array[float] = [0.0, 0.0, 0.0]
	var counts: Array[int] = [0, 0, 0]
	for i: int in spots.size():
		var color: Color = colors[i]
		var band: int = roundi(spots[i].z * 2.0)
		if color.a > 0.03:
			wide_at[band] = maxf(wide_at.get(band, 0.0), absf(spots[i].x))
		var third: int = -1
		if spots[i].z > 0.3 and spots[i].z < 0.9:
			third = 0
		elif spots[i].z > 1.8 and spots[i].z < 2.4:
			third = 1
		elif spots[i].z > 3.2 and spots[i].z < 4.0:
			third = 2
		if third >= 0:
			strength[third] += color.a
			counts[third] += 1
	# Half a meter of mouth opens to well over a meter and a half across at its widest, then narrows to a tip.
	var widest: float = 0.0
	for band: int in wide_at:
		widest = maxf(widest, wide_at[band])
	if wide_at.get(0, 0.0) <= 0.0 or widest < 1.8 * wide_at[0] or widest < 1.0:
		return "the blue does not open out: %s" % str(wide_at)
	if wide_at.get(8, 0.0) > 0.7 * widest:
		return "the blue does not narrow to a tip: %s" % str(wide_at)
	# Fingers: across a row 1.7 to 2.5 m out the strength rises and falls, with a gap between two
	# fingers at least 40 percent thinner than the thinner of them.
	for i: int in spots.size():
		if spots[i].z > 1.7 and spots[i].z < 2.5:
			var row: int = roundi(spots[i].z * 100.0)
			if not rows.has(row):
				rows[row] = []
			rows[row].append([spots[i].x, colors[i].a])
	var gaps: int = 0
	for row: int in rows:
		var line: Array = rows[row]
		line.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var here: int = 0
		for k: int in range(1, line.size() - 1):
			var left: float = 0.0
			var right: float = 0.0
			for j: int in k:
				left = maxf(left, line[j][1])
			for j: int in range(k + 1, line.size()):
				right = maxf(right, line[j][1])
			if line[k][1] < 0.6 * minf(left, right) and line[k][1] <= line[k - 1][1] and line[k][1] <= line[k + 1][1]:
				here += 1
		gaps = maxi(gaps, here)
	if gaps < 1:
		return "no fingers: no row of the blue has a gap between two strands."
	for third: int in 3:
		strength[third] /= float(maxi(counts[third], 1))
	if not (strength[0] > strength[1] and strength[1] > strength[2]):
		return "the blue does not thin out: %.2f, %.2f, %.2f." % [strength[0], strength[1], strength[2]]
	return ""


func test_the_blue_fades_to_nothing_before_its_border() -> String:
	var data: Array = _fan()
	var spots: PackedVector3Array = data[0]
	var colors: PackedColorArray = data[1]
	var side: float = 0.0
	var far: float = 0.0
	for spot: Vector3 in spots:
		side = maxf(side, absf(spot.x))
		far = maxf(far, spot.z)
	for i: int in spots.size():
		if (absf(spots[i].x) > side - 0.02 or spots[i].z > far - 0.02) and colors[i].a > 0.02:
			return "the blue is still %.2f strong at its border (%.2f, %.2f)." % [colors[i].a, spots[i].x, spots[i].z]
	if far < 3.0:
		return "the blue is only %.2f m long." % far
	return ""


func test_the_blue_is_bluer_than_the_lake() -> String:
	var data: Array = _fan()
	var spots: PackedVector3Array = data[0]
	var colors: PackedColorArray = data[1]
	var best: float = -INF
	for i: int in spots.size():
		if colors[i].a > 0.3 and spots[i].z > 1.0:
			best = maxf(best, _blueness(colors[i]))
	# At the last stage the lake is blue itself, so the comparison is with the stages before it.
	for stage: int in [2, 3, 4, 5, 6]:
		for lake: Color in PuckerLook.colors_of(stage):
			if best - _blueness(lake) < 0.2:
				return "the blue is only %.2f bluer than the lake at stage %d." % [best - _blueness(lake), stage]
	return ""


## The fan begins at the mouth, where the ground lies only 0.011 m under it, so "land" here is
## where the ground is up to the fan or over it. Water over ground less than 0.03 m under the
## fan stays pale (0.25 at most), and none is drawn where the ground is at the fan's height.
func test_no_blue_is_drawn_over_land() -> String:
	var data: Array = _fan()
	var spots: PackedVector3Array = data[0]
	var colors: PackedColorArray = data[1]
	var cache: Dictionary[Vector2i, float] = {}
	for i: int in spots.size():
		if colors[i].a <= 0.01:
			continue
		var at: Vector2 = MOUTH_AT + Vector2(spots[i].x, spots[i].z)
		var ground: float = maxf(PuckerLook._ground(at), RoadSurface.ground_m(at, {}, cache))
		if 1.0 + 0.011 - ground < 0.0:
			return "blue is drawn over land at %s: %.3f m of water." % [at, 1.011 - ground]
		if 1.0 + 0.011 - ground < 0.03 and colors[i].a > 0.25:
			return "blue is %.2f strong at %s with only %.3f m of water." % [colors[i].a, at, 1.011 - ground]
	for i: int in range(0, spots.size() - 2, 3):
		var middle: Vector2 = MOUTH_AT + Vector2(spots[i].x + spots[i + 1].x + spots[i + 2].x, spots[i].z + spots[i + 1].z + spots[i + 2].z) / 3.0
		var ground: float = maxf(PuckerLook._ground(middle), RoadSurface.ground_m(middle, {}, cache))
		if 1.011 - ground < -0.0001 and (colors[i].a + colors[i + 1].a + colors[i + 2].a) > 0.1:
			return "blue is drawn over land in a triangle at %s." % middle
	return ""


## The edges used by one triangle only, as pairs of vertex numbers.
func _open_edges(spots: PackedVector3Array) -> Array[Vector2i]:
	var uses: Dictionary[String, int] = {}
	var ends: Dictionary[String, Vector2i] = {}
	for first: int in range(0, spots.size() - 2, 3):
		for k: int in 3:
			var a: int = first + k
			var b: int = first + (k + 1) % 3
			var ka: String = "%d,%d" % [roundi(spots[a].x * 1000.0), roundi(spots[a].z * 1000.0)]
			var kb: String = "%d,%d" % [roundi(spots[b].x * 1000.0), roundi(spots[b].z * 1000.0)]
			var key: String = ka + "|" + kb if ka < kb else kb + "|" + ka
			uses[key] = uses.get(key, 0) + 1
			ends[key] = Vector2i(a, b)
	var open: Array[Vector2i] = []
	for key: String in uses:
		if uses[key] == 1:
			open.append(ends[key])
	return open


func test_the_blue_has_no_strength_along_any_open_edge() -> String:
	var data: Array = _fan()
	var spots: PackedVector3Array = data[0]
	var colors: PackedColorArray = data[1]
	var open: Array[Vector2i] = _open_edges(spots)
	if open.size() < 10:
		return "the blue has only %d open edges: the check looks at nothing." % open.size()
	for edge: Vector2i in open:
		for id: int in [edge.x, edge.y]:
			if colors[id].a > BORDER_MOST:
				return "the blue is %.2f strong on an open edge at (%.2f, %.2f): a cut." % [colors[id].a, spots[id].x, spots[id].z]
	return ""


## For each of a pool's 48 rays, its vertices as [meters out, strength, luminance], nearest first.
func _rays(pool: Dictionary) -> Dictionary[int, Array]:
	var rays: Dictionary[int, Array] = {}
	var spots: PackedVector3Array = pool["spots"]
	var colors: PackedColorArray = pool["colors"]
	for i: int in spots.size():
		var off := Vector2(spots[i].x, spots[i].z)
		if off.length() < 0.01:
			continue
		var ray: int = posmod(roundi(off.angle() / TAU * 48.0), 48)
		if not rays.has(ray):
			rays[ray] = []
		rays[ray].append([off.length(), colors[i].a, colors[i].get_luminance()])
	for ray: int in rays:
		rays[ray].sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return rays


func test_each_pool_thins_out_toward_its_own_rim_along_every_ray() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		for pool: Dictionary in [_cove(view), _drip(view)]:
			var radius: float = COVE_RADIUS_M if pool["middle"] == COVE_AT else DRIP_RADIUS_M
			var rays: Dictionary[int, Array] = _rays(pool)
			if rays.size() != 48:
				return "a pool has %d rays, not 48." % rays.size()
			for ray: int in rays:
				var line: Array = rays[ray]
				var reach: float = line[-1][0]
				if reach < 0.65 * radius:
					return "ray %d of a %.1f m pool reaches only %.2f m." % [ray, radius, reach]
				var middle: float = 0.0
				var rim: float = 0.0
				var in_middle: int = 0
				var in_rim: int = 0
				for k: int in line.size():
					if k > 0 and line[k][1] > line[k - 1][1] + 0.002:
						return "ray %d of a %.1f m pool gets stronger toward the rim: %.2f at %.2f m." % [ray, radius, line[k][1], line[k][0]]
					if line[k][0] >= 0.95 * reach and line[k][1] > 0.02:
						return "ray %d of a %.1f m pool is still %.2f strong at its own reach %.2f m." % [ray, radius, line[k][1], reach]
					if line[k][0] <= 0.3 * reach:
						middle += line[k][1]
						in_middle += 1
					elif line[k][0] >= 0.8 * reach:
						rim += line[k][1]
						in_rim += 1
				if in_middle == 0 or in_rim == 0:
					return "ray %d of a %.1f m pool has no vertex in its middle or rim." % [ray, radius]
				if rim / in_rim > 0.6 * middle / in_middle:
					return "ray %d of a %.1f m pool: the rim (%.2f) is nearly as strong as the middle (%.2f)." % [ray, radius, rim / in_rim, middle / in_middle]
		return "")


func test_each_pool_has_its_own_material_and_leaves_the_source_alone() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		var cove: Dictionary = _cove(view)
		var drip: Dictionary = _drip(view)
		for pool: Dictionary in [cove, drip]:
			var own := pool["material"] as StandardMaterial3D
			var source := pool["source"] as StandardMaterial3D
			if own == null or source == null:
				return "a pool lacks its own material or a source material."
			if own == source:
				return "a pool draws with the shared mesh material, not its own copy."
			if source.emission_enabled:
				return "the source material of a pool got an emission: other users of it glow."
			if not own.emission_enabled:
				return "the pool's own material does not glow."
			for material: StandardMaterial3D in [own, source]:
				if not material.vertex_color_use_as_albedo:
					return "a pool material does not use the vertex colors."
				if material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
					return "a pool material is not see-through."
		if cove["material"] == drip["material"]:
			return "the cove and the Drip share one material."
		return "")


## How many nodes of that name are really visible in the tree.
func _seen_in(called: String, view: PuckerLook.View) -> int:
	var seen: int = 0
	for node: Node in view._stage_root.find_children(called, "MeshInstance3D", true, false):
		if (node as MeshInstance3D).is_visible_in_tree():
			seen += 1
	return seen


func test_each_stage_shows_the_same_pools_and_inflow_as_before() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		for stage: int in 8:
			view.set_stage(stage, false)
			var fans: int = _seen_in("BlueFan", view)
			var pools: int = _seen_in("RefugePool", view)
			if fans != (1 if stage in BLUE_STAGES else 0):
				return "stage %d draws %d blue inflows." % [stage, fans]
			if pools != (1 if stage in COVE_STAGES else 0):
				return "stage %d draws %d red pools." % [stage, pools]
			if view._features.has("refuge_drip"):
				return "the Drip shows at stage %d without being chosen." % stage
		view.set_stage(5, false, ["refuge_drip"])
		if view._features.has("refuge") or _mesh_of(view, "refuge_drip", "RefugePool") == null:
			return "choosing the Drip should show only the Drip."
		var pools: int = _seen_in("RefugePool", view)
		return "" if pools == 1 else "choosing the Drip drew %d pools." % pools)


func test_the_water_adds_no_collider_and_keeps_its_names() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		view.set_stage(7, false)
		for feature: String in ["blue_fan", "refuge"]:
			var holder: Node = view._features[feature]
			if not holder.find_children("*", "CollisionObject3D", true, false).is_empty():
				return "%s has a collider." % feature
			if not holder.find_children("*", "Light3D", true, false).is_empty():
				return "%s has a light." % feature
		for pair: Array in [["blue_fan", "BlueFan"], ["refuge", "RefugePool"], ["refuge", "RefugeFloats"], ["refuge", "RefugeWall"]]:
			var node: Node = (view._features[pair[0]] as Node).get_node_or_null(pair[1])
			if node == null:
				return "%s is gone." % pair[1]
			if pair[1] in ["BlueFan", "RefugePool"] and node.get_child_count() != 0:
				return "%s has children." % pair[1]
		view.set_stage(5, false, ["refuge_drip"])
		var drip: Node = view._features["refuge_drip"]
		if not drip.find_children("*", "CollisionObject3D", true, false).is_empty():
			return "the Drip has a collider."
		if not drip.find_children("*", "Light3D", true, false).is_empty():
			return "the Drip has a light."
		for name: String in ["RefugePool", "DripRoof", "DripAlgae"]:
			if (view._features["refuge_drip"] as Node).get_node_or_null(name) == null:
				return "%s is gone." % name
		return "")


## What a node of the water looks like now: its place, glow, size and every vertex color.
func _snapshot(view: PuckerLook.View, pairs: Array) -> Array:
	var pass_seen: Array = []
	for pair: Array in pairs:
		var node := (view._features[pair[0]] as Node).get_node(pair[1]) as MeshInstance3D
		var glow: float = 0.0
		if node.material_override is StandardMaterial3D:
			glow = (node.material_override as StandardMaterial3D).emission_energy_multiplier
		var colors: PackedColorArray = (node.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		pass_seen.append([node.position, node.scale, node.rotation, glow, node.mesh.get_aabb(), colors])
	return pass_seen


func test_reduced_effects_hold_the_water_still() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		view.set_stage(7, false)
		GameSettings.set_reduced_effects(true)
		var seen: Array[Array] = []
		for round: int in 2:
			seen.append(_snapshot(view, [["blue_fan", "BlueFan"], ["refuge", "RefugePool"]]))
			for i: int in 100:
				view._process(0.1)
		var moving: Variant = view._shine_mat.get_shader_parameter("moving")
		# The Drip stands in no other stage's view, so it is looked at on its own.
		view.set_stage(5, false, ["refuge_drip"])
		var drip: Array[Array] = []
		for round: int in 2:
			drip.append(_snapshot(view, [["refuge_drip", "RefugePool"]]))
			for i: int in 100:
				view._process(0.1)
		GameSettings.set_reduced_effects(false)
		if seen[0] != seen[1]:
			return "the water moved with reduced effects on."
		if drip[0] != drip[1]:
			return "the Drip moved with reduced effects on."
		return "" if moving == 0.0 else "the shine still moves with reduced effects.")


func _fan_node(view: PuckerLook.View) -> MeshInstance3D:
	return _mesh_of(view, "blue_fan", "BlueFan")


func test_the_water_stays_within_the_budget() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		view.set_stage(7, false)
		var fan: MeshInstance3D = _fan_node(view)
		var fan_mesh := fan.mesh as ArrayMesh
		if fan_mesh.get_surface_count() != 1:
			return "the blue has %d surfaces: one draw." % fan_mesh.get_surface_count()
		var spots: PackedVector3Array = fan_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if spots.size() / 3 > FAN_TRIANGLES_MOST:
			return "the blue has %d triangles, over %d." % [spots.size() / 3, FAN_TRIANGLES_MOST]
		var pieces: Array[Dictionary] = [_cove(view), _drip(view)]
		pieces.append({"spots": spots, "surfaces": 1})
		for piece: Dictionary in pieces:
			if piece["surfaces"] != 1:
				return "a piece of water has %d surfaces: one draw each." % piece["surfaces"]
			var points: PackedVector3Array = piece["spots"]
			for spot: Vector3 in points:
				if is_nan(spot.x) or is_nan(spot.y) or is_nan(spot.z):
					return "a piece of water has a point that is not a number."
		for pool: Dictionary in pieces.slice(0, 2):
			if (pool["spots"] as PackedVector3Array).size() / 3 > POOL_TRIANGLES_MOST:
				return "a pool has %d triangles, over %d." % [(pool["spots"] as PackedVector3Array).size() / 3, POOL_TRIANGLES_MOST]
		return "")


func test_the_blue_lies_under_the_shine_by_height_and_over_it_by_priority_and_the_pools_over_both() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		view.set_stage(7, false)
		# The water level is 1.0 m and the shine sheet lies 0.022 m above it (a trickle's edge dips to 1.02).
		var shine := root.get_node("PuckerShine") as MeshInstance3D
		var shine_low: float = shine.position.y + shine.mesh.get_aabb().position.y
		var shine_priority: int = (shine.material_override as Material).render_priority
		if shine_low < 1.019 or shine_low > 1.023:
			return "the shine's lowest point is %.3f m, not about 1.02." % shine_low
		if shine_priority != 0:
			return "the shine's render priority is %d, not 0." % shine_priority
		var fan: MeshInstance3D = _fan_node(view)
		var fan_material := fan.material_override as BaseMaterial3D
		if fan_material == null:
			fan_material = fan.mesh.surface_get_material(0) as BaseMaterial3D
		var fan_top: float = fan.position.y + fan.mesh.get_aabb().end.y
		if fan.position.y > 1.022 - 0.005:
			return "the blue is %.3f m, too near the shine." % fan.position.y
		if fan_top > shine_low - 0.005:
			return "the blue's top, %.3f m, is not under the shine, %.3f m." % [fan_top, shine_low]
		if fan_material.render_priority <= shine_priority or fan_material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
			return "the blue is not drawn after the shine in a fixed order."
		var cove: Dictionary = _cove(view)
		var drip: Dictionary = _drip(view)
		for pool: Dictionary in [cove, drip]:
			if pool["bottom"] < shine_low + 0.01:
				return "the red water's lowest point, %.3f m, lies too low." % pool["bottom"]
			if pool["priority"] <= shine_priority or pool["priority"] < 1:
				return "the red water is not drawn after the shine in a fixed order."
			if (pool["material"] as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
				return "the red water is not see-through in a fixed order."
		return "")
