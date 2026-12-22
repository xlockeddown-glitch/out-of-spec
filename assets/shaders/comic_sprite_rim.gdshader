shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// comic_rim for a picture: the same quiet line just outside its shape. The picture needs a few
// empty pixels round it.

uniform sampler2D picture : source_color, filter_linear, repeat_disable;
uniform vec3 ink : source_color = vec3(0.102, 0.071, 0.149); // #1A1226
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform uint seen_on = 1048575u;
/// The picture turns to the camera, as Sprite3D does it.
uniform bool billboard = false;

const float RIM_INK = 0.8;

void vertex() {
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
			INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
			INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz),
			MODEL_MATRIX[3]);
	}
}

void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & seen_on) == 0u) {
		discard;
	}
	float wide = max(1.0, round(VIEWPORT_SIZE.y / 540.0));
	vec2 right = dFdx(UV) * wide;
	vec2 down = dFdy(UV) * wide;
	float near = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.7853982;
		near = max(near, textureLod(picture, UV + right * cos(angle) + down * sin(angle), 0.0).a);
	}
	float inside = textureLod(picture, UV, 0.0).a;
	ALBEDO = ink;
	ALPHA = RIM_INK * amount * near * (1.0 - inside);
}
