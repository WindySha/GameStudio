shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;
// Stylised water: a see-through sheet with drifting light ripples and a bright rim
// where it meets the shore (UV2.x = 1 at the shore, 0 one cell away).

uniform vec3 deep_col : source_color = vec3(0.16, 0.55, 0.72);
uniform vec3 shallow_col : source_color = vec3(0.45, 0.85, 0.88);
uniform vec3 foam_col : source_color = vec3(1.0);
uniform float opacity = 0.72;
varying highp vec3 world_pos;

// Phones run fragment shaders at medium precision unless told otherwise, which turns
// hash noise into blocks: everything here is explicitly highp, and the hash only uses
// small numbers.
highp float hash(highp vec2 p) {
	highp vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

highp float noise(highp vec2 p) {
	highp vec2 i = floor(p);
	highp vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.3 + world_pos.x * 1.7 + world_pos.z * 1.1) * 0.012;
}

void fragment() {
	highp vec2 p = world_pos.xz;
	float a = noise(p * 2.2 + vec2(TIME * 0.25, TIME * 0.11));
	float b = noise(p * 3.7 - vec2(TIME * 0.18, -TIME * 0.2));
	float ripple = smoothstep(0.47, 0.5, abs(a - b) * 2.2) ;
	float lines = 1.0 - smoothstep(0.0, 0.07, abs(a - b));
	float shore = UV2.x;
	float foam = smoothstep(0.84, 0.99, shore + (a - 0.5) * 0.22 + sin(TIME * 1.5 + shore * 9.0) * 0.035);
	vec3 col = mix(deep_col, shallow_col, clamp(shore * 0.7 + a * 0.3, 0.0, 1.0));
	col = mix(col, foam_col, clamp(lines * 0.3 + foam * 0.65, 0.0, 1.0) + ripple * 0.0);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	ALPHA = clamp(opacity + foam * 0.2 + lines * 0.15, 0.0, 1.0);
}
