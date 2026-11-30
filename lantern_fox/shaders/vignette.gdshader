shader_type canvas_item;
// A soft dark rim round the picture: it draws the eye to the island.

uniform vec4 tint : source_color = vec4(0.05, 0.07, 0.2, 0.34);

void fragment() {
	vec2 p = UV - vec2(0.5);
	float d = length(p * vec2(1.05, 1.25));
	COLOR = vec4(tint.rgb, smoothstep(0.42, 0.92, d) * tint.a);
}
