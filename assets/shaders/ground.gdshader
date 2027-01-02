shader_type spatial;
// The ground: vertex color (the real colour, set per biome in TerrainGround) times the neutral grey base, and on steep faces (dug pit
// sides) strata bands from Ryan's plateau colors so a wall reads as layers.

uniform vec4 base = vec4(0.6, 0.6, 0.6, 1.0);
uniform vec4 band_1 : source_color = vec4(0.659, 0.259, 0.169, 1.0);
uniform vec4 band_2 : source_color = vec4(0.557, 0.208, 0.133, 1.0);
uniform vec4 band_3 : source_color = vec4(0.431, 0.149, 0.09, 1.0);
uniform vec4 band_4 : source_color = vec4(0.761, 0.42, 0.29, 1.0);
// The upward part of a normal where a face starts, and ends, to read as a wall.
// Hills are under 15 degrees (0.966); dug sides are about 27 degrees (0.89) on
// level land. One that faces up a steep hill can be flatter and stay ground.
uniform float wall_from = 0.955;
uniform float wall_to = 0.925;
uniform float band_m = 0.25;
uniform float strata_mix = 0.8;
// The season's tint over level ground: rgb, and alpha for how far the ground leans to it (slice 299).
uniform vec4 season_tint = vec4(1.0, 1.0, 1.0, 0.0);
// F8 biome map (slice 341). Level ground skips the season tint and the surface detail.
uniform bool biome_map = false;

// Blurred Badlands, frost, grass and other weights. Only play sets half_m.
uniform sampler2D detail_map : filter_linear, repeat_disable, hint_default_black;
uniform float half_m = 0.0;
// [PLACEHOLDER] Grid sizes in metres and the pixel range for fading out specks.
uniform float cell_m = 0.15;
uniform float patch_m = 1.7;
uniform vec2 fade_px = vec2(1.4, 2.6);
// [PLACEHOLDER] Brightness by channel, in detail_map order.
uniform vec4 tone = vec4(0.05, 0.035, 0.04, 0.032);
uniform vec4 fleck = vec4(0.07, 0.0, 0.06, 0.048);
uniform vec4 density = vec4(0.09, 0.0, 0.13, 0.065);
uniform vec4 crack = vec4(0.07, 0.08, 0.0, 0.0);
// [PLACEHOLDER] Broken seams follow a narrow contour through the patches.
uniform float seam_width = 0.026;
uniform float seam_break = 0.35;
// 1 is the painted field: the ground and the soil tiles set it. 0 is the vertex color alone,
// for a material nobody set up; the biome map over the ground takes that way too.
uniform float cute_amount = 0.0;
// Stone paving: red 0.5 is a paved edge, one metre across its range; green is 1 at a plaza centre, falling 1 a metre.
uniform sampler2D path_plazas : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D path_field : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D path_cuts : filter_nearest, repeat_disable, hint_default_black;
uniform vec4 cute_sand : source_color;
uniform vec4 cute_rim : source_color;
uniform vec4 cute_clay : source_color = vec4(0.850980, 0.560784, 0.384314, 1.0); // #D98F62
// Farm plot only. source_color so the hex stays the sRGB swatch, not a lighter linear guess.
uniform float farm_shade = 1.0;
uniform vec4 soil_brown : source_color = vec4(0.674510, 0.380392, 0.227451, 1.0); // #AC613A
uniform vec4 soil_rust : source_color = vec4(0.725490, 0.317647, 0.207843, 1.0); // #B95135
uniform vec4 soil_rose : source_color = vec4(0.792157, 0.505882, 0.419608, 1.0); // #CA816B
uniform vec4 soil_tilled : source_color = vec4(0.474510, 0.243137, 0.172549, 1.0); // #793E2C

uniform bool farm_tile = false;
// The field's soil (FieldSoil, slice 631). Red is 1 where a cell of the plot is tilled.
uniform sampler2D tilled_cells : filter_nearest, repeat_disable, hint_default_black;
// The top of the tile's mesh, how deep a furrow is under it and how far the worn edge of packed soil lies under it, m.
uniform float soil_top = 0.1;
uniform float furrow_m = 0.075;
uniform float packed_m = 0.034;
// How far the mesh of packed soil swells up inside its border. It is worn down from there, unevenly, m.
uniform float packed_swell_m = 0.022;
// [PLACEHOLDER] How much darker the border between two cells is at most.
uniform float border_hint = 0.24;
// How far the drawn land is let down where the field covers it, so it doesn't show in the furrows. Only play sets it.
uniform float under_field_m = 0.0;

// The ground's form in the cute look (slice 467). The light is bent; no point of the land is moved.
// Red and green are slopes, blue is height (GroundRelief.picture). It tiles, and its mipmaps calm it far away.
uniform sampler2D relief : filter_linear_mipmap, repeat_enable, hint_normal;
// Basalt, landing and lab weights, beside detail_map's Badlands, frost and farm, and the six colours in that order.
uniform sampler2D kind_map : filter_linear, repeat_disable, hint_default_black;
uniform vec3 biome_colours[6];
// [PLACEHOLDER] Metres one turn of the swells and of the lumps covers.
uniform float swell_m = 41.0;
uniform float lump_m = 8.7;
// [PLACEHOLDER] How steep the light sees swells, lumps and wind ripples: Badlands, frost, farm, basalt, landing, lab.
const float SWELL_BY[6] = { 0.55, 0.60, 0.50, 0.45, 0.46, 0.56 };
const float LUMP_BY[6] = { 0.20, 0.12, 0.30, 0.42, 0.18, 0.22 };
const float RIPPLE_BY[6] = { 0.20, 0.09, 0.0, 0.0, 0.14, 0.12 };
uniform float ripple_m = 1.3;

// 1 under a high sun, less as it sinks (TerrainGround): low light would turn every swell into a black hole.
uniform float sun_height = 1.0;

