shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;
// The inked comic look: outlines, three flat bands of light, hatching in the shade.
// It stands in for cute_post while a comic place is on screen (ComicLook swaps them).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
/// How much of the whole look is mixed in.
uniform float amount : hint_range(0.0, 1.0) = 1.0;
/// Opposite pairs of depth taps round each pixel: 4 for smooth lines, 2 on Light.
uniform int depth_pairs : hint_range(2, 4) = 2;
/// How much the hatch lines darken the shadow band. Only Full sets it.
uniform float hatch : hint_range(0.0, 1.0) = 0.0;
/// Strength of the dots in the mid band and the sky. Only Full sets it.
uniform float halftone : hint_range(0.0, 0.2) = 0.0;

const vec3 INK = vec3(0.0103, 0.0060, 0.0194); // #1A1226
// Brightest-channel steps between the bands, and the bands themselves, as seen (not linear).
const float SHADOW_TO_MID = 0.52;
const float MID_TO_LIGHT = 0.76;
const float SOFT = 0.018;
const float BAND_LOW = 0.52;
const float BAND_MID = 0.68;
const float BAND_HIGH = 0.96;
const float SATURATION = 1.12;
// Depth steps in metres where a silhouette starts and is full.
const float STEP_FROM_M = 0.14;
const float STEP_FULL_M = 0.24;
const float HATCH_EVERY_M = 0.25;
const float HATCH_WIDE_M = 0.06;
const float DOT_PX = 6.0;
// Off every axis, so the lines slant on the ground and on walls that face either way.
const vec3 HATCH_ALONG = vec3(0.80, 0.55, -0.24);
const vec2 RING[4] = {vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.7071, 0.7071), vec2(0.7071, -0.7071)};

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float luminance(vec3 color) {
	return dot(color, vec3(0.2126, 0.7152, 0.0722));
}

vec3 view_at(vec2 uv, float raw, mat4 inverse_projection) {
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return view.xyz / view.w;
}

float depth_at(vec2 uv, mat4 inverse_projection) {
	return -view_at(uv, textureLod(depth_tex, uv, 0.0).x, inverse_projection).z;
}

// A stored normal of no length gives zero, and then draws no crease.
vec3 normal_at(vec2 uv) {
	vec3 normal = textureLod(normal_tex, uv, 0.0).xyz * 2.0 - 1.0;
	float size = length(normal);
	return size < 0.1 ? vec3(0.0) : normal / size;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 pixel = 1.0 / VIEWPORT_SIZE;
	vec3 plain = textureLod(screen_tex, uv, 0.0).rgb;
	float raw = textureLod(depth_tex, uv, 0.0).x;
	bool sky = raw < 0.000001;
	vec3 view = view_at(uv, raw, INV_PROJECTION_MATRIX);
	float value = max(plain.r, max(plain.g, plain.b));
	float seen = pow(max(value, 0.0), 1.0 / 2.2);

	// Bands: only the brightness steps, so a colour keeps its hue. What is near black stays so.
	float to_mid = smoothstep(SHADOW_TO_MID - SOFT, SHADOW_TO_MID + SOFT, seen);
	float to_light = smoothstep(MID_TO_LIGHT - SOFT, MID_TO_LIGHT + SOFT, seen);
	float band = mix(mix(min(BAND_LOW, seen * 1.5), BAND_MID, to_mid), BAND_HIGH, to_light);
	vec3 color = plain * pow(band, 2.2) / max(value, 0.0001);
	color = max(mix(vec3(luminance(color)), color, SATURATION), vec3(0.0));

	// Lamps and readouts keep their own light.
	float low = min(plain.r, min(plain.g, plain.b));
	float cyan = step(plain.r, min(plain.g, plain.b) * 0.8)
		* smoothstep(0.35, 0.6, (value - low) / max(value, 0.0001)) * smoothstep(0.6, 0.8, value);
	float skip = max(smoothstep(0.85, 0.95, luminance(plain)), cyan);

	if (sky) {
		// The sky shader has its own flat bands.
		color = plain;
		skip = 0.0;
	}
	if (halftone > 0.0) {
		vec2 cell = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy / DOT_PX;
		float dot_in = 1.0 - smoothstep(0.22, 0.38, length(fract(cell) - 0.5));
		float where = sky ? 1.0 : to_mid * (1.0 - to_light);
		color *= 1.0 - halftone * dot_in * where;
	}
	if (hatch > 0.0 && !sky) {
		// Drawn on the world, not on the screen, so the lines stay put as the camera moves.
		float along = dot((INV_VIEW_MATRIX * vec4(view, 1.0)).xyz, HATCH_ALONG);
		float from_line = abs(fract(along / HATCH_EVERY_M) - 0.5) * HATCH_EVERY_M;
		float pixel_m = abs(INV_PROJECTION_MATRIX[1][1]) * 2.0 * pixel.y;
		float line = 1.0 - smoothstep(HATCH_WIDE_M * 0.5 - pixel_m * 0.5, HATCH_WIDE_M * 0.5 + pixel_m * 0.5, from_line);
		color *= 1.0 - hatch * line * (1.0 - to_mid);
	}
	color = mix(color, plain, skip);

	// Ink. A flat face has no bend in depth between opposite taps, whatever its slope,
	// so only steps show. The share of pairs that cross the step softens the line's edge.
	float wide = max(1.0, round(VIEWPORT_SIZE.y / 540.0));
	float here = -view.z;
	float crossed = 0.0;
	for (int i = 0; i < depth_pairs; i++) {
		// Never half a pixel: a tap between two pixels picks either, and the line would flicker.
		vec2 off = RING[i] * pixel * wide * 0.8;
		float before = depth_at(uv - off, INV_PROJECTION_MATRIX);
		float after = depth_at(uv + off, INV_PROJECTION_MATRIX);
		float bend = abs(before + after - 2.0 * here);
		// A smoothed pixel sits halfway down the step and has no bend: ask the pixels past it.
		float step_m = abs(after - before);
		if (bend < STEP_FULL_M && step_m > STEP_FROM_M) {
			float past = depth_at(uv + off * 2.0, INV_PROJECTION_MATRIX) - depth_at(uv - off * 2.0, INV_PROJECTION_MATRIX);
			bend = max(bend, abs(2.0 * (after - before) - past));
		}
		crossed += smoothstep(STEP_FROM_M, STEP_FULL_M, bend);
	}
	float edge = smoothstep(0.0, 0.6, crossed / float(depth_pairs));
	if (!sky) {
		vec3 normal = normal_at(uv);
		float crease = 0.0;
		for (int i = 0; i < 2; i++) {
			// A crease has a flat face behind it. Detail a pixel or two wide does not, and gets no line.
			vec2 off = RING[i] * pixel * max(1.0, floor(wide * 0.5));
			vec3 next = normal_at(uv + off);
			float flat_behind = step(0.9, dot(normal, normal_at(uv - off))) * step(0.9, dot(normal, normal_at(uv - off * 2.0)));
			if (dot(next, next) > 0.5) {
				crease = max(crease, flat_behind * smoothstep(0.35, 0.6, 1.0 - dot(normal, next)));
			}
		}
		edge = max(edge, crease * 0.85);
	}
	color = mix(color, INK, edge);
	ALBEDO = mix(plain, color, amount);
	ALPHA = 1.0;
}
