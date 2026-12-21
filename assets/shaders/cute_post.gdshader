shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform float tilt_shift : hint_range(0.0, 1.0) = 1.0;
uniform float outline : hint_range(0.0, 1.0) = 1.0;
uniform float toon : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float luminance(vec3 color) {
	return dot(color, vec3(0.2126, 0.7152, 0.0722));
}

float linear_depth(vec2 uv, float depth, mat4 inverse_projection) {
	// Forward+ uses reversed Z and NDC depth in [0, 1].
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return -view.z / view.w;
}

vec3 read_normal(vec2 uv) {
	return normalize(textureLod(normal_tex, uv, 0.0).xyz * 2.0 - 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 pixel = 1.0 / VIEWPORT_SIZE;
	vec2 offsets[4] = {vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0)};
	vec3 color = textureLod(screen_tex, uv, 0.0).rgb;
	float local_max = luminance(color);
	float blur = smoothstep(0.62, 1.0, abs(uv.y - 0.5) * 2.0) * 2.0 * tilt_shift;
	vec3 blurred = color;
	for (int i = 0; i < 4; i++) {
		blurred += textureLod(screen_tex, uv + offsets[i] * pixel * blur, 0.0).rgb;
		local_max = max(local_max, luminance(textureLod(screen_tex, uv + offsets[i] * pixel * 4.0, 0.0).rgb));
	}
	color = blurred * 0.2;
	float L = luminance(color);
	// Bands relative to the neighbourhood's brightest pixel; darkest is 30% of lit.
	float level = L / max(local_max, 0.0001);
	float band = 0.30 + 0.35 * smoothstep(0.625, 0.705, level)
		+ 0.35 * smoothstep(0.85, 0.93, level);
	float newL = min(band * local_max, max(L, local_max * 0.3));
	vec3 graded = color * newL / max(L, 0.0001);
	graded *= mix(vec3(1.0), vec3(1.03, 1.0, 0.96), clamp(newL, 0.0, 1.0));
	// Leave emissive glow (bright or saturated cyan) ungraded.
	float mx = max(color.r, max(color.g, color.b));
	float sat = (mx - min(color.r, min(color.g, color.b))) / max(mx, 0.0001);
	float cyan = step(color.r, min(color.g, color.b) * 0.8) * smoothstep(0.35, 0.6, sat);
	float skip = max(smoothstep(0.85, 0.95, L), cyan);
	color = mix(color, graded, 0.35 * toon * (1.0 - skip));

	float raw_depth = textureLod(depth_tex, uv, 0.0).x;
	if (raw_depth > 0.000001 && outline > 0.0) {
		float depth = linear_depth(uv, raw_depth, INV_PROJECTION_MATRIX);
		vec3 normal = read_normal(uv);
		// Scale by the visible world units per pixel in the orthographic view.
		float pixel_world = abs(INV_PROJECTION_MATRIX[1][1]) * 2.0 * pixel.y;
		bool ground = (INV_VIEW_MATRIX * vec4(normal, 0.0)).y > 0.8;
		float edge = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 neighbor = uv + offsets[i] * pixel * 1.5;
			float raw_neighbor = textureLod(depth_tex, neighbor, 0.0).x;
			float neighbor_depth = linear_depth(neighbor, raw_neighbor, INV_PROJECTION_MATRIX);
			float depth_edge = smoothstep(pixel_world * 10.0, pixel_world * 16.0, abs(depth - neighbor_depth));
			float normal_edge = 0.0;
			bool both_ground = false;
			if (raw_neighbor > 0.000001) {
				vec3 neighbor_normal = read_normal(neighbor);
				both_ground = ground && (INV_VIEW_MATRIX * vec4(neighbor_normal, 0.0)).y > 0.8;
				normal_edge = smoothstep(0.85, 1.1, 1.0 - dot(normal, neighbor_normal));
			}
			// Ground and tile seams never get an outline.
			if (!both_ground) {
				edge = max(edge, max(depth_edge, normal_edge));
			}
		}
		color = mix(color, vec3(0.0423, 0.0203, 0.0648), edge * 0.35 * outline);
	}
	ALBEDO = max(color, vec3(0.0));
	ALPHA = 1.0;
}
