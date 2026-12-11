shader_type spatial;
// The season wash over a rock (a material_overlay), cut away with the rock under it.
#include "res://assets/shaders/occluder_fade.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.3);

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool main_pass = dot(normalize(INV_VIEW_MATRIX[2].xyz), oos_fade_axis) > 0.999;
	if (main_pass && oos_fade_cut(world, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
	ROUGHNESS = 1.0;
}
