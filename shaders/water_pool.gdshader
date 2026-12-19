shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 shallow_turquoise : source_color = vec3(0.12, 0.88, 0.84);
uniform vec3 mid_lagoon_cyan : source_color = vec3(0.04, 0.60, 0.86);
uniform vec3 deep_sapphire : source_color = vec3(0.02, 0.25, 0.60);
uniform vec3 sky_reflect : source_color = vec3(0.68, 0.93, 1.0);
uniform vec3 foam_color : source_color = vec3(0.95, 0.99, 1.0);

// Dynamic hydrodynamic Kelvin V-wake, concentric ripples & frozen Crystal Alpine ice uniforms!
uniform vec3 gary_water_pos = vec3(0.0, -999.0, 0.0);
uniform vec2 gary_water_dir = vec2(0.0, -1.0);
uniform float skim_intensity = 0.0;
uniform float ripple_time = 0.0;
uniform float ripple_amp = 0.0;
uniform float is_frozen = 0.0;

varying vec3 world_pos;
varying float v_depth_m;
varying float v_flow_dir;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float organic_caustics(vec2 p, float t) {
	vec2 w1 = p * 0.58 + vec2(sin(p.y * 0.45 + t * 0.9) * 0.8, cos(p.x * 0.42 - t * 0.8) * 0.8);
	float a = sin(w1.x * 1.9 + t * 1.1) * cos(w1.y * 1.7 - t * 0.9);
	vec2 w2 = p * 0.92 - vec2(cos(p.y * 0.6 - t * 1.1) * 0.65, sin(p.x * 0.55 + t * 1.0) * 0.65);
	float b = sin(w2.x * 2.1 - t * 1.3 + a * 0.9) * cos(w2.y * 2.0 + t * 1.0);
	float c = (a + b) * 0.5;
	float ribbon = 1.0 - abs(c);
	return pow(clamp(ribbon, 0.0, 1.0), 5.2);
}

float ice_cracks(vec2 p) {
	vec2 g = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = o + vec2(hash21(g + o), hash21(g + o + vec2(13.7, 29.1))) - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float edge = sqrt(d2) - sqrt(d1);
	return 1.0 - smoothstep(0.015, 0.085, edge);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_depth_m = COLOR.r * 4.5;
	v_flow_dir = (COLOR.g > 0.5) ? 1.0 : -1.0;
	float liquid = 1.0 - smoothstep(0.25, 0.75, is_frozen);
	float damp = smoothstep(0.0, 0.6, v_depth_m) * liquid;

	float wave = sin(world_pos.x * 0.85 - v_flow_dir * TIME * 3.1) * cos(world_pos.z * 0.9 + TIME * 1.7) * 0.035 * damp;

	// Dynamic concentric ripples + V-wake crest displacement around Gary!
	if (ripple_amp > 0.01 && liquid > 0.05) {
		vec2 rel = world_pos.xz - gary_water_pos.xz;
		float dist = length(rel);
		if (dist < 18.0) {
			float env = exp(-dist * 0.22) * ripple_amp * damp;
			wave += sin(dist * 3.4 - ripple_time * 12.5) * 0.20 * env;
		}
		if (skim_intensity > 0.05) {
			vec2 fwd = normalize(gary_water_dir);
			vec2 right = vec2(-fwd.y, fwd.x);
			float behind = -dot(rel, fwd);
			float side = abs(dot(rel, right));
			if (behind > -0.5 && behind < 16.0) {
				float arm_x = 0.72 + behind * 0.44;
				float arm_d = abs(side - arm_x);
				float arm_h = exp(-arm_d * arm_d * 2.2) * exp(-max(0.0, behind) * 0.13) * smoothstep(-0.4, 0.8, behind);
				wave += arm_h * 0.28 * skim_intensity * damp;
			}
		}
	}
	VERTEX.y += wave;
}

