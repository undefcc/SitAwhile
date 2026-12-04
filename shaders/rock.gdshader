shader_type spatial;
render_mode unshaded, cull_back;

varying vec3 albedo;

void vertex() {
	albedo = COLOR.rgb;
}

void fragment() {
	ALBEDO = albedo;
}
