shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Material IDs share the mesh's colour stream. Never output ALPHA here.
// Even the luminous backing remains behind the jambs in the depth buffer.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	int finish = int(COLOR.a * 8.0 + 0.5);
	vec2 p = local.xy + local.z * vec2(-0.81, 0.37);
	vec2 sample_at = p * 0.38;
	if (finish == 1) {
		// Each post and brace has its own long axis and growth-ring phase.
		sample_at = UV * vec2(0.49, 2.5) + vec2(local.y * 0.045, dot(local, vec3(0.11, 0.04, -0.13)));
	} else if (finish == 3) {
		sample_at = local.xz * vec2(0.71, 0.47);
	}
	vec3 cut = texture(grain, sample_at).rgb - vec3(0.5);
	vec3 wash = texture(grain, p * 0.143).rgb - vec3(0.5);
	vec3 tint = COLOR.rgb;
	vec3 glow = vec3(0.0);
	float rough = 0.84;
	float gloss = 0.22;
	float metal = 0.0;
	vec3 bump = vec3(0.0);
	if (finish == 1) {
		float heart = cut.r * 0.37 + cut.g * 0.19 + cut.b * 0.073;
		tint *= 1.0 + heart + wash.g * 0.16;
		tint *= 0.77 + 0.23 * smoothstep(0.34, 0.78, local.y);
		rough = 0.70 - heart * 0.6;
		gloss = 0.29;
		bump = vec3(cut.r, cut.b, -cut.r) * 0.066;
	} else if (finish == 2) {
		// Limewash darkens beneath the overhang and near the splash line.
		float shade = smoothstep(0.64, 0.96, UV.y + wash.g * 0.09);
		float damp = 1.0 - smoothstep(0.34, 0.94, local.y + cut.g * 0.27);
		tint *= 0.98 + cut.g * 0.14 + cut.b * 0.06 + wash.g * 0.19 - shade * 0.22 - damp * 0.23;
		rough = 0.95;
		gloss = 0.14;
	} else if (finish == 3) {
		// Kiln blush crosses the rolled edges. Moss gathers in sheltered
		// pockets near the eaves, leaving the sunlit ridges exposed.
		float stain = wash.g + 0.47 * cut.g + 0.13 * cut.b;
		float moss = smoothstep(0.26, 0.53, stain) * smoothstep(0.66, 1.55, abs(local.z));
		tint *= 0.98 + 0.20 * cut.g + 0.17 * wash.g + 0.09 * cut.b;
		tint = mix(tint, vec3(0.38, 0.44, 0.22), 0.56 * moss);
		rough = 0.61 + cut.g * 0.25 + moss * 0.14;
		gloss = 0.34 - moss * 0.18;
		bump = vec3(cut.g, cut.b, wash.g) * 0.11;
	} else if (finish == 4) {
		metal = 0.44;
		rough = 0.39 + 0.23 * cut.g;
		gloss = 0.48;
		tint *= 1.03 + wash.g * 0.18;
	} else if (finish == 5 || finish == 6) {
		vec2 d = abs(UV - 0.5);
		float rim = smoothstep(0.32, 0.51, max(d.x, d.y));
		float hearth = 1.0 - smoothstep(0.06, 0.60, length(UV - vec2(0.46, 0.39)));
		glow = tint * (0.91 - 0.24 * rim + 0.17 * hearth);
		glow += vec3(0.085, 0.078, 0.04) * hearth;
		if (finish == 5) {
			// Warm leaded glass above the transom and a soft sky reflection.
			vec2 pane = abs(fract(2.0 * (UV.x + vec2(UV.y, -UV.y))) - 0.5);
			float lead = 1.0 - smoothstep(0.0, 0.12, min(pane.x, pane.y));
			glow *= 1.0 - 0.49 * lead * smoothstep(0.59, 0.65, UV.y);
			glow += vec3(0.035, 0.066, 0.11) * (1.0 - smoothstep(0.02, 0.12, abs(UV.y - UV.x * 0.28 - 0.51)));
		}
		tint = vec3(0.0);
		rough = 0.34;
		gloss = 0.27;
	} else if (finish == 7) {
		tint *= 0.98 + cut.b * 0.13 + cut.g * 0.24 + wash.g * 0.17;
		tint *= 0.70 + 0.30 * smoothstep(-0.025, 0.36, local.y);
		rough = 0.89 + cut.g * 0.12;
		bump = vec3(cut.b, cut.g, wash.g) * 0.14;
	}
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * bump);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
	EMISSION = OUTPUT_IS_SRGB ? glow : pow(glow, vec3(2.2));
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = gloss;
}
