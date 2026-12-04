shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

// Recreates the ground shader's old warm radial falloff as a separate additive
// layer, so the StandardMaterial3D snow can still receive real shadows below.

uniform vec3 tint = vec3(1.0, 0.42, 0.14);
uniform float strength = 0.45;
uniform float falloff = 0.62;

void fragment() {
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(wpos.xz);
	ALBEDO = tint;
	ALPHA = exp(-d * falloff) * strength;
}
