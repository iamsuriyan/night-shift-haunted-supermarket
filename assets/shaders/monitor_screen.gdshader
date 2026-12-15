shader_type spatial;
// CCTV monitor: dim green feed with scanlines; `flicker` 0..1 tears it into static and
// reveals a figure standing where nothing stands.
render_mode unshaded;

uniform float flicker = 0.0;
uniform float cam_id = 0.0;
uniform sampler2D feed_tex : source_color, filter_linear;
uniform bool has_feed = false;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	// Fake feed: a dim corridor gradient with a moving horizontal sync bar.
	float feed = 0.25 + 0.25 * smoothstep(0.0, 1.0, 1.0 - abs(uv.x - 0.5) * 2.0) * (1.0 - uv.y);
	feed += 0.08 * step(0.97, fract(uv.y * 3.0 - t * 0.2 + cam_id));
	float scan = 0.85 + 0.15 * sin(uv.y * 240.0);
	vec3 col = vec3(0.25, 0.85, 0.45) * feed * scan;
	if (has_feed) {
		// Live CCTV: washed-out colour, lifted blacks, a little sensor noise.
		vec3 cam = texture(feed_tex, uv).rgb;
		float lum = dot(cam, vec3(0.299, 0.587, 0.114));
		cam = mix(vec3(lum), cam, 0.45) * 1.9 + 0.035;
		cam += (hash(uv * 512.0 + t) - 0.5) * 0.05;
		col = cam;
	}
	// Flicker: static + tearing + a dark figure silhouette in the middle of the frame.
	float s = hash(floor(uv * vec2(160.0, 90.0)) + floor(t * 30.0));
	float tear = step(0.5, fract(uv.y * 7.0 + t * 13.0));
	vec2 f = (uv - vec2(0.5, 0.62)) * vec2(5.0, 2.2);
	float figure = 1.0 - smoothstep(0.35, 0.45, length(f)) ;
	vec3 fl = mix(vec3(s), vec3(0.0), figure * 0.9) * (0.6 + 0.4 * tear);
	col = mix(col, fl, flicker);
	ALBEDO = col;
	EMISSION = col * 1.6;
}
