shader_type spatial;
render_mode cull_back;

// Low-poly Christmas pine. Each cone tier is green with an irregular snow band
// along its bottom rim (separates tier from tier) and a small snow cap on top.
// The band is hash noise around the tier, seeded per cone, so every tier gets a
// different ragged edge instead of a clean stripe.
uniform vec3 needle_color : source_color = vec3(0.16, 0.42, 0.20);
uniform vec3 snow_color : source_color = vec3(0.70, 0.76, 0.88);
uniform float cone_height = 1.0;   // set per material from the mesh height
uniform float skirt_top = 0.18;    // average height of the bottom snow band
uniform float cap_start = 0.86;    // where the top snow cap fades in
uniform float snow_seed = 0.0;     // per-cone seed
uniform float snow_amount = 1.0;   // 0 = bare tier, 1 = snowy tier

varying float local_y;
varying float local_ang;

void vertex() {
	local_y = VERTEX.y;
	local_ang = atan(VERTEX.z, VERTEX.x);
}

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float seg_noise(float x, float seed) {
	float n = floor(x);
	float f = fract(x);
	float v0 = hash11(n + seed);
	float v1 = hash11(n + 1.0 + seed);
	float u = f * f * (3.0 - 2.0 * f);
	return mix(v0, v1, u);
}

void fragment() {
	float t = clamp((local_y + cone_height * 0.5) / max(cone_height, 0.001), 0.0, 1.0);
	// two octaves of angular noise -> ragged snow lobes around the tier
	float a01 = local_ang / 6.2831853 + 0.5;
	float n1 = seg_noise(a01 * 8.0, snow_seed);
	float n2 = seg_noise(a01 * 17.0, snow_seed + 3.7);
	float n = clamp(0.72 * n1 + 0.45 * n2 - 0.08, 0.0, 1.0);
	float st = skirt_top * (0.12 + 1.45 * n);
	float skirt = 1.0 - smoothstep(st * 0.30, st, t);
	float cap = smoothstep(cap_start, 0.97, t);
	float snow = clamp(max(skirt, cap), 0.0, 1.0) * snow_amount;
	ALBEDO = mix(needle_color, snow_color, snow);
	// a touch of self-illumination so the green still reads in the dark
	EMISSION = needle_color * (1.0 - snow) * 0.22 + snow_color * snow * 0.12;
	ROUGHNESS = mix(0.95, 0.72, snow);
	METALLIC = 0.0;
}
