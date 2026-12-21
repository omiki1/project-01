shader_type canvas_item;

uniform float flash_modifier : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 outline_color : source_color = vec4(0.83, 0.61, 0.22, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 tinted = tex * COLOR;

	if (outline_strength > 0.01 && tex.a < 0.1) {
		vec2 px = TEXTURE_PIXEL_SIZE * 1.5;
		float a = 0.0;
		a = max(a, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
		a = max(a, texture(TEXTURE, UV + vec2(-px.x, 0.0)).a);
		a = max(a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
		a = max(a, texture(TEXTURE, UV + vec2(0.0, -px.y)).a);
		if (a > 0.1) {
			tinted = vec4(outline_color.rgb, outline_color.a * outline_strength);
		}
	}

	tinted.rgb = mix(tinted.rgb, flash_color.rgb, flash_modifier);
	COLOR = tinted;
}
