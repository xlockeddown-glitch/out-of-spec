shader_type spatial;
// One mood laid over the whole picture (scripts/world/zone_mood.gd). It only blends over what is
// drawn, so it works with and without the cute look, and labels and prompts are drawn on top of it.
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
// ZoneMood.KINDS: 1 lights out, 2 smoky, 3 dusty, 4 glitter, 5 damp, 6 old film, 7 flickering lamps,
// 8 frost, 9 blue dusk, 10 breath fog, 11 aurora, 12 steam, 13 drips on a visor, 14 ripples of light,
// 15 dive camera.
uniform int kind = 0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float clock = 0.0;  // seconds; stands still with reduced effects
uniform float grain : hint_range(0.0, 1.0) = 1.0;
uniform float lamp : hint_range(0.0, 1.0) = 1.0;
uniform vec3 rover = vec3(0.0);
uniform vec3 ahead = vec3(0.0, 0.0, -1.0);
// Places the mood keeps clear (xyz) and how wide (w, metres): finds, hazards, the ways up and down.
uniform vec4 spots[24];
uniform int spot_count = 0;
uniform vec4 people[8];  // players on foot: they always stand in the clear
uniform int people_count = 0;
uniform vec4 lamps[4];
uniform int lamp_count = 0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 1.7) * 0.15;
}

