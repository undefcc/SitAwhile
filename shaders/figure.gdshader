shader_type spatial;
render_mode unshaded, cull_back;

// Cel-shaded character: one material per surface (hair / skin / top / shorts /
// shoes / socks / eyes). Hard three-band light, cool shadow, warm fire rim.
// Thresholds match campfire_stone.gdshader (0.36 / 0.64) so the girl and the
// stones read as one palette.

uniform vec3 base_color = vec3(0.6, 0.7, 0.85);
uniform vec3 fire_pos = vec3(0.0, 0.14, 0.0);
uniform float rim_strength = 0.42;
// Hair secondary motion: the tips lag behind and swing with the body.
uniform float sway = 0.0;        // 1 on the hair material only
uniform float sway_time = 0.0;
uniform float sway_amount = 0.014;
uniform float sway_speed = 6.0;
uniform float hair_top = 1.36;   // model-space y where the hair starts
uniform float hair_len = 0.36;   // how far the tips reach down
// Cool moonlight from above: one direction shared by every shader in the scene.
uniform vec3 moon_dir = vec3(-0.35, 0.86, 0.38);
uniform vec3 moon_color = vec3(0.74, 0.80, 0.96);
uniform float moon_strength = 0.42;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	if (sway > 0.5) {
		// 0 at the crown, 1 at the tips
		float w = clamp((hair_top - VERTEX.y) / hair_len, 0.0, 1.0);
		w = w * w;
		// The strands framing the face barely move, otherwise the visible face
		// edge pulses and reads as the head wobbling.
		w *= 1.0 - 0.95 * smoothstep(-0.02, 0.045, VERTEX.z);
		float sx = sin(sway_time * sway_speed + VERTEX.y * 14.0) * sway_amount * w;
		float sz = cos(sway_time * sway_speed * 0.8 + VERTEX.x * 9.0) * sway_amount * 0.6 * w;
		VERTEX.x += sx;
		VERTEX.z += sz;
		// tips sag a little under gravity
		VERTEX.y -= sway_amount * 0.35 * w;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 to_fire = normalize(fire_pos - wpos);

	// Light key: how much this facet faces the fire, 0..1.
	// Fire is the key light.
	float k = clamp(dot(n, to_fire) * 0.5 + 0.5, 0.0, 1.0);

	// Three hard bands, no interpolation between them.
	float band = 0.70;
	if (k > 0.36) band = 0.88;
	if (k > 0.64) band = 1.08;

	// Shadow leans cool, the lit band leans warm.
	vec3 shade = vec3(0.88, 0.93, 1.06);
	vec3 lit = vec3(1.06, 1.00, 0.94);
	vec3 col = base_color * band * mix(shade, lit, smoothstep(0.64, 0.66, k));

	// Moonlight: soft cool fill on the faces that look up at the moon.
	float moon = smoothstep(0.10, 0.80, dot(n, normalize(moon_dir)));
	col = mix(col, col * vec3(0.86, 0.90, 1.02) + vec3(0.030, 0.035, 0.050), moon * moon_strength);

	// Warm rim only on the side that faces the fire.
	float rim = smoothstep(0.55, 0.92, 1.0 - abs(dot(n, v)));
	float near_fire = smoothstep(2.4, 0.5, length(wpos.xz - fire_pos.xz));
	col = mix(col, col * vec3(1.16, 0.94, 0.74), rim * rim_strength * near_fire);

	ALBEDO = col;
}
