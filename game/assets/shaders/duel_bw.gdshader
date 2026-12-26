shader_type canvas_item;
render_mode unshaded;

// Wave 11 胜负手「黑白一闪」 fullscreen grade (U3 §1.3):
// mix the scene toward its luminance by bw_amount, but keep strongly red
// pixels (blood, boss auras, seal ink) in crimson. Applied by a ColorRect
// above the HUD layer; bw_amount is peak-scaled by SettingsManager.flash_scale
// on the CPU side, and stays 0 whenever the finisher is not running.
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float bw_amount : hint_range(0.0, 1.0) = 0.0;
uniform float red_keep : hint_range(0.0, 1.0) = 0.18;

void fragment() {
	vec3 rgb = textureLod(scene, SCREEN_UV, 0.0).rgb;
	float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
	vec3 graded = vec3(luma);
	// Red dominance keeps vermilion: pixels whose red channel beats the
	// green/blue mean by red_keep (or more) blend back toward full colour.
	float red_excess = rgb.r - max(rgb.g, rgb.b);
	float keep = smoothstep(red_keep, red_keep + 0.22, red_excess);
	graded = mix(graded, rgb, keep);
	COLOR = vec4(mix(rgb, graded, clamp(bw_amount, 0.0, 1.0)), 1.0);
}
