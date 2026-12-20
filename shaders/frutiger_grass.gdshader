shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;

// Biome A (natural painterly Ghibli / Breath of the Wild meadow greens — zero acid neon!)
uniform vec3 sun_crest_gold : source_color = vec3(0.42, 0.68, 0.24);
uniform vec3 mid_emerald : source_color = vec3(0.24, 0.54, 0.20);
uniform vec3 deep_teal_shade : source_color = vec3(0.14, 0.38, 0.19);
uniform vec3 wind_band_color : source_color = vec3(0.76, 0.93, 0.58);
uniform vec3 dry_sand : source_color = vec3(0.78, 0.69, 0.50);
uniform vec3 wet_sand : source_color = vec3(0.56, 0.47, 0.32);

// Biome B (next ahead of player for seamless spatial transition!)
uniform vec3 next_sun_crest : source_color = vec3(0.36, 0.68, 0.30);
uniform vec3 next_mid_emerald : source_color = vec3(0.16, 0.54, 0.32);
uniform vec3 next_deep_shade : source_color = vec3(0.08, 0.36, 0.28);
uniform vec3 next_wind_band_color : source_color = vec3(0.74, 0.95, 0.90);
uniform vec3 next_dry_sand : source_color = vec3(0.80, 0.74, 0.58);
uniform vec3 next_wet_sand : source_color = vec3(0.56, 0.49, 0.35);

uniform float trans_d_start = 1670.0;
uniform float trans_d_end = 1930.0;
uniform float desert_a : hint_range(0.0, 1.0) = 0.0;
uniform float desert_b : hint_range(0.0, 1.0) = 0.0;
uniform float metro_a : hint_range(0.0, 1.0) = 0.0;
uniform float metro_b : hint_range(0.0, 1.0) = 0.0;
uniform float coral_a : hint_range(0.0, 1.0) = 0.0;
uniform float coral_b : hint_range(0.0, 1.0) = 0.0;

uniform vec3 cliff_light : source_color = vec3(0.76, 0.72, 0.60);
uniform vec3 cliff_dark : source_color = vec3(0.38, 0.40, 0.37);
uniform vec3 next_cliff_light : source_color = vec3(0.76, 0.72, 0.60);
uniform vec3 next_cliff_dark : source_color = vec3(0.38, 0.40, 0.37);

varying vec3 world_pos;
varying vec3 world_norm;
varying float v_rel_water;
varying float v_lagoon_mask;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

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

// EXACT SAME meadow ground color function used by grass_blade.gdshader for invisible BotW roots!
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


