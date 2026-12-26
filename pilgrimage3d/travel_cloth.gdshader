shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The rider and the opponent never share this vector. An explicit phase
// keeps replays, pauses, reduced effects and the garment's shadow in sync.
// x = phase, y = turn, z = trailing speed, w = wave strength.
uniform vec4 motion = vec4(0.0);
uniform bool silk = false;
uniform vec2 hem_lag = vec2(0.0);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
// Two strips, each with one fastening and eight inextensible links.
uniform vec3 knots[18];
varying vec2 yarn;

void vertex() {
	vec3 p = VERTEX;
	float u;
	if (silk) {
		bool short_tail = p.z < -0.04;
		int base = short_tail ? 9 : 0;
		u = clamp(p.x / (short_tail ? 0.55 : 0.82), 0.0, 1.0);
		float at = u * 8.0;
		int link = min(int(at), 7);
		int i = base + link;
		float t = at - float(link);
		vec3 a = knots[i];
		vec3 b = knots[i + 1];
		// Average adjacent tangents to keep the ribbon and the sewn
		// piping continuous at each link, including on a sharp turn.
		vec3 before = b - knots[max(base, i - 1)];
		vec3 after = knots[min(base + 8, i + 2)] - a;
		vec3 along = normalize(mix(normalize(before), normalize(after), t));
		vec3 across = vec3(0.47, 0.0, 0.88);
		across = normalize(across - along * dot(across, along));
		vec3 normal = cross(along, across);
		float curl = 0.33 * sin(6.3 * u + (short_tail ? 2.2 : 0.0));
		curl += u * (0.48 * motion.y + 0.51 * motion.w * sin(motion.x - 8.7 * u));
		across = across * cos(curl) + normal * sin(curl);
		mat3 frame = mat3(along, across, cross(along, across));
		VERTEX = mix(a, b, t) + frame * vec3(0.0, p.y, p.z + (short_tail ? 0.08 : 0.0));
		NORMAL = frame * NORMAL;
	} else {
		u = clamp(-p.y / 1.12, 0.0, 1.0);
		// The shoulder attachment and the slope there remain fixed.
		float fall = u * u;
		float turn = motion.y;
		float wind = motion.w;
		float angle = motion.x - u * 5.6;
		float roll = sin(angle);
		float rise = cos(angle);
		// An oblique ripple crosses the lower wool and lifts the corner
		// opposite the turn. Crease lines and piping share the same map.
		float fold = angle + p.x * 4.4;
		float billow = sin(fold);
		float crease = cos(fold);
		vec3 offset = vec3(-0.19 * turn - 0.18 * hem_lag.y + wind * 0.067 * roll,
			0.052 * motion.z + 0.096 * hem_lag.x + 0.106 * turn * p.x + wind * 0.036 * rise,
			-0.044 * motion.z - 0.18 * hem_lag.x + wind * 0.090 * billow);
		vec3 slope = wind * vec3(-0.375 * rise, 0.202 * roll, -0.504 * crease);
		vec3 n = NORMAL;
		NORMAL.y += dot(n, 2.0 * u * offset + fall * slope) / 1.12;
		NORMAL.x -= fall * (0.106 * turn * n.y + wind * 0.396 * crease * n.z);
		VERTEX += fall * offset;
	}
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
	float damp = wetness * (1.0 - gold);
	ALBEDO *= 1.0 - 0.24 * damp;
	ROUGHNESS = mix(ROUGHNESS, silk ? 0.33 : 0.53, damp);
	METALLIC = gold * 0.45;
	SPECULAR = (silk ? 0.39 : 0.27) + 0.09 * damp;
	// Soft grazing sheen, strongest on the scarf. Never bloom over a tell.
	EMISSION = tint * (0.04 + fringe * fringe * (silk ? 0.23 : 0.12));
}
