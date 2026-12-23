shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

// One atlas fetch. RG holds the broadleaf sprig, BA the evergreen spray.
// Negative U identifies solid geometry, U above one selects the evergreen.
uniform sampler2D sprigs : filter_linear_mipmap, repeat_disable;
uniform vec2 breeze = vec2(0.0);
varying vec3 rest;

void vertex() {
	rest = VERTEX;
	if (breeze.y > 0.0 && VERTEX.y > 0.10) {
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float gust = sin(breeze.x * 1.53 - dot(world.xz, vec2(0.72, 0.36)) + world.y * 0.52);
		float bend = 0.038 * smoothstep(0.55, 4.4, VERTEX.y) * gust;
		float flutter = 0.0;
		if (UV.x >= 0.0) {
			flutter = UV.y * sin(breeze.x * 2.81 + dot(world, vec3(3.9, 1.86, 2.15)));
			bend += 0.009 * flutter;
		}
		vec3 offset = vec3(bend, 0.007 * flutter, bend * 0.41);
		VERTEX += offset * mat3(MODEL_MATRIX);
	}
}

void fragment() {
	vec3 tint = COLOR.rgb;
	float thin = 0.0;
	if (UV.x >= 0.0) {
		bool needles = UV.x > 1.5;
		vec4 ink = texture(sprigs, vec2(needles ? UV.x - 2.0 : UV.x, UV.y));
		vec2 leaf = needles ? ink.ba : ink.rg;
		if (leaf.x < 0.44) discard;
		tint *= 0.54 + leaf.y / leaf.x;
		thin = 0.28 + 0.16 * UV.y;
	} else if (UV.x < -1.5) {
		// Long furrows on the bole, tapering into moss at the soil line.
		float grain = dot(rest.xz, vec2(75.0, 53.0)) + sin(rest.y * 6.3 + rest.x * 8.0);
		float fade = 1.0 - smoothstep(0.67, 2.6, fwidth(grain));
		tint *= 1.0 + fade * (0.075 * sin(grain) + 0.041 * cos(1.86 * grain + rest.z * 71.0));
		float damp = 1.0 - smoothstep(0.01, 0.36, rest.y + 0.08 * sin(grain * 0.29));
		tint *= mix(vec3(1.0), vec3(0.63, 0.94, 0.72), damp);
	}
	if (!OUTPUT_IS_SRGB) tint = pow(max(tint, vec3(0.0)), vec3(2.2));
	if (!FRONT_FACING && thin == 0.0) NORMAL = -NORMAL;
	ALBEDO = tint;
	BACKLIGHT = tint * vec3(1.0, 0.95, 0.67) * thin;
	ROUGHNESS = 0.94;
}
