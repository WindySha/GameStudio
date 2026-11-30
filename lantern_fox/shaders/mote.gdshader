shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// One soft dot of light that faces the camera: used for every particle.

uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	mat4 face = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	face = face * mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = face;
	MODELVIEW_NORMAL_MATRIX = mat3(face);
}

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = pow(max(0.0, 1.0 - d), 2.0);
	ALBEDO = tint.rgb * a * tint.a * COLOR.a;
}
