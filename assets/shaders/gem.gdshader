shader_type canvas_item;
render_mode unshaded;

// A cut gem. Faceted stones are a solid bounded by flat planes, and light is followed through it.
// Domed stones are a smooth half egg with their pattern under the surface.
// Space: x right, y up, z toward the viewer. The outline is about 1 unit from the middle.
const int MOST = 80;
uniform vec4 planes[MOST];
uniform int count = 0;
uniform bool dome = false;
uniform vec3 radii = vec3(0.8, 1.0, 0.6);
uniform int inside = 0; // 0 plain, 1 bands of color, 2 color change, 3 melon, 4 flame, 5 fern, 6 wave, 7 rings, 8 star, 9 band, 10 fire, 11 rose
uniform vec3 tint_a : source_color = vec3(0.8, 0.1, 0.2);
uniform vec3 tint_b : source_color = vec3(0.8, 0.1, 0.2);
uniform vec3 tint_c : source_color = vec3(0.8, 0.1, 0.2);
uniform mat3 turn;
uniform float change = 0.0;
uniform float polish : hint_range(0.0, 1.0) = 1.0;
uniform float rough : hint_range(0.0, 1.0) = 0.0;
uniform float extent = 1.2;
// How much of its own color a stone shows where little light comes back.
uniform float own_glow : hint_range(0.0, 1.0) = 0.3;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 1.7) * 0.15;
}

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

float lamp(vec3 d, vec3 to, float wide, float soft) {
	return smoothstep(wide - soft, wide + soft, dot(d, normalize(to)));
}

// The room the gem sits in: a dim floor, a soft sky and a few bright windows.
float room(vec3 d) {
	float glow = 0.1 + 0.34 * smoothstep(-0.3, 1.0, d.z) + 0.16 * smoothstep(-0.2, 0.9, d.y);
	glow += 1.25 * lamp(d, vec3(-0.55, 0.7, 0.75), 0.93, 0.04);
	glow += 0.8 * lamp(d, vec3(0.8, 0.25, 0.7), 0.95, 0.03);
	glow += 0.7 * lamp(d, vec3(0.2, -0.85, 0.55), 0.95, 0.03);
	glow += 0.55 * lamp(d, vec3(-0.9, -0.3, 0.45), 0.96, 0.025);
	glow += 0.6 * lamp(d, vec3(0.45, 0.85, 0.3), 0.96, 0.025);
	// The viewer's own shadow gives the dark facets their contrast.
	glow *= 1.0 - 0.55 * lamp(d, vec3(0.05, -0.02, 1.0), 0.965, 0.03);
	return glow;
}

float edge_gap(vec3 q) {
	float gap = 9.0;
	for (int i = 0; i < count; i++) {
		if (abs(planes[i].z) < 0.01) {
			gap = min(gap, planes[i].w - dot(planes[i].xyz, q));
		}
	}
	return gap;
}

vec3 body(vec3 q) {
	if (inside == 1) {
		vec3 low = mix(tint_c, tint_b, smoothstep(-0.62, -0.2, q.y));
		return mix(low, tint_a, smoothstep(-0.05, 0.55, q.y));
	}
	if (inside == 2) {
		return mix(tint_a, tint_b, smoothstep(-0.28, 0.28, q.x + change));
	}
	if (inside == 3) {
		float gap = edge_gap(q);
		vec3 inner = mix(tint_c, tint_b, smoothstep(0.24, 0.32, gap));
		return mix(tint_a, inner, smoothstep(0.13, 0.19, gap));
	}
	return tint_a;
}

float line(float gap, float wide) {
	return exp(-gap * gap / (wide * wide));
}

float fern(vec2 p, vec2 from, float lean, float size) {
	p = (p - from) / size;
	float bend = lean * p.y * p.y;
	float x = p.x - bend;
	float up = clamp(p.y, 0.0, 1.0);
	float in_leaf = step(0.0, p.y) * step(p.y, 1.0);
	float reach = 0.42 * (1.0 - up) * smoothstep(0.0, 0.16, up);
	float stem = line(x, 0.022);
	float side = abs(x);
	float cell = fract((p.y - side * 0.85) * 8.0) - 0.5;
	float twig = line(cell, 0.17) * step(side, reach);
	float small_cell = fract((p.y + side * 1.1) * 26.0) - 0.5;
	float fuzz = line(small_cell, 0.3) * line(cell, 0.34) * step(side, reach) * 0.5;
	return in_leaf * clamp(stem + twig + fuzz, 0.0, 1.0);
}

