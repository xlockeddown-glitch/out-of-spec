shader_type spatial;
render_mode specular_disabled;

// The West River in the cute look: one smooth sheet. UV is the meters from the shore and
// the meters down the river, UV2.x how much of the current shows here, UV2.y how much of the bed.
// Every number here is [PLACEHOLDER].
const float SPEED = 0.8;

varying float shore_m;
varying float along_m;
varying float current;
varying float bed;
varying vec2 spot;

void vertex() {
	shore_m = UV.x;
	along_m = UV.y;
	current = UV2.x;
	bed = UV2.y;
	spot = VERTEX.xz;
}

void fragment() {
	float down = along_m - TIME * SPEED;
	float wobble = 0.05 * sin(spot.x * 2.1 + TIME * 0.5) + 0.05 * sin(spot.y * 2.7 - TIME * 0.4);
	float foam = 1.0 - smoothstep(0.10, 0.18, shore_m + wobble * 0.6);
	float swell = sin(spot.x * 0.9 + spot.y * 1.7 + 0.6 * sin(spot.x * 0.7 - TIME * 0.2) + TIME * 0.25);
	// Long soft streaks that run down the river, bending a little across it.
	float bend = shore_m + 0.22 * sin(down * 0.55) + 0.08 * sin(down * 1.7);
	float lanes = sin(bend * 7.5) * sin(down * 0.9 + floor(bend * 1.19 + 0.5) * 2.4);
	float streak = smoothstep(0.72, 0.9, lanes) * smoothstep(0.25, 0.7, shore_m) * current;
	float glint = smoothstep(0.965, 0.99, swell) * smoothstep(0.4, 1.0, shore_m) * (1.0 - current);
	ALBEDO = mix(mix(COLOR.rgb, vec3(0.22, 0.38, 0.33), 0.5 * bed) * (1.0 + 0.05 * swell), vec3(0.78, 0.9, 0.86), max(foam * 0.85, max(streak * 0.3, glint * 0.14)));
	ROUGHNESS = 1.0;
}
