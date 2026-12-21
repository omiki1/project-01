shader_type canvas_item;

uniform float flash_modifier : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 outline_color : source_color = vec4(0.83, 0.61, 0.22, 1.0);
uniform float strip_smear : hint_range(0.0, 1.0) = 0.0;
varying float opacity;

void vertex() {
	opacity = COLOR.a;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 tex = texture(TEXTURE, UV);
	bool stripped = false;
	if (strip_smear > 0.5 && tex.a > 0.08 && min(tex.r, min(tex.g, tex.b)) > 0.95) {
		vec2 d = px * 2.0;
		vec4 w0 = texture(TEXTURE, UV + vec2(d.x, 0.0));
		vec4 w1 = texture(TEXTURE, UV + vec2(-d.x, 0.0));
		vec4 w2 = texture(TEXTURE, UV + vec2(0.0, d.y));
		vec4 w3 = texture(TEXTURE, UV + vec2(0.0, -d.y));
		stripped = (w0.a > 0.08 && min(w0.r, min(w0.g, w0.b)) > 0.95)
			|| (w1.a > 0.08 && min(w1.r, min(w1.g, w1.b)) > 0.95)
			|| (w2.a > 0.08 && min(w2.r, min(w2.g, w2.b)) > 0.95)
			|| (w3.a > 0.08 && min(w3.r, min(w3.g, w3.b)) > 0.95);
	}

	float eff_a = stripped ? 0.0 : tex.a;
	// CanvasItem COLOR already contains the texture sample and sprite modulation.
	vec4 tinted = stripped ? vec4(0.0) : COLOR;
	// Cool rim on the top-facing surfaces keeps dark hair and cloth legible.
	if (eff_a > 0.5 && texture(TEXTURE, UV - vec2(0.0, px.y)).a < 0.1) {
		tinted.rgb = mix(tinted.rgb, vec3(0.58, 0.78, 1.0), 0.31);
	}

	if (eff_a < 0.1) {
		vec2 opx = px;
		vec4 o0 = texture(TEXTURE, UV + vec2(opx.x, 0.0));
		vec4 o1 = texture(TEXTURE, UV + vec2(-opx.x, 0.0));
		vec4 o2 = texture(TEXTURE, UV + vec2(0.0, opx.y));
		vec4 o3 = texture(TEXTURE, UV + vec2(0.0, -opx.y));
		float a = 0.0;
		if (o0.a > 0.1 && (strip_smear < 0.5 || min(o0.r, min(o0.g, o0.b)) <= 0.95)) a = max(a, o0.a);
		if (o1.a > 0.1 && (strip_smear < 0.5 || min(o1.r, min(o1.g, o1.b)) <= 0.95)) a = max(a, o1.a);
		if (o2.a > 0.1 && (strip_smear < 0.5 || min(o2.r, min(o2.g, o2.b)) <= 0.95)) a = max(a, o2.a);
		if (o3.a > 0.1 && (strip_smear < 0.5 || min(o3.r, min(o3.g, o3.b)) <= 0.95)) a = max(a, o3.a);
		if (a > 0.1) {
			vec3 edge = mix(vec3(0.063, 0.075, 0.122), outline_color.rgb, outline_strength);
			tinted = vec4(edge, opacity * a);
		}
	}

	// Preserve internal silhouette luminance contrast on hit-flash so armor never clips to flat #FFFFFF
	if (flash_modifier > 0.01 && tinted.a > 0.08) {
		float luma = dot(tinted.rgb, vec3(0.299, 0.587, 0.114));
		vec3 shaded_flash = flash_color.rgb * mix(0.46, 1.0, luma);
		tinted.rgb = mix(tinted.rgb, shaded_flash, flash_modifier * 0.68);
	}
	COLOR = tinted;
}
