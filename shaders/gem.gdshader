shader_type spatial;
// Faceted gem: flat facets, view-dependent inner fire and twinkling glints per facet.
render_mode specular_schlick_ggx;

uniform vec3 color : source_color = vec3(0.45, 0.12, 0.75);
uniform vec3 fire : source_color = vec3(1.0, 0.7, 1.0);
uniform float brightness = 1.0;
uniform float seed = 0.0;

varying vec3 obj_n;

void vertex() {
	obj_n = NORMAL;
}

float hash(vec3 v) {
	return fract(sin(dot(v, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float h = hash(floor(obj_n * 8.0) + seed);
	float glint = pow(max(sin(TIME * (1.2 + h * 2.0) + h * 40.0), 0.0), 24.0);
	float inner = pow(nv, 2.0);
	ALBEDO = color * (0.35 + 0.65 * inner);
	EMISSION = (color * 0.25 * (1.0 - nv) + fire * glint * 1.6 + color * h * 0.12) * brightness;
	ROUGHNESS = 0.03;
	METALLIC = 0.15;
	SPECULAR = 1.0;
}
