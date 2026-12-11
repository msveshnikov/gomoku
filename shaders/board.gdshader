shader_type spatial;
// Board top: wood (ink lines) or steel (engraved lines), procedural anti-aliased grid + star points.
// UV 0..1 covers the whole top face; `half` is the half size of the face in grid units.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tex_scale = 1.0;
uniform float half_size = 8.6;
uniform float grid = 7.0;
uniform float line_w = 0.045;
uniform float border_w = 0.085;
uniform float star_r = 0.13;
uniform vec3 line_color : source_color = vec3(0.07, 0.045, 0.03);
uniform float engraved = 0.0;          // 1 = steel: dark groove with a bright lip
uniform float rough = 0.42;
uniform float metal = 0.0;
uniform float normal_strength = 0.6;

float line1(float x, float w) {
	float g = abs(x - round(x));
	float fw = max(fwidth(x), 1e-4);
	return 1.0 - smoothstep(w * 0.5 - fw * 0.5, w * 0.5 + fw * 0.5, g);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_size;
	vec3 base = texture(albedo_tex, UV * tex_scale).rgb * tint;
	float lx = line1(p.x, line_w) * step(abs(p.y), grid + line_w * 0.5);
	float ly = line1(p.y, line_w) * step(abs(p.x), grid + line_w * 0.5);
	float m = max(lx, ly) * step(abs(p.x), grid + 0.05) * step(abs(p.y), grid + 0.05);
	// thicker border
	vec2 fw = max(fwidth(p), vec2(1e-4));
	vec2 bd = abs(abs(p) - grid);
	float border = 0.0;
	border = max(border, (1.0 - smoothstep(border_w * 0.5 - fw.x, border_w * 0.5 + fw.x, bd.x)) * step(abs(p.y), grid + border_w * 0.5));
	border = max(border, (1.0 - smoothstep(border_w * 0.5 - fw.y, border_w * 0.5 + fw.y, bd.y)) * step(abs(p.x), grid + border_w * 0.5));
	m = max(m, border);
	// star points (hoshi) at (±4, ±4) and the centre
	float star = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 c = i == 4 ? vec2(0.0) : vec2(i % 2 == 0 ? -4.0 : 4.0, i < 2 ? -4.0 : 4.0);
		float d = length(p - c);
		float f = max(fwidth(d), 1e-4);
		star = max(star, 1.0 - smoothstep(star_r - f, star_r + f, d));
	}
	m = max(m, star);
	vec3 col = mix(base, line_color, m * 0.92);
	if (engraved > 0.5) {
		// a light lip just below each groove (light from the far side)
		float lip = max(line1(p.y + line_w * 0.9, line_w * 0.6), line1(p.x - line_w * 0.9, line_w * 0.6)) * (1.0 - m);
		col += vec3(0.18) * lip * step(abs(p.x), grid + 0.05) * step(abs(p.y), grid + 0.05);
	}
	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.75, m * (1.0 - engraved));
	METALLIC = metal * (1.0 - m * 0.6);
	NORMAL_MAP = texture(normal_tex, UV * tex_scale).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
}