// The land near its edge at night (slice 504): 0 by day, 1 at night, the sky's colour then, and how much of it
// comes back from the ground. No lamp reaches there, so red ground was black.
uniform float night = 0.0;
uniform vec3 night_sky = vec3(0.26, 0.34, 0.74);
uniform float night_lift = 0.115;
// [PLACEHOLDER] How far one biome's ground stands over the next: Badlands, frost, farm, basalt, landing, lab.
const float STEP_BY[6] = { 0.0, 0.22, 0.0, 0.10, 0.18, 0.14 };

// Where two areas meet (slice 1253, data/ground_fade.json). The new ground comes in patches about arrive_m apart before
// it covers everything; patch_push is how far ahead of the border they lie, and crisp how clear their own edge is.
uniform float arrive_m = 14.3;
uniform float patch_push = 0.42;
uniform float crisp = 0.72;
// How much of the ground beside it a dirt road takes on, in its middle and at its edge, and how much blows over it.
uniform vec2 road_take = vec2(0.16, 0.42);
uniform float road_dust = 0.75;

// Half of the farm plot (BiomeData.PLOT_HALF_M).
const float PLOT_M = 12.0;
const float FIELD_M = 8.0;
uniform vec4 gate_strips[5];

varying float bank;
// On the rise past the land's edge: 1 at its foot, 2 at its top. 0 everywhere else.
varying float climb;
varying vec3 world_at;
// Field soil only: 0 in a furrow and 1 on a ridge.
varying float ridge;
varying flat vec2 field_cell;

// [PLACEHOLDER] About how far one tussock of the lawn is from the next, m.
const float TUFT_M = 0.62;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float cell_hash(vec2 cell) {
	uvec2 p = uvec2(ivec2(cell));
	uint h = (p.x * 0x8da6b343u) + (p.y * 0xd8163841u);
	h = (h ^ (h >> 16u)) * 0x7feb352du;
	h = (h ^ (h >> 15u)) * 0x846ca68bu;
	return float(h ^ (h >> 16u)) / 4294967296.0;
}

// The tussocks of the lawn round `at`: how far inside the nearest one this is (m, below 0 outside), and its own tone.
// `grow` is how well grass does here: below 0 only a tussock here and there, from about 1 they close up.
vec3 grass_tufts(vec2 at, float grow) {
	vec2 p = vec2(0.86 * at.x + 0.51 * at.y, 0.86 * at.y - 0.51 * at.x) / TUFT_M;
	vec2 home = floor(p);
	vec3 best = vec3(-1.0, 0.5, 0.0);
	for (int i = 0; i < 9; i++) {
		vec2 cell = home + vec2(float(i % 3), float(i / 3)) - 1.0;
		float seed = cell_hash(cell);
		vec2 off = p - cell - vec2(fract(seed * 57.0), fract(seed * 191.0));
		// Not round: a few soft lobes, turned its own way.
		float angle = atan(off.y, off.x);
		float far = length(off);
		float lobes = 1.0 + smoothstep(0.1, 0.7, far) * (0.07 * sin(4.0 * angle + seed * 40.0) + 0.055 * sin(11.0 * angle + seed * 90.0));
		float reach = clamp(0.55 + 0.75 * grow + 0.9 * (fract(seed * 7.0) - 0.5), 0.0, 1.0) * lobes;
		float inside = reach - far;
		best = inside > best.x ? vec3(inside, fract(seed * 23.0), 0.0) : best;
	}
	return vec3(best.x * TUFT_M, best.yz);
}

// Smooth value noise on the integer lattice.
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float a = mix(cell_hash(i), cell_hash(i + vec2(1.0, 0.0)), f.x);
	float b = mix(cell_hash(i + vec2(0.0, 1.0)), cell_hash(i + vec2(1.0)), f.x);
	return mix(a, b, f.y);
}

// Farm cells are 2 m. Patches are domain-warped noise (two octaves, fixed seed
// offset), so they wander across the plot instead of meeting in a cross at the
// origin, and their edges blend over a few metres. Clay mottling (blotches and a
// fine grain, in world space) runs straight across tile edges.
vec3 farm_mottle(vec2 at, vec3 soil) {
	float blot = value_noise(at * 1.3 + vec2(13.1, 5.7)) * 0.6 + value_noise(at * 3.1 + vec2(2.3, 17.9)) * 0.4;
	float grain = value_noise(at * 9.0 + vec2(7.7, 3.3));
	soil *= mix(0.84, 1.1, blot) * mix(0.95, 1.03, grain);
	soil = mix(soil, soil_rose.rgb, 0.2 * smoothstep(0.62, 0.85, blot));
	// Skew the clay patches across several cells, with ragged edges from the blotches.
	float clay = value_noise(vec2(at.x + 0.35 * at.y, at.y - 0.35 * at.x) / 5.5 + vec2(6.4, 2.7));
	float ochre = smoothstep(0.34, 0.68, clay + 0.18 * (blot - 0.5));
	return soil * mix(vec3(0.91, 0.87, 0.90), vec3(1.06, 1.12, 1.04), ochre);
}

// How far `at` is from the nearest edge between two plates of cracked soil, m.
float dry_crack(vec2 at) {
	const float PLATE_M = 0.78;
	vec2 p = at / PLATE_M;
	vec2 home = floor(p);
	vec2 best = vec2(8.0);
	for (int i = 0; i < 9; i++) {
		vec2 cell = home + vec2(float(i % 3), float(i / 3)) - 1.0;
		float seed = cell_hash(cell + 17.0);
		float far = length(cell + 0.15 + 0.7 * vec2(fract(seed * 57.0), fract(seed * 191.0)) - p);
		best = far < best.x ? vec2(far, best.x) : vec2(best.x, min(best.y, far));
	}
	return 0.5 * PLATE_M * (best.y - best.x);
}

