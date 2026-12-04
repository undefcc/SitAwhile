shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

// Smooth additive halo behind the fire. Procedural, so no sprite edges:
// a radial falloff that fades before the quad border.

uniform vec3 tint = vec3(1.0, 0.40, 0.12);
uniform float strength = 0.35;
uniform float falloff = 2.8;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = clamp(length(p), 0.0, 1.0);
	float a = pow(1.0 - d, falloff);
	ALBEDO = tint;
	ALPHA = a * strength;
}
