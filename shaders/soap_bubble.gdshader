shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform float tint_shift : hint_range(0.0, 6.28) = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.6);

	// Iridescent soap-bubble rainbow Fresnel rim (Refs 1 & 2)
	float phase = fresnel * 5.5 + n.y * 2.2 + tint_shift + TIME * 0.6;
	vec3 rainbow = 0.55 + 0.45 * cos(phase + vec3(0.0, 2.094, 4.188));
	vec3 rim = mix(vec3(0.72, 0.96, 1.0), rainbow, 0.55);

	float glint = smoothstep(0.86, 0.97, dot(n, normalize(vec3(-0.35, 0.78, 0.52))));

	ALBEDO = mix(vec3(0.75, 0.95, 1.0), rim, fresnel) + vec3(1.0) * glint;
	EMISSION = rim * fresnel * 0.45 + vec3(1.0) * glint * 0.9;
	ROUGHNESS = 0.02;
	SPECULAR = 1.0;
	ALPHA = clamp(0.10 + fresnel * 0.68 + glint * 0.85, 0.08, 0.94);
}
