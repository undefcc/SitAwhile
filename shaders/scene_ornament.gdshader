shader_type spatial;
render_mode cull_back;

// Christmas bauble: instance colour from the MultiMesh, lit by the scene and
// with a small self-glow so the colours still read in the dark.
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 0.28;
	ROUGHNESS = 0.35;
	METALLIC = 0.1;
}
