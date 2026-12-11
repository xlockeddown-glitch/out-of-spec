shader_type spatial;
// A voxel-look surface (flat colour, palette texture and/or vertex colours) that dithers away where it hides
// the player's rover or walker. Built from a StandardMaterial3D by OccluderFade; one per look, shared.
#include "res://assets/shaders/occluder_fade.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_nearest, hint_default_white;
uniform bool vertex_colors = false;
uniform bool vertex_srgb = true;
uniform float roughness = 0.95;
uniform float metallic = 0.0;

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Shadow passes render from the light, not the main camera: keep shadows solid.
	bool main_pass = dot(normalize(INV_VIEW_MATRIX[2].xyz), oos_fade_axis) > 0.999;
	if (main_pass && oos_fade_cut(world, FRAGCOORD.xy)) {
		discard;
	}
	vec4 c = albedo * texture(albedo_tex, UV);
	if (vertex_colors) {
		vec3 v = COLOR.rgb;
		if (vertex_srgb) {
			v = mix(pow((v + vec3(0.055)) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045)));
		}
		c.rgb *= v;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;
}
