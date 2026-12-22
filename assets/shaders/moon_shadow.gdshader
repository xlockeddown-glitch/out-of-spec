shader_type spatial;
// The shadow under the farm's own moon (OwnMoonView): a soft round patch laid on whatever the box
// covers, worked out from the picture's depth. A Decal did the same but left a burnt-out white dot
// where its box cut a surface. It darkens the picture only: no light in the farm changes.
render_mode unshaded, blend_mul, cull_front, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_picture : hint_depth_texture, repeat_disable, filter_nearest;
uniform float radius_m = 3.7;
uniform float half_height_m = 3.5;
uniform float dark : hint_range(0.0, 1.0) = 0.6;

varying flat vec3 middle;

void vertex() {
	middle = MODEL_MATRIX[3].xyz;
}

void fragment() {
	float depth = texture(depth_picture, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 off = (INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz - middle;
	float share = length(off.xz) / radius_m;
	float shade = abs(off.y) < half_height_m ? dark * (1.0 - smoothstep(0.45, 1.0, share)) : 0.0;
	ALBEDO = vec3(1.0 - shade);  // multiplied into what is there, so it never lights a dark night up
}
