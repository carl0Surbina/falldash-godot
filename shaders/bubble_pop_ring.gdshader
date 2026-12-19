shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform float pop_progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	// Crisp thin expanding iridescent soap-bubble membrane ring
	float ring_r = mix(0.24, 0.90, pop_progress);
	float ring_w = mix(0.055, 0.022, pop_progress);
	float ring = exp(-pow((r - ring_r) / max(ring_w, 0.008), 2.0));

	// Delicate crisp inner refraction ripple
	float ring2_r = max(0.05, ring_r - 0.11);
	float ring2 = exp(-pow((r - ring2_r) / max(ring_w * 0.65, 0.006), 2.0)) * 0.48;

	// Tiny radial pop-burst sparkle ticks around the breaking membrane!
	float burst_wave = pow(0.5 + 0.5 * cos(ang * 14.0 + pop_progress * 4.0), 8.0);
	float burst = exp(-pow((r - (ring_r + 0.05)) / 0.04, 2.0)) * burst_wave * 0.72;

	// Pure pastel-vivid soap-bubble rainbow (cyan, pink, lavender, pearl white)
	float phase = ang * 2.0 + pop_progress * 5.0;
	vec3 rainbow = vec3(
		0.72 + 0.28 * cos(phase + 0.0),
		0.78 + 0.22 * cos(phase + 2.2),
		0.92 + 0.08 * cos(phase + 4.0)
	);
	vec3 col = mix(rainbow, vec3(1.0, 1.0, 1.0), clamp(ring * 0.65 + burst * 0.5, 0.0, 1.0));

	float fade = (1.0 - smoothstep(0.62, 1.0, pop_progress));
	float a = (ring * 0.95 + ring2 + burst) * fade * (1.0 - smoothstep(0.95, 1.0, r));

	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.96);
}
