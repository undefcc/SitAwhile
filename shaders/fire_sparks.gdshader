shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// P3 sparks. All motion is computed in the vertex shader from TIME and the
// per-instance seed, then the quad is snapped to whole pixels so it stays a
// 1-2 px square instead of a soft dot.

uniform float spark_amount = 1.0;
uniform float rise = 1.10;
uniform float period = 2.2;
uniform float pixels = 2.0;
uniform vec2 viewport_size = vec2(960.0, 540.0);

varying float v_t;

void vertex() {
	float seed = INSTANCE_CUSTOM.r;
	float t = fract(TIME / period + seed);
	v_t = t;

	vec3 p = VERTEX;
	// Fast first, slow later.
	p.y += rise * (1.0 - (1.0 - t) * (1.0 - t));
	p.x += sin(t * 9.0 + seed * 20.0) * 0.12 * t;
	p.z += cos(t * 7.0 + seed * 13.0) * 0.08 * t;

	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0);
	vec2 px = (clip.xy / clip.w * 0.5 + 0.5) * viewport_size;
	vec2 corner = floor(px - pixels * 0.5 + 0.5) + UV * pixels;
	POSITION = vec4((corner / viewport_size * 2.0 - 1.0) * clip.w, clip.z, clip.w);
}

void fragment() {
	float t = v_t;
	vec3 col = t < 0.22 ? vec3(1.00, 0.94, 0.62)
		: t < 0.50 ? vec3(1.00, 0.63, 0.20)
		: t < 0.78 ? vec3(0.78, 0.24, 0.06)
		: vec3(0.30, 0.06, 0.02);
	// Last quarter: blink on and off.
	float blink = t > 0.78 ? step(0.45, fract(t * 41.0)) : 1.0;
	ALBEDO = col;
	ALPHA = (1.0 - t) * spark_amount * blink;
}
