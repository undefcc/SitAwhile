shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;

// Volumetric pixel campfire, after Wayoung7/3D-Pixel-Campfire (MIT).
// A BoxMesh is only a container: the flame itself is a scalar heat field that
// every pixel ray-marches, so the silhouette is torn by noise instead of
// being a mesh surface.
//
// The box must stay unrotated and unscaled: object space is assumed to be
// world space shifted by box_origin.

uniform vec3 box_origin = vec3(0.0, 0.525, 0.0);
uniform vec3 box_size = vec3(1.0, 1.2, 1.0);

uniform float flame_height = 0.88;
uniform float flame_radius = 0.30;
uniform float rise_speed = 1.4;
uniform float turbulence = 1.2;
uniform float march_length = 1.70;

uniform vec2 heat_steps = vec2(0.50, 0.82);
uniform vec3 fire_alpha = vec3(0.82, 0.92, 1.0);
uniform vec4 color_outer = vec4(0.96, 0.42, 0.12, 1.0);
uniform vec4 color_mid = vec4(0.97, 0.52, 0.16, 1.0);
uniform vec4 color_core = vec4(1.0, 0.90, 0.55, 1.0);
uniform float burn = 0.6;

const int MARCH_STEPS = 28;
const int PARTICLE_COUNT = 20;

// Seven licks on a golden-angle ring plus one fat central body.
const vec2 BASES[7] = vec2[7](
	vec2(0.045, 0.000),
	vec2(-0.042, 0.038),
	vec2(0.004, -0.045),
	vec2(0.035, 0.045),
	vec2(-0.044, -0.008),
	vec2(0.048, -0.031),
	vec2(-0.011, 0.043)
);
const float RADII[7] = float[7](0.068, 0.050, 0.086, 0.050, 0.068, 0.086, 0.050);
const float HEIGHTS[7] = float[7](1.00, 1.16, 0.89, 1.05, 0.94, 1.10, 0.97);
const float PHASES[7] = float[7](0.0, 1.73, 3.46, 5.19, 6.92, 8.65, 10.38);

uniform vec4 fire_particles[20];

varying vec3 v_obj;

float bayer2(vec2 pix) {
	vec2 f = mod(floor(pix), 2.0);
	float m = f.x + f.y * 2.0;
	float v = m < 0.5 ? 0.0 : (m < 1.5 ? 2.0 : (m < 2.5 ? 3.0 : 1.0));
	return v * 0.25;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.65 + vnoise(p * 2.3 + 11.0) * 0.35;
}

float fire_tongue(vec3 p, vec2 base, float radius, float height, float phase) {
	float h = p.y / height;
	if (h <= 0.0 || h >= 1.0) {
		return 0.0;
	}
	vec2 sway = vec2(
		sin(p.y * 5.0 - TIME * 7.0 + phase),
		cos(p.y * 4.0 - TIME * 5.5 + phase * 1.7)
	) * 0.06 * h;
	vec2 d = p.xz - base - sway;
	// Wider waist: the falloff is gentler and the mid-height bulge stronger,
	// so the body does not pinch in above the belly.
	float w = radius * pow(1.0 - h, 0.55) * (0.8 + 1.15 * sqrt(h) * (1.0 - h));
	// Explicit belly: the silhouette stays wide through the middle instead of
	// pinching into an hourglass.
	w *= 1.0 + 0.40 * smoothstep(0.15, 0.40, h) * (1.0 - smoothstep(0.55, 0.90, h));
	if (w <= 0.0001) {
		return 0.0;
	}
	float f = max(1.0 - dot(d, d) / (w * w), 0.0);
	return f * f;
}

float particle_field(vec3 p) {
	float f = 0.0;
	for (int i = 0; i < PARTICLE_COUNT; i++) {
		vec4 q = fire_particles[i];
		vec3 d = p - q.xyz;
		d.y *= 0.45;
		float s = max(1.0 - dot(d, d) / (q.w * q.w), 0.0);
		f += s * s * s;
	}
	return f;
}

