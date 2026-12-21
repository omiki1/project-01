shader_type canvas_item;
render_mode unshaded;

uniform float crimson_mood : hint_range(0.0, 1.0) = 0.0;

// Extra water below the painting keeps the horizon moving slowly even on high launches.
void fragment() {
	vec2 uv = vec2(UV.x, UV.y * 1.5);
	float water = smoothstep(0.815, 0.86, uv.y);
	float row = floor(uv.y * 420.0);
	float wave = sin(1.76 * row + TIME * 1.5) + sin(row * 0.22 - TIME);
	uv.x += 0.0028 * wave * water;
	if (uv.y > 1.0) {
		uv.y = 0.94 + abs(mod(uv.y - 1.0, 0.12) - 0.06);
	}
	vec3 rgb = texture(TEXTURE, uv).rgb;
	float edge = smoothstep(0.26, 0.52, abs(UV.x - 0.5));
	float shade = 0.22 * edge + 0.36 * (1.0 - smoothstep(0.03, 0.28, uv.y));
	vec3 sky_dark = mix(vec3(0.035, 0.060, 0.125), vec3(0.115, 0.025, 0.055), crimson_mood);
	rgb = mix(rgb, sky_dark, shade + 0.18);

	// R4 Blood Moon / Crimson Shrine dramatic blood-moon atmosphere
	if (crimson_mood > 0.01) {
		float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
		float bright_moon = smoothstep(0.45, 0.88, luma);
		vec3 blood_moon = vec3(1.0, 0.26, 0.24) * (0.72 + luma * 0.55);
		vec3 crimson_haze = vec3(rgb.r * 1.28 + 0.05, rgb.g * 0.64, rgb.b * 0.72);
		vec3 graded = mix(crimson_haze, blood_moon, bright_moon * 0.86);
		rgb = mix(rgb, graded, crimson_mood);
	}
	COLOR = vec4(rgb, 1.0);
}
