shader_type canvas_item;
// The sky behind the menus: the same painting as the 3D backdrop.

uniform vec3 top_col : source_color = vec3(0.55, 0.8, 0.95);
uniform vec3 mid_col : source_color = vec3(0.85, 0.94, 0.9);
uniform vec3 low_col : source_color = vec3(0.98, 0.9, 0.72);
uniform vec3 cloud_col : source_color = vec3(1.0);
uniform float stars = 0.0;
uniform float aspect = 1.78;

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
	highp vec2 uv = UV;
	vec3 col = mix(top_col, mid_col, smoothstep(0.0, 0.55, uv.y));
	col = mix(col, low_col, smoothstep(0.45, 1.0, uv.y));
	highp vec2 p = vec2(uv.x * aspect, uv.y);
	float c = fbm(vec2(p.x * 1.2 + TIME * 0.01, p.y * 3.6));
	c = smoothstep(0.5, 0.86, c);
	col = mix(col, cloud_col, c * 0.5);
	if (stars > 0.0) {
		highp vec2 g = p * 40.0;
		highp vec2 id = floor(g);
		float r = hash(id);
		vec2 o = vec2(hash(id + 3.1), hash(id + 7.7)) * 0.7 + 0.15;
		float s = smoothstep(0.1, 0.0, distance(fract(g), o)) * step(0.8, r);
		s *= 0.55 + 0.45 * sin(TIME * (1.0 + r * 3.0) + r * 40.0);
		col += vec3(1.0, 0.96, 0.85) * s * stars * (1.0 - c);
	}
	COLOR = vec4(col, 1.0);
}
