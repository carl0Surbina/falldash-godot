shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

void fragment() {
	// UV.x: 0.0 (left edge) -> 0.5 (center groove) -> 1.0 (right edge)
	// UV.y: 0.0 (head right under Gary) -> 1.0 (tail end)
	float edge_d = abs(UV.x * 2.0 - 1.0);
	float v_age = clamp(UV.y, 0.0, 1.0);

	// Soft recessed Journey golden furrow: only ~20% darker than sunlit sand, NEVER dark brown!
	vec3 center_furrow = vec3(0.76, 0.56, 0.28);
	vec3 outer_ridge = vec3(1.0, 0.89, 0.62);
	float ridge_mask = smoothstep(0.32, 0.72, edge_d);
	vec3 col = mix(center_furrow, outer_ridge, ridge_mask);

	// 100% soft feathering on BOTH lateral edges AND both head & tail ends (ZERO hard square cutoff!)
	float lat_fade = pow(clamp(1.0 - edge_d, 0.0, 1.0), 1.8);
	float len_fade = smoothstep(1.0, 0.22, v_age) * smoothstep(0.0, 0.08, v_age);
	// Slightly stronger ridge highlight near outer lip, subtle soft trough in center
	float profile = mix(0.46, 0.28, ridge_mask);
	float alpha = lat_fade * len_fade * profile;

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.52);
}