void fragment() {
	float edge_fade = smoothstep(0.02, 0.30, v_depth_m);
	vec3 v = normalize(VIEW);
	float frozen_f = smoothstep(0.25, 0.75, is_frozen);

	// --- LIQUID RIVER SHADING ---
	vec2 flow_p = world_pos.xz - vec2(v_flow_dir * TIME * 2.8, 0.0);
	float nx = cos(flow_p.x * 1.6 + flow_p.y * 0.5 + TIME * 1.6) * 0.05;
	float nz = sin(flow_p.y * 1.7 - flow_p.x * 0.35 - TIME * 1.4) * 0.048;

	// Organic hydrodynamic Kelvin V-wake + frothy center trail + concentric ripple rings!
	vec2 rel = world_pos.xz - gary_water_pos.xz;
	float dist_g = length(rel);
	float wake_foam = 0.0;
	if (ripple_amp > 0.01 && dist_g < 18.0 && frozen_f < 0.95) {
		float liq = 1.0 - frozen_f;
		// Concentric radial ripples
		vec2 rdir = dist_g > 0.05 ? (rel / dist_g) : vec2(1.0, 0.0);
		float env = exp(-dist_g * 0.22) * ripple_amp * liq;
		float r_cos = cos(dist_g * 3.4 - ripple_time * 12.5);
		nx += rdir.x * r_cos * 0.24 * env;
		nz += rdir.y * r_cos * 0.24 * env;
		float ring_peak = pow(clamp(sin(dist_g * 3.4 - ripple_time * 12.5) * 0.5 + 0.5, 0.0, 1.0), 3.4);
		wake_foam = max(wake_foam, ring_peak * env * 0.92);

		// Graceful V-shaped Kelvin wake arms + churning foam trail directly on the water surface!
		if (skim_intensity > 0.05) {
			vec2 fwd = normalize(gary_water_dir);
			vec2 right = vec2(-fwd.y, fwd.x);
			float behind = -dot(rel, fwd);
			float side = abs(dot(rel, right));
			if (behind > -0.8 && behind < 18.0) {
				float fade_len = exp(-max(0.0, behind) * 0.13) * smoothstep(-0.7, 0.45, behind);
				// Flowing lacy foam breakup noise so it reads like real churning water spray!
				float f_noise = vnoise(vec2(side * 2.2, behind * 1.4 - TIME * 9.5)) * 0.65
				              + vnoise(vec2(side * 5.0 + 3.1, behind * 3.6 - TIME * 15.0)) * 0.35;
				// Two diverging Kelvin V-wake arms (~24 deg)
				float arm_x = 0.68 + max(0.0, behind) * 0.44;
				float arm_w = 0.38 + max(0.0, behind) * 0.08;
				float arm = exp(-pow((side - arm_x) / arm_w, 2.0));
				float arm_froth = arm * smoothstep(0.24, 0.78, f_noise + 0.25 * (1.0 - max(0.0, behind) / 14.0));
				// Secondary inner feathered chevron ripples
				float chev = sin((behind * 1.8 - side * 2.4) * 2.6 - TIME * 10.0) * 0.5 + 0.5;
				float inner = smoothstep(arm_x + 0.3, 0.0, side) * pow(chev, 2.4) * 0.42;
				// Bright bow splash collar right around Gary's contact point
				float collar = exp(-dist_g * dist_g * 0.65) * smoothstep(0.18, 0.75, f_noise + 0.25);
				// Soft frothy center trail right behind Gary
				float center_trail = exp(-side * side * 1.45) * smoothstep(0.32, 0.82, f_noise) * 0.62;

				float total_wake = clamp((arm_froth * 1.15 + inner + collar * 0.95 + center_trail) * fade_len * skim_intensity * liq, 0.0, 0.98);
				wake_foam = max(wake_foam, total_wake);
				// Tilt water normal along wake ridges for crisp sunlit specular highlights!
				float side_sign = dot(rel, right) >= 0.0 ? 1.0 : -1.0;
				nx += right.x * side_sign * arm * fade_len * 0.34 * skim_intensity * liq;
				nz += right.y * side_sign * arm * fade_len * 0.34 * skim_intensity * liq;
			}
		}
	}

	vec3 n_liq = normalize(NORMAL + vec3(nx, 0.0, nz));
	float ndv = clamp(dot(n_liq, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.0);

	float d_mid = smoothstep(0.15, 1.35, v_depth_m);
	float d_deep = smoothstep(1.05, 3.00, v_depth_m);
	vec3 water_col = mix(shallow_turquoise, mid_lagoon_cyan, d_mid);
	water_col = mix(water_col, deep_sapphire, d_deep);

	float c_soft = organic_caustics(flow_p, TIME);
	float c_fine = organic_caustics(flow_p * 1.6 + vec2(3.7, -2.1), TIME * 1.25);
	float caust = clamp(c_soft * 0.72 + c_fine * 0.45, 0.0, 1.0) * (1.0 - d_deep * 0.45);
	water_col = mix(water_col, vec3(0.80, 0.99, 1.0), caust * 0.56);

	float streak = pow(clamp(sin(flow_p.y * 1.45 + sin(flow_p.x * 0.22) * 1.6) * 0.5 + 0.5, 0.0, 1.0), 6.0);
	water_col = mix(water_col, foam_color, streak * 0.16 * smoothstep(0.3, 1.2, v_depth_m));
	water_col = mix(water_col, sky_reflect, fresnel * 0.44);

	float wave_lap = sin(flow_p.x * 1.1 + world_pos.z * 1.1 + TIME * 1.8) * 0.07;
	float foam_band = (1.0 - smoothstep(0.03, 0.44 + wave_lap, v_depth_m)) * smoothstep(0.0, 0.04, v_depth_m);
	float foam_wisps = smoothstep(0.28, 0.82, sin(flow_p.x * 2.1 - world_pos.z * 2.2) * 0.5 + 0.5);
	float foam = clamp(foam_band * (0.55 + 0.45 * foam_wisps) + wake_foam, 0.0, 0.98);
	water_col = mix(water_col, foam_color, clamp(foam * 0.92, 0.0, 0.96));

	// --- FROZEN CRYSTAL ALPINE ICE SHADING ---
	float crack1 = ice_cracks(world_pos.xz * 0.24);
	float crack2 = ice_cracks(world_pos.xz * 0.58 + vec2(4.2, -3.1)) * 0.55;
	float cracks = clamp(crack1 + crack2, 0.0, 1.0);
	vec3 ice_col = mix(vec3(0.64, 0.88, 0.98), vec3(0.34, 0.72, 0.94), d_mid);
	ice_col = mix(ice_col, vec3(0.18, 0.50, 0.82), d_deep * 0.75);
	ice_col = mix(ice_col, vec3(0.94, 0.98, 1.0), cracks * 0.58);
	float frost_rim = 1.0 - smoothstep(0.05, 0.55, v_depth_m);
	ice_col = mix(ice_col, vec3(0.90, 0.96, 1.0), frost_rim * 0.72);
	ice_col = mix(ice_col, vec3(0.88, 0.96, 1.0), fresnel * 0.48);

	NORMAL = mix(n_liq, NORMAL, frozen_f);
	ALBEDO = mix(water_col, ice_col, frozen_f);
	vec3 liq_em = vec3(0.18, 0.72, 0.86) * (caust * 0.14 + wake_foam * 0.28);
	vec3 ice_em = vec3(0.42, 0.76, 0.94) * (0.10 + cracks * 0.20);
	EMISSION = mix(liq_em, ice_em, frozen_f);
	ROUGHNESS = mix(0.08, 0.05, frozen_f);
	METALLIC = mix(0.04, 0.12, frozen_f);
	SPECULAR = mix(0.76, 0.94, frozen_f);

	float base_alpha = edge_fade * mix(0.32, 0.88, smoothstep(0.12, 2.4, v_depth_m));
	float liq_alpha = clamp((max(base_alpha, foam * 0.86 * edge_fade) + fresnel * 0.12 * edge_fade), 0.0, 0.97);
	float ice_alpha = clamp(edge_fade * mix(0.76, 0.96, smoothstep(0.05, 1.4, v_depth_m)), 0.0, 0.97);
	ALPHA = mix(liq_alpha, ice_alpha, frozen_f);
}
