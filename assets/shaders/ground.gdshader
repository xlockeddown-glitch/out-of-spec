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
varying vec3 world_at;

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
// fine grain, in world space) runs straight across tile edges, and each tile keeps
// only a faint brightness step, so the 2 m grid shows without reading as tiles.
vec3 farm_mottle(vec2 at, vec3 soil) {
	float blot = value_noise(at * 1.3 + vec2(13.1, 5.7)) * 0.6 + value_noise(at * 3.1 + vec2(2.3, 17.9)) * 0.4;
	float grain = value_noise(at * 9.0 + vec2(7.7, 3.3));
	soil *= mix(0.84, 1.1, blot) * mix(0.95, 1.03, grain);
	soil = mix(soil, soil_rose.rgb, 0.2 * smoothstep(0.62, 0.85, blot));
	// Skew the clay patches across several cells, with ragged edges from the blotches.
	float clay = value_noise(vec2(at.x + 0.35 * at.y, at.y - 0.35 * at.x) / 5.5 + vec2(6.4, 2.7));
	float ochre = smoothstep(0.34, 0.68, clay + 0.18 * (blot - 0.5));
	soil *= mix(vec3(0.91, 0.87, 0.90), vec3(1.06, 1.12, 1.04), ochre);

	// Two winding passes, each with a soft pair of tyre marks.
	float pass_a = at.y + 4.3 - 0.23 * at.x - 0.85 * sin(at.x * 0.39);
	float pass_b = at.x - 4.8 + 0.34 * at.y + 1.1 * sin(at.y * 0.31);
	float rut = min(abs(abs(pass_a) - 0.65), abs(abs(pass_b) - 0.65));
	soil *= 1.0 - (0.05 + 0.09 * blot) * (1.0 - smoothstep(0.035, 0.21, rut));

	// Vary how much of the bevel shadow is lifted. Keep tilled edges clearer.
	float wear = smoothstep(0.25, 0.75, value_noise(at * 0.72 + vec2(8.3, 3.7)));
	wear *= farm_shade < 0.99 ? 0.45 : 1.0;
	vec2 edge = abs(fract(at / 2.0) - 0.5) * 2.0;
	float rim = smoothstep(mix(0.96, 0.89, wear), 0.995, max(edge.x, edge.y));
	return soil * (1.0 + mix(0.02, 0.18, wear) * rim);
}

