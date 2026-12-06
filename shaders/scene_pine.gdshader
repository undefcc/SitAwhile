shader_type spatial;
render_mode cull_back;

// Low-poly pine: the lower part of each cone layer stays dark green (needles),
// the upper part is buried in snow. Height-based, so every layer gets its own
// white cap regardless of how steep the cone is.
uniform vec3 needle_color : source_color = vec3(0.070, 0.105, 0.090);
uniform vec3 snow_color : source_color = vec3(0.68, 0.74, 0.86);
uniform float cone_height = 1.0;   // set per material from the mesh height
uniform float snow_start = 0.30;
uniform float snow_end = 0.72;

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	float t = clamp((local_y + cone_height * 0.5) / max(cone_height, 0.001), 0.0, 1.0);
	float snow = smoothstep(snow_start, snow_end, t);
	ALBEDO = mix(needle_color, snow_color, snow);
	ROUGHNESS = mix(0.95, 0.72, snow);
	METALLIC = 0.0;
}
