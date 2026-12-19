shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform float in_water = 0.0;
uniform float airborne_01 = 0.0;

void fragment() {
	vec2 c = (UV - vec2(0.5)) * 2.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}
	// Soft ground contact shadow core (dark emerald-teal on grass/sand)
	float core = smoothstep(0.78, 0.08, r);
	// Crisp luminous cyan landing ring that appears smoothly when airborne so you can judge slope drops!
	float air_ring = smoothstep(0.96, 0.84, r) * smoothstep(0.68, 0.82, r) * airborne_01;
	float inner_ring = smoothstep(0.56, 0.46, r) * smoothstep(0.36, 0.46, r) * airborne_01 * 0.45;
	// Glowing aqua caustic pool on water surface
	float w_ring = smoothstep(0.95, 0.62, r) * smoothstep(0.30, 0.60, r);

	vec3 grass_shadow = vec3(0.05, 0.24, 0.14);
	vec3 ring_cyan = vec3(0.45, 0.96, 1.0);
	vec3 water_caustic = vec3(0.42, 0.95, 1.0);

	float shadow_alpha = core * mix(0.32, 0.18, airborne_01);
	float ring_alpha = (air_ring * 0.68 + inner_ring * 0.40);
	vec3 land_col = mix(grass_shadow, ring_cyan, clamp(ring_alpha / max(0.001, shadow_alpha + ring_alpha), 0.0, 1.0));
	float land_alpha = clamp(shadow_alpha + ring_alpha, 0.0, 0.82);

	float water_alpha = (core * 0.18 + w_ring * 0.26);
	ALBEDO = mix(land_col, water_caustic, in_water);
	ALPHA = mix(land_alpha, water_alpha, in_water);
}
