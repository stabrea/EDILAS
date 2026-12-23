shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

// Everything is fixed to the masonry. Neither the camera nor the animation
// clock moves the polished stone, salt, moss, or the reflected lantern tint.
uniform sampler2D field : filter_linear_mipmap, repeat_enable;
uniform sampler2D hollows : filter_linear_mipmap, repeat_disable;
uniform int finish = 0;
uniform vec3 ember_tint = vec3(1.0, 0.7, 0.44);
varying vec3 at;
varying vec3 slope;

void vertex() {
	at = VERTEX;
	slope = NORMAL;
}

void fragment() {
	vec2 p = at.xz + at.y * vec2(0.27, 0.81);
	vec3 grit = texture(field, p * 0.353).rgb - vec3(0.5);
	vec3 flake = texture(field, p * 0.054).rgb - vec3(0.5);
	vec3 drift = texture(field, p * 0.0086).rgb - vec3(0.5);
	vec3 tint = COLOR.rgb;
	vec3 shine = vec3(0.0);
	float rough = 0.87;
	float gloss = 0.21;
	float edge = smoothstep(1.08, 4.80, abs(at.z) + drift.g * 0.43);
	// Falloff beyond the causeway keeps distant architecture readable under
	// the HUD. The fighting lane stays the same brightness at both ends.
	float shadow = 1.0 - 0.39 * edge;
	if (abs(at.y)<0.05) {
		float contact = texture(hollows, (at.xz + vec2(6.0, 8.0)) / vec2(48.0, 16.0)).r;
		shadow *= 1.0 - 0.62 * contact;
		float polish = 1.0 - smoothstep(0.38, 1.93, abs(at.z) + drift.b * 0.37);
		float grain = grit.r * 0.11 + flake.b * 0.13 + drift.g * 0.15;
		float moisture = smoothstep(0.15, 0.33, drift.r + flake.r * 0.145 + grit.b * 0.054 + 0.26 * edge);
		float inlay = step(0.007, at.y);
		vec2 relief = grit.gb * 0.056 + flake.rb * 0.065;
		if (finish == 0) {
			// Sun-worn practice stones. Fine streaks of lichen stay at the
			// edge of the path, where feet have not polished it away.
			float lichen = smoothstep(0.02, 0.41, drift.b * 0.77 + flake.b * 0.49 + grit.r * 0.13 + edge * 0.41);
			tint = mix(tint, vec3(0.224, 0.264, 0.17), lichen * (0.78 - polish * 0.71));
			tint += vec3(0.034, 0.030, 0.023) * polish;
			rough = mix(0.90, 0.65, polish);
			float slant = at.x + 0.64 * at.z + drift.g * 0.35;
			float patch = smoothstep(0.37, 0.82, sin(slant * 0.87) + drift.b * 0.54);
			shadow *= 1.0 - patch * (0.064 + edge * 0.23);
		} else if (finish == 1) {
			// Wet mineral edges. Narrow vertical facets catch the lamps,
			// but the dry slate at the crown still reads under attack FX.
			float glaze = moisture * (1.0 - polish * 0.68);
			tint = mix(tint, ember_tint * vec3(0.22, 0.25, 0.32), glaze * 0.66);
			shine = ember_tint * glaze * (0.024 + 0.036 * smoothstep(0.29, 0.38, flake.b + grit.g * 0.21));
			rough = mix(0.78, 0.36, glaze);
			gloss += 0.24 * glaze;
			relief *= 1.0 - glaze * 0.64;
		} else if (finish == 2) {
			// Wind-packed ripples fade in the footsteps of the runners.
			float ridge = sin(p.y * 21.0 + p.x * 2.8 + sin(p.x * 1.7 + p.y * 0.45) * 3.2 + drift.g + flake.b);
			tint += vec3(0.084, 0.058, 0.039) * ridge * (0.53 + drift.r) * (1.0 - 0.64 * polish);
			relief.y += 0.11 * ridge * (1.0 - polish);
		} else if (finish == 3) {
			// Tarred decking. Warp the grain around knots. Sea spray dries
			// to a salt line above the damp wood at the seaward edge.
			vec2 uv = p * vec2(0.027, 0.42);
			uv.y += drift.r * 0.023 + flake.g * 0.009;
			vec3 timber = texture(field, uv).rgb - vec3(0.5);
			grain = 0.21 * timber.r + 0.12 * timber.g + 0.13 * drift.g;
			relief = vec2(timber.b * 0.034, timber.g * 0.14);
			float wet = smoothstep(-0.14, 0.63, drift.r * 0.44 + edge * 0.79 - at.z * 0.035 + timber.r * 0.08);
			tint = mix(tint, tint * vec3(0.58, 0.75, 0.93), wet);
			shine += vec3(0.045, 0.076, 0.078) * wet * (0.72 + timber.r);
			tint += vec3(0.059, 0.068, 0.062) * (1.0 - smoothstep(0.02, 0.11, abs(wet - 0.55)));
			rough = mix(0.71, 0.37, wet);
			gloss += 0.20 * wet;
		} else {
			// Silvery quartz suspended in obsidian.
			float vein = abs(drift.b + flake.r * 0.11 + grit.b * 0.019);
			shine = ember_tint * (1.0 - smoothstep(0.002, 0.034, vein)) * (0.019 + edge * 0.115);
			tint *= vec3(0.96, 0.92, 1.11);
			rough = 0.51 + 0.23 * drift.g;
			gloss = 0.37;
			relief *= 0.42;
		}
		// The inlaid seal is above the flagstones and below the combat
		// overlays. Preserve its silhouette without competing with the tells.
		if (inlay > 0.5) {
			tint = mix(COLOR.rgb, tint, 0.16);
			tint *= 0.87;
			rough = 0.46;
			gloss = 0.37;
			relief *= 0.29;
			shine *= 0.12;
		}
		// Mild facet variation on actual horizontal surfaces only.
		if (slope.y > 0.995) {
			NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(relief.x, 0.0, relief.y));
		}
		tint *= 1.0 + grain * (1.0 - 0.44 * polish);
	} else {
		// Set the rubble and columns into the ground. A soft edge of
		// reflected skylight separates the roof lines from the shadows.
		float base = smoothstep(-0.04, 0.61, at.y);
		tint *= 0.72 + 0.28 * base + flake.b * 0.095 + grit.r * 0.074;
		shadow = mix(shadow, 0.80, smoothstep(0.2, 3.7, at.y));
		float depth = smoothstep(3.0, 12.0, -at.z);
		tint = mix(tint, vec3(0.176, 0.215, 0.30), depth * 0.25);
		shine += vec3(0.017, 0.023, 0.033) * depth;
	}
	vec3 result = max(vec3(0.0), tint * shadow);
	ALBEDO = OUTPUT_IS_SRGB ? result : pow(result, vec3(2.2));
	EMISSION = OUTPUT_IS_SRGB ? shine : pow(shine, vec3(2.2));
	ROUGHNESS = rough;
	SPECULAR = gloss;
}