// ---- v0.10.1 beach details: scattered seashells + subtle sand ripples (procedural, sand only) ----
vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// rgb = shell colour, a = coverage.  shadow_out = soft contact shadow under shells.
vec4 beach_shells(vec2 xz, float wet_f, inout float shadow_out) {
	float cell = 1.45;
	vec2 g = xz / cell;
	vec2 id = floor(g);
	vec4 best = vec4(0.0);
	float shadow = 0.0;
	for (int oy = -1; oy <= 1; oy++) {
		for (int ox = -1; ox <= 1; ox++) {
			vec2 nid = id + vec2(float(ox), float(oy));
			vec2 h = hash22(nid);
			float present = step(0.25, hash21(nid + 7.7));
			vec2 c = (nid + 0.22 + 0.56 * h) * cell;
			vec2 d = xz - c;
			float ang0 = hash21(nid + 3.1) * TAU;
			float ca = cos(ang0);
			float sa = sin(ang0);
			vec2 q0 = vec2(ca * d.x - sa * d.y, sa * d.x + ca * d.y);
			float kind = hash21(nid + 11.3);
			float sz = mix(0.40, 0.56, hash21(nid + 5.9));
			float cov = 0.0;
			float shade = 1.0;
			float edge = 0.0;
			vec3 scol = vec3(0.0);
			float tint = hash21(nid + 1.7);
			if (kind < 0.42) {
				// Scallop: clean fan opening upward from a small hinge, gently scalloped rim, radial ribs
				vec2 q = vec2(q0.x, -q0.y) / sz;
				vec2 qh = q - vec2(0.0, -0.55);
				float r = length(qh);
				float fa = atan(qh.x, max(qh.y, 0.0001));
				float in_fan = step(0.0, qh.y) * (1.0 - smoothstep(1.02, 1.10, abs(fa)));
				float lobe = 0.5 + 0.5 * cos(fa * 7.0);
				float rim_r = 1.12 + 0.045 * lobe;
				cov = in_fan * (1.0 - smoothstep(rim_r - 0.05, rim_r + 0.02, r));
				// hinge: small rounded base below the fan
				float hinge = 1.0 - smoothstep(0.16, 0.23, length((qh - vec2(0.0, -0.06)) * vec2(1.0, 1.3)));
				cov = max(cov, hinge);
				float ribs = 0.5 + 0.5 * cos(fa * 7.0);
				shade = mix(1.04, 0.82, ribs * smoothstep(0.18, 0.55, r));
				shade *= mix(0.94, 1.05, clamp(r / rim_r, 0.0, 1.0));
				// thin darker rim line
				edge = in_fan * smoothstep(rim_r - 0.12, rim_r - 0.03, r) * (1.0 - smoothstep(rim_r - 0.03, rim_r + 0.02, r));
				if (tint < 0.45) { scol = vec3(1.0, 0.96, 0.90); }
				else if (tint < 0.78) { scol = vec3(1.0, 0.76, 0.70); }
				else { scol = vec3(1.0, 0.88, 0.58); }
			} else if (kind < 0.78) {
				// Spiral shell: teardrop body, pointed spire at the back, curved growth bands
				vec2 q = q0 / sz;
				float t = clamp((q.y + 1.0) / 1.75, 0.0, 1.0); // 0 tip -> 1 mouth
				float half_w = 0.62 * pow(t, 0.75) * (1.0 - 0.25 * smoothstep(0.8, 1.0, t));
				float dxw = abs(q.x) / max(half_w, 0.001);
				float in_len = step(-1.0, q.y) * (1.0 - smoothstep(0.66, 0.78, q.y));
				cov = (1.0 - smoothstep(0.86, 1.0, dxw)) * in_len;
				// rounded mouth cap
				float mouth = 1.0 - smoothstep(0.80, 1.0, length((q - vec2(0.0, 0.55)) * vec2(1.0, 1.5)) / 0.62);
				cov = max(cov, mouth);
				// curved growth bands across the shell (darker grooves)
				float band = 0.5 + 0.5 * cos((q.y - 0.35 * q.x * q.x) * 15.0);
				shade = mix(0.74, 1.02, smoothstep(0.25, 0.75, band));
				// spiral grooves near the spire tip
				shade *= mix(0.70, 1.0, smoothstep(-1.0, -0.45, q.y));
				// darker rim for definition
				edge = smoothstep(0.70, 0.95, dxw) * in_len;
				edge = max(edge, smoothstep(0.70, 0.95, length((q - vec2(0.0, 0.55)) * vec2(1.0, 1.5)) / 0.62) * mouth);
				scol = (tint < 0.5) ? vec3(0.97, 0.84, 0.64) : vec3(0.96, 0.72, 0.62);
			} else {
				// Tiny pearl / coral speck
				float rr = length(q0) / (sz * 0.38);
				cov = 1.0 - smoothstep(0.65, 1.0, rr);
				shade = 1.0 - 0.18 * smoothstep(0.3, 1.0, rr);
				shade += 0.18 * (1.0 - smoothstep(0.0, 0.35, length(q0 / (sz * 0.38) - vec2(-0.25, 0.25))));
				scol = (tint < 0.5) ? vec3(1.0, 0.99, 0.97) : vec3(1.0, 0.64, 0.60);
			}
			cov *= present;
			edge *= present;
			vec2 ds = q0 - vec2(0.04, -0.04);
			shadow = max(shadow, (1.0 - smoothstep(sz * 0.6, sz * 1.25, length(ds))) * present);
			if (cov > best.a) {
				best = vec4(scol * shade * mix(0.90, 0.52, edge), cov);
			}
		}
	}
	shadow_out = shadow * (1.0 - clamp(best.a, 0.0, 1.0));
	best.a *= mix(1.0, 0.6, wet_f);
	return best;
}


