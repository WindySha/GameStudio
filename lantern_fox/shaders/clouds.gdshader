shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// The sea of clouds under the islands: a big flat sheet with soft moving holes.

uniform vec3 light_col : source_color = vec3(1.0);
uniform vec3 shade_col : source_color = vec3(0.8, 0.86, 0.95);
uniform float scale = 0.16;
uniform float cover = 0.5;
uniform float speed = 0.02;
uniform float radius = 30.0;
uniform float opacity = 1.0;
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

highp float fbm(highp vec2 p) {
	highp float v = 0.0;
	highp float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.07 + vec2(31.0, 11.0);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	highp vec2 p = world_pos.xz * scale + vec2(TIME * speed, TIME * speed * 0.35);
	float n = fbm(p);
	float n2 = fbm(p * 2.3 + vec2(5.0, -TIME * speed));
	float body = smoothstep(cover - 0.12, cover + 0.22, n * 0.75 + n2 * 0.25);
	// Lit from the upper left: compare with the noise a little "towards the sun".
	float lit = fbm(p + vec2(-0.08, -0.06));
	float shade = clamp((n - lit) * 6.0 + 0.6, 0.0, 1.0);
	vec3 col = mix(shade_col, light_col, shade * (0.4 + 0.6 * body));
	float edge = 1.0 - smoothstep(radius * 0.55, radius, length(world_pos.xz));
	ALBEDO = col;
	ALPHA = body * edge * opacity;
}
