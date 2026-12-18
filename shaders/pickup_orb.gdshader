shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.3);

	// Glossy iridescent Frutiger Aero soap bubble pickup (clear center + rainbow rim + white glint)
	float phase = fresnel * 5.8 + n.y * 2.4 + TIME * 1.6;
	vec3 rainbow = 0.56 + 0.44 * cos(phase + vec3(0.0, 2.094, 4.188));
	vec3 rim = mix(vec3(0.32, 0.94, 1.0), rainbow, 0.65);

	float glint = smoothstep(0.86, 0.96, dot(n, normalize(vec3(-0.36, 0.76, 0.54))));
	vec3 col = mix(vec3(0.70, 0.96, 1.0), rim, fresnel) + vec3(1.0) * glint;

	ALBEDO = col;
	EMISSION = rim * fresnel * 0.62 + vec3(1.0) * glint * 0.85;
	ROUGHNESS = 0.02;
	SPECULAR = 1.0;
	ALPHA = clamp(0.16 + fresnel * 0.72 + glint * 0.82, 0.14, 0.96);
}
