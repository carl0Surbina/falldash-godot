shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.04, 0.44, 0.84, 1.0);
uniform vec4 mid_color : source_color = vec4(0.03, 0.64, 0.88, 1.0);
uniform vec4 deep_color : source_color = vec4(0.02, 0.28, 0.58, 1.0);

float caustic_layer(vec2 uv, float t) {
	vec2 p = uv * 5.2 + vec2(sin(uv.y * 4.5 + t * 0.7) * 0.45, cos(uv.x * 4.2 - t * 0.6) * 0.45);
	float a = sin(p.x * 2.1 + t * 1.1) * cos(p.y * 1.9 - t * 0.9);
	vec2 q = uv * 7.8 - vec2(cos(uv.y * 5.1 - t * 0.85) * 0.35, sin(uv.x * 4.8 + t * 0.75) * 0.35);
	float b = sin(q.x * 2.0 - t * 1.2 + a * 0.8) * cos(q.y * 2.2 + t * 0.95);
	float r = 1.0 - abs((a + b) * 0.5);
	return pow(clamp(r, 0.0, 1.0), 5.0);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// Vertical Frutiger Aero sunlit underwater depth gradient
	vec3 col = mix(top_color.rgb, mid_color.rgb, smoothstep(0.0, 0.48, uv.y));
	col = mix(col, deep_color.rgb, smoothstep(0.45, 1.0, uv.y));

	// Soft upper-left volumetric underwater sunbeams
	float beam_x = uv.x * 1.35 - uv.y * 0.55;
	float beam = pow(clamp(sin(beam_x * 9.0 + t * 0.35) * 0.5 + 0.5, 0.0, 1.0), 3.0) * (1.0 - uv.y * 0.78);
	col += vec3(0.24, 0.56, 0.66) * beam * 0.32;

	// Rippling sunlit caustics strongest near top/mid water
	float c1 = caustic_layer(uv, t * 0.85);
	float c2 = caustic_layer(uv * 1.35 + vec2(0.4, -0.2), t * 1.15);
	float caust = clamp(c1 * 0.65 + c2 * 0.45, 0.0, 1.0) * (1.05 - uv.y * 0.65);
	col += vec3(0.45, 0.92, 1.0) * caust * 0.36;

	// Subtle glossy water-surface shimmer wave along very top
	float top_glow = exp(-uv.y * 6.5) * (0.65 + 0.35 * sin(uv.x * 14.0 + t * 1.8));
	col += vec3(0.55, 0.94, 1.0) * top_glow * 0.28;

	COLOR = vec4(col, 1.0);
}
