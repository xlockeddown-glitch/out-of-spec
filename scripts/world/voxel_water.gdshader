shader_type spatial;
render_mode specular_disabled;

// Every number here is [PLACEHOLDER].
// Patches this wide rise and fall together, a step at a time.
const float PATCH_M = 0.5;
const float STEP_S = 0.7;
const float STEP_M = 0.025;

// Running water: how fast, how long and wide a streak's cells are, how many of them there
// are down the stream before the pattern comes round, and how many of a hundred show.
const float RUN_M_S = 0.8;
const vec2 STREAK_M = vec2(1.5, 0.25);
const float STREAKS = 64.0;
const float STREAK_SHARE = 0.16;

uniform bool runs = false;

varying flat vec3 tint;

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec3 column = MODEL_MATRIX[3].xyz;
	vec2 at = floor(column.xz / PATCH_M);
	float beat = floor(TIME / STEP_S);
	float wave = sin(at.x * 0.9 + beat * 0.8) + sin(at.y * 1.1 - beat * 0.6 + at.x * 0.5);
	float rise = clamp(round(wave * 0.7), -1.0, 1.0);
	// Foam comes and goes column by column.
	if (COLOR.a > 0.5) {
		rise = mod(floor(column.x * 4.0) + floor(column.z * 4.0) + floor(beat * 0.5), 3.0) < 1.0 ? 0.0 : 1.0;
	}
	if (VERTEX.y > 0.0) {
		VERTEX.y += rise * STEP_M / length(MODEL_MATRIX[1].xyz);
	}
	tint = COLOR.rgb * (1.0 + 0.1 * rise);
	if (runs && COLOR.a < 0.5) {
		// INSTANCE_CUSTOM: meters down the stream, from the shore (below 0), the current,
		// and how much of the bed shows.
		tint = mix(tint, vec3(0.13, 0.27, 0.25), 0.6 * INSTANCE_CUSTOM.w);
		float lane = floor(-INSTANCE_CUSTOM.y / STREAK_M.y);
		float quick = RUN_M_S * (0.8 + 0.4 * hash(vec2(lane, 3.0)));
		// By column steps, so a streak jumps from voxel to voxel.
		float down = floor((INSTANCE_CUSTOM.x - TIME * quick) / 0.25) * 0.25;
		float cell = mod(floor(down / STREAK_M.x), STREAKS);
		if (hash(vec2(lane, cell)) < STREAK_SHARE * INSTANCE_CUSTOM.z) {
			tint = mix(tint, vec3(0.42, 0.62, 0.66), 0.35);
		}
	}
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
