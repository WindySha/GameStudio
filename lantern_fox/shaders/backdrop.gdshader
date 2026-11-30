shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// The painted sky behind everything: a quad fixed in front of the camera at the far end
// of the view. Drawn in its own UV space (0,0 = top left of the screen).

uniform vec3 top_col : source_color = vec3(0.55, 0.8, 0.95);
uniform vec3 mid_col : source_color = vec3(0.85, 0.94, 0.9);
uniform vec3 low_col : source_color = vec3(0.98, 0.9, 0.72);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.8);
uniform vec3 cloud_col : source_color = vec3(1.0);
uniform vec2 sun_pos = vec2(0.72, 0.12);
uniform float sun_size = 0.5;
uniform float stars = 0.0;
uniform float aspect = 1.78;
uniform float cloud_amount = 0.5;
// When the player turns the island round, the sky slides the other way ("turn", in
// the same units as p.x below; one full turn is "period"). "tilt" lifts or lowers it
// a little when the view looks down more or less steeply.
uniform highp float turn = 0.0;
uniform highp float period = 11.73913;
uniform highp float tilt = 0.0;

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
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	highp vec2 uv = vec2(UV.x, UV.y + tilt);
	vec3 col = mix(top_col, mid_col, smoothstep(0.0, 0.55, uv.y));
	col = mix(col, low_col, smoothstep(0.45, 1.0, uv.y));
	highp vec2 p = vec2(uv.x * aspect - turn, uv.y);
	// Long, soft cloud bands drifting sideways.
	float c = fbm(vec2(p.x * 1.3 + TIME * 0.012, p.y * 4.2));
	c = smoothstep(0.52 - cloud_amount * 0.2, 0.86, c) * (1.0 - smoothstep(0.55, 0.95, uv.y));
	col = mix(col, cloud_col, c * 0.55);
	// Sun or moon: a small disc inside a wide halo.
	// The sun comes round again after a full turn.
	highp float sun_dx = mod(p.x - sun_pos.x * aspect + period * 0.5, period) - period * 0.5;
	float d = length(vec2(sun_dx, p.y - sun_pos.y));
	col += sun_col * (exp(-d * d / (sun_size * sun_size)) * 0.5 + smoothstep(0.055, 0.045, d) * 0.6);
	if (stars > 0.0) {
		highp vec2 g = vec2(mod(p.x, period), p.y) * 46.0;
		highp vec2 id = floor(g);
		float r = hash(id);
		vec2 o = vec2(hash(id + 3.1), hash(id + 7.7)) * 0.7 + 0.15;
		float s = smoothstep(0.09, 0.0, distance(fract(g), o)) * step(0.82, r);
		s *= 0.55 + 0.45 * sin(TIME * (1.0 + r * 3.0) + r * 40.0);
		col += vec3(1.0, 0.96, 0.85) * s * stars * (1.0 - c);
	}
	ALBEDO = col;
}
