shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D tones : source_color, repeat_disable, filter_linear;

void fragment() {
	vec3 rgb = textureLod(scene, SCREEN_UV, 0.0).rgb;
	float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
	// Preserve warning reds and bright slash cores while cooling neutral shadows.
	float peak = max(max(rgb.r, rgb.g), rgb.b);
	float weight = 1.0 - smoothstep(0.55, 0.92, peak);
	vec3 tone = texture(tones, vec2(luma, 0.5)).rgb;
	float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711, 0.00584))));
	COLOR = vec4(mix(rgb, tone, weight * 0.14) + weight * (grain - 0.5) * 0.032, 1.0);
}
