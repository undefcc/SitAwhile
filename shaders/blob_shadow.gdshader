shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// Flat blob shadow: a soft dark disc under the character. Cheaper and calmer
// than a real shadow map, and it never shimmers with the pixel grid.
uniform float strength = 0.85;
uniform vec3 tint = vec3(0.02, 0.015, 0.02);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = smoothstep(1.0, 0.15, d) * strength;
	ALBEDO = tint;
	ALPHA = a;
}
