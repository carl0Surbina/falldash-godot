shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 root_emerald : source_color = vec3(0.12, 0.44, 0.15);
uniform vec3 mid_meadow : source_color = vec3(0.24, 0.62, 0.16);
uniform vec3 tip_sunlit_gold : source_color = vec3(0.58, 0.86, 0.20);

uniform vec3 next_root : source_color = vec3(0.08, 0.46, 0.30);
uniform vec3 next_mid : source_color = vec3(0.16, 0.66, 0.32);
uniform vec3 next_tip : source_color = vec3(0.52, 0.88, 0.28);

uniform float trans_d_start = 1670.0;
uniform float trans_d_end = 1930.0;

// Interactive Gary push/bend, landing squash & 5-point trailing wake ring!
uniform vec3 gary_pos = vec3(0.0, -999.0, 0.0);
uniform vec3 gary_vel = vec3(0.0, 0.0, -20.0);
uniform float gary_squash = 0.0;
uniform vec4 trail_0 = vec4(0.0, -999.0, 0.0, 0.0);
uniform vec4 trail_1 = vec4(0.0, -999.0, 0.0, 0.0);
uniform vec4 trail_2 = vec4(0.0, -999.0, 0.0, 0.0);
uniform vec4 trail_3 = vec4(0.0, -999.0, 0.0, 0.0);
uniform vec4 trail_4 = vec4(0.0, -999.0, 0.0, 0.0);

varying float v_height;
varying float v_dist;
varying float v_macro;
varying float v_bt;

vec3 calc_trail_push(vec3 wpos, vec4 tr) {
	if (tr.w <= 0.01) return vec3(0.0);
	vec2 d = wpos.xz - tr.xz;
	float dist = length(d);
	float dy = abs(wpos.y - tr.y);
	float rad = 2.4;
	if (dist < rad && dy < 2.2) {
		float f = (1.0 - dist / rad);
		f = f * f * tr.w;
		vec2 dir = dist > 0.01 ? (d / dist) : vec2(1.0, 0.0);
		return vec3(dir.x * f * 0.65, -f * 0.42, dir.y * f * 0.65);
	}
	return vec3(0.0);
}

void vertex() {
	v_height = clamp(1.0 - UV.y, 0.0, 1.0);
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float bend = v_height * v_height;

	// Rolling multi-octave wind waves sweeping across the meadow
	float wave_main = sin(TIME * 2.4 + wpos.x * 0.12 + wpos.z * 0.09) * 0.24;
	float wave_gust = cos(TIME * 3.8 - wpos.z * 0.22 + wpos.x * 0.08) * 0.11;
	vec3 push_world = vec3(wave_main + wave_gust, 0.0, (wave_main * 0.45) - wave_gust * 0.35);

	// Direct interactive push/bend & landing flatten right around Gary's droplet!
	vec2 gd = wpos.xz - gary_pos.xz;
	float gdist = length(gd);
	float gdy = abs(wpos.y - gary_pos.y);
	float g_rad = 2.9 + gary_squash * 1.4;
	if (gdist < g_rad && gdy < 2.8) {
		float f = 1.0 - gdist / g_rad;
		f = f * f;
		vec2 out_dir = gdist > 0.02 ? (gd / gdist) : vec2(0.0, -1.0);
		vec2 fwd_dir = length(gary_vel.xz) > 0.5 ? normalize(gary_vel.xz) : vec2(0.0, -1.0);
		vec2 push_dir = normalize(out_dir * 0.65 + fwd_dir * 0.45);
		float amp = 1.05 + gary_squash * 0.85;
		push_world.x += push_dir.x * f * amp;
		push_world.z += push_dir.y * f * amp;
		push_world.y -= f * (0.58 + gary_squash * 0.32);
	}

	// Trailing wake behind Gary so grass springs back smoothly after he passes!
	push_world += calc_trail_push(wpos, trail_0);
	push_world += calc_trail_push(wpos, trail_1);
	push_world += calc_trail_push(wpos, trail_2);
	push_world += calc_trail_push(wpos, trail_3);
	push_world += calc_trail_push(wpos, trail_4);

	// Smooth distance shrink so distant grass fades out gracefully with zero pop-in!
	vec3 cam_pos = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_dist = length(wpos - cam_pos);
	float dist_scale = 1.0 - smoothstep(150.0, 200.0, v_dist);
	VERTEX *= dist_scale;

	// Transform world push into instance local space
	mat3 inv_m = inverse(mat3(MODEL_MATRIX));
	vec3 push_local = inv_m * push_world;
	VERTEX += push_local * bend * dist_scale;

	NORMAL = normalize(vec3(0.0, 1.0, 0.0));
	v_macro = sin(wpos.x * 0.028 + wpos.z * 0.021) * 0.5 + 0.5;
	v_bt = smoothstep(trans_d_start, trans_d_end, -wpos.z);
}

void fragment() {
	if (v_dist > 202.0) {
		discard;
	}
	vec3 r_c = mix(root_emerald, next_root, v_bt);
	vec3 m_c = mix(mid_meadow, next_mid, v_bt);
	vec3 t_c = mix(tip_sunlit_gold, next_tip, v_bt);

	vec3 col = mix(r_c, m_c, smoothstep(0.0, 0.48, v_height));
	col = mix(col, t_c, smoothstep(0.42, 1.0, v_height) * (0.68 + 0.32 * v_macro));
	ALBEDO = col;
	ROUGHNESS = 0.66;
	SPECULAR = 0.28;
}