// Soil nobody has worked yet: dry and packed.
vec3 packed_soil(vec2 at, float pixel) {
	vec2 q = at / 15.0 + vec2(37.4, 91.7);
	vec2 warp = vec2(value_noise(q * 0.8 + vec2(3.1, 7.7)), value_noise(q * 0.8 + vec2(11.3, 2.9)));
	q += (warp - 0.5) * 1.8;
	float n = value_noise(q) * 0.68 + value_noise(q * 2.07 + vec2(5.2, 1.3)) * 0.32;
	float light = value_noise(q * 0.6 + vec2(21.0, 4.0));
	// Brown to rust, with only a breath of the rose: soil, not tiles of colour.
	vec3 patch = mix(soil_brown.rgb, soil_rust.rgb, smoothstep(0.32, 0.72, n));
	patch = mix(patch, soil_rose.rgb, 0.3 * smoothstep(0.55, 0.9, light));
	vec3 soil = farm_mottle(at, patch);

	// Two winding passes, each with a soft pair of tyre marks.
	float pass_a = at.y + 4.3 - 0.23 * at.x - 0.85 * sin(at.x * 0.39);
	float pass_b = at.x - 4.8 + 0.34 * at.y + 1.1 * sin(at.y * 0.31);
	float rut = min(abs(abs(pass_a) - 0.65), abs(abs(pass_b) - 0.65));
	soil *= 1.0 - 0.09 * (1.0 - smoothstep(0.035, 0.21, rut));

	// Bleached where it dried out most, and there it has cracked into plates.
	float dry = smoothstep(0.50, 0.74, 0.7 * value_noise(at * 0.38 + 71.0) + 0.3 * value_noise(at * 1.6 + 23.0));
	soil = mix(soil, soil_rose.rgb * vec3(1.10, 1.02, 0.86), 0.30 * dry);
	float thin = dry_crack(at + 0.16 * (vec2(value_noise(at * 2.3), value_noise(at * 2.3 + 9.0)) - 0.5));
	float line = 1.0 - smoothstep(0.012, 0.045 + 0.6 * pixel, thin);
	return soil * (1.0 - 0.34 * dry * line * (1.0 - smoothstep(0.05, 0.12, pixel)));
}

// The soft, broken trace of the border between two cells, 0 to 1. [PLACEHOLDER] widths.
float worn_border(vec2 at) {
	vec2 off = 1.0 - 2.0 * abs(fract(at / 2.0) - 0.5);
	off += 0.05 * (value_noise(at * 2.1 + 40.0) - 0.5);
	float near = 1.0 - smoothstep(0.01, 0.13, min(off.x, off.y));
	return near * mix(0.40, 1.0, smoothstep(0.35, 0.62, value_noise(at * 1.15 + 55.0)));
}

// Turned soil: moist and dark down in the furrow, drier and crumbly on the ridge. [PLACEHOLDER] shades.
vec3 turned_soil(vec2 at, float high, float pixel) {
	vec3 soil = farm_mottle(at, mix(soil_tilled.rgb, soil_brown.rgb, 0.2));
	float crumbs = (value_noise(at * 13.0) - 0.5) * (1.0 - smoothstep(0.03, 0.09, pixel));
	float dry = smoothstep(0.15, 0.95, high + 0.45 * crumbs);
	return soil * mix(vec3(0.62, 0.60, 0.64), vec3(1.36, 1.27, 1.14), dry) * (1.0 + 0.30 * crumbs);
}

// How far `at` lies inside the tilled cells (m, up to 1), or below 0 how far outside them. `cell` is the cell it is in.
// The plot is 8 cells each way, 4 of them on either side of the middle; off it nothing is tilled.
float tilled_margin(vec2 at, vec2 cell) {
	ivec2 here = ivec2(cell + 0.5 * FIELD_M);
	bool worked = texelFetch(tilled_cells, clamp(here, ivec2(0), ivec2(int(FIELD_M) - 1)), 0).r > 0.5;
	float near = 1.0;
	for (int i = 0; i < 9; i++) {
		ivec2 step_to = ivec2(i % 3, i / 3) - 1;
		ivec2 next = here + step_to;
		bool on_plot = all(greaterThanEqual(next, ivec2(0))) && all(lessThan(next, ivec2(int(FIELD_M))));
		bool other = on_plot && texelFetch(tilled_cells, next, 0).r > 0.5;
		if (other != worked) {
			vec2 off = abs(at - 2.0 * (cell + vec2(step_to)) - 1.0) - 1.0;
			near = min(near, length(max(off, vec2(0.0))));
		}
	}
	return worked ? near : -near;
}

// Broad, continuous patches span several two-metre farm cells.
vec3 clay_color(vec2 at) {
	vec2 p = at / 7.0;
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float a = mix(cell_hash(i), cell_hash(i + vec2(1, 0)), f.x);
	float b = mix(cell_hash(i + vec2(0, 1)), cell_hash(i + vec2(1)), f.x);
	float t = mix(a, b, f.y);
	vec3 tint = mix(vec3(0.79, 0.81, 0.75), vec3(1.08, 0.94, 0.87), smoothstep(0.1, 0.55, t));
	return cute_clay.rgb * mix(tint, vec3(1.12, 1.08, 1.26), smoothstep(0.55, 0.95, t));
}