// What is drawn inside the stone, on its middle plane. The alpha is how solid it is.
vec4 inner_picture(vec3 q) {
	vec2 p = q.xy;
	if (inside == 4) {
		float y = p.y - 0.08;
		float up = clamp((y + 0.5) / 0.95, 0.0, 1.0);
		float bend = 0.13 * sin(y * 8.5 - change * 1.4) * (0.4 + up);
		float wide = 0.2 * sin(3.1416 * pow(up, 0.75)) + 0.012;
		float reach = abs(p.x - bend) / wide;
		float tail = 0.09 * sin(3.1416 * clamp((y + 0.35) / 0.6, 0.0, 1.0)) + 0.004;
		float second = abs(p.x - 0.17 - 0.1 * sin(y * 9.0 + 2.2 + change)) / tail;
		float inside_y = smoothstep(-0.52, -0.4, y) * (1.0 - smoothstep(0.3, 0.5, y));
		float heat = max(1.0 - smoothstep(0.1, 1.15, reach), 0.75 * (1.0 - smoothstep(0.1, 1.2, second))) * inside_y;
		float halo = exp(-dot(p * vec2(2.6, 1.7), p * vec2(2.6, 1.7)));
		return vec4(mix(tint_b, tint_c, smoothstep(0.25, 0.8, heat)), max(heat, halo * 0.6));
	}
	if (inside == 5) {
		float leaf = max(fern(p, vec2(-0.2, -0.72), 0.36, 1.32), fern(vec2(-p.x, p.y), vec2(-0.12, -0.74), 0.45, 0.78));
		leaf = max(leaf, fern(vec2(-p.x, p.y), vec2(0.22, -0.56), 0.5, 0.62));
		float glow = exp(-dot(p - vec2(0.05, -0.12), p - vec2(0.05, -0.12)) * 5.0);
		return vec4(mix(tint_b, vec3(1.0), leaf), max(leaf * 0.88, glow * 0.62));
	}
	if (inside == 6) {
		vec2 r = p - vec2(0.2, 0.1);
		float a = atan(r.y, r.x) + 3.1416;
		float rags = 0.6 + 0.6 * fbm(p * 8.0);
		// The crest curls over from the left and thins toward its tip.
		float curl = length(r) - (0.12 + 0.05 * a);
		float wide = 0.02 + 0.014 * a;
		float crest = line(curl, wide) * smoothstep(0.2, 1.4, a);
		float inner = line(curl + 0.1, 0.018) * smoothstep(1.2, 2.6, a) * 0.7;
		float top = -0.2 - 0.17 * sin(p.x * 3.2 + 0.9);
		float low = -0.46 + 0.09 * sin(p.x * 4.2 + 0.4);
		float foam = max(max(crest, inner), max(line(p.y - top, 0.05), line(p.y - low, 0.04) * 0.85)) * rags * 1.35;
		foam = max(foam, 0.5 * line(p.y - top + 0.11, 0.018));
		float sea = max(1.0 - smoothstep(-0.05, 0.02, p.y - top), (1.0 - smoothstep(-0.04, 0.03, curl)) * smoothstep(0.5, 1.6, a) * 0.6);
		foam = clamp(foam, 0.0, 1.0);
		vec3 water = mix(tint_b, tint_a, smoothstep(-0.7, 0.1, p.y) * 0.6);
		return vec4(mix(water, tint_c, foam), max(foam * 0.95, sea * 0.72));
	}
	if (inside == 11) {
		float r = length(p);
		float ring = log(max(r, 0.02) / 0.95) * -2.1;
		float tier = floor(ring);
		float turnings = atan(p.y, p.x) / 6.2832 * 8.0 + ring * 0.75;
		float petal = fract(turnings);
		float shade = 0.5 + 0.75 * petal * (1.0 - 0.25 * fract(ring)) + 0.3 * smoothstep(0.93, 1.0, petal) - 0.09 * tier;
		vec3 rose = mix(tint_b, tint_a, clamp(shade, 0.0, 1.0));
		rose = mix(rose, tint_c, smoothstep(0.95, 1.3, shade));
		return vec4(rose, 0.72 * (1.0 - smoothstep(0.6, 0.86, r)));
	}
	if (inside == 7) {
		vec2 w = mat2(vec2(0.966, 0.259), vec2(-0.259, 0.966)) * p;
		float r = length(w * vec2(1.0, 2.35));
		float rings = 0.0;
		float gold = 0.0;
		for (int i = 0; i < 5; i++) {
			float ring = line(r - (0.12 + 0.15 * float(i)), 0.018) + 0.35 * line(r - (0.12 + 0.15 * float(i)), 0.05);
			rings += ring;
			gold += i % 2 == 0 ? ring : 0.0;
		}
		return vec4(mix(tint_b, tint_c, clamp(gold, 0.0, 1.0)), clamp(rings, 0.0, 1.0));
	}
	return vec4(0.0);
}

