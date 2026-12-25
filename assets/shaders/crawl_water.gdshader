shader_type spatial;
render_mode depth_draw_never;
// Water in the crawls (CrawlWater). COLOR.r: how deep it is, from the shore (0) to the middle (1); COLOR.a: how far
// inside its own edge a place lies, with the edge at about 0.27. Dark where it is deep, pale where it is thin, and slow soft light on top.

uniform vec3 shallow : source_color = vec3(0.44, 0.80, 0.80);
uniform vec3 mid : source_color = vec3(0.13, 0.50, 0.62);
uniform vec3 deep : source_color = vec3(0.04, 0.22, 0.36);

varying vec3 world_at;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Short bent crests that come and go, each at its own time.
float crests(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	float lit = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 n = vec2(float(i), float(j));
			vec2 own = hash2(cell + n);
			vec2 off = local - n - 0.25 - 0.5 * own;
			float far = length(off);
			float round_m = 0.26 + 0.16 * own.x;
			float bend = smoothstep(0.35, 1.0, dot(off / max(far, 0.001), normalize(vec2(-0.8 + own.y * 0.5, -0.7))));
			float now = 0.35 + 0.65 * (0.5 + 0.5 * sin(TIME * 0.6 + 6.2831 * own.y));
			lit = max(lit, (1.0 - smoothstep(0.0, 0.075, abs(far - round_m))) * bend * now);
		}
	}
	return lit;
}

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_at.xz;
	p += 0.12 * vec2(sin(p.y * 2.3 + TIME * 0.4), sin(p.x * 1.9 - TIME * 0.3));
	float d = COLOR.r;
	vec3 skin = mix(shallow, mid, smoothstep(0.02, 0.38, d));
	skin = mix(skin, deep, smoothstep(0.34, 0.95, d));
	skin += vec3(0.20, 0.34, 0.35) * crests(p * vec2(1.15, 1.15)) * mix(0.55, 1.0, smoothstep(0.1, 0.5, d));
	// The thin line where the water ends.
	float edge = smoothstep(0.22, 0.32, COLOR.a);
	skin = mix(vec3(0.62, 0.88, 0.86), skin, smoothstep(0.30, 0.50, COLOR.a));
	ALBEDO = skin;
	EMISSION = skin * 0.22;
	ALPHA = edge * mix(0.62, 0.95, smoothstep(0.0, 0.5, d));
	ROUGHNESS = 0.4;
	SPECULAR = 0.35;
}
