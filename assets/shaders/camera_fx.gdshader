shader_type spatial;
// Full-screen post overlay drawn inside the 3D pass (so it runs at the 3D render scale,
// not native resolution): film grain, vignette, danger pulse, blackout.
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float grain = 0.05;
uniform float vignette = 0.75;
uniform float danger = 0.0;
uniform float blackout = 0.0;
uniform float blood = 0.0; // 0..1 death splatter

float splat(vec2 uv, vec2 c, float r, float seed) {
	vec2 d = uv - c;
	float a = atan(d.y, d.x);
	// Ragged edge: radius wobbles with angle.
	float rr = r * (0.75 + 0.25 * sin(a * 7.0 + seed) + 0.15 * sin(a * 13.0 + seed * 2.0));
	return smoothstep(rr, rr * 0.85, length(d * vec2(1.7, 1.0)));
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 p3 = fract(vec3(floor(FRAGCOORD.xy * 0.5).xyx) * 0.1031 + fract(floor(TIME * 24.0) * 0.1371));
	p3 += dot(p3, p3.yzx + 33.33);
	float g = fract((p3.x + p3.y) * p3.z);
	vec2 d = (uv - 0.5) * vec2(1.6, 1.25);
	float v = clamp(dot(d, d) * 1.9 - 0.25, 0.0, 1.0);
	float pulse = danger * (0.6 + 0.4 * sin(TIME * 7.0));
	// Blending happens in linear HDR where the dark store is ~0.01-0.05, so this overlay must only
	// DARKEN: grain is dark speckle, vignette is black, danger is a very dark (linear) red.
	float ga = grain * g * 2.0;
	float va = v * vignette;
	float pa = v * pulse * 0.7;
	float b = 0.0;
	if (blood > 0.0) {
		b = max(b, splat(uv, vec2(0.32, 0.38), 0.22 * blood, 1.0));
		b = max(b, splat(uv, vec2(0.7, 0.6), 0.28 * blood, 4.0));
		b = max(b, splat(uv, vec2(0.52, 0.15), 0.14 * blood, 9.0));
		b = max(b, splat(uv, vec2(0.15, 0.8), 0.18 * blood, 2.0));
		// Drips running down from the splats.
		float drip = step(fract(uv.x * 23.0) , 0.12) * smoothstep(0.9, 0.2, uv.y) * step(0.5, blood);
		b = max(b, drip * 0.8 * blood);
	}
	float a = clamp(ga + va + pa + b + blackout, 0.0, 1.0);
	vec3 bl = vec3(0.09, 0.0, 0.0);
	ALBEDO = (vec3(0.06, 0.0, 0.0) * pa + bl * b) / (ga + va + pa + b + 0.0001) * (1.0 - blackout);
	ALPHA = a;
}
