shader_type spatial;
render_mode unshaded, cull_disabled;

// Warm fairy lights on the Christmas trees. Each instance gets a random phase
// in INSTANCE_CUSTOM.x so the string twinkles instead of blinking in unison.
uniform vec3 tint : source_color = vec3(1.0, 0.80, 0.42);

varying float phase;

void vertex() {
	phase = INSTANCE_CUSTOM.x;
}

void fragment() {
	float tw = 0.55 + 0.45 * sin(TIME * 2.2 + phase * 6.2831);
	ALBEDO = tint * mix(0.55, 1.25, tw);
}
