shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.18, 0.78, 0.99, 1.0);
uniform vec4 mid_color : source_color = vec4(0.06, 0.64, 0.94, 1.0);
uniform vec4 deep_color : source_color = vec4(0.03, 0.36, 0.70, 1.0);

float caustic_layer(vec2 uv, float t) {
	vec2 p = uv * 5.0 + vec2(sin(uv.y * 4.2 + t * 0.65) * 0.42, cos(uv.x * 4.0 - t * 0.55) * 0.42);
	float a = sin(p.x * 2.0 + t * 1.0) * cos(p.y * 1.8 - t * 0.85);
	vec2 q = uv * 7.4 - vec2(cos(uv.y * 4.9 - t * 0.8) * 0.34, sin(uv.x * 4.5 + t * 0.7) * 0.34);
	float b = sin(q.x * 1.9 - t * 1.15 + a * 0.75) * cos(q.y * 2.1 + t * 0.9);
	float r = 1.0 - abs((a + b) * 0.5);
	return pow(clamp(r, 0.0, 1.0), 4.5);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// Silky continuous sunlit Frutiger Aero underwater gradient (zero step banding!)
	vec3 col = mix(top_color.rgb, mid_color.rgb, smoothstep(0.0, 0.46, uv.y));
	col = mix(col, deep_color.rgb, smoothstep(0.40, 1.0, uv.y));

	// Radiant upper-left sunlit volumetric shafts
	float beam_x = uv.x * 1.32 - uv.y * 0.52;
	float beam = pow(clamp(sin(beam_x * 8.5 + t * 0.32) * 0.5 + 0.5, 0.0, 1.0), 2.8) * (1.0 - uv.y * 0.76);
	col += vec3(0.32, 0.72, 0.82) * beam * 0.30;

	// Shimmering aqua caustics dancing near top & mid water
	float c1 = caustic_layer(uv, t * 0.80);
	float c2 = caustic_layer(uv * 1.32 + vec2(0.38, -0.18), t * 1.10);
	float caust = clamp(c1 * 0.62 + c2 * 0.42, 0.0, 1.0) * (1.0 - uv.y * 0.62);
	col += vec3(0.55, 0.96, 1.0) * caust * 0.34;

	// Luminous crystal surface glow at the top
	float top_glow = exp(-uv.y * 5.2) * (0.72 + 0.28 * sin(uv.x * 12.0 + t * 1.6));
	col += vec3(0.62, 0.96, 1.0) * top_glow * 0.32;

	COLOR = vec4(col, 1.0);
}
