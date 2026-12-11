shader_type spatial;
// Glowing ring / disc marker on the board (last move, hint, threats, hover).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float inner = 0.55;
uniform float outer = 0.85;
uniform float pulse = 0.0;
uniform float fill = 0.0;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float f = fwidth(d);
	float ring = smoothstep(inner - f, inner + 0.08, d) * (1.0 - smoothstep(outer - 0.08, outer + f, d));
	float disc = (1.0 - smoothstep(0.0, outer, d)) * fill;
	float p = 1.0 - pulse * (0.5 + 0.5 * sin(TIME * 5.0));
	ALBEDO = color.rgb * (ring + disc) * color.a * p;
}
