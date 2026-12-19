shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform float aura_alpha : hint_range(0.0, 1.0) = 0.0;
uniform vec3 core_color : source_color = vec3(0.16, 0.84, 1.0);
uniform vec3 rim_color : source_color = vec3(0.92, 0.99, 1.0);

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = abs(dot(n, v));
	float fresnel = pow(1.0 - clamp(ndv, 0.0, 1.0), 1.65);

	// Crisp aerodynamic wind/water cone streaks flowing back from the nose
	float flow1 = sin(UV.x * 37.699 + UV.y * 10.0 - TIME * 22.0) * 0.5 + 0.5;
	float flow2 = sin(UV.x * 62.831 - UV.y * 16.0 - TIME * 30.0) * 0.5 + 0.5;
	float streaks = smoothstep(0.45, 0.92, flow1 * 0.65 + flow2 * 0.35);

	// Sharp luminous leading shock-cone ring near nose + tapered wispy tail
	float y_fade = smoothstep(0.0, 0.14, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	float shock_ring = exp(-pow((UV.y - 0.16) / 0.08, 2.0)) * 0.78;
	float ring2 = exp(-pow((UV.y - 0.42) / 0.07, 2.0)) * 0.35;

	vec3 col = mix(core_color, rim_color, clamp(fresnel * 0.65 + shock_ring * 0.75 + streaks * 0.35, 0.0, 1.0));
	float a = (fresnel * 0.58 + streaks * 0.32 + shock_ring + ring2) * y_fade * aura_alpha;

	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.88);
}
