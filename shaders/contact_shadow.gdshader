shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

void fragment() {
	vec2 c = (UV - vec2(0.5)) * 2.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}
	float a = smoothstep(1.0, 0.15, r) * 0.44;
	ALBEDO = vec3(0.02, 0.14, 0.10);
	ALPHA = a;
}
