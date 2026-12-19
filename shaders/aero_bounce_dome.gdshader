shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 dome_core : source_color = vec3(0.14, 0.84, 0.96);
uniform vec3 dome_rim : source_color = vec3(0.84, 0.99, 1.0);
uniform float desert_tint : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_boost : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.1);

	vec3 core = mix(dome_core, vec3(0.96, 0.70, 0.24), desert_tint);
	vec3 rim = mix(dome_rim, vec3(1.0, 0.95, 0.74), desert_tint);

	// Iridescent soap-bubble dome shimmer + concentric bouncy rings
	float phase = fresnel * 5.2 + n.y * 2.8 + TIME * 1.4;
	vec3 rainbow = 0.58 + 0.42 * cos(phase + vec3(0.0, 2.094, 4.188));
	float ring_wave = sin(UV.y * 18.0 - TIME * 4.5) * 0.5 + 0.5;
	float rings = smoothstep(0.76, 0.97, ring_wave) * 0.30;
	float top_glint = smoothstep(0.82, 0.97, dot(n, normalize(vec3(-0.32, 0.82, 0.46))));

	vec3 col = mix(core, mix(rim, rainbow, 0.42), fresnel);
	col += vec3(1.0) * top_glint * 0.85 + rim * (rings + pulse_boost * 0.45);

	ALBEDO = col;
	EMISSION = mix(core, rim, 0.55) * (fresnel * 0.55 + rings * 0.85 + 0.16 + pulse_boost * 0.75) + vec3(1.0) * top_glint * 0.65;
	ROUGHNESS = 0.03;
	METALLIC = 0.06;
	SPECULAR = 1.0;
	ALPHA = clamp(0.62 + fresnel * 0.34 + top_glint * 0.28 + pulse_boost * 0.15, 0.60, 0.97);
}
