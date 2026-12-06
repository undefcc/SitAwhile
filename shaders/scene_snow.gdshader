shader_type spatial;
render_mode cull_back;

// Snow drift / mound: bright blue-white, soft.
uniform vec3 snow_color : source_color = vec3(0.62, 0.68, 0.82);

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float up = smoothstep(0.0, 1.0, wn.y);
	ALBEDO = snow_color * (0.82 + 0.30 * up);
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
