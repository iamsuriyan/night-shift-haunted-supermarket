shader_type canvas_item;
// Cheap full-screen overlay (no screen read): film grain, vignette, danger pulse, blackout.
uniform float grain = 0.05;
uniform float vignette = 0.75;
uniform float danger = 0.0;
uniform float blackout = 0.0;

void fragment() {
	vec2 uv = UV;
	vec3 p3 = fract(vec3(floor(uv * vec2(640.0, 360.0)).xyx) * 0.1031 + fract(floor(TIME * 24.0) * 0.1371));
	p3 += dot(p3, p3.yzx + 33.33);
	float g = fract((p3.x + p3.y) * p3.z);
	float v = smoothstep(0.4, 1.15, length((uv - 0.5) * vec2(1.6, 1.25)) * 1.3);
	float pulse = danger * (0.6 + 0.4 * sin(TIME * 7.0));
	float va = v * vignette;
	float pa = v * pulse * 0.6;
	// Grain contributes grey noise; vignette contributes black; danger contributes dark red.
	vec3 col = (vec3(g) * grain + vec3(0.3, 0.0, 0.0) * pa) / (grain + va + pa + 0.0001);
	float a = clamp(grain + va + pa, 0.0, 1.0);
	COLOR = vec4(col * (1.0 - blackout), clamp(a + blackout, 0.0, 1.0));
}
