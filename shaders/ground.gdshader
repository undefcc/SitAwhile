shader_type spatial;
render_mode cull_back;

// Warm dark field, now lit by the real fire light so it can RECEIVE shadows.

void fragment() {
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(wpos.xz);
	float glow = exp(-d * 0.62);
	vec3 base = vec3(0.105, 0.105, 0.125);
	vec3 warm = vec3(0.58, 0.24, 0.10);
	vec3 moon = vec3(0.016, 0.022, 0.040) * (1.0 - 0.6 * glow);
	ALBEDO = base + moon + warm * glow * 0.45;
}

// Explicit light pass so the ground actually receives the fire light and its
// shadow. ATTENUATION carries the shadow map term.
void light() {
	DIFFUSE_LIGHT += ATTENUATION * ALBEDO * LIGHT_COLOR;
}
