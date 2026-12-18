shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Breath of the Wild style: root matches underlying meadow green seamlessly, tips diffuse to sunlit warm yellow-green!
uniform vec3 root_meadow : source_color = vec3(0.11, 0.58, 0.06);
uniform vec3 mid_spring : source_color = vec3(0.24, 0.74, 0.06);
uniform vec3 tip_warm_chartreuse : source_color = vec3(0.56, 0.92, 0.09);

varying float v_tip;
varying float v_gust;

void vertex() {
	v_tip = clamp(UV.y, 0.0, 1.0);
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	// Smooth BotW distance height-fade so grass dissolves invisibly into the horizon (ZERO abrupt cutoff!)
	float cam_dist = length(CAMERA_POSITION_WORLD - wpos);
	float dist_fade = 1.0 - smoothstep(105.0, 265.0, cam_dist);
	VERTEX.y *= dist_fade;

	// Sweeping diagonal world-space wind gust waves across the hillside
	float gust = sin(wpos.x * 0.075 + wpos.z * 0.095 - TIME * 2.4) * 0.5 + 0.5;
	v_gust = gust * gust;
	float micro_sway = sin(TIME * 3.1 + wpos.x * 0.42 + wpos.z * 0.36) * 0.08;
	float bend = (0.14 + v_gust * 0.34 + micro_sway) * v_tip * v_tip * dist_fade;
	VERTEX.x += bend * 0.85;
	VERTEX.z += bend * 0.55;

	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.72));
}

void fragment() {
	vec3 col = mix(root_meadow, mid_spring, smoothstep(0.0, 0.50, v_tip));
	col = mix(col, tip_warm_chartreuse, smoothstep(0.45, 1.0, v_tip));
	// Sunlit wind-wave highlight shimmering across swaying tips
	col += vec3(0.10, 0.14, 0.01) * v_gust * v_tip;
	ALBEDO = col;
	ROUGHNESS = 0.66;
	SPECULAR = 0.20;
}
