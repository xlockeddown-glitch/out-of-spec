shader_type spatial;
// The walls people built in the crawls (CrawlWalls). They keep their mesh's soft normals, and the light is painted
// on as cute_rock.gdshader paints the floor's, so round forms read in rooms with little light of their own.

uniform float gain = 1.6;
uniform vec4 dust : source_color = vec4(0.62, 0.42, 0.30, 1.0);
uniform float dusty = 0.5;

varying vec3 world_at;
varying vec3 world_way;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

float lump(vec3 p) {
	return (noise2(p.xy + p.z * 0.7) + noise2(p.yz + 3.0 + p.x * 0.7) + noise2(p.zx + 9.0 + p.y * 0.7)) / 3.0;
}

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_way = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 way = normalize(world_way);
	vec3 skin = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	if (COLOR.a < 0.5) {
		// Rock that grew over the metal: lumps in the light, mottled, with a paler vein here and there.
		vec3 p = world_at * 2.3;
		float a = lump(p);
		way = normalize(way + (vec3(lump(p + vec3(0.3, 0.0, 0.0)), lump(p + vec3(0.0, 0.3, 0.0)), lump(p + vec3(0.0, 0.0, 0.3))) - a) * -1.9);
		skin *= 0.72 + 0.56 * a;
	}
	// Dust lies in soft patches on what faces up. The grid of the noise is turned and bent, so it never shows.
	vec2 flat_at = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * world_at.xz;
	flat_at += 0.45 * vec2(sin(flat_at.y * 2.1), sin(flat_at.x * 1.7));
	float patchy = noise2(flat_at * 1.1) * 0.6 + noise2(flat_at.yx * 2.7 + 7.0) * 0.4;
	skin = mix(skin, dust.rgb, dusty * smoothstep(0.55, 0.95, way.y) * smoothstep(0.38, 0.85, patchy));
	float sun = dot(way, normalize(vec3(-0.25, 0.80, 0.55)));
	skin *= (0.42 + 0.78 * max(sun, 0.0)) * gain;
	// Darker at the foot, where the wall meets the floor.
	skin *= mix(0.6, 1.0, smoothstep(0.0, 0.32, world_at.y));
	ALBEDO = skin;
	ROUGHNESS = 0.82;
	SPECULAR = 0.3;
}
