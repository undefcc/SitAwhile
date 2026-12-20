shader_type spatial;
render_mode unshaded, cull_disabled;

// Warm golden star on top of each tree.
uniform vec3 tint : source_color = vec3(1.0, 0.84, 0.36);

void fragment() {
	ALBEDO = tint;
}
