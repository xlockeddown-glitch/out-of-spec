shader_type spatial;
render_mode world_vertex_coords;
// Cute look only (slice 357): TunnelRock's block MultiMesh (tunnels, Olympus).
// Overlapping wall columns share a world-space warp and mineral field.
// Only the exposed shoulders show through neighbouring columns.

// Means of the instance colours (sRGB), set by TunnelRock once the zone has painted them.
uniform vec4 wall_mean : source_color = vec4(0.3, 0.28, 0.27, 1.0);
uniform vec4 floor_mean : source_color = vec4(0.3, 0.28, 0.27, 1.0);
// Only the Polar Caps settle snow on the warped rock. [PLACEHOLDER]
uniform bool polar_ice = false;
uniform vec4 cap_blue : source_color;
uniform vec4 cap_frost : source_color;
uniform vec4 cap_snow : source_color;
uniform vec4 packed_snow : source_color;
uniform bool rust_strata = false;
uniform float flatten = 0.55;
uniform vec4 vein_color : source_color = vec4(0.5, 0.86, 0.8, 1.0);
uniform float vein_mix = 0.35;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness_value = 0.95;
// Sideways push (m) at full height, and how far wall tops rise or sink.
uniform float warp_m = 0.45;
uniform float lift_m = 0.55;

// Slice 469. The ground's slopes (red, green) and height (blue), GroundRelief's picture: the floor is flat, its light is not.
uniform sampler2D relief : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float relief_deep = 0.0;
// 1 paints the light on the rock as well, for crawls that have little light of their own.
uniform float painted = 0.0;
uniform float painted_gain = 1.0;
// The continuous crawl mesh has its own rounded shoulders.
uniform float soft = 0.0;

// The cave floor's broken edge (CaveLedge). INSTANCE_CUSTOM: sag (m), turn, unused, 1 for a front block and 2 for a hanging rock.
// Those darken downward and end in the backdrop's color at lost_m. 0 is off.
uniform vec4 backdrop : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float lost_m = 0.0;

// Hub lamps only. XYZ is the foot on the ledge, W the radius in meters.
uniform vec4 gate_pools[12];
uniform vec4 gate_color : source_color = vec4(0.0);
uniform int gate_count = 0;
// Snow is already white, so light can only color it by taking the blue away.
uniform float gate_stain = 0.0;

varying flat float edge;
varying vec3 world_at;
varying vec3 world_normal;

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

// Whole-number hash: both sides of a lattice plane get the same value, so broad patches show no seam.
float lattice(ivec3 p) {
	uvec3 q = uvec3(p + ivec3(4096)) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint n = (q.x ^ q.y ^ q.z) * 1597334673u;
	return float((n ^ (n >> 16u)) & 65535u) / 65535.0;
}

