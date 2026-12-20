shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// EXACT SAME terrain uniforms so root color (v_height 0.0..0.32) is 100% indistinguishable from the hill!
uniform vec3 sun_crest_gold : source_color = vec3(0.42, 0.68, 0.24);
uniform vec3 mid_emerald : source_color = vec3(0.24, 0.54, 0.20);
uniform vec3 deep_teal_shade : source_color = vec3(0.14, 0.38, 0.19);
uniform vec3 tip_sunlit_gold : source_color = vec3(0.52, 0.78, 0.28);
uniform vec3 wind_band_color : source_color = vec3(0.76, 0.93, 0.58);

uniform vec3 next_sun_crest : source_color = vec3(0.36, 0.68, 0.30);
uniform vec3 next_mid_emerald : source_color = vec3(0.16, 0.54, 0.32);
uniform vec3 next_deep_shade : source_color = vec3(0.08, 0.36, 0.28);
uniform vec3 next_tip : source_color = vec3(0.46, 0.80, 0.36);
uniform vec3 next_wind_band_color : source_color = vec3(0.74, 0.95, 0.90);

uniform float trans_d_start = 1670.0;
uniform float trans_d_end = 1930.0;

// Interactive Gary push/parting, landing squash & 5-point trailing wake ring!
uniform vec3 gary_pos = vec3(0.0, -999.0, 0.0);
uniform vec3 gary_vel = vec3(0.0, 0.0, -20.0);
uniform float gary_squash = 0.0;
uniform vec4 trail_pts[20];

varying float v_height;
varying float v_dist;
varying float v_bt;
varying float v_wind_band;
varying vec3 v_world_pos;
varying vec3 v_surf_norm;
varying vec3 v_view_norm;

// v0.13.0: Sweeping Final Fantasy / Sonic Frontiers rolling wind-light currents (EXACT SAME math as grass_blade.gdshader!)
float wind_band_wave(vec2 xz, float t) {
	float warp1 = sin(xz.x * 0.0085 - xz.y * 0.011 + t * 0.28) * 2.1;
	float diag1 = xz.x * 0.016 + xz.y * 0.024 - t * 1.05 + warp1;
	float w1 = sin(diag1) * 0.5 + 0.5;
	float band1 = smoothstep(0.46, 0.94, w1);

	float diag2 = xz.x * 0.026 - xz.y * 0.018 - t * 1.45 + cos(xz.y * 0.014) * 1.2;
	float w2 = sin(diag2) * 0.5 + 0.5;
	float band2 = smoothstep(0.58, 0.96, w2);

	float combined = clamp(band1 * 0.78 + band2 * 0.34, 0.0, 1.0);
	return combined * combined * (3.0 - 2.0 * combined);
}

vec3 compute_meadow_color(vec3 wpos, vec3 wnorm, float bt) {
	vec3 c_crest = mix(sun_crest_gold, next_sun_crest, bt);
	vec3 c_mid = mix(mid_emerald, next_mid_emerald, bt);
	vec3 c_deep = mix(deep_teal_shade, next_deep_shade, bt);
	vec3 c_wind = mix(wind_band_color, next_wind_band_color, bt);

	float macro1 = sin(wpos.x * 0.024 + wpos.z * 0.018) * 0.5 + 0.5;
	float macro2 = cos(wpos.x * 0.013 - wpos.z * 0.026 + 1.1) * 0.5 + 0.5;
	float macro = clamp(macro1 * 0.60 + macro2 * 0.40, 0.0, 1.0);
	float sun_facing = clamp(dot(normalize(wnorm), normalize(vec3(-0.38, 0.82, 0.42))) * 0.5 + 0.5, 0.0, 1.0);

	vec3 col = mix(c_deep, c_mid, smoothstep(0.16, 0.76, sun_facing));
	col = mix(col, c_crest, smoothstep(0.34, 0.92, macro * 0.52 + sun_facing * 0.48));

	// Occasional warm sunlit yellow-green / golden-lime meadow patches (only on green meadows, not snowy alpine!)
	float is_meadow = smoothstep(0.12, 0.35, c_mid.g - c_mid.b);
	float p_n = sin(wpos.x * 0.031 + wpos.z * 0.023 + 0.7) * cos(wpos.x * 0.019 - wpos.z * 0.027 - 0.5) * 0.5 + 0.5;
	float yellow_patch = smoothstep(0.64, 0.88, p_n) * is_meadow;
	col = mix(col, vec3(0.70, 0.84, 0.22), yellow_patch * 0.50);

	float wband = wind_band_wave(wpos.xz, TIME);
	// Cool emerald shadow trough between wind crests -> warm sunlit golden-lime wind waves!
	col *= mix(0.90, 1.06, wband);
	col = mix(col, c_wind, wband * 0.52);
	return col;
}

vec3 calc_trail_push(vec3 wpos, vec4 tr) {
	if (tr.w <= 0.01) return vec3(0.0);
	vec2 d = wpos.xz - tr.xz;
	float dist = length(d);
	float dy = abs(wpos.y - tr.y);
	float rad = 4.6;
	if (dist < rad && dy < 3.6) {
		float f = 1.0 - smoothstep(0.0, rad, dist);
		f = pow(f, 1.35) * tr.w;
		vec2 dir = dist > 0.01 ? (d / dist) : vec2(1.0, 0.0);
		return vec3(dir.x * f * 1.48, -f * 1.08, dir.y * f * 1.48);
	}
	return vec3(0.0);
}

