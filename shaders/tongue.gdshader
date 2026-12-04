shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 tint = vec3(1.0, 0.62, 0.28);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p * vec2(1.15, 0.72));
	if (d > 0.92) {
		discard;
	}
	float band = step(0.48, d);
	ALBEDO = mix(vec3(1.0, 0.86, 0.55), tint, band);
	ALPHA = 0.28;
}
