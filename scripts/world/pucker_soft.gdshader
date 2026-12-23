shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;

// Pucker Lake in the cute look: the shine on the still water, and the three trickles that feed it.
// UV.x is the meters in from the shine's edge (on a trickle -1 to 1 across it, UV.y the meters up it),
// UV2.x is 1 on a trickle, whose color is the vertices' own.
// Every number here is [PLACEHOLDER].
uniform vec4 shallow : source_color = vec4(0.85, 0.3, 0.1, 1.0);
uniform vec4 deep : source_color = vec4(0.62, 0.11, 0.06, 1.0);
uniform float foam = 0.5;
uniform float cloudy = 0.0;
// 0 holds everything still.
uniform float moving = 1.0;

varying vec2 spot;

float bumps(vec2 at) {
	return sin(at.x * 1.3 + 1.7 * sin(at.y * 0.8)) * sin(at.y * 1.5 + 1.4 * sin(at.x * 0.7));
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float now = TIME * moving;
	if (UV2.x > 0.5) {
		float down = UV.y + now * 0.35;
		float side = abs(UV.x + 0.18 * sin(UV.y * 3.1));
		float thread = smoothstep(0.55, 0.9, sin(down * 5.0 + UV.x * 2.0)) * (1.0 - smoothstep(0.2, 0.7, side));
		ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.97, 0.9), 0.38 * thread + 0.12 * smoothstep(0.55, 0.9, side));
		ALPHA = COLOR.a * (0.9 - 0.5 * smoothstep(0.75, 1.0, abs(UV.x)));
	} else {
		float inside = UV.x;
		vec2 drift = spot + vec2(now * 0.10, now * 0.06);
		float wobble = 0.05 * sin(spot.x * 3.1 + now * 0.5) + 0.04 * sin(spot.y * 4.3 - now * 0.4);
		float line = smoothstep(-0.02, 0.04, inside) * (1.0 - smoothstep(0.10, 0.19, inside + wobble));
		float second = smoothstep(0.30, 0.36, inside + wobble * 2.0) * (1.0 - smoothstep(0.39, 0.47, inside + wobble * 2.0)) * smoothstep(-0.2, 0.5, bumps(spot * 1.1));
		// Thin soft ripples in short arcs that come and go.
		float swell = sin(drift.y * 3.1 + 0.55 * sin(drift.x * 1.1 + now * 0.12) + 0.35 * sin(drift.x * 2.7 + drift.y));
		float arcs = smoothstep(0.15, 0.75, bumps(drift * vec2(0.9, 1.5) + vec2(4.0, now * 0.05)));
		float ripple = smoothstep(0.90, 0.985, swell) * arcs * smoothstep(0.3, 1.0, inside);
		// A glint is a small four-pointed star, one in each square of 2 m, that shows now and then.
		vec2 cell = floor(spot * 0.5);
		vec2 star = abs(fract(spot * 0.5) - 0.5 + 0.3 * vec2(sin(cell.x * 5.1 + cell.y * 2.3), sin(cell.y * 7.7 + cell.x * 3.9)));
		float twinkle = smoothstep(0.75, 1.0, sin(now * 0.8 + cell.x * 2.4 + cell.y * 4.1));
		float glint = (1.0 - smoothstep(0.02, 0.045, sqrt(star.x * star.y) + 0.35 * length(star))) * twinkle * smoothstep(0.6, 1.2, inside);
		float cloud = cloudy * smoothstep(-0.9, 1.1, bumps(drift * 0.7) + 0.35 * bumps(drift * 1.9 + 2.0));
		float dark = 0.55 * smoothstep(1.6, 5.5, inside);
		float light = max(max(line * foam, second * foam * 0.45), max(ripple * 0.24, max(glint * 0.8, cloud * 0.5)));
		float body = max(dark, 0.30 * (1.0 - smoothstep(0.1, 1.6, inside))) * smoothstep(-0.02, 0.04, inside);
		vec3 water = mix(shallow.rgb, deep.rgb, smoothstep(0.6, 4.0, inside));
		ALPHA = light + body * (1.0 - light);
		ALBEDO = mix(water, mix(shallow.rgb, vec3(1.0, 0.98, 0.93), 0.72), light / max(ALPHA, 0.001));
	}
	ROUGHNESS = 1.0;
}
