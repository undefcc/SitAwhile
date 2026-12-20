shader_type spatial;
render_mode cull_back;

// Low-poly Christmas pine. Each cone tier is green with:
//   * a white snow skirt along its bottom rim  -> separates tier from tier
//   * a snow cap at the very top               -> snowy apex for the top tier
// Height-based, so every tier gets its own band regardless of how steep it is.
uniform vec3 needle_color : source_color = vec3(0.16, 0.42, 0.20);
uniform vec3 snow_color : source_color = vec3(0.70, 0.76, 0.88);
uniform float cone_height = 1.0;   // set per material from the mesh height
uniform float skirt_top = 0.30;    // where the bottom snow band fades out
uniform float cap_start = 0.82;    // where the top snow cap fades in

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	float t = clamp((local_y + cone_height * 0.5) / max(cone_height, 0.001), 0.0, 1.0);
	float skirt = 1.0 - smoothstep(0.10, skirt_top, t);
	float cap = smoothstep(cap_start, 0.97, t);
	float snow = clamp(max(skirt, cap), 0.0, 1.0);
	ALBEDO = mix(needle_color, snow_color, snow);
	// a touch of self-illumination so the green still reads in the dark
	EMISSION = needle_color * (1.0 - snow) * 0.22 + snow_color * snow * 0.14;
	ROUGHNESS = mix(0.95, 0.72, snow);
	METALLIC = 0.0;
}
