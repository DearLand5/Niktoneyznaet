shader_type canvas_item;
render_mode unshaded;
uniform float danger = 0.0;
uniform float grain = 0.029;
uniform float vignette = 0.32;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	vec2 v = (UV - vec2(0.5)) * vec2(1.0, 0.82);
	float edge = smoothstep(0.24, 0.68, length(v));
	float noise = hash(floor(FRAGCOORD.xy * 0.5) + floor(TIME * 18.0)) * grain;
	COLOR = vec4(vec3(0.012, 0.017, 0.018) + vec3(danger * edge * 0.22, noise * 0.3, noise * 0.52), edge * (vignette + danger * 0.32) + noise * 1.4);
}
