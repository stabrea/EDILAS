shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The rider and the opponent never share this vector. An explicit phase
// keeps replays, pauses, reduced effects and the garment's shadow in sync.
// x = phase, y = turn, z = trailing speed, w = wave strength.
uniform vec4 motion = vec4(0.0);
uniform bool silk = false;
varying vec2 yarn;

void vertex() {
	vec3 p = VERTEX;
	float u = clamp(silk ? p.x / 0.84 : -p.y / 1.12, 0.0, 1.0);
	// Displacement and its first derivative both vanish at the fastening.
	float fall = u * u;
	float turn = motion.y;
	float wind = motion.w;
	float angle = motion.x - u * (silk ? 8.7 : 5.6);
	float roll = sin(angle);
	float rise = cos(angle);
	vec3 offset;
	vec3 slope;
	if (silk) {
		// Light silk rises into the slipstream. The curling tail trails
		// the direction change and turns over at a different frequency.
		float flutter = 2.0 * angle + 0.6;
		offset = vec3(-0.032 * wind,
			wind * (0.093 * roll + 0.014 * sin(flutter)),
			-0.105 * turn + wind * 0.068 * rise);
		slope = wind * vec3(0.0, -8.7 * (0.093 * rise + 0.028 * cos(flutter)), 0.592 * roll);
		NORMAL.x -= dot(NORMAL, 2.0 * u * offset + fall * slope) / 0.84;
	} else {
		// An oblique ripple crosses the lower wool and lifts the corner
		// opposite the turn. Crease lines and piping share the same map.
		float fold = angle + p.x * 4.4;
		float billow = sin(fold);
		float crease = cos(fold);
		offset = vec3(-0.17 * turn + wind * 0.067 * roll,
			0.052 * motion.z + 0.106 * turn * p.x + wind * 0.036 * rise,
			-0.044 * motion.z + wind * 0.090 * billow);
		slope = wind * vec3(-0.375 * rise, 0.202 * roll, -0.504 * crease);
		vec3 n = NORMAL;
		NORMAL.y += dot(n, 2.0 * u * offset + fall * slope) / 1.12;
		NORMAL.x -= fall * (0.106 * turn * n.y + wind * 0.396 * crease * n.z);
	}
	VERTEX += fall * offset;
	NORMAL = normalize(NORMAL);
	yarn = vec2(u, (p.x + p.y * 0.71 + p.z * 0.17) * (silk ? 68.0 : 42.0));
}

void fragment() {
	vec3 tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		tint = mix(tint / 12.92, pow((tint + vec3(0.055)) / 1.055, vec3(2.4)), step(vec3(0.04045), tint));
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float fringe = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float gold = smoothstep(0.20, 0.40, tint.r - tint.b) * smoothstep(0.22, 0.50, tint.g);
	// Keep the twill anchored to the original fabric. Fade the weave away
	// below a few pixels per thread to avoid crawling at gameplay distance.
	float clarity = 1.0 - smoothstep(0.12, 0.36, fwidth(yarn.y));
	float thread = abs(fract(yarn.y) - 0.5) * 4.0 - 1.0;
	ALBEDO = tint * (0.89 + 0.11 * smoothstep(0.0, 0.45, yarn.x) +
		0.055 * clarity * thread * (1.0 - gold));
	ROUGHNESS = mix(silk ? 0.61 : 0.87, 0.39, gold);
	METALLIC = gold * 0.45;
	SPECULAR = silk ? 0.39 : 0.27;
	// Soft grazing sheen, strongest on the scarf. Never bloom over a tell.
	EMISSION = tint * (0.04 + fringe * fringe * (silk ? 0.23 : 0.12));
}
