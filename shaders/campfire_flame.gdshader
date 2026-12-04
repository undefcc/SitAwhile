shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// Height weight, same idea as the Wayoung7 campfire, but on the whole body.
// The root stays planted. The base only squeezes. Sway grows toward the top.
// Several noise layers scroll upward out of phase so the belly billows.

uniform float base_y = 0.0;
uniform float top_y = 0.6;

varying vec3 obj_pos;
varying float height_k;

void vertex() {
	float span = max(top_y - base_y, 0.001);
	float h = clamp((VERTEX.y - base_y) / span, 0.0, 1.0);
	float y = VERTEX.y;

	// Root weight is zero. It grows through the belly and is full at the tip.
	float weight = pow(h, 0.55);

	// Upward-scrolling layers, different speeds and phases. Not one crown lick.
	float w1 = sin((y - TIME * 0.46) * 9.0 + 0.4);
	float w2 = sin((y - TIME * 0.28) * 15.0 + 2.2);
	float w3 = sin((y - TIME * 0.61) * 22.0 + VERTEX.x * 6.0 + 1.1);
	float w4 = sin((y - TIME * 0.19) * 6.5 + 4.0);
	float bend = w1 * 0.40 + w2 * 0.30 + w3 * 0.16 + w4 * 0.24;
	float depth = w2 * 0.45 + w4 * 0.30 + sin((y - TIME * 0.34) * 12.0 + 1.7) * 0.25;

	// A small radial squeeze at the base, gone before the belly.
	float pinch = sin(TIME * 2.5) * 0.055 * (1.0 - smoothstep(0.0, 0.2, h));
	// Belly puffs in and out as a separate wave climbs. The root is left out.
	float puff = sin((y - TIME * 0.37) * 11.0) * 0.55 + sin((y - TIME * 0.22) * 7.0 + 1.9) * 0.45;
	float puff_w = smoothstep(0.08, 0.28, h) * (1.0 - smoothstep(0.82, 1.0, h));
	float scale = (1.0 - pinch) * (1.0 + puff * puff_w * 0.28);
	VERTEX.x *= scale;
	VERTEX.z *= scale;

	VERTEX.x += bend * weight * 0.20;
	VERTEX.z += depth * weight * 0.08;

	// Pixel-art change: near the crown, pinch some columns in so the tip
	// splits into separate tongues instead of ending in one smooth point.
	float lick = sin(VERTEX.x * 22.0 + TIME * 1.6) * sin(VERTEX.z * 18.0 - TIME * 1.1 + VERTEX.y * 7.0);
	float split = smoothstep(0.66, 1.0, h) * smoothstep(0.05, 0.55, lick);
	float pinch_tip = 1.0 - split * 0.38;
	VERTEX.x *= pinch_tip;
	VERTEX.z *= pinch_tip;

	// Pixel-art change: snap the silhouette to a coarse grid so the outline is
	// stepped instead of a smooth curve. This is what sells "pixel" at game size.
	float snap_xz = 0.012;
	float snap_y = 0.016;
	VERTEX.x = floor(VERTEX.x / snap_xz + 0.5) * snap_xz;
	VERTEX.z = floor(VERTEX.z / snap_xz + 0.5) * snap_xz;
	VERTEX.y = floor(VERTEX.y / snap_y + 0.5) * snap_y;

	obj_pos = VERTEX;
	height_k = h;
}

void fragment() {
	// Five-step fire ramp. Every pixel snaps to one of these, so nothing is
	// left as a gradient at game resolution.
	vec3 deep = vec3(0.30, 0.045, 0.02);
	vec3 band_red = vec3(0.66, 0.12, 0.03);
	vec3 orange = vec3(0.97, 0.38, 0.04);
	vec3 gold = vec3(1.0, 0.72, 0.13);
	vec3 hot = vec3(1.0, 0.95, 0.65);

	// The same three noise layers as before.
	float s1 = obj_pos.y * 8.0 - TIME * 0.52;
	float s2 = obj_pos.y * 5.5 - TIME * 0.31;
	float s3 = obj_pos.y * 12.0 - TIME * 0.74;
	float n1 = sin(obj_pos.x * 28.0 + s1) * sin(obj_pos.z * 22.0 - s1 * 0.6);
	float n2 = sin(obj_pos.x * 16.0 + s2 + 1.5) * sin(obj_pos.z * 14.0 + s2 * 0.45);
	float n3 = sin(obj_pos.x * 40.0 - s3 + 0.7) * sin(obj_pos.z * 31.0 + s3);
	float n = n1 * 0.42 + n2 * 0.34 + n3 * 0.24;
	n = n * 0.5 + 0.5;

	// Keep the original shape: hot core low in the belly, gold patches on top.
	float span = max(top_y - base_y, 0.001);
	float belly_y = base_y + span * 0.28;
	float core = length(vec2(obj_pos.x * 1.7, (obj_pos.y - belly_y) * 0.85));
	float core_k = 1.0 - smoothstep(0.02, 0.11, core);
	vec3 color = mix(orange, hot, core_k);

	float in_belly = smoothstep(0.08, 0.24, height_k) * smoothstep(0.80, 0.45, height_k);
	float patch = in_belly * smoothstep(0.42, 0.72, n);
	color = mix(color, gold, patch * 0.8);

	// The crown cools toward red, so the top reads as the coolest part.
	color = mix(color, band_red, smoothstep(0.70, 1.0, height_k) * 0.75);

	// Pixel-art change: one hard rim colour instead of a soft gradient edge.
	vec3 nrm = normalize(NORMAL);
	vec3 view_dir = normalize(VIEW);
	float facing = 1.0 - abs(dot(nrm, view_dir));
	if (facing > 0.84) {
		color = band_red;
	}

	// Pixel-art change: snap to the nearest ramp colour (no dithering).
	vec3 pal[5] = vec3[5](deep, band_red, orange, gold, hot);
	vec3 best_color = color;
	float best_dist = 1e9;
	for (int i = 0; i < 5; i++) {
		vec3 d = color - pal[i];
		float dd = dot(d, d);
		if (dd < best_dist) {
			best_dist = dd;
			best_color = pal[i];
		}
	}
	color = best_color;

	ALBEDO = color;
	EMISSION = color;
}