// Distances in metres, sampled in world space with the same footprint as the soil.
// `high` is how far the stones, joints and drifted dirt stand over the bed (slice 551).
vec3 paving(vec2 at, float inset, vec2 plaza, float pixel, float sunward, out float high) {
	high = 0.0;
	float fine = 1.0 - smoothstep(0.024, 0.065, pixel);
	float broad = value_noise(at * 0.53) - 0.5;
	float grain = (value_noise(at * 12.0) - 0.5) * fine;
	vec3 sand = cute_sand.rgb * (1.0 + 0.17 * broad + 0.12 * grain);
	vec2 grid = at * 1.65;
	vec2 cell = floor(grid);
	float seed = cell_hash(cell);
	vec2 offset = vec2(cell_hash(cell + 31.0), cell_hash(cell - 57.0));
	vec2 d = fract(grid) - 0.22 - offset * 0.56;
	float radius = mix(0.07, 0.18, fract(seed * 43.0));
	float pebble = 1.0 - smoothstep(radius * 0.65, radius + 0.035, length(d * vec2(1.0, 1.45)));
	// Bleached path sand, on purpose paler than the solid cream of the pads and props.
	vec3 pale_stone = mix(cute_sand.rgb, vec3(1.0), 0.43);
	vec3 stone = mix(cute_clay.rgb, pale_stone, smoothstep(0.77, 0.94, seed));
	sand = mix(sand, stone, 0.72 * pebble * step(0.68, seed) * fine);
	// Sparse, soft patches of compacted sand survive the fine-detail fade.
	float patch_level = value_noise(at * 0.63 + 39.0) - 0.5;
	sand *= 1.0 + 0.14 * sign(patch_level) * smoothstep(0.23, 0.43, abs(patch_level));
	float edge = plaza.x - 0.5;
	float laid = smoothstep(0.0, 0.06, edge);
	// The kerb stands up from the sand, so there is shade at its foot.
	if (plaza.x > 0.02) {
		sand *= 1.0 - 0.34 * smoothstep(-0.26, -0.02, edge) * smoothstep(0.1, 0.4, inset + 0.3);
	}
	if (laid > 0.0) {
		vec2 tile = at * vec2(0.88, 1.24) + 0.08 * vec2(broad, patch_level);
		tile.x += 0.5 * mod(floor(tile.y), 2.0);
		vec2 corner = abs(fract(tile) - 0.5) - 0.34;
		float joint = smoothstep(0.09, 0.17, length(max(corner, vec2(0.0))));
		vec3 block = mix(cute_clay.rgb, pale_stone, 0.56 + 0.32 * cell_hash(floor(tile)));
		// Joints are cracks with worn edges, and no two stones lie quite alike.
		vec2 rim_m = (0.5 - abs(fract(tile) - 0.5)) / vec2(0.88, 1.24);
		float crack_m = min(rim_m.x, rim_m.y) - 0.05 * joint;
		float seen = 1.0 - smoothstep(0.03, 0.08, pixel);
		float worn_edge = smoothstep(0.012, 0.085, crack_m);
		vec2 lean = vec2(cell_hash(floor(tile) + 71.0), cell_hash(floor(tile) - 29.0)) - 0.5;
		float stone_high = 0.05 * worn_edge + 0.035 * dot(lean, fract(tile) - 0.5) * worn_edge;
		block *= mix(0.90, 1.08, cell_hash(floor(tile) + 113.0));
		vec3 stonework = mix(mix(block, cute_rim.rgb * 0.62, 0.75 * seen), block, smoothstep(0.0, 0.05, crack_m));
		stonework = mix(stonework, cute_clay.rgb, 0.40 * joint);
		// Inset pale stone diamond on a clay centre stone. Plaza centres are integral.
		vec2 local = abs(fract(at + 0.5) - 0.5);
		vec3 inlay = mix(mix(pale_stone, vec3(1.0), 0.36), cute_clay.rgb, smoothstep(0.30, 0.40, local.x + local.y));
		stonework = mix(stonework, inlay, smoothstep(0.50, 0.58, plaza.y));
		// A pale kerb all round, with a clay joint inside it, so the paving ends on purpose.
		float course = fract((at.x + at.y) * 0.9);
		vec3 kerb = mix(pale_stone, cute_clay.rgb, 0.30 * (1.0 - smoothstep(0.02, 0.06, min(course, 1.0 - course))));
		stonework = mix(stonework, mix(cute_clay.rgb, kerb, 1.0 - smoothstep(0.28, 0.34, edge)), 1.0 - smoothstep(0.34, 0.40, edge));
		stone_high = mix(0.075, stone_high, smoothstep(0.31, 0.37, edge)) - 0.03 * (1.0 - smoothstep(0.0, 0.035, abs(edge - 0.34)));
		stone_high *= smoothstep(0.0, 0.09, edge);
		// Dirt drifts over the rim here and there, and lies thin in low places.
		float blown = value_noise(at * 0.55 + 61.0) * 0.72 + value_noise(at * 2.3 + 15.0) * 0.28;
		float drift = min((blown - 0.5) * 4.0, 0.62) + 0.10 - 1.1 * edge - 0.45 * smoothstep(0.30, 0.50, edge);
		float heaped = smoothstep(0.0, 0.05, drift);
		stonework *= 1.0 - 0.22 * smoothstep(-0.05, 0.0, drift);
		vec3 dirt = mix(cute_sand.rgb, cute_rim.rgb, 0.45) * (0.94 + 0.2 * grain) * mix(1.0, 0.86, smoothstep(0.12, 0.0, drift));
		stonework = mix(stonework, dirt, heaped);
		sand = mix(sand, stonework, mix(0.90, 1.0, heaped) * laid);
		high = laid * mix(stone_high, 0.075 + 0.35 * max(drift, 0.0), smoothstep(-0.01, 0.09, drift));
	}
	// The bank is cut into the soil, so the soil shows in it: in its own shade on the sun's side, lit across the way.
	float lit = smoothstep(-0.5, 0.7, sunward);
	vec3 cut = mix(cute_rim.rgb * 0.62, mix(cute_rim.rgb, cute_sand.rgb, 0.55) * 1.08, lit);
	vec3 foot = mix(sand, cute_rim.rgb, 0.35) * mix(0.72, 1.02, lit);
	return mix(mix(cut, foot, smoothstep(0.08, 0.24, inset)), sand, smoothstep(0.20, 0.55, inset));
}

float surface_detail(vec2 at) {
	vec2 footprint = fwidth(at);
	float pixels = cell_m / max(max(footprint.x, footprint.y), 0.00001);
	float near_view = smoothstep(fade_px.x, fade_px.y, pixels);
	vec2 size = vec2(textureSize(detail_map, 0));
	vec2 grid = (at + half_m) * (size - 1.0) / (2.0 * max(half_m, 1.0));
	vec4 weights = texture(detail_map, (grid + 0.5) / size) * step(1.0, half_m);

	vec2 cell = floor(at / cell_m);
	// Keep the broad tones at distance, dropping the small steps with the specks.
	vec2 pos = mix(at, (cell + 0.5) * cell_m, near_view) / patch_m;
	vec2 tile = floor(pos);
	vec2 f = fract(pos);
	float a = mix(cell_hash(tile), cell_hash(tile + vec2(1, 0)), f.x);
	float b = mix(cell_hash(tile + vec2(0, 1)), cell_hash(tile + vec2(1)), f.x);
	float level = mix(a, b, f.y) * 2.0 - 1.0;
	float pick = cell_hash(cell + vec2(391, 107));
	vec4 specks = step(vec4(abs(pick * 2.0 - 1.0)), density) * sign(pick - 0.5);
	float line = (1.0 - step(seam_width, abs(level))) * step(seam_break, pick);
	vec4 marks = mix(fleck * specks, -crack, line * step(vec4(0.001), crack));
	return dot(weights, tone * level + near_view * marks);
}

