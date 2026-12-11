shader_type sky;
// Interior "sky": only used for ambient light and reflections. A warm room gradient with a bright
// band where the windows are, so metals and glass have something to reflect.

uniform vec3 top : source_color = vec3(0.35, 0.3, 0.25);
uniform vec3 horizon : source_color = vec3(0.85, 0.75, 0.6);
uniform vec3 bottom : source_color = vec3(0.25, 0.2, 0.14);
uniform vec3 window_color : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 window_dir = vec3(-1.0, 0.25, 0.0);
uniform float window_power = 2.0;

void sky() {
	vec3 d = EYEDIR;
	vec3 c = d.y > 0.0 ? mix(horizon, top, pow(d.y, 0.6)) : mix(horizon, bottom, pow(-d.y, 0.5));
	float w = pow(max(dot(d, normalize(window_dir)), 0.0), 6.0);
	c += window_color * w * window_power;
	COLOR = c;
}
