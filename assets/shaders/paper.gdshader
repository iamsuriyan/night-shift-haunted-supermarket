shader_type canvas_item;
// Aged paper: grain, blotches, darkened edges, coffee ring, torn bottom edge.
uniform vec4 paper : source_color = vec4(0.89, 0.86, 0.77, 1.0);
uniform float seed = 3.0;
uniform float stain = 1.0;
uniform float tear = 1.0;

// Precision-safe hash (sin-based hashes band into rectangles on large inputs / mobile GPUs).
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed * 0.0173);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 uv = UV;
	vec3 c = paper.rgb;
	c -= noise(uv * vec2(90.0, 140.0)) * 0.05;
	c -= noise(uv * 6.0) * 0.07;
	float d = length((uv - vec2(0.8, 0.8)) * vec2(1.0, 1.5));
	float ring = smoothstep(0.125, 0.115, d) * smoothstep(0.095, 0.118, d);
	c = mix(c, vec3(0.5, 0.36, 0.2), stain * (ring * 0.4 + smoothstep(0.12, 0.0, d) * 0.07));
	float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	c *= mix(0.72, 1.0, smoothstep(0.0, 0.07, edge));
	float torn = 1.0 - tear * (0.012 + noise(vec2(uv.x * 40.0, 1.0)) * 0.025);
	COLOR = vec4(c, step(uv.y, torn) * COLOR.a);
}