vec3 farm_albedo(vec2 at) {
	vec2 tile = floor(at / 2.0);
	float gain = mix(0.96, 1.04, cell_hash(tile));
	if (farm_shade < 0.99) {
		return farm_mottle(at, mix(soil_tilled.rgb, soil_brown.rgb, 0.2) * gain * farm_shade);
	}
	vec2 q = at / 15.0 + vec2(37.4, 91.7);
	vec2 warp = vec2(value_noise(q * 0.8 + vec2(3.1, 7.7)), value_noise(q * 0.8 + vec2(11.3, 2.9)));
	q += (warp - 0.5) * 1.8;
	float n = value_noise(q) * 0.68 + value_noise(q * 2.07 + vec2(5.2, 1.3)) * 0.32;
	float light = value_noise(q * 0.6 + vec2(21.0, 4.0));
	// Brown to rust, with only a breath of the rose: soil, not tiles of colour.
	vec3 patch = mix(soil_brown.rgb, soil_rust.rgb, smoothstep(0.32, 0.72, n));
	patch = mix(patch, soil_rose.rgb, 0.3 * smoothstep(0.55, 0.9, light));
	float turned = step(0.95, cell_hash(tile + vec2(41.0, 13.0)));
	patch = mix(patch, soil_tilled.rgb, 0.35 * turned);
	return farm_mottle(at, patch * gain);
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
vec3 paving(vec2 at, float inset, vec2 plaza, float pixel, float sunward) {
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
	if (laid > 0.0) {
		vec2 tile = at * vec2(0.88, 1.24) + 0.08 * vec2(broad, patch_level);
		tile.x += 0.5 * mod(floor(tile.y), 2.0);
		vec2 corner = abs(fract(tile) - 0.5) - 0.34;
		float joint = smoothstep(0.09, 0.17, length(max(corner, vec2(0.0))));
		vec3 block = mix(cute_clay.rgb, pale_stone, 0.56 + 0.32 * cell_hash(floor(tile)));
		vec3 stonework = mix(block, cute_clay.rgb, 0.48 * joint);
		// Inset pale stone diamond on a clay centre stone. Plaza centres are integral.
		vec2 local = abs(fract(at + 0.5) - 0.5);
		vec3 inlay = mix(mix(pale_stone, vec3(1.0), 0.36), cute_clay.rgb, smoothstep(0.30, 0.40, local.x + local.y));
		stonework = mix(stonework, inlay, smoothstep(0.50, 0.58, plaza.y));
		// A pale kerb all round, with a clay joint inside it, so the paving ends on purpose.
		float course = fract((at.x + at.y) * 0.9);
		vec3 kerb = mix(pale_stone, cute_clay.rgb, 0.30 * (1.0 - smoothstep(0.02, 0.06, min(course, 1.0 - course))));
		stonework = mix(stonework, mix(cute_clay.rgb, kerb, 1.0 - smoothstep(0.28, 0.34, edge)), 1.0 - smoothstep(0.34, 0.40, edge));
		sand = mix(sand, stonework, 0.83 * laid);
	}
	vec3 lip = mix(cute_rim.rgb * 0.63, cute_sand.rgb * 1.12, smoothstep(-0.5, 0.86, sunward));
	// The rim fades into the sand over a hand's width, so it reads as worn and not as a ribbon.
	vec3 shoulder = mix(lip, mix(cute_rim.rgb, sand, 0.3), smoothstep(0.05, 0.16, inset));
	return mix(shoulder, sand, smoothstep(0.10, 0.34, inset));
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
	if (cute_amount > 0.0) {
		marks = mix(fleck * specks * (1.0 - 0.7 * cute_amount), -crack * (1.0 - 0.75 * cute_amount), line * step(vec4(0.001), crack));
	}
	return dot(weights, tone * level + near_view * marks);
}

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (cute_amount > 0.0 && farm_tile) {
		ALBEDO = farm_albedo(world_at.xz);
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
			if (cute_amount > 0.0) {
				vec2 at = world_at.xz;
				vec2 uv = 0.5 + at / (2.0 * max(half_m, 1.0));
				float inset = texture(path_field, uv).r * 2.0 - 1.0;
				float pixel = length(fwidth(at));
				vec2 plaza = textureLod(path_plazas, uv, 0.0).rg;
				if (abs(inset) < 0.55) {
					// Sand edges wander a little. Laid stone keeps its line.
					float loose = 1.0 - smoothstep(0.1, 0.45, plaza.x);
					inset += loose * (0.18 * (value_noise(at * 1.12) - 0.5) + 0.06 * (value_noise(at * 3.1) - 0.5));
				}
				float cover = smoothstep(0.0, max(0.06, pixel), inset) * (1.0 - texture(path_cuts, uv).r);
				ground = COLOR.rgb;
				ground = mix(ground, ground * 0.35 + season_tint.rgb * 0.65, season_tint.a * 0.25);
				float warmth = smoothstep(0.05, 0.24, ground.r - ground.b);
				ground = mix(ground, clay_color(at), 0.18 * warmth);
				ground *= 1.0 + surface_detail(at) * (1.0 - wall);
				if (cover > 0.0) {
					// Compare inset toward the noon sun (yaw -30 degrees).
					vec2 offset = vec2(-0.5, 0.866) * 0.25 / (2.0 * half_m);
					float sunward = 4.0 * (textureLod(path_field, uv - offset, 0.0).r - textureLod(path_field, uv + offset, 0.0).r);
					ground = mix(ground, paving(at, inset, plaza, pixel, sunward), cover);
				}
				ground *= base.rgb;
			} else {
				ground = mix(ground, ground * 0.35 + season_tint.rgb * 0.65, season_tint.a);
				ground *= 1.0 + surface_detail(world_at.xz) * COLOR.a * (1.0 - wall);
			}
		}
		ALBEDO = mix(ground, rock, wall * strata_mix);
	}
	ROUGHNESS = 1.0;
}
