shader_type canvas_item;

// The low-res mask is the staircase. The high-res picture keeps the
// flame's soft yellow, orange, red, and gold. Background stays white.

uniform sampler2D hi_tex : filter_linear, repeat_disable;
uniform sampler2D lo_tex : filter_nearest, repeat_disable;
uniform vec2 view_size = vec2(960.0, 540.0);
uniform float step_px = 3.0;

int _kind(vec3 c) {
	if (distance(c, vec3(1.0)) <= 0.035) {
		return 0;
	}
	// Flame, including the yellow core and the dark red rim.
	if (c.r > 0.35 && c.r > c.g + 0.08 && c.r > c.b + 0.15) {
		return 1;
	}
	// Thin logs are the dark brown. Stones are the gray.
	if (c.r < 0.40 && c.r > c.b + 0.04 && c.g < c.r * 0.75) {
		return 2;
	}
	return 3;
}

void fragment() {
	vec2 frag = UV * view_size;
	vec2 cell = floor(frag / step_px) * step_px;
	vec2 center_uv = (cell + vec2(step_px * 0.5)) / view_size;
	vec3 lo = texture(lo_tex, center_uv).rgb;
	vec3 hi = texture(hi_tex, UV).rgb;
	int klo = _kind(lo);
	int khi = _kind(hi);
	// Same surface: keep the soft high-res color.
	// Edge of the cell: take the low-res sample so the outline stairs.
	if (klo == 0) {
		COLOR = vec4(1.0, 1.0, 1.0, 1.0);
	} else if (klo == khi) {
		COLOR = vec4(hi, 1.0);
	} else {
		COLOR = vec4(lo, 1.0);
	}
}
