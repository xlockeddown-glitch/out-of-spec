shader_type sky;
// Three flat bands and a flat sun. The bands follow the screen, because a camera with no
// perspective looks the same way at every pixel.

uniform vec3 top_color : source_color = vec3(0.95, 0.60, 0.10);
uniform vec3 middle_color : source_color = vec3(0.98, 0.72, 0.16);
uniform vec3 low_color : source_color = vec3(1.0, 0.84, 0.42);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.75);
uniform vec2 sun_at = vec2(0.80, 0.13);
uniform float sun_size = 0.07;

void sky() {
	vec3 color = SCREEN_UV.y < 0.18 ? top_color : (SCREEN_UV.y < 0.42 ? middle_color : low_color);
	if (!AT_CUBEMAP_PASS) {
		float aspect = FRAGCOORD.x * SCREEN_UV.y / max(FRAGCOORD.y * SCREEN_UV.x, 0.0001);
		vec2 off = (SCREEN_UV - sun_at) * vec2(aspect, 1.0);
		color = mix(sun_color, color, smoothstep(sun_size - 0.001, sun_size + 0.001, length(off)));
	}
	COLOR = color;
}
