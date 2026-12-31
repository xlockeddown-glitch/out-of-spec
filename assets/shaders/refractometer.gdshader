shader_type canvas_item;
render_mode unshaded;

// All distances, including the edge, are in the control's local coordinates.
uniform vec2 half_size;
uniform float edge_y;
uniform float depth;
uniform bool strip;
uniform bool filled;

vec3 brass(vec2 p, float rim) {
	float angle = atan(p.y, p.x + 0.0001);
	float gleam = sin(3.0 * angle - 0.5) * 0.32 + cos(5.0 * angle) * 0.19;
	float bevel = sin(6.283185 * rim - 0.85);
	float light = 0.51 + gleam + 0.27 * bevel - 0.12 * p.y / half_size.y;
	vec3 metal = mix(vec3(0.37, 0.17, 0.08), vec3(1.0, 0.72, 0.29), smoothstep(-0.2, 0.75, light));
	metal = mix(metal, vec3(1.0, 0.94, 0.69), smoothstep(0.64, 1.15, light));
	// Two burnished lips and a dark groove at the glass.
	metal += vec3(0.25, 0.22, 0.16) * (1.0 - smoothstep(0.01, 0.075, abs(rim - 0.8)));
	metal *= 0.52 + 0.48 * smoothstep(0.03, 0.13, abs(rim - 0.23));
	return mix(vec3(0.16, 0.08, 0.07), metal, 1.0 - smoothstep(0.89, 0.95, rim));
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * half_size;
	vec2 q = abs(p) - half_size + 12.0;
	float outer = strip ? length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 12.0 : length(p) - half_size.x;
	float rim = (outer + depth) / depth;
	float shade = strip ? smoothstep(-40.0, -4.0, outer) : pow(length(p) / half_size.x, 3.0);
	float y = p.y + half_size.y - edge_y;
	float glow = filled ? exp(-abs(y) * 0.021) : 0.0;
	vec3 dark = vec3(0.025, 0.16, 0.235) + glow * vec3(0.0, 0.22, 0.21);
	vec3 bright = mix(vec3(0.52, 0.9, 0.88), vec3(1.0, 0.985, 0.8), glow);
	float bloom = 1.0 - smoothstep(0.0, 0.94, length(p / half_size - vec2(-0.38, 0.44)));
	bright += vec3(0.32, 0.13, 0.06) * bloom;
	vec3 glass = (filled && y >= 0.0 ? bright : dark) * (1.0 - 0.37 * shade);
	if (filled) {
		// The discontinuity stays exactly at zero. Only the tint falls off.
		vec3 fringe = y < 0.0 ? vec3(0.19, 0.48, 0.94) : vec3(1.0, 0.66, 0.25);
		glass = mix(glass, fringe, 0.9 * (1.0 - smoothstep(0.25, 2.4, abs(y))));
	}
	// A reflection from the top left, confined to the curved edge of the lens.
	vec2 direction = p / max(length(p), 0.001);
	float reflection = smoothstep(0.79, 1.0, dot(direction, vec2(-0.73, -0.68)));
	float arc = 1.0 - smoothstep(0.0, 5.0, abs(outer + depth + 8.0));
	glass += vec3(0.21, 0.26, 0.24) * reflection * arc * (strip ? 0.0 : 1.0);
	float aa = max(fwidth(outer) * 0.55, 0.5);
	vec3 surface = mix(glass, brass(p, rim), smoothstep(-aa, aa, outer + depth));
	COLOR = vec4(surface, 1.0 - smoothstep(-aa, aa, outer));
}
