shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// A quiet ink line for see-through things. They are drawn after comic_post, so it cannot ink them.
// ComicLook lays this over a box or a flat square: a line where its outside edge is seen, a hair
// line on the edges in between. The lines lie inside the edge, so the ground never hides them.

uniform vec3 ink : source_color = vec3(0.102, 0.071, 0.149); // #1A1226
uniform float amount : hint_range(0.0, 1.0) = 1.0;
/// Only a camera that sees one of these layers draws the line.
uniform uint seen_on = 1048575u;
uniform vec3 middle = vec3(0.0);
uniform vec3 half_size = vec3(0.5);

const float RIM_INK = 0.8;
const float HAIR_INK = 0.4;

varying vec3 at;
varying vec3 to_eye;
varying flat vec3 face;

void vertex() {
	at = VERTEX - middle;
	face = abs(NORMAL);
	mat4 inside = inverse(MODELVIEW_MATRIX);
	bool flat_view = PROJECTION_MATRIX[3][3] > 0.5;
	to_eye = flat_view ? inside[2].xyz : inside[3].xyz - VERTEX;
}

void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & seen_on) == 0u) {
		discard;
	}
	float wide = max(1.0, round(VIEWPORT_SIZE.y / 540.0));
	float line = 0.0;
	for (int axis = 0; axis < 3; axis++) {
		bool this_face = face[axis] > 0.5;
		for (int side = -1; side <= 1; side += 2) {
			float from_edge = half_size[axis] - float(side) * at[axis];
			float px = from_edge / max(length(vec2(dFdx(from_edge), dFdy(from_edge))), 0.0000001);
			// The next face looks away, or a flat square has none: this is the outside.
			bool outside = float(side) * to_eye[axis] <= 0.0 || dot(face, half_size) < 0.0001;
			float drawn = outside ? RIM_INK * (1.0 - smoothstep(wide - 0.5, wide + 0.5, px))
				: HAIR_INK * (1.0 - smoothstep(0.5, 1.0, px));
			line = max(line, this_face ? 0.0 : drawn);
		}
	}
	ALBEDO = ink;
	ALPHA = line * amount;
}
