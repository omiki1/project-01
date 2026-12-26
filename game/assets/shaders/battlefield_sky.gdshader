shader_type canvas_item;
render_mode unshaded;

// Selectable battlefield sky treatments. The painted base travels in TEXTURE;
// all motion below is real-time and paused with the arena's process mode.
// weather_mode: 1 = 雾涧竹影 (mist), 2 = 绯枫古社 (embers), 3 = 雷雨塔顶 (storm).

uniform int weather_mode : hint_range(0, 3) = 1;
uniform float anim_time = 0.0;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;
// Photosensitivity gate (SettingsManager.flash_scale): scales the whole-sky
// lightning wash only; the bolt channel itself is drawn by ArenaMapBackdrop.
uniform float flash_scale : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float amplitude = 0.55;
	for (int i = 0; i < 3; i++) {
		v += amplitude * value_noise(p);
		p = p * 2.03 + vec2(11.7, 5.1);
		amplitude *= 0.48;
	}
	return v;
}

void fragment() {
	vec3 col = texture(TEXTURE, UV).rgb;
	vec2 p = vec2(UV.x * 1.77778, UV.y);
	float t = anim_time;

	if (weather_mode == 1) {
		// Mistveil Bamboo Ravine: two scales of drifting silk fog and a low cold haze.
		float fog_a = fbm3(vec2(p.x * 1.35 - t * 0.032, p.y * 3.2 + t * 0.010));
		float fog_b = fbm3(vec2(p.x * 2.65 + t * 0.055, p.y * 4.1 - t * 0.016));
		float low = smoothstep(0.24, 0.88, UV.y);
		float veil = smoothstep(0.40, 0.75, fog_a * 0.66 + fog_b * 0.34) * low;
		col = mix(col, vec3(0.36, 0.66, 0.68), veil * 0.27);

		// Long ribbons of valley fog creeping across at different depths.
		float ribbon = fbm3(vec2(p.x * 2.0 + t * 0.027 + 0.25 * sin(t * 0.19), p.y * 7.2 + 2.4));
		float band_window = smoothstep(0.32, 0.64, UV.y) * (1.0 - smoothstep(0.68, 1.02, UV.y));
		float band = smoothstep(0.49, 0.78, ribbon) * band_window;
		col = col * (1.0 - band * 0.31) + vec3(0.53, 0.80, 0.79) * band * 0.36;

		// Glints on the pale stream / wet paper light.
		float pale = smoothstep(0.34, 0.62, dot(col, vec3(0.30, 0.60, 0.10)));
		float shimmer = 0.5 + 0.5 * sin(p.x * 29.0 + t * 1.35 + sin(p.y * 49.0 - t * 0.8) * 1.4);
		col += vec3(0.11, 0.22, 0.21) * shimmer * pale * 0.085;

		// Tiny luminous dew spores suspended in the fog.
		vec2 cell = vec2(p.x * 15.0 + t * 0.17, UV.y * 8.5 - t * 0.042);
		vec2 id = floor(cell);
		vec2 local = fract(cell) - 0.5;
		float rnd = hash21(id);
		float glow = smoothstep(0.09, 0.0, length(local + vec2(sin(t * 0.8 + rnd * 31.0) * 0.13, cos(t * 0.6 + rnd * 17.0) * 0.10)));
		col += vec3(0.48, 0.90, 0.82) * glow * step(0.84, rnd) * (0.42 + 0.24 * sin(t * 1.7 + rnd * 48.0));
	} else if (weather_mode == 2) {
		// Emberfall Shrine: furnace breathing at the roots, heat licks and rising firelight.
		float surge = 0.5 + 0.5 * sin(t * 1.48 + p.x * 2.3 + 1.15 * sin(t * 0.41));
		float heat = smoothstep(0.30, 0.98, UV.y) * (0.24 + 0.76 * surge);
		col += vec3(0.20, 0.050, 0.011) * heat * 0.72;

		float lick = fbm3(vec2(p.x * 6.2 + 0.34 * sin(t * 0.8), p.y * 4.1 - t * 0.58));
		float fire = smoothstep(0.48, 0.78, lick) * smoothstep(0.53, 1.0, UV.y);
		col += vec3(1.0, 0.35, 0.075) * fire * 0.27;

		float sway = 0.5 + 0.5 * sin(UV.y * 29.0 - t * 2.15 + fbm3(vec2(p.x * 2.8, p.y * 2.2 - t * 0.17)) * 5.5);
		col += vec3(0.13, 0.055, 0.022) * sway * smoothstep(0.44, 0.96, UV.y) * smoothstep(0.40, 0.72, fbm3(vec2(p.x * 1.2 - t * 0.065, p.y * 3.0 + 1.3))) * 0.44;

		// Rising soot motes: very small orange sparks that flicker and climb.
		vec2 cell = vec2(p.x * 19.0 + 0.24 * sin(t * 0.5 + UV.y * 13.0), UV.y * 17.0 + t * 0.85);
		vec2 local = fract(cell) - 0.5;
		float rnd = hash21(floor(cell));
		float spark = smoothstep(0.11, 0.0, length(local * vec2(1.0, 1.45)));
		float flicker = 0.55 + 0.45 * sin(t * 5.3 + rnd * 44.0);
		col += mix(vec3(1.0, 0.38, 0.08), vec3(1.0, 0.78, 0.35), rnd) * spark * step(0.83, rnd) * flicker * 0.86;
		col *= 1.0 - 0.08 * (1.0 - smoothstep(0.0, 0.48, UV.y));
	} else if (weather_mode == 3) {
		// Stormspire Pagoda: fast rolling thunderheads and lightning-lit cloud sheets.
		vec2 q = vec2(p.x * 1.55 + t * 0.030, p.y * 2.25 + t * 0.010);
		float n = fbm3(q + fbm3(q * 0.55 + vec2(t * 0.014, 0.0)) * 0.82);
		float clouds = smoothstep(0.34, 0.73, n);
		col *= mix(1.02, 0.71, clouds);
		col += vec3(0.065, 0.150, 0.240) * smoothstep(0.58, 0.86, n) * 0.30;

		// Sultry scudding rain curtain (shifts faster near camera).
		float curtain = fbm3(vec2(p.x * 4.2 + t * 0.048, p.y * 1.35 - t * 0.018));
		col *= 1.0 - 0.10 * smoothstep(0.37, 0.74, curtain);

		// Lightnings brighten the cloud deck unevenly, then the whole sky.
		float flick = lightning_flash * flash_scale;
		float sheet = smoothstep(0.36, 0.77, fbm3(vec2(p.x * 2.2 + 3.1, p.y * 1.45 - 1.7 + t * 0.022)));
		col += vec3(0.34, 0.63, 0.97) * flick * (0.25 + sheet * 0.58);
		col += vec3(0.72, 0.87, 1.0) * flick * flick * 0.14;

		// Wet shimmer where rain drives diagonally across the image.
		float rain_glint = max(0.0, sin(p.x * 86.0 + UV.y * 37.0 + t * 7.0));
		col += vec3(0.13, 0.20, 0.30) * pow(rain_glint, 14.0) * (0.10 + 0.25 * flick);
	}
	COLOR = vec4(col, 1.0);
}
