shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 root_emerald : source_color = vec3(0.08, 0.36, 0.14);
uniform vec3 mid_meadow : source_color = vec3(0.20, 0.58, 0.15);
uniform vec3 tip_sunlit_gold : source_color = vec3(0.54, 0.82, 0.18);

uniform vec3 next_root : source_color = vec3(0.05, 0.40, 0.28);
uniform vec3 next_mid : source_color = vec3(0.14, 0.64, 0.32);
uniform vec3 next_tip : source_color = vec3(0.48, 0.86, 0.28);

uniform float trans_d_start = 1670.0;
uniform float trans_d_end = 1930.0;

varying float v_height;
varying float v_dist;
varying float v_macro;
varying float v_bt;

void vertex() {
	v_height = clamp(1.0 - UV.y, 0.0, 1.0);
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 2.1 + wpos.x * 0.18 + wpos.z * 0.14) * 0.20
	           + cos(TIME * 1.4 - wpos.z * 0.24) * 0.10;
	float bend = v_height * v_height;
	VERTEX.x += gust * bend;
	VERTEX.z += gust * 0.42 * bend;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0));
	vec3 cam_pos = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_dist = length(wpos - cam_pos);
	v_macro = sin(wpos.x * 0.028 + wpos.z * 0.021) * 0.5 + 0.5;
	v_bt = smoothstep(trans_d_start, trans_d_end, -wpos.z);
}

void fragment() {
	if (v_dist > 205.0) {
		discard;
	}
	vec3 r_c = mix(root_emerald, next_root, v_bt);
	vec3 m_c = mix(mid_meadow, next_mid, v_bt);
	vec3 t_c = mix(tip_sunlit_gold, next_tip, v_bt);

	vec3 col = mix(r_c, m_c, smoothstep(0.0, 0.52, v_height));
	col = mix(col, t_c, smoothstep(0.45, 1.0, v_height) * (0.65 + 0.35 * v_macro));
	ALBEDO = col;
	ROUGHNESS = 0.72;
	SPECULAR = 0.22;
}