// ---- v0.11.1 True Journey Desert Sand: silky plain sculptural dunes + delicate reflective micro-freckles (ZERO wavy lines!) ----
vec3 hash32(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yzz) * p3.zyx);
}

void compute_journey_sand(vec3 wpos, vec3 wnorm, vec3 view_world, float cam_dist, out vec3 out_albedo, out vec3 out_emission) {
	vec3 wn = normalize(wnorm);
	vec3 sun_dir = normalize(vec3(-0.46, 0.58, 0.67));
	float ndl = dot(wn, sun_dir);
	// Pure silky sculptural slope shading: sunlit golden-ochre crests -> warm amber/terracotta -> dusty-violet shadow troughs
	float wrap_lit = clamp(ndl * 0.66 + 0.38, 0.0, 1.0);
	float crest_hl = smoothstep(0.52, 0.96, wrap_lit);

	vec3 col_crest = vec3(0.84, 0.54, 0.20);
	vec3 col_mid = vec3(0.64, 0.34, 0.13);
	vec3 col_trough = vec3(0.32, 0.18, 0.24);

	vec3 sand = mix(col_trough, col_mid, smoothstep(0.08, 0.60, wrap_lit));
	sand = mix(sand, col_crest, crest_hl);

	// Soft golden grazing rim sheen along sunlit dune silhouettes
	float ndv = clamp(dot(wn, view_world), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.5) * smoothstep(0.32, 0.86, wrap_lit);
	sand = mix(sand, vec3(0.98, 0.74, 0.38), rim * 0.38);

	// Unmistakably visible, sparkling Journey view-dependent reflective silica freckles (ZERO wavy lines!)
	vec3 h_vec = normalize(sun_dir + view_world);
	float glint_fade = smoothstep(165.0, 8.0, cam_dist) * smoothstep(0.20, 0.72, wrap_lit);
	float sparkle = 0.0;
	if (glint_fade > 0.01) {
		// Layer 1: crisp medium sunlit silica freckles
		vec2 p1 = wpos.xz * 2.35;
		vec3 r1 = hash32(floor(p1));
		vec2 lf1 = fract(p1) - (0.20 + 0.60 * r1.xy);
		float dot1 = smoothstep(0.18, 0.03, length(lf1));
		vec3 fn1 = normalize(wn + (r1 - 0.5) * 0.65);
		float tw1 = 0.65 + 0.35 * sin(TIME * 3.2 + r1.x * 24.0 + r1.y * 17.0);
		float s1 = pow(max(dot(fn1, h_vec), 0.0), 14.0) * dot1 * step(0.42, r1.z) * tw1;

		// Layer 2: larger bright golden-white diamond glints scattered sparsely
		vec2 p2 = wpos.xz * 1.35 + vec2(17.3, -9.1);
		vec3 r2 = hash32(floor(p2));
		vec2 lf2 = fract(p2) - (0.22 + 0.56 * r2.xy);
		float dot2 = smoothstep(0.14, 0.02, length(lf2));
		vec3 fn2 = normalize(wn + (r2 - 0.5) * 0.55);
		float tw2 = 0.60 + 0.40 * sin(TIME * 2.6 + r2.z * 31.0);
		float s2 = pow(max(dot(fn2, h_vec), 0.0), 12.0) * dot2 * step(0.55, r2.x) * tw2;

		// Layer 3: fine foreground micro-freckles
		vec2 p3 = wpos.xz * 4.2 + vec2(-11.4, 23.7);
		vec3 r3 = hash32(floor(p3));
		vec2 lf3 = fract(p3) - (0.22 + 0.56 * r3.xy);
		float dot3 = smoothstep(0.22, 0.04, length(lf3));
		vec3 fn3 = normalize(wn + (r3 - 0.5) * 0.72);
		float s3 = pow(max(dot(fn3, h_vec), 0.0), 18.0) * dot3 * step(0.48, r3.y);

		sparkle = clamp((s1 * 1.55 + s2 * 1.85 + s3 * 1.15) * glint_fade, 0.0, 2.2);
	}

	out_albedo = sand;
	out_emission = vec3(1.0, 0.95, 0.74) * sparkle * 1.95;
}

