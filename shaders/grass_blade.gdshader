shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 root_emerald : source_color = vec3(0.16, 0.52, 0.14);
uniform vec3 mid_meadow : source_color = vec3(0.30, 0.68, 0.14);
uniform vec3 tip_sunlit_gold : source_color = vec3(0.62, 0.88, 0.20);

varying float v_tip;
varying float v_gust;
varying float v_macro;

void vertex() {
	v_tip = clamp(UV.y, 0.0, 1.0);
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	// Smooth BotW distance height-fade so blades dissolve invisibly into the meadow shader
	float cam_dist = length(CAMERA_POSITION_WORLD - wpos);
	float dist_fade = 1.0 - smoothstep(85.0, 210.0, cam_dist);
	VERTEX.y *= dist_fade;

	v_macro = sin(wpos.x * 0.022 + wpos.z * 0.017) * 0.5 + 0.5;

	// Sweeping diagonal world-space wind gust waves
	float gust = sin(wpos.x * 0.075 + wpos.z * 0.095 - TIME * 2.4) * 0.5 + 0.5;
	v_gust = gust * gust;
	float micro_sway = sin(TIME * 3.2 + wpos.x * 0.42 + wpos.z * 0.36) * 0.08;
	float bend = (0.14 + v_gust * 0.36 + micro_sway) * v_tip * v_tip * dist_fade;
	VERTEX.x += bend * 0.85;
	VERTEX.z += bend * 0.55;

	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.72));
}

void fragment() {
	vec3 root_c = mix(root_emerald, mid_meadow, v_macro * 0.35);
	vec3 col = mix(root_c, mid_meadow, smoothstep(0.0, 0.48, v_tip));
	col = mix(col, tip_sunlit_gold, smoothstep(0.42, 1.0, v_tip));
	col += vec3(0.12, 0.14, 0.02) * v_gust * v_tip;
	ALBEDO = col;
	ROUGHNESS = 0.68;
	SPECULAR = 0.18;
}
