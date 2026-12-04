shader_type spatial;
render_mode unshaded, cull_back;

// Cel-shaded cartoon stones: three flat tones with narrow edges, a warm glow
// on the fire side, and a crisp dark outline. The shape stays rounded (smooth
// normals); the cartoon look comes from the shading, not the geometry.

uniform float variation = 0.0;
uniform vec3 fire_pos = vec3(0.0, 0.14, 0.0);
uniform vec3 stone_center = vec3(0.0);
uniform float stone_radius = 0.1;
uniform float roundness = 0.0;
uniform vec3 moon_dir = vec3(-0.35, 0.86, 0.38);
uniform vec3 moon_color = vec3(0.62, 0.70, 1.00);
uniform float moon_strength = 0.22;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	return vnoise(p) * 0.62 + vnoise(p * 2.1 + 7.0) * 0.38;
}

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	vec3 d = VERTEX - stone_center;
	float r = length(d);
	if (roundness > 0.001 && r > 0.0001) {
		vec3 target = stone_center + normalize(d) * stone_radius;
		VERTEX = mix(VERTEX, target, roundness);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 to_fire = normalize(fire_pos - wpos);

	// Light value from the fire, 0 on the far side, 1 facing it.
	// Fire from the side, sky from above: keeps most of the rock mid-toned.
	float moon = max(dot(n, normalize(moon_dir)), 0.0);
	float k = clamp(dot(n, to_fire) * 0.45 + moon * 0.30 + 0.34, 0.0, 1.0);

	// Three cel tones. Narrow smoothstep keeps the edge crisp but not aliased.
	float s1 = smoothstep(0.36, 0.42, k);
	float s2 = smoothstep(0.64, 0.70, k);

	vec3 dark = vec3(0.115, 0.098, 0.086);
	vec3 mid = vec3(0.265, 0.222, 0.190);
	vec3 lit = vec3(0.450, 0.390, 0.325);

	vec3 col = mix(dark, mid, s1);
	col = mix(col, lit, s2);

	// Irregular patches instead of veins: two noise fields, quantised to three
	// levels so the stone reads mottled, not scratched.
	vec2 mp = wpos.xz * 22.0 + vec2(wpos.y * 10.0, wpos.y * 14.0);
	float p1 = fbm2(mp);
	float p2 = fbm2(mp * 2.4 + vec2(19.0, 7.0));
	float pat = clamp(p1 * 0.68 + p2 * 0.32 + (variation * 2.0), 0.0, 1.0);
	float lvl = pat < 0.40 ? 0.0 : (pat < 0.62 ? 0.5 : 1.0);
	// Dark patches are cooler, light patches warmer, so it does not go silver.
	vec3 t0 = vec3(0.700, 0.690, 0.700);
	vec3 t1 = vec3(1.000, 0.970, 0.930);
	vec3 t2 = vec3(1.260, 1.200, 1.100);
	vec3 tint = lvl < 0.25 ? t0 : (lvl < 0.75 ? t1 : t2);
	col *= tint;

	// A warm bounce right where the flames hit.
	col = mix(col, vec3(0.950, 0.620, 0.380), smoothstep(0.70, 0.96, k) * 0.42);

	// A touch of sky on the top face.
	col *= 0.92 + 0.16 * clamp(n.y, 0.0, 1.0);

	// Crisp cartoon outline: only a thin ring at the silhouette.
	float edge = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	float line = smoothstep(0.66, 0.78, edge);
	col = mix(col, vec3(0.040, 0.040, 0.050), line * 0.95);

	// Per-facet jitter: neighbouring faces get slightly different paint, so the
	// rock reads as rough stone instead of polished metal.
	vec3 fn = normalize(cross(dFdx(wpos), dFdy(wpos)));
	float fh = fract(sin(dot(fn, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	col *= 0.94 + 0.10 * fh;

	col += vec3(variation * 1.15, variation * 0.95, variation * 0.75);
	ALBEDO = col;
}
