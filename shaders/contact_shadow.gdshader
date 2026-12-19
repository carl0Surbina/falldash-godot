shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform float in_water = 0.0;
uniform float airborne_01 = 0.0;
uniform float alignment_score : hint_range(-1.0, 1.0) = 0.0;

void fragment() {
	vec2 c = (UV - vec2(0.5)) * 2.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}
	float perf_01 = clamp(alignment_score, 0.0, 1.0);
	float bad_01 = clamp(-alignment_score, 0.0, 1.0);
	float angle = atan(c.y, c.x);

	// Soft ground contact shadow core (dark emerald-teal on grass/sand)
	float core = smoothstep(0.78, 0.08, r);
	// Sunlit caustic shimmer wave along the airborne projection ring!
	float caustic_rip = 0.84 + 0.16 * sin(angle * 6.0 + TIME * (4.5 + perf_01 * 4.0));
	float air_ring = smoothstep(0.98, 0.84, r) * smoothstep(0.64, 0.82, r) * airborne_01 * caustic_rip;
	float inner_ring = smoothstep(0.58, 0.46, r) * smoothstep(0.32, 0.46, r) * airborne_01 * (0.45 + perf_01 * 0.40);
	float perf_glow = smoothstep(0.88, 0.25, r) * airborne_01 * perf_01 * 0.34;
	// Glowing aqua caustic pool on water surface
	float w_ring = smoothstep(0.95, 0.62, r) * smoothstep(0.30, 0.60, r);

	vec3 grass_shadow = vec3(0.05, 0.24, 0.14);
	vec3 ring_cyan = vec3(0.45, 0.96, 1.0);
	vec3 ring_perf = mix(vec3(0.44, 1.0, 0.88), vec3(1.0, 0.92, 0.38), smoothstep(0.40, 0.92, r));
	vec3 ring_bad = vec3(1.0, 0.44, 0.14);
	vec3 ring_col = mix(ring_cyan, ring_perf, perf_01);
	ring_col = mix(ring_col, ring_bad, bad_01);

	vec3 water_caustic = vec3(0.42, 0.95, 1.0);

	float shadow_alpha = core * mix(0.32, 0.16, airborne_01);
	float ring_alpha = (air_ring * (0.72 + perf_01 * 0.22 + bad_01 * 0.16) + inner_ring * 0.44 + perf_glow);
	vec3 land_col = mix(grass_shadow, ring_col, clamp(ring_alpha / max(0.001, shadow_alpha + ring_alpha), 0.0, 1.0));
	float land_alpha = clamp(shadow_alpha + ring_alpha, 0.0, 0.90);

	float water_alpha = (core * 0.18 + w_ring * 0.26);
	ALBEDO = mix(land_col, water_caustic, in_water);
	ALPHA = mix(land_alpha, water_alpha, in_water);
}
