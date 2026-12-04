shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

void fragment() {
	ALBEDO = vec3(0.95, 0.48, 0.12);
	ALPHA = 1.0;
}
