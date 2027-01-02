shader_type spatial;
// Boulders and border stones in the cute look (slice 504): a rock of its own colour, not the ground's.
// INSTANCE_CUSTOM is the rock's colour, COLOR the ground it stands on, which lies as dust on its lee side.

uniform vec4 base = vec4(0.6, 0.6, 0.6, 1.0);
// 0 by day, 1 at night (TerrainGround.night), and the sky's colour then.
uniform float night = 0.0;
uniform vec3 night_sky = vec3(0.26, 0.34, 0.74);
uniform float night_lift = 0.1;
// [PLACEHOLDER] What the sun has bleached the tops towards.
uniform vec4 bleach : source_color = vec4(1.0, 0.94, 0.84, 1.0);

varying float high;
varying vec3 world_at;
varying vec3 own;

float cell_hash(vec2 cell) {
	uvec2 p = uvec2(ivec2(cell));
	uint h = (p.x * 0x8da6b343u) + (p.y * 0xd8163841u);
	h = (h ^ (h >> 16u)) * 0x7feb352du;
	h = (h ^ (h >> 15u)) * 0x846ca68bu;
	return float(h ^ (h >> 16u)) / 4294967296.0;
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float a = mix(cell_hash(i), cell_hash(i + vec2(1.0, 0.0)), f.x);
	float b = mix(cell_hash(i + vec2(0.0, 1.0)), cell_hash(i + vec2(1.0)), f.x);
	return mix(a, b, f.y);
}

void vertex() {
	high = VERTEX.y;
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	// Only a breath of its flat faces: worn smooth, with a hand-made touch left.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= sign(dot(face, VIEW));
	NORMAL = normalize(mix(NORMAL, face, 0.05));
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float rough = value_noise(world_at.xz * 2.7 + world_at.y * 1.9) - 0.5;
	// A dark foot, the rock, and a top the sun has bleached.
	vec3 rock = own * mix(vec3(0.50, 0.44, 0.54), vec3(1.0), smoothstep(-0.05, 0.42, high + 0.16 * rough));
	rock *= 1.0 + 0.10 * sin(world_at.y * 11.0 + 5.0 * rough) + 0.16 * rough;
	rock = mix(rock, mix(own * 1.35, bleach.rgb, 0.20), 0.85 * smoothstep(0.35, 0.86, up.y + 0.25 * rough) * smoothstep(0.25, 0.75, high));
	// Dust in the lee of the wind that draws the ground's ripples.
	float lee = smoothstep(0.05, 0.75, dot(up.xz, vec2(0.42, 0.907)));
	float dust = lee * (1.0 - smoothstep(0.12, 0.52, high + 0.35 * rough));
	rock = mix(rock, COLOR.rgb * base.rgb * 1.1, 0.7 * dust);
	ALBEDO = rock;
	float seen = dot(rock, vec3(0.3, 0.6, 0.1));
	EMISSION = night * night_lift * (0.35 * rock + (0.06 + 0.7 * seen) * night_sky) * (0.35 + 0.9 * max(up.y, 0.0));
	ROUGHNESS = 1.0;
}