void vertex() {
	ridge = 0.0;
	field_cell = vec2(0.0);
	if (farm_tile) {
		// The mesh stops 6 mm short of its cell's edge: drawn out to the edge, the soil is one piece.
		vec2 middle = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
		field_cell = floor(middle / 2.0);
		VERTEX.xz *= 1.0 / 0.994;
		vec2 at = middle + VERTEX.xz;
		float low = soil_top - VERTEX.y;
		if (low < 0.12) {
			float sunk = 0.010 * value_noise(at * 0.9);
			if (farm_shade < 0.99) {
				// Rows run out over half a meter before soil that isn't tilled, not all at the same place.
				float margin = tilled_margin(at, field_cell) - 0.16 * value_noise(at * 1.7 + 4.0);
				float worked = smoothstep(0.0, 0.42, margin);
				ridge = worked * clamp(1.0 - low / furrow_m, 0.0, 1.0);
				low = mix(packed_m, low, worked) + 0.008 * ridge * value_noise(vec2(at.x * 1.1, floor(at.y * 1.5 + 0.5) * 7.3));
				NORMAL = normalize(vec3(NORMAL.x * worked, NORMAL.y, NORMAL.z * worked));
				// No row is quite straight.
				VERTEX.z += 0.11 * (value_noise(vec2(at.x * 0.55, at.y * 0.2) + 19.0) - 0.5) * worked;
			} else {
				// Low swells, and a worn border that comes and goes, so that no two cells are alike.
				vec2 off = 1.0 - abs(at - middle);
				float inner = smoothstep(0.0, 0.5, min(off.x, off.y));
				float swell = value_noise(at * 0.8 + 63.0);
				vec2 rise = vec2(value_noise((at + vec2(0.2, 0.0)) * 0.8 + 63.0), value_noise((at + vec2(0.0, 0.2)) * 0.8 + 63.0)) - swell;
				low += inner * (packed_swell_m - 0.020 * swell);
				float trace = 0.5 * smoothstep(0.35, 0.62, value_noise(at * 1.15 + 55.0));
				NORMAL = normalize(vec3(NORMAL.xz * trace - 0.45 * rise, NORMAL.y).xzy);
			}
			VERTEX.y = soil_top - low - sunk;
		}
	} else if (under_field_m > 0.0) {
		vec2 inside = FIELD_M - abs((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz);
		VERTEX.y -= under_field_m * clamp(min(inside.x, inside.y), 0.0, 1.0);
	}
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bank = UV2.x;
	climb = UV2.y;
}

// The slope of a height worked out for this pixel, from its neighbours on the screen.
vec2 slope_of(float high, vec2 at) {
	vec2 a = dFdx(at);
	vec2 b = dFdy(at);
	float turn = a.x * b.y - a.y * b.x;
	vec2 rise = vec2(dFdx(high), dFdy(high));
	vec2 slope = vec2(b.y * rise.x - a.y * rise.y, a.x * rise.y - b.x * rise.x) / (abs(turn) < 1e-9 ? 1e9 : turn);
	// Ground seen edge-on has no slope worth the name.
	return slope / max(1.0, length(slope) / 0.7);
}

vec3 leaned(vec3 up, vec2 slope) {
	return normalize(up - vec3(slope.x, 0.0, slope.y) * up.y);
}

// Layers of rock that melt into each other, for banks and pit walls.
// The cute look does without band_3, the darkest: band_1 counts twice.
vec3 layer_colour(float id) {
	float pick = hash(id) * 4.0;
	return pick < 1.0 ? band_1.rgb : pick < 2.0 ? band_2.rgb : pick < 3.0 ? band_1.rgb : band_4.rgb;
}

void fragment() {
	if (cute_amount > 0.0 && farm_tile) {
		vec2 at = world_at.xz;
		float pixel = length(fwidth(at));
		vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		// Tilled soil ends in crumbs, some of them thrown on the packed soil beside it.
		float margin = tilled_margin(at, field_cell);
		float crumbled = margin + 0.34 * (value_noise(at * 2.9) - 0.5) + 0.26 * (value_noise(at * 8.0 + 5.0) - 0.5);
		float turned = smoothstep(-0.05, 0.06 + pixel, crumbled);
		ALBEDO = mix(packed_soil(at, pixel), turned_soil(at, mix(0.55, ridge, smoothstep(0.0, 0.4, margin)), pixel), turned);
		ALBEDO *= 1.0 - border_hint * worn_border(at);
		vec2 lumps = vec2(value_noise(at * 1.9), value_noise(at * 1.9 + 31.7)) - 0.5;
		vec2 crumbs = (vec2(value_noise(at * 7.0), value_noise(at * 7.0 + 31.7)) - 0.5) * (1.0 - smoothstep(0.04, 0.12, pixel));
		NORMAL = normalize((VIEW_MATRIX * vec4(leaned(up, 0.10 * lumps + 0.30 * turned * crumbs), 0.0)).xyz);
	} else if (cute_amount > 0.0 && !biome_map) {
		vec2 at = world_at.xz;
		float pixel = length(fwidth(at));
		vec3 swell = texture(relief, at / swell_m).rgb - 0.5;
		vec3 lump = texture(relief, vec2(0.8 * at.x + 0.6 * at.y, 0.8 * at.y - 0.6 * at.x) / lump_m).rgb - 0.5;
		// The lumps' picture lies turned, so their slope is turned back.
		vec2 lumps = 2.0 * vec2(0.8 * lump.x - 0.6 * lump.y, 0.8 * lump.y + 0.6 * lump.x);

		// A third size between the two, for the patches in which one ground gives way to the next. It is turned the other way.
		vec3 island = texture(relief, vec2(0.6 * at.x - 0.8 * at.y, 0.6 * at.y + 0.8 * at.x) / arrive_m + 0.37).rgb - 0.5;

		// How much of each biome is here. Where two meet, the swells push the border into tongues.
		vec2 size = vec2(textureSize(detail_map, 0));
		vec2 spot = ((clamp(at, vec2(-half_m), vec2(half_m)) + half_m) * (size - 1.0) / (2.0 * max(half_m, 1.0)) + 0.5) / size;
		vec4 near = texture(detail_map, spot);
		vec3 far = texture(kind_map, spot).rgb;
		vec3 ground = COLOR.rgb;
		float turf = 0.0;
		float green = near.b;
		vec3 beside = ground;
		// The ground next to a lawn, for the soil under it: a lawn has its own way to end.
		vec3 wild = biome_colours[0] * 0.80;
		float mixed = 1.0 - max(max(near.r, max(near.g, near.b)), max(far.r, max(far.g, far.b)));
		if (mixed > 0.004 && half_m > 0.0) {
			vec3 soft = biome_colours[0] * near.r + biome_colours[1] * near.g + biome_colours[2] * near.b
					+ biome_colours[3] * far.r + biome_colours[4] * far.g + biome_colours[5] * far.b;
			float push = min(1.0, mixed * 4.0);
			float one = push * (0.70 * swell.b + patch_push * island.b + 0.34 * lump.b);
			float two = push * (0.50 * swell.r + 0.6 * patch_push * island.r - 0.34 * lump.b);
			// The lawn has its own way to end, so the soil under it is that of the ground next to it.
			// A ground that has no share here gets none, or snow would lie in the middle of the badlands.
			near.rgb = max(near.rgb + vec3(one, -one, two) * min(near.rgb * 7.0, 1.0), 0.0);
			far = max(far + vec3(-0.8 * one - two, 0.5 * two - 0.8 * one, -0.5 * (one + two)) * min(far * 7.0, 1.0), 0.0);
			near.rgb *= near.rgb;
			near.rgb *= near.rgb;
			far *= far;
			far *= far;
			vec3 others = biome_colours[0] * near.r + biome_colours[1] * near.g + biome_colours[3] * far.r + biome_colours[4] * far.g + biome_colours[5] * far.b;
			wild = mix(wild, others / max(near.r + near.g + far.r + far.g + far.b, 1e-9), smoothstep(0.02, 0.2, 1.0 - green));
			float whole = 1.0 / max(near.r + near.g + near.b + far.r + far.g + far.b, 1e-9);
			near *= whole;
			far *= whole;
			vec3 clear = biome_colours[0] * near.r + biome_colours[1] * near.g + biome_colours[2] * near.b
					+ biome_colours[3] * far.r + biome_colours[4] * far.g + biome_colours[5] * far.b;
			// The vertex colour also carries the height's tint, so its brightness is kept.
			const vec3 SEEN = vec3(0.3, 0.6, 0.1);
			clear *= dot(ground, SEEN) / max(dot(soft, SEEN), 0.01);
			ground = mix(ground, clear, crisp * smoothstep(0.004, 0.03, mixed));
		}
		vec2 uv = 0.5 + at / (2.0 * max(half_m, 1.0));
		float inset = half_m > 0.0 ? texture(path_field, uv).r * 2.0 - 1.0 : -1.0;
		// Worn earth from the roads and board to the gates, outside the path map.
		float yard = max(abs(at.x), abs(at.y));
		float worn_way = 0.0;
		if (yard > FIELD_M && yard < PLOT_M + 1.5 && gate_strips[0].x != 0.0) {
			for (int i = 0; i < 5; i++) {
				vec2 off = at - gate_strips[i].xy;
				vec2 run = gate_strips[i].zw - gate_strips[i].xy;
				float gap = length(off - run * clamp(dot(off, run) / dot(run, run), 0.0, 1.0));
				float width = i == 4 ? 0.65 : 1.15;
				worn_way = max(worn_way, 1.0 - smoothstep(width - 0.52, width + 0.3, gap + 0.35 * lump.b));
			}
		}
		// The lawn (slice 551) grows in clumps on bare soil: thin where people walk and drive, and at its border it
		// stops in tufts and crumbs. How thick it stands is a height too, so the light shows it.
		float grown = 0.0;
		if (green > 0.01) {
			float broad = 0.5 + 1.1 * swell.b;
			float clump = value_noise(vec2(0.8 * at.x + 0.6 * at.y, 0.8 * at.y - 0.6 * at.x) * 0.36 + 11.3);
			float plot = abs(yard - (FIELD_M + 1.0));
			float trodden = max(smoothstep(-0.95, -0.1, inset), 1.0 - smoothstep(0.2, 1.7, plot));
			float grow = 2.9 * green - 0.42 + 1.1 * (broad - 0.5) - 2.2 * smoothstep(0.62, 0.95, 1.0 - clump) - 0.85 * trodden - 2.4 * worn_way;
			vec3 tufts = grass_tufts(at, grow);
			grown = smoothstep(0.0, 0.05 + 2.0 * pixel, tufts.x);
			float dome = smoothstep(0.0, 0.6, tufts.x);
			float thick = smoothstep(0.1, 1.3, grow);
			vec3 bare = wild;
			beside = mix(beside, bare, 0.7);
			vec3 grass = biome_colours[2] * mix(vec3(1.22, 1.02, 0.72), vec3(0.88, 0.96, 0.95), thick);
			grass *= mix(0.80, 1.10, dome) * mix(0.90, 1.08, tufts.y) * mix(vec3(0.76, 0.84, 0.92), vec3(1.14, 1.09, 0.98), smoothstep(0.15, 0.85, clump));
			// Shade of the grass on the soil beside it.
			bare *= mix(1.0, 0.74, smoothstep(-0.16, 0.0, tufts.x));
			float bright = clamp(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1)) / max(dot(mix(bare, biome_colours[2], green), vec3(0.3, 0.6, 0.1)), 0.01), 0.8, 1.25);
			ground = mix(bare, grass, grown) * bright;
			ground = mix(ground, soil_rose.rgb * (0.85 + 0.32 * swell.b), worn_way * 0.70);
			turf = 0.03 * grown + 0.07 * grown * dome + 0.62 * clump * grown;
		}
		// Snow, grass and sand lie on the ground, so their edge has a thickness, with shade at its foot.
		float most = max(max(near.r, near.g), max(far.r, max(far.g, far.b))) + near.b;
		ground *= 1.0 - 0.11 * (1.0 - smoothstep(0.50, 0.94, most));
		float over = near.g + far.g;
		ground *= 1.0 + 0.06 * smoothstep(0.80, 0.95, over) * (1.0 - smoothstep(0.975, 1.0, over));
		float raised = dot(near.rgb, vec3(STEP_BY[0], STEP_BY[1], STEP_BY[2])) + dot(far, vec3(STEP_BY[3], STEP_BY[4], STEP_BY[5])) + turf;
		float swells = dot(near.rgb, vec3(SWELL_BY[0], SWELL_BY[1], SWELL_BY[2])) + dot(far, vec3(SWELL_BY[3], SWELL_BY[4], SWELL_BY[5]));
		float small = dot(near.rgb, vec3(LUMP_BY[0], LUMP_BY[1], LUMP_BY[2])) + dot(far, vec3(LUMP_BY[3], LUMP_BY[4], LUMP_BY[5]));
		float wind = dot(near.rgb, vec3(RIPPLE_BY[0], RIPPLE_BY[1], RIPPLE_BY[2])) + dot(far, vec3(RIPPLE_BY[3], RIPPLE_BY[4], RIPPLE_BY[5]));

		ground = mix(ground, ground * 0.35 + season_tint.rgb * 0.65, season_tint.a * 0.25);
		float warmth = smoothstep(0.05, 0.24, ground.r - ground.b);
		ground = mix(ground, clay_color(at), 0.18 * warmth);
		// Hollows are darker, crowns paler.
		ground *= 1.0 + 0.42 * swells * swell.b + 0.45 * small * lump.b;
		vec2 slope = 2.0 * swells * swell.rg + small * lumps;
		// Wind ripples in patches, gone before they are too fine for the screen.
		wind *= 0.6 * smoothstep(0.02, 0.24, swell.b + 0.6 * lump.b) * (1.0 - smoothstep(0.09, 0.22, pixel));
		if (wind > 0.004) {
			vec2 blow = vec2(0.42, 0.907);
			float wave = dot(at, blow) * 6.2831853 / ripple_m + 9.0 * swell.b + 4.5 * lump.b;
			slope += blow * wind * cos(wave);
			ground *= 1.0 + 0.22 * wind * sin(wave);
		}

		// Dug sides and river banks: soft layers with rounded ledges, and a worn, paler lip.
		float wall = 0.0;
		if (bank > 0.0) {
			// The land's points are a metre apart: the rim wanders between them, so their outline doesn't show.
			float crumble = 0.65 * value_noise(at * 0.9 + 5.3) + 0.35 * value_noise(at * 2.3 + 17.1) - 0.5;
			float worn = bank + 5.0 * crumble * bank * (1.0 - bank);
			wall = smoothstep(0.22, 0.88, worn);
			float lip = smoothstep(0.08, 0.40, worn) * (1.0 - wall);
			// Few, broad layers. The sines make some thick and some thin.
			float drift = value_noise(at * 0.31 + 41.7);
			float layer = world_at.y / (band_m * 1.9) + 1.1 * swell.b + 1.3 * drift + 0.45 * crumble;
			layer += 0.20 * sin(layer * 2.4) + 0.06 * sin(layer * 5.3 + 1.0);
			// Under snow the layers are broad, and hidden in places.
			float rim = step(0.5, climb);
			float snowy = rim * clamp(over, 0.0, 1.0);
			layer *= 1.0 - 0.5 * snowy;
			float id = floor(layer);
			float part = layer - id;
			vec3 rock = mix(layer_colour(id), layer_colour(id + 1.0), smoothstep(0.45, 1.0, part));
			// Some of the ground's own colour, so a wall belongs to its biome.
			float height = clamp(climb - 1.0, 0.0, 1.0);
			rock = mix(rock, ground * 0.72, 0.30 + 0.38 * rim + snowy * mix(0.10, 0.30, smoothstep(0.35, 0.6, value_noise(at * 0.37 + 11.0)))) * (0.96 + 0.06 * smoothstep(0.0, 0.45, part));
			// The rise at the land's edge has shade at its foot and a pale top line, so it reads as higher ground.
			rock *= mix(1.0, mix(0.66, 1.16, smoothstep(0.05, 0.95, height)), rim);
			ground = mix(ground * (1.0 + (0.13 + 0.30 * rim * smoothstep(0.5, 0.9, height)) * lip), rock, wall * strata_mix);
			slope *= 1.0 - 0.6 * wall;
			// A wall seen edge-on has no room for ledges.
			// Each ledge has its own strength, and comes and goes along the wall. It is level at both ends of its layer.
			float kept = (0.35 + 0.65 * hash(id + 7.0)) * smoothstep(0.22, 0.62, value_noise(at * 0.42 + id * vec2(7.3, 3.1)));
			raised += 0.11 * (1.0 - 0.65 * snowy) * kept * wall * smoothstep(0.0, 0.55, part) * (1.0 - smoothstep(0.55, 1.0, part)) * (1.0 - smoothstep(2.2, 3.4, pixel / max(length(fwidth(VERTEX.xy)), 1e-6)));
		}

		vec4 laid = textureLod(path_plazas, uv, 0.0);
		vec2 plaza = laid.rg;
		// A soft worn strip. Road paving above it takes the join right to its edge.
		if (laid.b > 0.0 && inset < 0.25) {
			float wear = value_noise(at * 2.7);
			float trail = smoothstep(0.31, 0.57, laid.b + 0.12 * (wear - 0.5));
			trail *= 1.0 - texture(path_cuts, uv).r;
			vec3 dust = mix(cute_clay.rgb, cute_sand.rgb, 0.55 + 0.16 * wear);
			float stone = smoothstep(0.29, 0.63, laid.a);
			ground = mix(ground, mix(dust, cute_sand.rgb, stone), 0.79 * trail);
			raised += trail * (0.14 * stone - 0.09 - turf);
		}
		if (abs(inset) < 0.95) {
			// Sand edges wander a little. Laid stone keeps its line.
			float loose = (1.0 - smoothstep(0.1, 0.45, plaza.x)) * smoothstep(0.95, 0.6, abs(inset));
			inset += loose * (0.20 * (value_noise(at * 1.12) - 0.5) + 0.10 * (value_noise(at * 3.1) - 0.5));
		}
		if (inset > -0.97) {
			float open = 1.0 - texture(path_cuts, uv).r;
			float laid_high = 0.0;
			float cover = smoothstep(0.0, max(0.06, pixel), inset) * open;
			if (cover > 0.0) {
				// Compare inset toward the noon sun (yaw -30 degrees).
				vec2 offset = vec2(-0.5, 0.866) * 0.25 / (2.0 * half_m);
				float sunward = 4.0 * (textureLod(path_field, uv - offset, 0.0).r - textureLod(path_field, uv + offset, 0.0).r);
				vec3 paved = paving(at, inset, plaza, pixel, sunward, laid_high);
				// A dirt road is made of the ground it crosses, most at its edges. Snow and pale sand also blow over it.
				float earth = 1.0 - smoothstep(0.1, 0.45, plaza.x);
				float middle = smoothstep(0.05, 0.75, inset);
				float blown = over * road_dust * smoothstep(-0.06, 0.12, island.b + 0.35 * (value_noise(at * 0.9 + 3.7) - 0.5)) * mix(1.0, 0.62, middle);
				paved = mix(paved, beside, earth * max(mix(road_take.y, road_take.x, middle), blown));
				ground = mix(ground, paved, cover);
			}
			// A trodden path lies lower than the ground (slice 551), with the dirt it pushed aside lying along it in
			// uneven heaps, and two worn lines where wheels go. All of it is light: no point of the land moves.
			float way = 1.0 - smoothstep(0.1, 0.45, plaza.x);
			float heap = value_noise(at * 0.83 + 21.3) * 0.7 + value_noise(at * 2.7 + 5.1) * 0.3;
			float crest = smoothstep(-0.95, -0.42, inset) * (1.0 - smoothstep(-0.34, -0.04, inset));
			float wheel = way * smoothstep(0.42, 0.60, inset) * (1.0 - smoothstep(0.72, 0.92, inset));
			wheel *= smoothstep(0.10, 0.50, value_noise(at * 0.5 + 77.0));
			ground *= 1.0 + open * 0.20 * crest * smoothstep(0.2, 0.7, heap);
			ground = mix(ground, cute_rim.rgb, 0.34 * open * wheel);
			raised += open * (0.24 * crest * smoothstep(0.1, 0.75, heap) - 0.07 * wheel);
			float bed = smoothstep(-0.16, 0.30, inset);
			raised -= turf * open * smoothstep(-0.25, 0.1, inset);
			raised += open * (0.05 * smoothstep(-0.8, -0.3, inset) - 0.30 * bed + laid_high * cover);
			slope *= 1.0 - open * bed * mix(0.45, 0.9, smoothstep(0.5, 0.6, plaza.x));
		}
		slope = (slope + slope_of(raised, at)) * sun_height;
		vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(leaned(up, slope), 0.0)).xyz);
		ALBEDO = ground * base.rgb;
		if (night > 0.0) {
			float out_there = smoothstep(45.0, 95.0, max(abs(at.x), abs(at.y)));
			float seen = dot(ALBEDO, vec3(0.3, 0.6, 0.1));
			// The slopes that face the moon take more of the sky, so the form still shows.
			vec3 moon = normalize(vec3(-0.6, 0.7, 0.35));
			float form = 0.25 + 1.0 * max(dot(leaned(up, slope), moon), 0.0);
			EMISSION = night * out_there * night_lift * (0.35 * ALBEDO + (0.06 + 0.7 * seen) * night_sky) * form * form;
		}
	} else {
		vec3 ground = COLOR.rgb * base.rgb;
		// The face's own slope, from the screen, though the vertex normals are smooth.
		vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		face *= sign(dot(face, VIEW));
		float wall = 1.0 - smoothstep(wall_to, wall_from, (INV_VIEW_MATRIX * vec4(face, 0.0)).y);
		// Walls are lit as the flat faces they are, so their layers show.
		NORMAL = normalize(mix(NORMAL, face, wall));
		// Layers are level, a little wavy so they are not ruled lines.
		float layer = world_at.y / band_m + 0.3 * sin(world_at.x * 1.7 + world_at.z * 2.3);
		float id = floor(layer);
		float pick = hash(id) * 4.0;
		vec3 rock = band_1.rgb;
		rock = mix(rock, band_2.rgb, step(1.0, pick));
		rock = mix(rock, band_3.rgb, step(2.0, pick));
		rock = mix(rock, band_4.rgb, step(3.0, pick));
		// A dark seam where one layer meets the next.
		rock *= 0.85 + 0.15 * smoothstep(0.0, 0.18, fract(layer));
		// Play is these two lines. The biome map leaves level ground as COLOR.rgb * base.
		if (!biome_map) {
			ground = mix(ground, ground * 0.35 + season_tint.rgb * 0.65, season_tint.a);
			ground *= 1.0 + surface_detail(world_at.xz) * COLOR.a * (1.0 - wall);
		}
		ALBEDO = mix(ground, rock, wall * strata_mix);
	}
	ROUGHNESS = 1.0;
}
