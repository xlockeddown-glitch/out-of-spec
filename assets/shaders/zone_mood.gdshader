shader_type spatial;
// One mood laid over the whole picture (scripts/world/zone_mood.gd). It only blends over what is
// drawn, so it works with and without the cute look, and labels and prompts are drawn on top of it.
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
// ZoneMood.KINDS: 1 lights out, 2 smoky, 3 dusty, 4 glitter, 5 damp, 6 old film, 7 flickering lamps.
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
	}
	// Beyond the rock there is nothing to light, so the dark there stays dark.
	cover *= deep > 0.0 && place.y > -1.0 ? 1.0 : 0.12;
	ALBEDO = tint;
	ALPHA = clamp(cover * strength, 0.0, 0.9);
}