vec4 faceted(vec3 ro, vec3 rd, mat3 back) {
	float near = -1e6;
	float far = 1e6;
	vec3 n = vec3(0.0, 0.0, 1.0);
	for (int i = 0; i < count; i++) {
		float d = dot(planes[i].xyz, rd);
		float gap = planes[i].w - dot(planes[i].xyz, ro);
		if (d < -1e-5) {
			if (gap / d > near) {
				near = gap / d;
				n = planes[i].xyz;
			}
		} else if (d > 1e-5) {
			far = min(far, gap / d);
		} else if (gap < 0.0) {
			return vec4(0.0);
		}
	}
	if (near >= far) {
		return vec4(0.0);
	}
	vec3 entry = ro + rd * near;
	vec3 shine_way = back * reflect(rd, n);
	float glare = 0.05 + 0.95 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);
	float shine = room(shine_way);
	vec3 way = refract(rd, n, 1.0 / 1.75);
	vec3 at = entry;
	vec3 color = vec3(0.0);
	float left = 1.0;
	float path = 0.0;
	float relief = 1.0;
	vec3 seen = body(entry + way * 0.3);
	for (int step_no = 0; step_no < 4; step_no++) {
		float go = 1e6;
		vec3 wall = vec3(0.0, 0.0, 1.0);
		for (int i = 0; i < count; i++) {
			float d = dot(planes[i].xyz, way);
			if (d > 1e-5) {
				float t = (planes[i].w - dot(planes[i].xyz, at)) / d;
				if (t < go) {
					go = t;
					wall = planes[i].xyz;
				}
			}
		}
		at += way * max(go, 0.0);
		path += go;
		if (step_no < 2) {
			relief += (step_no == 0 ? 0.55 : 0.3) * dot(wall, vec3(-0.75, 0.6, 0.0));
		}
		vec3 out_way = refract(way, -wall, 1.75);
		vec3 mirror = reflect(way, wall);
		vec3 deep = pow(inside > 0 && inside < 4 ? seen : body(at), vec3(0.75 + 0.3 * path));
		if (dot(out_way, out_way) > 0.01) {
			float keep = 0.12 + 0.88 * pow(1.0 - max(dot(out_way, wall), 0.0), 5.0);
			vec3 spread = back * out_way;
			// White light spreads into a little color as it leaves.
			vec3 lit = vec3(room(normalize(spread + vec3(0.035, 0.02, 0.0))), room(spread), room(normalize(spread - vec3(0.035, 0.02, 0.0))));
			color += left * (1.0 - keep) * lit * deep * 1.55;
			left *= keep;
		}
		if (left < 0.04) {
			break;
		}
		way = mirror;
	}
	color += left * 0.5 * seen;
	color = max(color, seen * own_glow * relief * (0.8 + 0.35 * dot(back * n, vec3(-0.4, 0.6, 0.6))));
	// Bright spots go toward white, like sparkles.
	float top = max(color.r, max(color.g, color.b));
	color = mix(color, vec3(top), smoothstep(1.0, 1.9, top) * 0.8);
	vec3 flat_way = refract(rd, n, 1.0 / 1.5);
	vec3 middle = entry + flat_way * max(entry.z, 0.0) / max(-flat_way.z, 0.2);
	vec4 drawn = inner_picture(middle);
	color = mix(color, drawn.rgb * (0.85 + 0.25 * shine), drawn.a * smoothstep(0.35, 0.8, n.z));
	color += shine * glare * 1.3 * vec3(1.0, 0.98, 0.95);
	// Before polishing, the facets are ground glass.
	vec3 facing = back * n;
	float grain = noise(entry.xy * 60.0) * 0.12;
	vec3 matte = mix(seen, vec3(0.93), 0.34) * (0.42 + 0.62 * max(dot(facing, normalize(vec3(-0.5, 0.65, 0.75))), 0.0) + grain);
	return vec4(mix(matte, color, polish), 1.0);
}

