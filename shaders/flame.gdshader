shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec2 viewport_size = vec2(960.0, 540.0);
uniform float texel_px = 0.50;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 foot = vec3(0.0, 0.08, 0.18);
	vec4 clip = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(foot, 1.0));
	vec2 origin = (clip.xy / clip.w * 0.5 + 0.5) * viewport_size;
	vec2 pix = SCREEN_UV * viewport_size;
	vec2 sz = vec2(textureSize(mask_tex, 0));

	float tx0 = (pix.x - origin.x) / texel_px + (sz.x - 1.0) * 0.5;
	float ty = (sz.y - 1.0) - (origin.y - pix.y) / texel_px;

	// Top fifth. Positive sample shift moves the crown left on screen.
	float zone = 1.0 - smoothstep(sz.y * 0.02, sz.y * 0.20, ty);
	float side = sin(TIME * 0.64 + 1.28);
	float tx = tx0 + ((side * 18.0 + 8.0) / texel_px) * zone * zone;

	if (tx < 1.0 || ty < 1.0 || tx > sz.x - 2.0 || ty > sz.y - 2.0) {
		discard;
	}
	vec4 photo = texture(mask_tex, (vec2(tx, ty) + 0.5) / sz);
	if (photo.a < 0.35) {
		discard;
	}

	vec3 col = photo.rgb;

	// Brighter part of the crescent that is already in the texture.
	float is_gold = step(0.62, photo.g) * step(0.20, photo.b);
	float up = clamp(side * -0.5 + 0.5, 0.0, 1.0);
	float crawl = mix(sz.y * 0.86, sz.y * 0.70, up);
	float band = 1.0 - smoothstep(4.0, 16.0, abs(ty - crawl));
	col += vec3(0.06, 0.08, 0.04) * is_gold * band;

	// A few hard red steps, and a few of them flicker.
	float rim = step(photo.a, 0.82);
	vec2 cell = floor(pix / 3.0);
	float notch = hash21(cell);
	if (rim > 0.5 && notch > 0.78 && notch < 0.88) {
		col = vec3(0.52, 0.14, 0.04);
	}
	float flick = hash21(cell + vec2(floor(TIME * 3.0), 4.0));
	if (rim > 0.5 && flick > 0.93) {
		discard;
	}

	ALBEDO = col;
	ALPHA = 1.0;
}
