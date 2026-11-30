shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// A soft light blob that always faces the camera. tint.a = strength.

uniform vec4 tint : source_color = vec4(1.0);
uniform float size = 1.0;
uniform float pulse = 0.0;

void vertex() {
	float s = size * (1.0 + pulse * sin(TIME * 3.0 + MODEL_MATRIX[3].x * 3.1 + MODEL_MATRIX[3].z * 1.7));
	vec4 center = VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * (center + vec4(VERTEX.xy * s, 0.0, 0.0));
}

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = pow(max(0.0, 1.0 - d), 2.4);
	ALBEDO = tint.rgb * a * tint.a;
}