void vertex() {
	v_height = clamp(1.0 - UV.y, 0.0, 1.0);
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_pos = wpos;
	// Tuft local +Y was aligned to exact terrain surface normal in terrain_course.gd!
	v_surf_norm = normalize((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	v_view_norm = normalize((VIEW_MATRIX * vec4(v_surf_norm, 0.0)).xyz);

	float bend = v_height * v_height;

	// Wide silky rolling wind wave leaning blades smoothly in unison!
	v_wind_band = wind_band_wave(wpos.xz, TIME);
	float gust = 0.16 + v_wind_band * 0.62;
	float micro = sin(TIME * 2.8 + wpos.x * 0.45 + wpos.z * 0.35) * 0.08;
	vec3 push_world = vec3(gust + micro, -v_wind_band * 0.18, gust * 0.56 - micro * 0.3);

	// Wide, strong interactive push/parting & landing flatten around Gary!
	vec2 gd = wpos.xz - gary_pos.xz;
	float gdist = length(gd);
	float gdy = abs(wpos.y - gary_pos.y);
	float g_rad = 5.0 + gary_squash * 1.6;
	if (gdist < g_rad && gdy < 3.8) {
		float f = 1.0 - smoothstep(0.0, g_rad, gdist);
		f = pow(f, 1.3);
		vec2 out_dir = gdist > 0.02 ? (gd / gdist) : vec2(0.0, -1.0);
		vec2 fwd_dir = length(gary_vel.xz) > 0.5 ? normalize(gary_vel.xz) : vec2(0.0, -1.0);
		vec2 push_dir = normalize(out_dir * 0.76 + fwd_dir * 0.42);
		float amp = 1.95 + gary_squash * 1.10;
		push_world.x += push_dir.x * f * amp;
		push_world.z += push_dir.y * f * amp;
		push_world.y -= f * (1.18 + gary_squash * 0.42);
	}

	// 20-point persistent flattened wake behind Gary so downed grass STAYS down!
	vec3 best_trail = vec3(0.0);
	float best_mag = 0.0;
	for (int ti = 0; ti < 20; ti++) {
		vec3 tp = calc_trail_push(wpos, trail_pts[ti]);
		float tm = dot(tp, tp);
		if (tm > best_mag) {
			best_mag = tm;
			best_trail = tp;
		}
	}
	push_world += best_trail;

	// Smooth distance shrink (85m..138m) so distant grass melts seamlessly into the terrain!
	vec3 cam_pos = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_dist = length(wpos - cam_pos);
	float dist_scale = 1.0 - smoothstep(64.0, 110.0, v_dist);
	VERTEX *= dist_scale;

	mat3 inv_m = inverse(mat3(MODEL_MATRIX));
	vec3 push_local = inv_m * push_world;
	VERTEX += push_local * bend * dist_scale;

	// Use the EXACT terrain surface normal (local +Y = exact ground normal) so lighting matches the hill 100%!
	NORMAL = vec3(0.0, 1.0, 0.0);
	v_bt = smoothstep(trans_d_start, trans_d_end, -wpos.z);
}

void fragment() {
	if (v_dist > 112.0) {
		discard;
	}
	// CRITICAL: Force EXACT terrain view-space normal on BOTH front & back faces -> ZERO dark blades & 100% invisible roots!
	NORMAL = normalize(v_view_norm);
	// 1. EXACT ground color right beneath this blade -> base (v_height 0.0..0.32) is 100% INVISIBLE!
	vec3 ground_col = compute_meadow_color(v_world_pos, v_surf_norm, v_bt);

	// 2. Soft Breath-of-the-Wild diffuminated blend from exact ground color -> sunlit blade tips!
	vec3 tip_c = mix(tip_sunlit_gold, next_tip, v_bt);
	vec3 wind_c = mix(wind_band_color, next_wind_band_color, v_bt);
	float tip_grad = smoothstep(0.32, 0.98, v_height);
	vec3 col = mix(ground_col, tip_c, tip_grad * 0.56);

	// 3. Broad, silky rolling wind-wave highlight sweeping across the tips (whiteish-lime in Aero Meadow!)
	float band_mix = v_wind_band * smoothstep(0.24, 0.95, v_height) * 0.68;
	col = mix(col, wind_c, band_mix);

	// 4. Smoothly fade tip contrast out with distance so far blades vanish invisibly into the hillside!
	float dist_blend = smoothstep(68.0, 128.0, v_dist);
	col = mix(col, ground_col, dist_blend * 0.85);

	ALBEDO = col;
	// Match terrain roughness & subtle sunlit translucency on blade tips only (zero root seam!)
	ROUGHNESS = 0.84;
	SPECULAR = 0.12;
	EMISSION = col * (0.04 * tip_grad + 0.08 * band_mix) * (1.0 - dist_blend);
}