float body_field(vec3 p) {
	float hb = flame_height * (0.45 + 0.75 * burn);
	float field = 0.0;
	for (int i = 0; i < 7; i++) {
		field += fire_tongue(p, BASES[i] * 1.35, RADII[i] * 1.10, hb * 0.58 * HEIGHTS[i], PHASES[i]);
	}
	// Fat central body so the licks read as one bonfire.
	field += fire_tongue(p, vec2(0.0), flame_radius, hb, 0.0) * 1.45;

	// A2: the base is not an ellipse. Its radius wobbles with the angle and a
	// few spill lobes reach out between the logs, so the fire reads as flowing
	// over the wood instead of sitting on a clean arc.
	vec3 db = p - vec3(0.0, 0.05, 0.0);
	float ang = atan(db.z, db.x);
	float wob = 1.0
		+ 0.22 * sin(ang * 5.0 + TIME * 0.6)
		+ 0.12 * sin(ang * 9.0 - TIME * 1.3);
	vec3 qb = vec3(db.x / (0.26 * wob), db.y / 0.09, db.z / (0.26 * wob));
	float base_lobe = max(1.0 - dot(qb, qb), 0.0);
	field += base_lobe * base_lobe * 1.25;

	// Four spills that creep out and back, draping over the logs.
	for (int k = 0; k < 4; k++) {
		float a = float(k) * 1.5708 + 0.55;
		vec2 dir = vec2(cos(a), sin(a));
		float reach = 0.165 + 0.035 * sin(TIME * 0.8 + float(k) * 1.7);
		vec3 dq = p - vec3(dir.x * reach, 0.03, dir.y * reach);
		vec3 q2 = vec3(dq.x / 0.070, dq.y / 0.060, dq.z / 0.070);
		float spill = max(1.0 - dot(q2, q2), 0.0);
		field += spill * spill * 0.70;
	}
	// P2: particles join the same field instead of being drawn as dots.
	float dots = particle_field(p);
	return field + dots * 0.25 * clamp(1.0 - field, 0.2, 1.0);
}

float heat_at(vec3 p) {
	float body = body_field(p);
	if (body <= 0.0001) {
		return 0.0;
	}
	float h = clamp(p.y / flame_height, 0.0, 1.0);
	vec2 q = vec2(p.x * 2.2 + p.z * 1.7, (p.y - TIME * rise_speed) * 1.8);
	float n = fbm(q);
	return (1.0 - exp(-body * 0.65)) * (1.0 - 0.3 * h) - 0.1
		+ (n - 0.5) * turbulence * (0.2 + 1.1 * h) * (0.35 + 0.65 * min(body * 4.0, 1.0)) * smoothstep(0.0, 0.12, body);
}

void vertex() {
	v_obj = VERTEX;
}

void fragment() {
	// Box mesh is centred, so lift it to put y = 0 at the logs.
	float half_h = box_size.y * 0.5;
	vec3 start = vec3(v_obj.x, v_obj.y + half_h, v_obj.z);

	// Orthographic camera: every ray is parallel to the view direction. Using
	// the per-fragment camera position (a perspective ray) skewed the marching
	// column, so the flame drifted off the logs when it sat off screen centre.
	vec3 dir = normalize(-(INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);

	vec3 lo = vec3(-box_size.x * 0.5, 0.0, -box_size.z * 0.5);
	vec3 hi = vec3( box_size.x * 0.5, box_size.y, box_size.z * 0.5);
	vec3 tA = (hi - start) / dir;
	vec3 tB = (lo - start) / dir;
	vec3 tv = max(tA, tB);
	float t1 = min(min(tv.x, tv.y), tv.z);

	float hottest = 0.0;
	if (t1 > 0.0) {
		for (int i = 0; i < MARCH_STEPS; i++) {
			float t = (float(i) + 0.5) / float(MARCH_STEPS) * t1;
			hottest = max(hottest, heat_at(start + dir * t));
		}
	}

	// B1: five hand-painted tones, ordered-dithered at the boundaries.
	float hs = hottest + (bayer2(FRAGCOORD.xy) - 0.5) * 0.030;
	if (hs < 0.03) {
		discard;
	}
	// Outer tone stops at the original #b24a07, not a blood red.
	vec3 c0 = vec3(0.698, 0.290, 0.027);
	vec3 c1 = vec3(0.800, 0.360, 0.060);
	vec3 c2 = color_mid.rgb;
	vec3 c3 = vec3(1.00, 0.72, 0.16);
	vec3 c4 = color_core.rgb;
	vec3 col;
	float a;
	if (hs < 0.24) {
		col = c1; a = 0.86;
	} else if (hs < 0.45) {
		col = c2; a = 0.90;
	} else if (hs < 0.78) {
		col = c3; a = 0.95;
	} else {
		col = c4; a = 1.0;
	}
	if (hs < 0.085) {
		// Opaque so the outermost tone stays exactly #b24a07 instead of being
		// darkened by the background through alpha.
		col = c0; a = 1.0;
	}
	ALBEDO = col;
	ALPHA = a;
}
