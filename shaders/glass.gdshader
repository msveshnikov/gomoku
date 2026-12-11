shader_type spatial;
// Glass marble: deep body colour, a twisted inner ribbon ("cat's eye"), fresnel rim and a hot specular.
render_mode specular_schlick_ggx;

uniform vec3 body : source_color = vec3(0.05, 0.07, 0.16);
uniform vec3 ribbon : source_color = vec3(0.2, 0.55, 1.0);
uniform vec3 rim : source_color = vec3(0.6, 0.75, 1.0);
uniform float ribbon_glow = 0.35;
uniform float twist = 5.0;
uniform float seed = 0.0;

varying vec3 obj_pos;

void vertex() {
	obj_pos = VERTEX;
}

void fragment() {
	vec3 p = obj_pos - vec3(0.0, 0.43, 0.0);
	float a = atan(p.z, p.x) + p.y * twist + seed * 6.2831;
	float band = pow(abs(sin(a * 1.5)), 18.0) * smoothstep(0.43, 0.15, length(p.xz));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(body, ribbon, band * 0.8);
	EMISSION = ribbon * band * ribbon_glow + rim * fres * 0.35;
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
}
