shader_type spatial;
render_mode cull_back;

// Low-poly Christmas pine. Each cone tier is green with an uneven snow band
// along its bottom rim (separates tier from tier) and a small snow cap on top.
// The band height wobbles around the tier so it doesn't look like a clean
// painted stripe.
uniform vec3 needle_color : source_color = vec3(0.16, 0.42, 0.20);
uniform vec3 snow_color : source_color = vec3(0.70, 0.76, 0.88);
uniform float cone_height = 1.0;   // set per material from the mesh height
uniform float skirt_top = 0.21;    // average height of the bottom snow band
uniform float cap_start = 0.86;    // where the top snow cap fades in

varying float local_y;
varying float local_ang;

void vertex() {
	local_y = VERTEX.y;
	local_ang = atan(VERTEX.z, VERTEX.x);
}

void fragment() {
	float t = clamp((local_y + cone_height * 0.5) / max(cone_height, 0.001), 0.0, 1.0);
	// uneven edge: the snow band rises and falls around the tier
	float wobble = 0.5 + 0.5 * sin(local_ang * 4.0 + 0.7) * 0.6
	                     + 0.25 * sin(local_ang * 9.0 + 2.1);
	float st = skirt_top * clamp(0.45 + 0.95 * wobble, 0.35, 1.6);
	float skirt = 1.0 - smoothstep(st * 0.35, st, t);
	float cap = smoothstep(cap_start, 0.97, t);
	float snow = clamp(max(skirt, cap), 0.0, 1.0);
	ALBEDO = mix(needle_color, snow_color, snow);
	// a touch of self-illumination so the green still reads in the dark
	EMISSION = needle_color * (1.0 - snow) * 0.22 + snow_color * snow * 0.12;
	ROUGHNESS = mix(0.95, 0.72, snow);
	METALLIC = 0.0;
}
