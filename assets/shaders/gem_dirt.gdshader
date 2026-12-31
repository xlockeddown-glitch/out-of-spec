shader_type canvas_item;
render_mode unshaded;

// Dried mud over a stone's picture. The mask is 1 where the dirt still is.
uniform sampler2D mask : filter_linear, repeat_disable;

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

float thick(vec2 uv) {
	float ragged = noise(uv * 14.0) * 0.3 + noise(uv * 31.0) * 0.16;
	return texture(mask, uv).r * 1.25 - ragged * 0.72;
}

void fragment() {
	float here = thick(UV);
	float lumps = noise(UV * 9.0) * 0.6 + noise(UV * 24.0) * 0.4;
	vec2 slope = vec2(thick(UV + vec2(0.012, 0.0)) - here, thick(UV + vec2(0.0, 0.012)) - here);
	vec3 mud = mix(vec3(0.47, 0.25, 0.14), vec3(0.79, 0.49, 0.29), lumps);
	mud *= 1.0 + clamp(dot(slope, vec2(1.6, 2.1)), -0.35, 0.4);
	mud = mix(mud, vec3(0.93, 0.68, 0.45), smoothstep(0.74, 0.9, noise(UV * 52.0)) * 0.5);
	COLOR = vec4(mud, texture(TEXTURE, UV).a * smoothstep(0.16, 0.26, here));
}
