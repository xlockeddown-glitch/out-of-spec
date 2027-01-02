shader_type spatial;
// The little things of a level-up firework. They carry their own soft light, so they read
// the same at noon, at night and in a cave, and they cast and take no shadow.
render_mode unshaded, shadows_disabled, fog_disabled;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 tint = to_linear(clamp(COLOR.rgb, 0.0, 1.0));
	float from_sun = dot(normal, normalize(vec3(-0.45, 0.75, 0.5)));
	float lit = mix(0.5, 1.0, smoothstep(-0.35, 0.55, from_sun));
	float shine = smoothstep(0.93, 0.99, from_sun) * 0.25;
	ALBEDO = tint * lit + vec3(shine);
}
