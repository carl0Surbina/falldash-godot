shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec3 glass_core : source_color = vec3(0.06, 0.72, 0.92);
uniform vec3 glass_rim : source_color = vec3(0.74, 0.98, 1.0);
uniform vec3 accent_glow : source_color = vec3(0.32, 0.94, 1.0);
uniform float desert_tint : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.3);

	// In Golden Desert: jewel-like oasis cyan-teal glass with warm gold rails so it contrasts gorgeously with amber sand!
	vec3 core = mix(glass_core, vec3(0.06, 0.58, 0.72), desert_tint);
	vec3 rim = mix(glass_rim, vec3(0.98, 0.86, 0.52), desert_tint);
	vec3 glow = mix(accent_glow, vec3(0.30, 0.92, 0.96), desert_tint);

	float c1 = sin(UV.x * 12.0 + UV.y * 16.0 - TIME * 3.8) * 0.5 + 0.5;
	float c2 = cos(UV.x * 18.0 - UV.y * 11.0 + TIME * 2.6) * 0.5 + 0.5;
	float caustic = smoothstep(0.62, 0.96, c1 * c2);

	float chev_y = fract(UV.y * 4.0 - TIME * 1.4 - abs(UV.x - 0.5) * 1.35);
	float chev = smoothstep(0.78, 0.92, chev_y) * (1.0 - smoothstep(0.92, 1.0, chev_y));
	float side_rail = smoothstep(0.41, 0.48, abs(UV.x - 0.5));

	float phase = fresnel * 4.5 + UV.y * 3.0 + TIME * 0.8;
	vec3 irid = 0.65 + 0.35 * cos(phase + vec3(0.0, 2.094, 4.188));
	vec3 col = mix(core, rim, fresnel * 0.68);
	col = mix(col, irid, fresnel * 0.24);
	col += glow * (caustic * 0.22 + chev * 0.32 + side_rail * 0.36);

	ALBEDO = col;
	EMISSION = glow * (fresnel * 0.28 + chev * 0.38 + side_rail * 0.44 + caustic * 0.14);
	ROUGHNESS = 0.06;
	METALLIC = 0.08;
	SPECULAR = 0.95;
	ALPHA = clamp(0.74 + fresnel * 0.22 + side_rail * 0.22 + chev * 0.12, 0.72, 0.96);
}
