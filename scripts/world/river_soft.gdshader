shader_type spatial;
render_mode specular_disabled;

// Water in the cute look: the West River, its lake, the Badlands pond and the spring. UV is the
// meters from the shore and the meters down the river, UV2.x how much of the current shows here,
// UV2.y how much of the bed. CUSTOM0.x is how far the drawn bank reaches in over the water,
// CUSTOM0.y where the river turns too sharply for strokes along it and has still ones.
// Every number here is [PLACEHOLDER].
const float SPEED = 0.8;

// 0 where the player asked for reduced effects: the water keeps its strokes but holds still.
uniform float moving = 1.0;

varying float shore_m;
varying float along_m;
varying float current;
varying float bed;
varying float reach;
varying float kink;
varying vec2 spot;

void vertex() {
	shore_m = UV.x;
	along_m = UV.y;
	current = UV2.x;
	bed = UV2.y;
	reach = CUSTOM0.x;
	kink = CUSTOM0.y;
	spot = VERTEX.xz;
}

vec4 chance(vec2 cell) {
	vec4 p = fract(cell.xyxy * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	p += dot(p, p.wzxy + 33.33);
	return fract((p.xxyz + p.yzzw) * p.zywx);
}

// Soft brush strokes, at most one to a cell, each with its own length, place, bend and strength.
// `at` is meters along the strokes and across them.
float strokes(vec2 at, vec2 cell, float rare, float t) {
	float lane = floor(at.y / cell.y);
	at.x += chance(vec2(lane, 7.0)).x * 37.0;
	vec4 roll = chance(vec2(floor(at.x / cell.x), lane));
	float half_m = cell.x * mix(0.08, 0.38, roll.x * roll.x);
	float along = (fract(at.x / cell.x) - 0.5) * cell.x - (roll.y - 0.5) * (cell.x - 2.0 * half_m);
	float part = along / half_m;
	float bend = cell.y * (0.5 + 0.3 * (roll.z - 0.5) + 0.13 * (part * part - 0.5) * (roll.w - 0.3));
	float off = abs(fract(at.y / cell.y) * cell.y - bend);
	float wide = mix(0.03, 0.062, roll.z) * (1.0 - part * part);
	float drawn = clamp((wide - off) / 0.03, 0.0, 1.0);
	// A few are much brighter than the rest, and each one comes and goes slowly.
	float bright = mix(0.42, 1.0, step(0.86, roll.y)) * (0.75 + 0.25 * sin(t * 0.4 + roll.w * 6.28));
	return drawn * bright * step(rare, roll.w);
}

void fragment() {
	float t = TIME * moving;
	float edge = shore_m - reach;
	// Slow waves of uneven length, so that nothing along the shore or on the water repeats.
	float slow = sin(spot.x * 0.83 + spot.y * 1.37 + 1.4 * sin(spot.x * 0.41 - spot.y * 0.23) + t * 0.2);
	float quick = sin(spot.x * 2.3 - spot.y * 1.9 + 1.1 * slow - t * 0.25);

	float down = along_m - t * SPEED;
	float across = shore_m + 0.14 * sin(down * 0.55) + 0.05 * sin(down * 1.7);
	float run = strokes(vec2(down, across), vec2(3.3, 0.46), 0.42, t);
	// None on the flat of the river's middle, where the distance from the shore hardly changes and
	// a stroke would smear into a patch.
	float steep = length(vec2(dFdx(shore_m), dFdy(shore_m))) / max(length(dFdx(spot)) + length(dFdy(spot)), 1e-5);
	run *= smoothstep(0.2, 0.36, steep);
	// Still water: level strokes as the camera sees them, hardly drifting.
	vec2 still = vec2(spot.x - spot.y, spot.x + spot.y) * 0.7071;
	float rest = strokes(vec2(still.x + 0.25 * slow - t * 0.05, still.y + 0.1 * slow), vec2(3.1, 0.62), 0.66, t);
	float stroke = mix(rest, run, current * (1.0 - kink)) * smoothstep(0.3, 0.7, edge);

	// The lap line comes and goes along the shore, with a fainter one behind it.
	float lap = 0.075 + 0.035 * sin(t * 0.5 + quick + spot.x * 0.6);
	float foam = (1.0 - smoothstep(lap, lap + 0.05, edge)) * mix(0.45, 0.92, smoothstep(-0.5, 0.5, slow + 0.6 * quick));
	// Where the bank stands back a little, wet sand shows there and not a wide white patch.
	foam *= smoothstep(-0.17, -0.07, edge);
	float after = 0.33 + 0.07 * quick + 0.03 * sin(t * 0.4 + spot.y);
	float ring = clamp((0.045 - abs(edge - after)) / 0.03, 0.0, 1.0) * smoothstep(0.0, 0.7, slow - 0.4 * quick) * 0.4;

	vec3 water = mix(COLOR.rgb, vec3(0.22, 0.38, 0.33), 0.5 * bed);
	water *= (1.0 + 0.05 * slow + 0.03 * quick) * (1.0 - 0.16 * smoothstep(1.6, 4.0, edge));
	// The sand shows through where the water is thinnest.
	water = mix(water, vec3(0.32, 0.4, 0.3), 0.6 * (1.0 - smoothstep(0.0, 0.7, edge + 0.08 * quick)));
	ALBEDO = mix(water, vec3(0.78, 0.9, 0.86), max(max(foam, ring), stroke * 0.62));
	ROUGHNESS = 1.0;
}