vec4 domed(vec3 ro, vec3 rd, mat3 back) {
	vec3 o = ro / radii;
	vec3 d = rd / radii;
	float a = dot(d, d);
	float b = dot(o, d);
	float h = b * b - a * (dot(o, o) - 1.0);
	if (h < 0.0) {
		return vec4(0.0);
	}
	vec3 q = ro + rd * (-b - sqrt(h)) / a;
	vec3 u = q / radii;
	vec3 n = normalize(u / radii);
	if (rough > 0.0) {
		n = normalize(n + rough * 1.3 * (vec3(noise(q.xy * 9.0), noise(q.yx * 9.0 + 5.0), 0.5) - 0.5));
	}
	vec3 face = back * n;
	// The pattern sits where the dome faces the lamp, so it slides as the stone turns.
	vec3 lamp_way = transpose(back) * normalize(vec3(-0.12, 0.2, 1.0));
	vec2 spot = normalize(lamp_way * radii).xy;
	vec2 g = u.xy;
	float rim = 1.0 - max(face.z, 0.0);
	vec3 color = mix(tint_a, tint_b, 1.0 - smoothstep(-0.75, 0.75, g.y + 0.35 * g.x));
	color *= 1.0 - 0.55 * smoothstep(0.35, 1.0, rim);
	// Light gathers at the far side from the lamp.
	color += tint_a * 0.55 * smoothstep(0.55, 1.0, length(g)) * smoothstep(0.1, 0.9, dot(normalize(g + 1e-4), normalize(vec2(0.55, -0.8))));
	if (inside == 8) {
		float silk = fbm(vec2(atan(g.y - spot.y, g.x - spot.x) * 9.0, length(g - spot) * 1.5));
		color *= 0.85 + 0.35 * silk;
		vec2 r = g - spot;
		float star = 0.0;
		for (int i = 0; i < 3; i++) {
			float way = 0.12 + float(i) * 1.0472;
			vec2 along = vec2(sin(way), cos(way));
			float off = dot(r, vec2(along.y, -along.x)) + 0.1 * dot(r, along) * dot(r, along) * sin(way * 2.0);
			float fade = 1.0 - smoothstep(0.35, 1.15, length(r));
			star += (line(off, 0.018 + 0.012 * (1.0 - fade)) + 0.45 * line(off, 0.06)) * fade;
		}
		star += 1.3 * exp(-dot(r, r) * 90.0);
		color = mix(color, tint_c, clamp(star, 0.0, 1.0));
	} else if (inside == 9) {
		float silk = fbm(vec2(g.x * 2.0 + g.y * 0.5, g.y * 34.0));
		color *= 0.78 + 0.45 * silk;
		float off = g.x - spot.x * 1.5 - 0.1 * (1.0 - g.y * g.y) * sign(spot.x) * abs(spot.x);
		float fade = 1.0 - smoothstep(0.82, 1.0, abs(g.y));
		color = mix(color, mix(tint_a, tint_c, 0.6), 0.55 * (1.0 - smoothstep(-0.5, 0.05, off)));
		color = mix(color, tint_c, clamp(line(off, 0.045) + 0.55 * line(off, 0.13), 0.0, 1.0) * fade);
	} else if (inside == 10) {
		// Long slanted flames of color that shift as the stone turns.
		vec2 w = vec2(g.x * 0.75 + g.y * 0.6, g.y * 1.9 - g.x * 1.0);
		w += 0.5 * vec2(noise(g * 2.2 + 3.0), noise(g * 2.2 + 11.0));
		float flame = noise(w * 1.9 + 4.0) * 0.72 + noise(w * 4.0 + 1.0) * 0.28;
		float lit = smoothstep(0.4, 0.6, flame);
		float shift = noise(w * 0.8 + 31.0) * 1.15 + dot(spot, vec2(0.7, 0.5)) + 0.08 * change;
		vec3 fire = 0.12 + 0.88 * smoothstep(0.0, 0.9, hue(shift));
		color = mix(color, fire * (0.55 + 0.8 * flame), lit * (1.0 - 0.6 * smoothstep(0.75, 1.0, length(g))));
	}
	vec3 matte = mix(tint_a, vec3(0.9), 0.32) * (0.4 + 0.65 * max(dot(face, normalize(vec3(-0.5, 0.65, 0.75))), 0.0) + 0.14 * noise(q.xy * 55.0));
	// A window's reflection, and the bright rim of the polished surface.
	vec2 w = (face.xy - vec2(-0.42, 0.52)) * mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
	float window = 1.0 - smoothstep(0.1, 0.34, length(w * vec2(1.0, 2.1)));
	color += window * 0.5 + 0.3 * pow(rim, 4.0);
	return vec4(mix(matte, color, polish), 1.0);
}

void fragment() {
	vec2 step_x = dFdx(UV);
	vec2 step_y = dFdy(UV);
	vec4 sum = vec4(0.0);
	mat3 back = turn;
	mat3 into = transpose(turn);
	for (int i = 0; i < 4; i++) {
		vec2 jitter = vec2(i % 2 == 0 ? -0.35 : 0.35, i < 2 ? -0.35 : 0.35) + vec2(i < 2 ? 0.17 : -0.17, i % 2 == 0 ? -0.17 : 0.17);
		vec2 uv = UV + step_x * jitter.x + step_y * jitter.y;
		vec2 p = (uv * 2.0 - 1.0) * vec2(extent, -extent);
		vec3 ro = into * vec3(p, 4.0);
		vec3 rd = into * vec3(0.0, 0.0, -1.0);
		vec4 one = dome ? domed(ro, rd, back) : faceted(ro, rd, back);
		sum += vec4(min(one.rgb, vec3(1.0)) * one.a, one.a);
	}
	COLOR = vec4(sum.rgb / max(sum.a, 0.001), sum.a / 4.0 * COLOR.a);
}
