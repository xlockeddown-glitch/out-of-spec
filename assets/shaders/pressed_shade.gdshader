shader_type spatial;
render_mode blend_mul, unshaded, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// Relief laid over ground that is already lit (slice 551): wheel ruts pressed into it, and the shade at a pad's foot.
// It only makes the ground under it a little darker or lighter, so night, storm and shadow stay as they are.
//
// UV.x: metres across from the middle of the rut (or out from the pad's rim). UV.y: how strong it is, 0 to 1.
// UV2: the way across, in the world's x and z. A pad's shade has none.

// Toward the noon sun, as the paths' banks have it (ground.gdshader).
const vec2 SUN = vec2(-0.5, 0.866);
const float RUT_M = 0.17;

varying vec2 ground_at;

float cell_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(cell_hash(i), cell_hash(i + vec2(1.0, 0.0)), f.x),
			mix(cell_hash(i + vec2(0.0, 1.0)), cell_hash(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	ground_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 shade = vec3(1.0);
	float broad = value_noise(ground_at * 0.55 + 200.0);
	float small = value_noise(ground_at * 4.3 + 90.0);
	if (dot(UV2, UV2) < 0.25) {
		float out_m = UV.x + 0.10 * (small - 0.5);
		shade = mix(vec3(1.0), vec3(0.20, 0.17, 0.24), UV.y * (1.0 - smoothstep(-0.05, 0.52, out_m)) * (0.75 + 0.25 * broad));
	} else {
		// Hard ground takes no mark: the rut thins and breaks there, and sooner toward its ends.
		float soft = smoothstep(-0.14, 0.20, UV.y * 1.15 - 0.36 - 0.80 * (1.0 - broad));
		// Crumbled sides: the edge wanders by a few centimetres.
		float u = UV.x + 0.06 * (small - 0.5) + 0.05 * (value_noise(ground_at * 1.7 + 40.0) - 0.5);
		float side = sign(u);
		float away = abs(u);
		float wall = smoothstep(RUT_M - 0.07, RUT_M, away) * (1.0 - smoothstep(RUT_M + 0.02, RUT_M + 0.09, away));
		float rim = smoothstep(RUT_M + 0.03, RUT_M + 0.09, away) * (1.0 - smoothstep(RUT_M + 0.12, RUT_M + 0.26, away));
		float floor_here = 1.0 - smoothstep(RUT_M - 0.03, RUT_M + 0.05, away);
		// Each wall looks at the middle; the heap beside it looks away from it.
		float lit = dot(normalize(UV2), SUN) * side;
		float light = -0.20 * floor_here - wall * (0.12 + 0.34 * lit) + rim * (0.15 + 0.17 * lit);
		// Cleats leave short marks along the floor.
		vec2 along = vec2(-UV2.y, UV2.x);
		light += 0.10 * floor_here * (smoothstep(0.3, 0.7, abs(fract(dot(ground_at, along) * 3.2) - 0.5) * 2.0) - 0.5) * (1.0 - smoothstep(0.03, 0.10, fwidth(dot(ground_at, along))));
		light *= soft;
		shade = vec3(1.0 + light) * mix(vec3(1.0), vec3(1.0, 0.95, 0.93), clamp(-light * 2.0, 0.0, 1.0));
	}
	ALBEDO = shade;
}