float near(vec2 at, vec2 middle, float width) {
	return 1.0 - smoothstep(width * 0.45, width, distance(at, middle));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float deep = textureLod(depth_tex, uv, 0.0).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, deep, 1.0);
	vec3 place = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	vec2 at = place.xz;  // where this pixel is, for the pools of light
	// The same pixel on the floor's level, so a pattern does not streak down the rock faces.
	vec3 look = -INV_VIEW_MATRIX[2].xyz;
	vec2 flat_at = (place - look * (place.y / min(look.y, -0.05))).xz;

	float headlamp = max(near(at, rover.xz, 6.5), near(at, rover.xz + ahead.xz * 5.0, 7.5));
	float marked = 0.0;
	for (int i = 0; i < spot_count; i++) {
		marked = max(marked, near(at, spots[i].xz, spots[i].w));
	}
	float close_by = near(at, rover.xz, 4.0);
	for (int i = 0; i < people_count; i++) {
		close_by = max(close_by, near(at, people[i].xz, people[i].w));
	}
	headlamp = max(headlamp, close_by);
	marked = max(marked, close_by);
	float hung = 0.0;
	for (int i = 0; i < lamp_count; i++) {
		hung = max(hung, 1.0 - smoothstep(0.0, lamps[i].w, distance(at, lamps[i].xz)));
	}

	// The picture as a pane of glass, 1 high, and how far in from its edges this pixel is.
	vec2 glass = uv * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 side = min(glass, vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0) - glass);
	float rim = side.x * side.y / max(side.x + side.y, 0.0001);

	vec3 tint = vec3(0.0);
	float cover = 0.0;
	if (kind == 1) {
		tint = vec3(0.008, 0.007, 0.012);
		cover = 0.86 * (1.0 - max(headlamp, max(marked * 0.72, hung * 0.6)));
	} else if (kind == 2) {
		// Two sheets of smoke drifting past each other. Grey, never the bad air's yellow-green.
		vec2 drift = vec2(clock * 0.22, clock * 0.09);
		float low = smoothstep(0.25, 0.80, cloud(flat_at * 0.16 + drift));
		float high = smoothstep(0.30, 0.85, cloud(flat_at * 0.30 - drift * 1.6 + 19.0));
		tint = mix(vec3(0.095, 0.092, 0.105), vec3(0.20, 0.195, 0.215), high);
		cover = (0.14 + 0.38 * low + 0.20 * high) * (1.0 - max(0.80 * marked, 0.56 * headlamp));
	} else if (kind == 3) {
		vec2 drift = vec2(clock * 0.12, -clock * 0.05);
		tint = vec3(0.26, 0.17, 0.105);
		cover = (0.14 + 0.26 * cloud(flat_at * 0.22 + drift)) * (1.0 - 0.72 * marked);
		vec2 mote_at = flat_at * 1.5 + drift * 3.0;
		vec2 mote_cell = floor(mote_at);
		float mote = step(0.80, hash(mote_cell + 3.1));
		vec2 mote_mid = 0.3 + 0.4 * vec2(hash(mote_cell + 11.0), hash(mote_cell + 23.0));
		mote *= 1.0 - smoothstep(0.03, 0.09, distance(fract(mote_at), mote_mid));
		tint = mix(tint, vec3(0.80, 0.72, 0.62), mote);
		cover = max(cover, mote * 0.6);
		cover += grain * 0.07 * (hash(floor(FRAGCOORD.xy * 0.5) + floor(clock * 2.5)) - 0.5);
	} else if (kind == 4) {
		tint = vec3(0.05, 0.03, 0.09);
		cover = 0.20 * (1.0 - max(headlamp, marked));
		for (int layer = 0; layer < 2; layer++) {
			vec2 p = flat_at * (layer == 0 ? 1.1 : 2.0) + float(layer) * 37.0;
			vec2 cell = floor(p);
			float lit = step(0.68, hash(cell + 5.0));
			vec2 off = fract(p) - (0.3 + 0.4 * vec2(hash(cell + 13.0), hash(cell + 29.0)));
			// A small four-pointed star.
			float star = max(0.0, 1.0 - 16.0 * length(off)) + max(0.0, 1.0 - 7.0 * (abs(off.x) + abs(off.y)) - 90.0 * abs(off.x * off.y));
			float twinkle = 0.55 + 0.45 * sin(clock * (0.8 + 1.4 * hash(cell + 41.0)) + 6.283 * hash(cell + 53.0));
			float glint = clamp(lit * star * twinkle, 0.0, 1.0);
			tint = mix(tint, mix(vec3(0.95, 0.93, 1.0), vec3(0.86, 0.70, 1.0), hash(cell + 61.0)), glint);
			cover = max(cover, glint * 0.9);
		}
	} else if (kind == 5) {
		float wet = smoothstep(0.42, 0.62, cloud(flat_at * 0.24));
		float sheen = smoothstep(0.55, 0.95, noise(flat_at * 0.55 + clock * 0.05));
		tint = mix(vec3(0.030, 0.038, 0.075), vec3(0.13, 0.15, 0.22), sheen * wet * 0.8);
		cover = (0.10 + 0.28 * wet) * (1.0 - 0.60 * marked);
		// A drop lands in a cell every few seconds and leaves a ring.
		vec2 p = flat_at * 0.42;
		vec2 cell = floor(p);
		float turn = clock * 0.28 + hash(cell + 71.0) * 9.0;
		float life = fract(turn);
		vec2 where = 0.35 + 0.3 * vec2(hash(cell + floor(turn)), hash(cell + floor(turn) + 17.0));
		float ring = 1.0 - smoothstep(0.0, 0.035, abs(distance(fract(p), where) - life * 0.32));
		ring *= step(0.62, hash(cell + floor(turn) * 3.0 + 7.0)) * (1.0 - life) * smoothstep(0.0, 0.08, life);
		tint = mix(tint, vec3(0.62, 0.66, 0.80), ring);
		cover = max(cover, ring * 0.45);
	} else if (kind == 6) {
		vec2 mid = uv - 0.5;
		float edge = smoothstep(0.32, 0.78, length(mid * vec2(1.15, 1.0)));
		float frame = floor(clock * 2.5);
		float speck = hash(floor(FRAGCOORD.xy * 0.5) + frame * 13.0);
		tint = mix(vec3(0.10, 0.088, 0.075), vec3(0.01), edge);
		cover = 0.14 + 0.46 * edge;
		cover += grain * 0.16 * (speck - 0.5);
		// One slow scratch down the film.
		float scratch = 1.0 - smoothstep(0.0, 0.0012, abs(uv.x - fract(0.23 + clock * 0.013) - 0.002 * noise(vec2(uv.y * 9.0, 1.0))));
		tint = mix(tint, vec3(0.70, 0.67, 0.62), scratch * grain);
		cover = max(cover, scratch * grain * 0.35);
		cover *= 1.0 - 0.5 * marked;
	} else if (kind == 7) {
		tint = vec3(0.014, 0.012, 0.016);
		cover = (0.42 + 0.26 * (1.0 - lamp)) * (1.0 - max(headlamp * 0.9, max(marked * 0.75, hung * (0.35 + 0.65 * lamp))));
		// The lamps' own glow, a pale one: amber is a warning colour.
		tint = mix(tint, vec3(0.42, 0.34, 0.28), hung * lamp * 0.8);
		cover = max(cover, hung * lamp * 0.13);
	} else if (kind == 8) {
		// Frost on the window, grown in from the picture's edges.
		float feather = cloud(glass * 6.0);
		// Needles of ice lying two ways, crossing like ferns.
		vec2 lie = vec2(glass.x * 0.8 + glass.y * 0.6, glass.y * 0.8 - glass.x * 0.6);
		float needle = max(1.0 - abs(2.0 * noise(lie * vec2(95.0, 13.0) + feather * 4.0) - 1.0),
				1.0 - abs(2.0 * noise(lie * vec2(11.0, 80.0) - feather * 4.0) - 1.0));
		needle *= needle;
		float reach = 0.03 + 0.17 * feather + 0.004 * sin(clock * 0.2);
		float frost = 1.0 - smoothstep(reach * 0.25, reach, rim);
		tint = mix(vec3(0.40, 0.52, 0.70), vec3(0.86, 0.90, 0.97), needle * needle);
		cover = (0.07 + frost * (0.32 + 0.42 * needle)) * (1.0 - 0.75 * marked);
	} else if (kind == 9) {
		// Dim and blue; the ice itself glows a little where the lamps hang.
		tint = vec3(0.010, 0.014, 0.030);
		cover = 0.70 * (1.0 - max(headlamp * 0.85, max(marked * 0.72, hung * 0.45)));
		float glow = hung * (0.85 + 0.15 * sin(clock * 0.5));
		tint = mix(tint, vec3(0.30, 0.42, 0.62), glow * 0.85);
		cover = max(cover, glow * 0.24);
	} else if (kind == 10) {
		// Lies on the floor, so the walls and pillars stand clear of it.
		vec2 drift = vec2(clock * 0.10, clock * 0.05);
		float low = 1.0 - smoothstep(0.3, 1.8, place.y);
		float puff = smoothstep(0.38, 0.72, cloud(flat_at * 0.17 + drift));
		tint = mix(vec3(0.26, 0.31, 0.39), vec3(0.58, 0.64, 0.73), puff);
		cover = low * (0.10 + 0.52 * puff) * (1.0 - max(0.80 * marked, 0.50 * headlamp));
	} else if (kind == 11) {
		// Slow curtains of light through the roof. The green is a pale one: a real green means "good".
		float along = dot(flat_at, vec2(0.30, -0.95));
		float across = dot(flat_at, vec2(0.95, 0.30));
		float wave = across * 0.085 + 0.9 * noise(vec2(along * 0.10, clock * 0.03)) + clock * 0.012;
		float band = 0.5 + 0.5 * sin(wave * 6.283);
		band *= band * (0.72 + 0.28 * noise(vec2(across * 1.6, along * 0.15 + clock * 0.08)));
		vec3 light = mix(vec3(0.604, 0.787, 0.710), vec3(0.342, 0.214, 0.710), 0.5 + 0.5 * sin(wave * 3.1416 + along * 0.05));
		tint = mix(vec3(0.020, 0.020, 0.050), light, band);
		cover = mix(0.42, 0.36, band) * (1.0 - max(0.75 * marked, 0.45 * headlamp));
	} else if (kind == 12) {
		// Wisps that climb the picture. Warm and white, so neither smoke nor a gas.
		vec2 up = normalize(look.xz + vec2(0.0001, 0.0));
		vec2 p = vec2(dot(flat_at, vec2(-up.y, up.x)), dot(flat_at, up));
		p.x += 1.6 * noise(vec2(p.x * 0.2, p.y * 0.25 - clock * 0.10));
		float wisp = smoothstep(0.47, 0.86, cloud(vec2(p.x * 0.34, p.y * 0.13 - clock * 0.09)));
		tint = mix(vec3(0.30, 0.25, 0.22), vec3(0.710, 0.604, 0.539), wisp);
		cover = (0.08 + 0.38 * wisp) * (1.0 - max(0.88 * marked, 0.50 * headlamp));
	} else if (kind == 13) {
		// The visor's own dark rim, beads that stay and drops that run down.
		float edge = 1.0 - smoothstep(0.0, 0.085, rim);
		tint = vec3(0.020, 0.025, 0.045);
		cover = 0.05 + 0.75 * edge;
		float wet = 0.0;
		float shine = 0.0;
		for (int layer = 0; layer < 2; layer++) {
			float lanes = layer == 0 ? 7.0 : 12.0;
			float lane = floor(glass.x * lanes);
			vec2 id = vec2(lane, float(layer) * 31.0 + 2.0);
			float size = (layer == 0 ? 0.017 : 0.010) * (0.75 + 0.5 * hash(id + 3.0));
			float fall = fract(clock * (0.020 + 0.030 * hash(id + 7.0)) + hash(id + 11.0)) * 1.5 - 0.1;
			float sway = 0.18 * sin(uv.y * 11.0 + 6.283 * hash(id + 17.0));
			vec2 off = vec2((fract(glass.x * lanes) - 0.5 - sway) / lanes, uv.y - fall);
			float lit = step(0.35, hash(id + 23.0));
			float drop = 1.0 - smoothstep(size * 0.8, size, length(off * vec2(1.0, 0.75)));
			float trail = step(off.y, 0.0) * (1.0 - smoothstep(size * 0.25, size * 0.5, abs(off.x))) * clamp(1.0 + off.y * 2.6, 0.0, 1.0);
			wet = max(wet, lit * max(drop, trail * 0.5));
			shine = max(shine, lit * drop * (1.0 - smoothstep(size * 0.15, size * 0.45, length(off + size * vec2(0.3, 0.45)))));
		}
		vec2 bead_at = glass * 15.0;
		vec2 bead_cell = floor(bead_at);
		vec2 bead_off = fract(bead_at) - (0.3 + 0.4 * vec2(hash(bead_cell + 5.0), hash(bead_cell + 19.0)));
		float bead_size = 0.10 + 0.12 * hash(bead_cell + 37.0);
		float bead = step(0.80, hash(bead_cell + 43.0));
		wet = max(wet, bead * 0.8 * (1.0 - smoothstep(bead_size * 0.8, bead_size, length(bead_off))));
		shine = max(shine, bead * (1.0 - smoothstep(0.02, 0.05, length(bead_off + bead_size * 0.35))));
		tint = mix(tint, vec3(0.42, 0.47, 0.56), wet * (1.0 - edge));
		tint = mix(tint, vec3(0.86, 0.90, 0.97), shine);
		cover = max(cover, max(wet * 0.34, shine * 0.75)) * (1.0 - 0.60 * marked);
	} else if (kind == 14) {
		// The net of light that water throws, on the floor and up the walls.
		vec2 p = flat_at * 0.85;
		float t = clock * 0.35;
		p += 0.75 * vec2(sin(p.y * 1.1 + t), cos(p.x * 1.3 - t * 0.8));
		p += 0.45 * vec2(sin(p.y * 1.9 - t * 0.7), cos(p.x * 1.7 + t * 0.9));
		float net = 1.0 - smoothstep(0.0, 0.34, abs(sin(p.x) + cos(p.y)));
		net *= 0.45 + 0.55 * noise(flat_at * 0.22 + t * 0.2);
		tint = mix(vec3(0.020, 0.030, 0.060), vec3(0.55, 0.70, 0.90), net);
		cover = mix(0.24, 0.30, net) * (1.0 - max(0.85 * marked, 0.35 * headlamp));
	} else if (kind == 15) {
		// The mine's old film again, taken for a swim.
		float edge = smoothstep(0.34, 0.66, length((uv - 0.5) * vec2(1.0, 1.05)));
		tint = mix(vec3(0.055, 0.070, 0.105), vec3(0.008, 0.010, 0.016), edge);
		cover = 0.22 + 0.66 * edge;
		cover += grain * 0.12 * (hash(floor(FRAGCOORD.xy * 0.5) + floor(clock * 2.5) * 13.0) - 0.5);
		float bubble = 0.0;
		for (int layer = 0; layer < 2; layer++) {
			vec2 p = glass * (layer == 0 ? 5.0 : 9.0) + float(layer) * 17.0;
			p.y += clock * (layer == 0 ? 0.22 : 0.30);
			p.x += 0.10 * sin(uv.y * 9.0 + clock * 0.5);
			vec2 cell = floor(p);
			float size = 0.09 + 0.13 * hash(cell + 3.0);
			vec2 off = fract(p) - (0.3 + 0.4 * vec2(hash(cell + 13.0), hash(cell + 29.0)));
			float ring = 1.0 - smoothstep(0.012, 0.040, abs(length(off) - size));
			float glint = 1.0 - smoothstep(0.02, 0.05, length(off + size * 0.42));
			bubble = max(bubble, step(0.70, hash(cell + 47.0)) * max(max(ring, glint), 0.18 * step(length(off), size)));
		}
		tint = mix(tint, vec3(0.60, 0.68, 0.80), bubble);
		cover = max(cover, bubble * 0.42);
		cover *= 1.0 - 0.55 * marked;
	}
	// Beyond the rock there is nothing to light, so the dark there stays dark. What is on the glass
	// itself (frost, drips, the dive camera) covers that too.
	bool on_glass = kind == 8 || kind == 13 || kind == 15;
	cover *= on_glass || deep > 0.0 && place.y > -1.0 ? 1.0 : 0.12;
	ALBEDO = tint;
	ALPHA = clamp(cover * strength, 0.0, 0.9);
}
