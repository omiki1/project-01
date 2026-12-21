shader_type canvas_item;

// Pure luminous phantom silhouette shader for high-speed ACT afterimages.
// Captures sprite.modulate in vertex() so fragment() outputs pure tinted silhouettes
// and strips baked-in flat-white smear blobs (inlined TEXTURE reads for Godot 4.8 GLSL).

varying vec4 v_tint;

uniform float rim_boost : hint_range(0.0, 1.5) = 1.25;
uniform float body_fill : hint_range(0.0, 1.0) = 0.28;

void vertex() {
	v_tint = COLOR;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.08) {
		discard;
	}

	// Strip giant baked-in pure-white smear blocks while keeping tiny 2x2 eyes intact
	if (min(c.r, min(c.g, c.b)) > 0.95) {
		vec2 d = px * 2.0;
		vec4 w0 = texture(TEXTURE, UV + vec2(d.x, 0.0));
		vec4 w1 = texture(TEXTURE, UV + vec2(-d.x, 0.0));
		vec4 w2 = texture(TEXTURE, UV + vec2(0.0, d.y));
		vec4 w3 = texture(TEXTURE, UV + vec2(0.0, -d.y));
		bool has_white_n = (w0.a > 0.08 && min(w0.r, min(w0.g, w0.b)) > 0.95)
			|| (w1.a > 0.08 && min(w1.r, min(w1.g, w1.b)) > 0.95)
			|| (w2.a > 0.08 && min(w2.r, min(w2.g, w2.b)) > 0.95)
			|| (w3.a > 0.08 && min(w3.r, min(w3.g, w3.b)) > 0.95);
		if (has_white_n) {
			discard;
		}
	}

	vec2 e_off = px * 1.5;
	vec4 n0 = texture(TEXTURE, UV + vec2(e_off.x, 0.0));
	vec4 n1 = texture(TEXTURE, UV + vec2(-e_off.x, 0.0));
	vec4 n2 = texture(TEXTURE, UV + vec2(0.0, e_off.y));
	vec4 n3 = texture(TEXTURE, UV + vec2(0.0, -e_off.y));
	float a0 = (n0.a > 0.08 && min(n0.r, min(n0.g, n0.b)) <= 0.95) ? n0.a : 0.0;
	float a1 = (n1.a > 0.08 && min(n1.r, min(n1.g, n1.b)) <= 0.95) ? n1.a : 0.0;
	float a2 = (n2.a > 0.08 && min(n2.r, min(n2.g, n2.b)) <= 0.95) ? n2.a : 0.0;
	float a3 = (n3.a > 0.08 && min(n3.r, min(n3.g, n3.b)) <= 0.95) ? n3.a : 0.0;

	float min_a = min(min(a0, a1), min(a2, a3));
	float edge = clamp(1.0 - min_a, 0.0, 1.0);
	vec3 body_rgb = clamp(v_tint.rgb * 1.15, vec3(0.0), vec3(1.0));
	vec3 rim_rgb = mix(body_rgb, vec3(1.0, 1.0, 1.0), 0.72);
	vec3 final_rgb = mix(body_rgb, rim_rgb, clamp(edge * rim_boost, 0.0, 1.0));
	float final_a = c.a * v_tint.a * mix(body_fill, 1.0, edge);

	COLOR = vec4(final_rgb, final_a);
}
