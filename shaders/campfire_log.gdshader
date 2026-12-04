shader_type spatial;
render_mode unshaded, cull_back;

// P6: the logs use the same five-step language as the stones.

uniform vec3 moon_dir = vec3(-0.35, 0.86, 0.38);
uniform vec3 moon_color = vec3(0.62, 0.70, 1.00);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 to_fire = normalize(vec3(0.0, 0.14, 0.0) - wpos);
	float lit = clamp(dot(n, to_fire), 0.0, 1.0);
	float moon = max(dot(n, normalize(moon_dir)), 0.0);
	float up = max(n.y, 0.0);
	float intensity = lit * 0.9 + moon * 0.22;

	// Cut end grain catches more light than the bark.
	float end_face = smoothstep(0.72, 0.92, abs(n.y));

	vec3 c0 = vec3(0.030, 0.018, 0.012);
	vec3 c1 = vec3(0.070, 0.038, 0.022);
	vec3 c2 = vec3(0.170, 0.085, 0.042);
	vec3 c3 = vec3(0.360, 0.180, 0.080);
	vec3 c4 = vec3(0.640, 0.380, 0.180);

	vec3 col;
	if (intensity <= 0.055) {
		col = c0;
	} else if (intensity <= 0.150) {
		col = c1;
	} else if (intensity <= 0.320) {
		col = c2;
	} else if (intensity <= 0.600) {
		col = c3;
	} else {
		col = c4;
	}
	col = mix(col, col * vec3(1.35, 1.15, 0.85), end_face);

	// A3: whatever faces up near the fire picks up its warmth, even if the
	// face normal does not point straight at the flames.
	float dist = length(wpos.xz);
	float near_fire = exp(-dist * dist * 9.0);
	col = mix(col, vec3(0.95, 0.46, 0.18), near_fire * (0.30 + 0.55 * up));

	ALBEDO = col;
}