// v0.13.0: Stylized BotW / Sonic Frontiers / Final Fantasy highland cliff faces (organic rock blocks + subtle irregular strata + overhanging turf lip!)
vec3 apply_terraced_cliff(vec3 base_col, vec3 wpos, vec3 wnorm, vec3 c_light, vec3 c_dark, float slope_rock, inout vec3 io_nrm, inout float io_nrm_depth) {
	vec3 wn = normalize(wnorm);
	vec2 side_uv = (abs(wn.x) > abs(wn.z)) ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
	vec3 r_tex = texture(rock_albedo, side_uv * 0.075).rgb;
	vec3 r_nrm = texture(rock_normal, side_uv * 0.075).rgb;
	float r_lum = clamp(dot(r_tex, vec3(0.333)) * 1.25, 0.0, 1.0);

	// Organic blocky cliff facets + irregular non-repeating geological strata (ZERO zebra stripes!)
	float n_macro = vnoise(side_uv * 0.065);
	float n_block = vnoise(vec2(side_uv.x * 0.14 + n_macro * 1.4, side_uv.y * 0.06));
	float n_strata = vnoise(vec2(side_uv.x * 0.025, wpos.y * 0.19 + n_macro * 2.4));
	float n_fine = vnoise(side_uv * 0.34);
	// Quantized painterly stone planes (BotW/Sonic Frontiers chiseled cliff look)
	float rock_tone = clamp(n_strata * 0.42 + n_block * 0.34 + r_lum * 0.16 + n_fine * 0.08, 0.0, 1.0);
	float chiseled = mix(rock_tone, floor(rock_tone * 4.0 + 0.5) / 4.0, 0.32);

	// Directional sunlit face lift vs cool shaded cliff crevices
	float sun_face = clamp(dot(wn, normalize(vec3(-0.42, 0.68, 0.58))) * 0.5 + 0.5, 0.0, 1.0);
	vec3 rock_col = mix(c_dark, c_light, clamp(chiseled * 0.66 + sun_face * 0.38, 0.0, 1.0));
	// Crisp subtle sunlit rock ledge catchlight on protruding strata shelves
	float ledge_hl = smoothstep(0.66, 0.88, n_strata) * smoothstep(0.45, 0.82, sun_face);
	rock_col += c_light * ledge_hl * 0.15;

	// Organic overhanging grass/turf lip right along the top shoulder of every terraced cliff!
	float lip_noise = (vnoise(wpos.xz * 0.22) - 0.5) * 0.14 + (n_block - 0.5) * 0.06;
	float turf_lip = smoothstep(0.63, 0.76, wn.y + lip_noise);
	float cliff_mask = clamp(slope_rock * (1.0 - turf_lip), 0.0, 1.0);

	// Rich darkened overhang shadow band right underneath the lush overhanging grass lip
	float overhang_ao = smoothstep(0.46, 0.65, wn.y) * (1.0 - turf_lip);
	rock_col *= (1.0 - overhang_ao * 0.26);

	io_nrm = mix(io_nrm, r_nrm, cliff_mask);
	io_nrm_depth = mix(io_nrm_depth, 0.58, cliff_mask);
	return mix(base_col, rock_col, cliff_mask);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_rel_water = COLOR.r * 10.0 - 5.0;
	v_lagoon_mask = COLOR.g;
}

