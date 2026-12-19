shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

uniform float in_water = 0.0;

void fragment() {
	vec2 c = (UV - vec2(0.5)) * 2.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}
	float soft = smoothstep(1.0, 0.10, r);
	float ring = smoothstep(0.95, 0.62, r) * smoothstep(0.28, 0.58, r);
	vec3 grass_col = vec3(0.06, 0.24, 0.09);
	vec3 water_col = vec3(0.36, 0.94, 1.0);
	ALBEDO = mix(grass_col, water_col, in_water);
	float a_grass = soft * 0.26;
	float a_water = (soft * 0.14 + ring * 0.18);
	ALPHA = mix(a_grass, a_water, in_water);
}
