shader_type spatial;
// Soft contact shadow under a piece (a quad on the board).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float strength = 0.55;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float s = smoothstep(1.0, 0.2, d);
	ALBEDO = vec3(0.05, 0.03, 0.02);
	ALPHA = s * s * strength;
}
