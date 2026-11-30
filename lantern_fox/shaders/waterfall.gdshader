shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Where a lake reaches the rim of its island, the water runs over the edge and thins
// out into mist. UV.y = 0 at the lip, 1 at the bottom.

uniform vec3 water_col : source_color = vec3(0.5, 0.85, 0.9);
uniform vec3 foam_col : source_color = vec3(1.0);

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

void fragment() {
	highp vec2 p = vec2(UV.x * 7.0, UV.y * 2.2 - TIME * 1.1);
	float n = noise(p) * 0.6 + noise(p * vec2(2.1, 0.8) + 7.0) * 0.4;
	float streak = smoothstep(0.4, 0.72, n);
	float lip = 1.0 - smoothstep(0.0, 0.07, UV.y);
	ALBEDO = mix(water_col, foam_col, clamp(streak * 0.75 + lip, 0.0, 1.0));
	float fade = 1.0 - smoothstep(0.3, 1.0, UV.y);
	ALPHA = (0.38 + streak * 0.4 + lip * 0.3) * fade;
}
