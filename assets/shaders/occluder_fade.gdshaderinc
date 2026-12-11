// Shared by occluder_fade.gdshader and occluder_fade_overlay.gdshader (slice 295).
// A see-through cut-out around the thing the player controls: only what stands between the camera and that
// point (nearer the camera by more than `margin`, and within `radius` of the camera's line through it)
// is cut away, as a dither so there is no transparency sorting. Mirrors OccluderFade.amount() in GDScript.
global uniform vec3 oos_fade_target;
global uniform vec3 oos_fade_axis;
// x strength 0..1, y radius m, z margin m.
global uniform vec3 oos_fade_params;

bool oos_fade_cut(vec3 world, vec2 frag) {
	if (oos_fade_params.x <= 0.0) {
		return false;
	}
	vec3 rel = world - oos_fade_target;
	float along = dot(rel, oos_fade_axis);
	float lateral = length(rel - oos_fade_axis * along);
	float inside = 1.0 - smoothstep(oos_fade_params.y * 0.55, oos_fade_params.y, lateral);
	float front = smoothstep(oos_fade_params.z, oos_fade_params.z + 1.5, along);
	float amount = inside * front * oos_fade_params.x * 0.92;
	float noise = fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715))));
	return amount > noise;
}