float patch_noise(vec3 p) {
	ivec3 i = ivec3(floor(p));
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	float a = mix(lattice(i), lattice(i + ivec3(1, 0, 0)), f.x);
	float b = mix(lattice(i + ivec3(0, 1, 0)), lattice(i + ivec3(1, 1, 0)), f.x);
	float c = mix(lattice(i + ivec3(0, 0, 1)), lattice(i + ivec3(1, 0, 1)), f.x);
	float d = mix(lattice(i + ivec3(0, 1, 1)), lattice(i + ivec3(1, 1, 1)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	vec3 w = VERTEX;
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 extent = 0.5 * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	edge = INSTANCE_CUSTOM.w;
	if ((center.y + extent.y > 0.25 && extent.x > 0.8) || edge > 1.5) {
		// Project box corners onto a rounded core and lean each crown separately.
		vec3 local = w - center;
		float bend = edge > 1.5 ? min(0.5, min(extent.x, min(extent.y, extent.z)) * 0.8) : 0.46;
		vec3 core = extent - vec3(bend);
		vec3 closest = clamp(local, -core, core);
		w = center + closest + normalize(local - closest) * bend;
		float crown = smoothstep(0.0, 1.0, local.y / extent.y);
		w.xz += crown * vec2(sin(center.z * 1.6), cos(center.x * 1.3)) * 0.29;
		float tilt = crown * dot(local.xz, vec2(sin(center.x), cos(center.z))) * 0.23;
		w.y += edge > 1.5 ? min(tilt, 0.0) : tilt;
		if (polar_ice) {
			// Round the snow over the crown, tapering at the shoulder. [PLACEHOLDER]
			w.y += 0.075 * crown * (1.0 - smoothstep(0.45, 1.2, length(local.xz / extent.xz)));
		}
		if (edge > 0.5) {
			// Each stone of the edge lies its own way.
			vec2 round_middle = w.xz - center.xz;
			float c = cos(INSTANCE_CUSTOM.y);
			float s = sin(INSTANCE_CUSTOM.y);
			w.xz = center.xz + vec2(c * round_middle.x + s * round_middle.y, c * round_middle.y - s * round_middle.x);
			w.y -= INSTANCE_CUSTOM.x;
		}
	}
	float up = smoothstep(0.15, 0.6, w.y);
	vec3 p = w * 0.42;
	vec2 push = vec2(noise3(p), noise3(p + vec3(17.3, 5.1, 9.7))) - 0.5;
	w.xz += push * 2.0 * warp_m * mix(0.3, 1.0, up);
	w.y += (noise3(w * 0.3 + vec3(3.3, 29.1, 1.7)) - 0.5) * 2.0 * lift_m * smoothstep(0.6, 1.6, VERTEX.y);
	VERTEX = w;
	world_at = w;
	world_normal = NORMAL;
}

void fragment() {
	// Facet normal from the screen: the pushed boxes are no longer square.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= sign(dot(face, VIEW));
	float wall = max(smoothstep(0.05, 0.4, world_at.y), step(0.5, edge));
	vec3 facing = (INV_VIEW_MATRIX * vec4(face, 0.0)).xyz;
	if (soft > 0.5 && COLOR.a > 0.5) {
		facing = normalize(world_normal);
	}
	// The ground keeps its mesh's soft light, and bends it by the picture. COLOR.a is 0 on what people built.
	float ground = (1.0 - wall) * smoothstep(0.55, 0.8, facing.y);
	vec3 way = normalize(mix(facing, normalize(world_normal), ground));
	vec4 broad = texture(relief, world_at.xz / 9.0);
	vec4 fine = texture(relief, vec2(world_at.z, -world_at.x) / 3.7 + 0.37);
	vec2 slope = (broad.rg * 2.0 - 1.0) + 0.35 * vec2(-(fine.g * 2.0 - 1.0), fine.r * 2.0 - 1.0);
	float dents = ground * COLOR.a * relief_deep;
	if (polar_ice) {
		dents *= 0.18;
	}
	way = normalize(way - vec3(slope.x, 0.0, slope.y) * dents);
	NORMAL = normalize((VIEW_MATRIX * vec4(way, 0.0)).xyz);
	vec3 mean = mix(floor_mean.rgb, wall_mean.rgb, wall);
	vec3 rock = mix(to_linear(COLOR.rgb), mean, mix(max(flatten, min(flatten * 1.6, 0.92)), flatten, wall));
	// Clean-edged patches of packed soil, darker in the hollows.
	float high = broad.b * 0.62 + fine.b * 0.38;
	rock *= mix(1.0, mix(0.80, 1.05, 0.5 * smoothstep(0.40, 0.43, high) + 0.5 * smoothstep(0.52, 0.55, high)), dents);
	float sun = dot(way, normalize(vec3(-0.35, 0.72, 0.60)));
	rock *= mix(1.0, (0.50 + 0.72 * max(sun, 0.0)) * painted_gain, painted);
	float mottle = noise3(world_at * 0.6) * 0.6 + noise3(world_at * 1.7 + vec3(4.1, 9.3, 2.2)) * 0.4;
	if (rust_strata) {
		// Broad beds with a thin seam of peach sandstone below each cap.
		float h = world_at.y + 0.44 * (noise3(world_at * 0.27) - 0.5);
		float bed = fract(h / 1.55);
		vec3 rust = to_linear(vec3(0.72, 0.30, 0.22));
		vec3 clay = to_linear(vec3(0.91, 0.48, 0.31));
		vec3 peach = to_linear(vec3(1.0, 0.72, 0.49));
		vec3 layer = mix(rust, clay, smoothstep(0.23, 0.31, bed));
		layer = mix(layer, peach, smoothstep(0.58, 0.62, bed));
		layer = mix(layer, rust, smoothstep(0.74, 0.82, bed));
		rock = mix(rock, mix(layer, clay, 0.38 * smoothstep(0.45, 0.95, abs((INV_VIEW_MATRIX * vec4(face, 0.0)).y))), wall);
	}
	rock *= mix(0.97, mix(0.8, 1.14, mottle), COLOR.a);
	// Soft strata: a gentle lighter band that wanders, not ruled courses.
	float band = sin(world_at.y * 2.2 + noise3(world_at * 0.25) * 5.0);
	rock *= 1.0 + 0.06 * band * wall * COLOR.a;
	float vein;
	if (soft > 0.5) {
		// Fill the whole pocket. The mineral fades into the stone on all sides.
		vec3 field = world_at * vec3(0.48, 0.54, 0.48);
		float mineral = patch_noise(field) * 0.72 + patch_noise(field * 0.61 + vec3(4.2, 0.0, 8.1)) * 0.28;
		vein = 0.4 * smoothstep(0.46, 0.72, mineral) * wall * COLOR.a;
	} else {
		// Patchy deposits pinch out along a folded stratum, with a darker rim.
		vec3 q = world_at * vec3(0.46, 0.8, 0.46);
		float pocket = smoothstep(0.39, 0.72, noise3(q + vec3(4.2, 0.0, 8.1)));
		float fold = noise3(q) + 0.23 * noise3(q * 3.1) + 0.07 * noise3(q * 8.0);
		float dist = abs(fold - 0.65);
		float steep = 1.0 - smoothstep(0.45, 0.85, abs((INV_VIEW_MATRIX * vec4(face, 0.0)).y));
		float width = 0.035 * pocket;
		float deposit = pocket * wall * steep * COLOR.a;
		rock *= 1.0 - 0.26 * deposit * (1.0 - smoothstep(width, width + 0.025, dist));
		vein = deposit * (1.0 - smoothstep(width * 0.45, width + 0.008, dist));
		// Thin rock at the broken edge would be all vein.
		vein *= edge > 0.5 ? 0.4 : 1.0;
	}
	rock = mix(rock, vein_color.rgb, vein * vein_mix);
	ALBEDO = rock * tint.rgb;
	EMISSION = vein_color.rgb * vein * 0.03;
	ROUGHNESS = roughness_value;
	if (polar_ice) {
		// Blue at the foot, with a pale seam just under the snowy lip. [PLACEHOLDER]
		float h = world_at.y + 0.32 * (mottle - 0.5);
		vec3 ice = mix(cap_blue.rgb, cap_frost.rgb, smoothstep(0.1, 3.2, h));
		float seam = smoothstep(0.8, 0.98, band) * 0.22;
		ice = mix(ice, cap_frost.rgb, seam) * (0.84 + 0.24 * mottle);
		float snow = smoothstep(0.42, 0.76, facing.y + 0.28 * (mottle - 0.5));
		vec3 crust = mix(ice, cap_snow.rgb, snow);
		vec3 snow_floor = mix(rock, packed_snow.rgb, 0.53) * (0.91 + 0.09 * broad.b);
		ALBEDO = mix(snow_floor, crust, max(wall, 1.0 - ground));
		EMISSION = vec3(0.0);
		ROUGHNESS = mix(0.34, 0.94, max(snow, ground));
	}
	if (gate_count > 0) {
		// Sample after the rock bends. The brightest pool wins where the
		// lanterns overlap, so even the snow keeps its surface detail.
		float spill = 0.0;
		for (int i = 0; i < gate_count; i++) {
			vec4 pool = gate_pools[i];
			vec3 offset = world_at - pool.xyz;
			spill = max(spill, 1.0 - dot(offset, offset) / (pool.w * pool.w));
		}
		float slope = 0.5 + 0.5 * way.y;
		ALBEDO *= mix(vec3(1.0), gate_color.rgb, gate_stain * smoothstep(0.0, 0.8, spill) * slope);
		EMISSION += gate_color.rgb * gate_color.a * spill * spill * slope * (0.75 + 0.5 * mottle);
	}
	if (edge > 0.5 && lost_m > 0.0) {
		float deep = clamp((0.15 - world_at.y + 0.5 * (mottle - 0.5)) / lost_m, 0.0, 1.0);
		float lost = smoothstep(0.25, 1.0, deep);
		ALBEDO *= mix(1.0, 0.6, smoothstep(0.0, 0.5, deep)) * (1.0 - lost);
		EMISSION = mix(EMISSION, backdrop.rgb, lost);
		SPECULAR = 0.5 * (1.0 - lost);
	}
}