void fragment() {
	float d = -world_pos.z;
	float bt = smoothstep(trans_d_start, trans_d_end, d);
	float desert_f = mix(desert_a, desert_b, bt);

	vec3 col;
	vec3 final_nrm = vec3(0.5, 0.5, 1.0);
	float final_nrm_depth = 0.0;
	float final_rough = 0.76;
	float final_spec = 0.16;
	vec3 final_em = vec3(0.0);

	vec3 c_cliff_l = mix(cliff_light, next_cliff_light, bt);
	vec3 c_cliff_d = mix(cliff_dark, next_cliff_dark, bt);
	float slope_rock = 1.0 - smoothstep(0.52, 0.76, world_norm.y);

	if (desert_f > 0.99) {
		// Fast-path Journey Golden Desert + layered sandstone canyon cliffs on steep flanks!
		vec3 to_cam = CAMERA_POSITION_WORLD - world_pos;
		float cam_dist = length(to_cam);
		vec3 view_world = to_cam / max(cam_dist, 0.001);
		compute_journey_sand(world_pos, world_norm, view_world, cam_dist, col, final_em);
		final_rough = 0.52;
		final_spec = 0.54;
		if (slope_rock > 0.01) {
			col = apply_terraced_cliff(col, world_pos, world_norm, c_cliff_l, c_cliff_d, slope_rock, final_nrm, final_nrm_depth);
			final_em *= (1.0 - slope_rock);
			final_rough = mix(final_rough, 0.84, slope_rock);
		}
	} else {
		vec3 c_dsand = mix(dry_sand, next_dry_sand, bt);
		vec3 c_wsand = mix(wet_sand, next_wet_sand, bt);

		// Soft painterly Mario Sunshine / BotW meadow ground (lean ALU for locked 60 FPS!)
		vec3 grass_col = compute_meadow_color(world_pos, world_norm, bt);
		float soft_grain = vnoise(world_pos.xz * 0.75);
		grass_col *= mix(0.96, 1.04, soft_grain);

		// Sandy shoreline & riverbed around rivers (guarded so meadow pixels skip 3x3 shell loop!)
		float sand_zone = v_lagoon_mask * (1.0 - smoothstep(0.85, 2.55, v_rel_water));
		float wet_f = 1.0 - smoothstep(-0.35, 0.55, v_rel_water);
		col = grass_col;
		if (sand_zone > 0.01) {
			vec3 sand_col = mix(c_dsand, c_wsand, wet_f);
			sand_col *= mix(0.94, 1.05, soft_grain);
			if (sand_zone > 0.78) {
				float bshadow = 0.0;
				vec4 shells = beach_shells(world_pos.xz, wet_f, bshadow);
				float shell_on_sand = smoothstep(0.80, 0.95, sand_zone);
				sand_col *= 1.0 - 0.14 * bshadow * shell_on_sand;
				sand_col = mix(sand_col, shells.rgb, clamp(shells.a, 0.0, 1.0) * shell_on_sand);
			}
			col = mix(col, sand_col, clamp(sand_zone, 0.0, 1.0));
		}

		// Terraced highland cliff rock strata + overhanging turf lip (triplanar side projection!)
		final_nrm = texture(grass_normal, world_pos.xz * 0.085).rgb;
		final_nrm_depth = 0.16;
		if (slope_rock > 0.01) {
			col = apply_terraced_cliff(col, world_pos, world_norm, c_cliff_l, c_cliff_d, slope_rock, final_nrm, final_nrm_depth);
		}

		final_rough = mix(0.82, 0.36, clamp(wet_f * sand_zone, 0.0, 1.0));
		final_spec = mix(0.14, 0.50, clamp(wet_f * sand_zone, 0.0, 1.0));

		if (desert_f > 0.001) {
			vec3 to_cam = CAMERA_POSITION_WORLD - world_pos;
			float cam_dist = length(to_cam);
			vec3 view_world = to_cam / max(cam_dist, 0.001);
			vec3 d_alb;
			vec3 d_em;
			compute_journey_sand(world_pos, world_norm, view_world, cam_dist, d_alb, d_em);
			col = mix(col, d_alb, desert_f);
			final_em = d_em * desert_f;
			final_nrm = mix(final_nrm, vec3(0.5, 0.5, 1.0), desert_f);
			final_nrm_depth = mix(final_nrm_depth, 0.0, desert_f);
			final_rough = mix(final_rough, 0.52, desert_f);
			final_spec = mix(final_spec, 0.54, desert_f);
		}
	}

	// Biome 4: Sunlit Coral Lagoon — rich sunlit turquoise-pearly dunes with vivid underwater caustic ribbons!
	float coral_f = mix(coral_a, coral_b, bt);
	if (coral_f > 0.001) {
		float c1 = sin(world_pos.x * 0.24 + world_pos.z * 0.18 + TIME * 1.4) * cos(world_pos.x * 0.16 - world_pos.z * 0.26 - TIME * 1.1);
		float c2 = sin((world_pos.x - world_pos.z) * 0.34 + TIME * 1.9);
		float caustic = pow(clamp(0.5 + 0.5 * (c1 * 0.65 + c2 * 0.35), 0.0, 1.0), 3.6);
		float sun_l = clamp(dot(normalize(world_norm), normalize(vec3(-0.35, 0.82, 0.42))) * 0.5 + 0.5, 0.0, 1.0);
		vec3 pearl_dune = mix(vec3(0.08, 0.46, 0.62), vec3(0.54, 0.88, 0.86), smoothstep(0.18, 0.90, sun_l));
		col = mix(col, pearl_dune, coral_f * 0.62);
		final_em += vec3(0.32, 0.96, 0.92) * caustic * coral_f * 0.42;
		final_rough = mix(final_rough, 0.26, coral_f);
		final_spec = mix(final_spec, 0.86, coral_f);
	}
	// Biome 6: Aqua Glass Metropolis — sleek glossy white-ceramic & deep reflective cerulean-teal glass hills!
	float metro_f = mix(metro_a, metro_b, bt);
	if (metro_f > 0.001) {
		vec2 g_uv = abs(fract(world_pos.xz * 0.075) - 0.5);
		float grid_line = 1.0 - smoothstep(0.455, 0.495, max(g_uv.x, g_uv.y));
		float inv_grid = 1.0 - grid_line;
		float sheen = smoothstep(0.20, 0.92, dot(normalize(world_norm), normalize(vec3(-0.38, 0.82, 0.42))));
		vec3 ceramic = mix(vec3(0.09, 0.48, 0.72), vec3(0.78, 0.94, 0.99), sheen);
		ceramic = mix(ceramic, vec3(0.04, 0.34, 0.58), inv_grid * 0.48);
		col = mix(col, ceramic, metro_f * 0.80);
		final_em += vec3(0.16, 0.78, 0.96) * inv_grid * metro_f * 0.22;
		final_nrm = mix(final_nrm, vec3(0.5, 0.5, 1.0), metro_f * 0.85);
		final_nrm_depth = mix(final_nrm_depth, 0.08, metro_f);
		final_rough = mix(final_rough, 0.09, metro_f);
		final_spec = mix(final_spec, 0.96, metro_f);
	}

	ALBEDO = col;
	EMISSION = final_em;
	NORMAL_MAP = final_nrm;
	NORMAL_MAP_DEPTH = final_nrm_depth;
	ROUGHNESS = final_rough;
	SPECULAR = final_spec;
}
