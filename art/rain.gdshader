shader_type canvas_item;
render_mode unshaded;
uniform float strength = 0.63;
float random_value(vec2 q) {
	return fract(sin(dot(q, vec2(47.19, 83.32))) * 43758.5453);
}
void fragment() {
	vec2 p = vec2(UV.x * 112.0 - UV.y * 4.0, UV.y * 17.0);
	vec2 col = vec2(floor(p.x), floor(p.y - TIME * 13.0));
	vec2 local = vec2(fract(p.x), fract(p.y - TIME * 13.0));
	float chance = step(0.94, random_value(col));
	float drop = (1.0 - smoothstep(0.0, 0.10, abs(local.x - 0.51))) * smoothstep(0.0, 0.28, local.y) * (1.0 - smoothstep(0.34, 0.67, local.y));
	COLOR = vec4(vec3(0.69, 0.77, 0.80), chance * drop * strength * 0.15);
}
