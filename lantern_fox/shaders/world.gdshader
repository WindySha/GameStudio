shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// All opaque scenery. Vertex colour = albedo (already linear); its alpha = how much the
// vertex sways in the wind.

uniform float wind = 1.0;
uniform vec3 tint : source_color = vec3(1.0);

void vertex() {
	float sway = COLOR.a;
	if (sway > 0.001) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float t = TIME * 1.6 + wp.x * 0.8 + wp.z * 0.6;
		VERTEX.x += (sin(t) + sin(t * 2.3 + 1.7) * 0.4) * 0.035 * sway * wind;
		VERTEX.z += cos(t * 0.8 + 0.5) * 0.025 * sway * wind;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb * tint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
