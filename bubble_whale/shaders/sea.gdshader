shader_type canvas_item;
// The sea behind everything: three bands of colour from the surface down, slow shafts
// of light from above, a soft shimmer and darker corners. Cheap enough for any phone.

uniform vec4 top_color : source_color = vec4(0.5, 0.88, 0.96, 1.0);
uniform vec4 mid_color : source_color = vec4(0.25, 0.7, 0.91, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.16, 0.44, 0.78, 1.0);
uniform vec4 ray_color : source_color = vec4(1.0, 1.0, 0.85, 1.0);
uniform float ray_strength = 0.2;
uniform float aspect = 1.78;

void fragment() {
	vec2 uv = UV;
	vec3 c = mix(top_color.rgb, mid_color.rgb, smoothstep(0.0, 0.5, uv.y));
	c = mix(c, bottom_color.rgb, smoothstep(0.42, 1.0, uv.y));
	float x = (uv.x - 0.5) * aspect + uv.y * 0.32;
	float r = sin(x * 4.6 + TIME * 0.11) * 0.5 + sin(x * 10.4 - TIME * 0.16 + 1.3) * 0.3 + sin(x * 21.0 + TIME * 0.07 + 4.0) * 0.2;
	r = smoothstep(0.1, 0.95, r) * (1.0 - smoothstep(0.05, 0.9, uv.y));
	c += ray_color.rgb * r * ray_strength;
	float shimmer = sin(uv.x * aspect * 34.0 + TIME * 0.8 + sin(uv.y * 19.0 + TIME * 0.5) * 2.0) * sin(uv.y * 27.0 - TIME * 0.6);
	c += ray_color.rgb * max(shimmer, 0.0) * 0.035 * (1.0 - uv.y);
	vec2 d = (uv - 0.5) * vec2(min(aspect, 1.6), 1.0 / max(1.0, 1.0 / aspect) );
	c *= mix(1.0, 0.84, smoothstep(0.35, 1.0, length(d)));
	COLOR = vec4(c, 1.0);
}
