shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The canal and the wet street use one noise tile. Grounded reflections
// project from the sign heights down the camera axis without a screen copy.
uniform sampler2D fleck : filter_linear_mipmap, repeat_enable;
uniform float elapsed = 0.0;
uniform float evening = 0.5;
uniform float power = 0.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

float streak(vec2 p, vec2 origin, float h, float width) {
	vec2 v = p - origin;
	vec2 q = vec2((v.x-v.y)*0.707 / width, ((v.x+v.y)*0.5-h)*0.77);
	float d = dot(q,q);
	return 1.0 / (1.0 + d * (2.4 + d));
}

void fragment() {
	vec2 p = at.xz;
	vec2 frame = vec2(p.x-p.y,p.x+p.y);
	vec3 fine = texture(fleck,p * 0.59).rgb - 0.50;
	vec3 grain = texture(fleck,p * 0.167).rgb - 0.50;
	vec3 tint = COLOR.rgb;
	vec3 glow = vec3(0.0);
	vec3 slope = vec3(0.0);
	if (at.y < -0.5) {
		vec2 drift = vec2(-0.042,0.034)*elapsed;
		float swell = texture(fleck,p*0.064 + drift*0.41).g - 0.5;
		vec2 q = frame*vec2(0.079,0.401)+drift+vec2(swell*0.31,swell*0.12);
		float wave = texture(fleck,q).g - 0.50;
		float wake = texture(fleck,q*1.68-drift*2.62).g - 0.50;
		float light = wave+wake*0.41+swell*0.34;
		float edge = max(p.x-7.0,p.y-5.0);
		if (p.y<4.82) { edge = min(edge,11.22-p.x); }
		float shade = smoothstep(0.0,1.0,edge);
		float hull = smoothstep(0.8,1.35,length((p-vec2(-3.91,5.985))*vec2(0.488,1.36)));
		shade *= hull;
		float bridge = smoothstep(0.68,2.1,abs(p.x));
		tint = mix(vec3(0.045,0.157,0.24),vec3(0.12,0.48,0.53),0.44+light);
		float glint = smoothstep(0.24,0.39,light);
		float bearing = (p.x>7.0 ? p.y-p.x+7.0 : p.x-p.y+5.0)-wave*1.23;
		float jetty = abs(fract((bearing-1.87)*0.317)-0.5);
		vec3 stripe = mix(vec3(1.0,0.54,0.22),vec3(0.16,0.93,0.89),step(0.0,bearing));
		glow = 0.12*vec3(0.41,0.75,0.93) + glint*vec3(0.39,0.52,0.64);
		glow += stripe*(1.0-smoothstep(0.0,0.24,jetty))*(0.32+light*0.70);
		glow *= (0.26+0.74*shade)*(0.25+0.75*bridge);
		slope = vec3(wave,0.0,wake)*0.32;
		ROUGHNESS = 0.245;
		SPECULAR = 0.63;
	} else {
		bool asphalt = (p.y > -0.65 && p.y < 2.05) || p.y < -5.62;
		// Chipped painted edges, longitudinal tyre wear, block bevels and
		// dark joints share the same microsurface and specular response.
		float low = texture(fleck,p * 0.063).g - 0.5;
		float puddle = smoothstep(0.045,0.19,low*0.61+grain.g*0.52+fine.g*0.10);
		float joint = 0.0;
		tint *= 0.96 + fine.b*0.21 + fine.g*0.1 + grain.g*0.26 + low*0.22;
		if (asphalt) {
			float track = abs(abs(p.y-0.7)-0.68);
			tint *= 0.86+smoothstep(0.0,0.31,track+grain.b*0.021)*0.14;
			if (COLOR.r > 0.6) {
				tint = mix(vec3(0.31,0.35,0.41), tint, smoothstep(-0.43,-0.12,grain.g+fine.r*0.36));
			}
		} else {
			vec2 blocks = p * vec2(1.276,2.143) + fine.gb*0.009;
			blocks.x += mod(floor(blocks.y),2.0)*0.5;
			float seed = fract(dot(floor(blocks),vec2(0.638,0.173)));
			vec2 edge = (fract(blocks)-0.5)*vec2(0.78,0.466);
			vec2 lip = vec2(0.39,0.233)-abs(edge);
			float gap = min(lip.x,lip.y);
			joint = 1.0 - smoothstep(0.0,0.014+fwidth(gap)*0.41,gap);
			vec2 bevel = sign(edge)*(1.0-smoothstep(vec2(0.0),vec2(0.024),lip));
			tint *= (0.90 + seed*0.20)*(1.0-0.53*joint);
			slope.xz = bevel*0.29;
		}
		vec2 ripple = texture(fleck, frame*vec2(0.16,0.67)).gr - 0.5;
		vec2 r = p + ripple*vec2(0.31,0.19) + grain.gr*0.31;
		vec3 reflected = vec3(1.0,0.49,0.16)*streak(r,vec2(-4.0,-3.9),2.18,1.38);
		reflected += vec3(0.085,0.79,1.0)*streak(r,vec2(4.0,-3.9),2.18,1.26);
		reflected += power*vec3(0.38,0.98,0.76)*streak(r,vec2(0.0,-4.12),2.4,1.11);
		reflected += vec3(0.97,0.36,0.21)*streak(r,vec2(-6.47,1.32),2.68,1.92);
		reflected += vec3(0.92,0.73,0.44)*streak(r,vec2(-6.51,-2.38),2.25,1.29);
		float wet = clamp(0.14 + puddle*0.60 + fine.g*0.211 + low*0.20,0.0,1.0);
		tint *= 1.0 - wet*0.21;
		glow = reflected*(0.21+wet*0.88+ripple.x*0.34)*(0.69+0.54*evening);
		glow += wet*vec3(0.14,0.19,0.24)*(0.7+grain.g);
		glow *= 1.0 - joint*0.42;
		slope.xz += fine.rg*(0.087-0.063*wet);
		ROUGHNESS = max(0.16,0.63-wet*0.55);
		SPECULAR = 0.47;
	}
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*slope);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(max(vec3(0.0),tint),vec3(2.2));
	EMISSION = OUTPUT_IS_SRGB ? glow : pow(max(vec3(0.0),glow),vec3(2.2));
}
