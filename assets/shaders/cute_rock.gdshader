shader_type spatial;
render_mode world_vertex_coords;
// Cute look only (slice 357): TunnelRock's block MultiMesh (tunnels, Olympus).
// Every vertex is pushed by one smooth world-space field, so corners that blocks
// share move together: the brick grid turns into leaning, irregular outcrops with
// no cracks, while the floor keeps its height. Faces are lit as the facets they
// become. Block colours are pulled toward the zone's mean and mottled in world
// space, and thin veins wind through the walls across block edges.

// Means of the instance colours (sRGB), set by TunnelRock once the zone has painted them.
uniform vec4 wall_mean : source_color = vec4(0.3, 0.28, 0.27, 1.0);
uniform vec4 floor_mean : source_color = vec4(0.3, 0.28, 0.27, 1.0);
uniform float flatten = 0.55;
uniform vec4 vein_color : source_color = vec4(0.5, 0.86, 0.8, 1.0);
uniform float vein_mix = 0.35;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness_value = 0.95;
// Sideways push (m) at full height, and how far wall tops rise or sink.
uniform float warp_m = 0.45;
uniform float lift_m = 0.55;

varying vec3 world_at;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	float a = mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x);
	float b = mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x);
	float c = mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x);
	float d = mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	vec3 w = VERTEX;
	float up = smoothstep(0.15, 0.6, w.y);
	vec3 p = w * 0.42;
	vec2 push = vec2(noise3(p), noise3(p + vec3(17.3, 5.1, 9.7))) - 0.5;
	w.xz += push * 2.0 * warp_m * mix(0.3, 1.0, up);
	w.y += (noise3(w * 0.3 + vec3(3.3, 29.1, 1.7)) - 0.5) * 2.0 * lift_m * smoothstep(0.6, 1.6, VERTEX.y);
	VERTEX = w;
	world_at = w;
}

void fragment() {
	// Facet normal from the screen: the pushed boxes are no longer square.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= sign(dot(face, VIEW));
	NORMAL = face;
	float wall = smoothstep(0.05, 0.4, world_at.y);
	vec3 mean = mix(floor_mean.rgb, wall_mean.rgb, wall);
	vec3 rock = mix(to_linear(COLOR.rgb), mean, flatten);
	float mottle = noise3(world_at * 0.6) * 0.6 + noise3(world_at * 1.7 + vec3(4.1, 9.3, 2.2)) * 0.4;
	rock *= mix(0.8, 1.14, mottle);
	// Soft strata: a gentle lighter band that wanders, not ruled courses.
	float band = sin(world_at.y * 2.2 + noise3(world_at * 0.25) * 5.0);
	rock *= 1.0 + 0.06 * band * wall;
	// Connected veins: where a smooth 3D field crosses its middle value.
	float v = noise3(world_at * vec3(0.32, 0.45, 0.32) + vec3(7.0, 1.0, 3.0));
	// Only on the steep sides, thin, so they read as seams of mineral, not paint.
	float steep = 1.0 - smoothstep(0.3, 0.6, abs((INV_VIEW_MATRIX * vec4(face, 0.0)).y));
	float vein = (1.0 - smoothstep(0.003, 0.009, abs(v - 0.5))) * wall * steep;
	rock = mix(rock, vein_color.rgb, vein * vein_mix);
	ALBEDO = rock * tint.rgb;
	EMISSION = vein_color.rgb * vein * 0.03;
	ROUGHNESS = roughness_value;
}
