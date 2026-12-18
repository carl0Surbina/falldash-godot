shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 rock_warm : source_color = vec3(0.62, 0.58, 0.52);
uniform vec3 rock_cool : source_color = vec3(0.36, 0.38, 0.36);
uniform vec3 moss_cap : source_color = vec3(0.28, 0.60, 0.18);

varying vec3 v_wpos;
varying vec3 v_wnrm;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float grain = sin(v_wpos.x * 2.4 + v_wpos.y * 3.1) * cos(v_wpos.z * 2.7 - v_wpos.x * 1.5) * 0.5 + 0.5;
	vec3 stone = mix(rock_cool, rock_warm, smoothstep(0.15, 0.85, grain * 0.6 + v_wnrm.y * 0.4));
	float moss = smoothstep(0.58, 0.86, v_wnrm.y + (grain - 0.5) * 0.25);
	ALBEDO = mix(stone, moss_cap, moss * 0.82);
	ROUGHNESS = mix(0.82, 0.74, moss);
	SPECULAR = 0.12;
}
