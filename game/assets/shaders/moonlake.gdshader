shader_type canvas_item;
render_mode unshaded;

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
	rgb = mix(rgb, vec3(0.035, 0.060, 0.125), shade + 0.18);
	COLOR = vec4(rgb, 1.0);
}
