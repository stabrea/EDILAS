shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Positions are in map units, independent of the chunk or the camera.
uniform sampler2D fleck : filter_linear_mipmap, repeat_enable;
uniform float flow = 1.0;
uniform float rain = 0.0;
uniform float frost = 0.0;
uniform bool open_mine = false;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

float edge_distance(vec2 p, int sides) {
	vec2 t = fract(p + 0.5);
	float e = min((sides & 1) != 0 ? t.y : 1.0, (sides & 2) != 0 ? 1.0-t.x : 1.0);
	return min(e, min((sides & 4) != 0 ? 1.0-t.y : 1.0, (sides & 8) != 0 ? t.x : 1.0));
}

// Staggered rows with chipped corners. vec3 = seam, top facet, mineral variety.
vec3 masonry(vec2 p, vec2 chip) {
	p += chip;
	p.x += 0.48 * mod(floor(p.y), 2.0);
	float seed = fract(dot(floor(p), vec2(0.384, 0.653)));
	vec2 d = abs(fract(p)-0.5);
	float lip = max(max(d.x,d.y), (d.x+d.y)*0.55);
	return vec3(smoothstep(0.43,0.5,lip),
		smoothstep(0.36,0.46,lip)*max(0.0,1.0-fract(p.y)*1.6),seed);
}

// Nearest projecting corner when neither of its two sides touches land.
// Only the nearest quadrant can influence the half-metre shore fringe.
float water_edge(vec2 p, int mask) {
	float shore = edge_distance(p,mask);
	vec2 q = fract(p+0.5);
	int corner = q.y<0.5 ? (q.x<0.5 ? 16 : 32) : (q.x<0.5 ? 128 : 64);
	if ((mask & corner) != 0) {
		shore = min(shore,length(min(q,1.0-q)));
	}
	return shore;
}

// Rounded fieldstones. Each course has its own pitch. Return recessed
// mortar, sandstone shade and a two-axis slope for the lit shoulders.
vec4 paving(vec2 q, float pixel) {
	float row = floor(q.y);
	q.x = q.x * (0.91+0.18*fract(row*0.731)) + row*0.443;
	vec2 cell = floor(q);
	float seed = fract(dot(cell,vec2(0.371,0.719))+fract(cell.x*0.27)*fract(row*0.57));
	vec2 face = fract(q)-0.5;
	vec2 shoulder = max(abs(face)-vec2(0.285,0.185),vec2(0.0));
	vec2 curve = shoulder*vec2(4.65,3.17);
	float radius = length(curve);
	float aa = clamp(pixel*4.3,0.078,0.36);
	float gap = smoothstep(0.84-aa,0.84+aa,radius+0.07*(seed-0.5));
	vec2 slope = sign(face)*curve*smoothstep(0.19,0.71,radius)*(1.0-gap);
	return vec4(gap,seed,slope);
}

// Mirrors WetPath.basin. Integer hashing picks a depression independently
// of the camera, while the existing grain breaks up its muddy rim.
float basin(vec2 p, vec3 noise) {
	vec2 cell = floor(p+0.5);
	ivec2 c = ivec2(mod(cell, vec2(53.0)));
	int k = (29*c.x+43*c.y+17*c.x*c.y+c.x*c.x+3*c.y*c.y)%53;
	if (k>=16) return 0.0;
	vec2 mid = vec2(float(k-7)*0.012,float((k*7)%13-6)*0.016);
	vec2 offset = (p-cell-mid)*vec2(1.0,1.16);
	float bank = length(offset)-(0.265+0.005*float(k));
	return 1.0-smoothstep(-0.033,0.026,bank+noise.g*0.091+noise.r*0.037);
}

void fragment() {
	// Negative tags distinguish all four walls and the soffit from
	// landscape tile masks. Cut only the side the camera is outside.
	// Rooms share this surface with the exterior preview. Compute the eye
	// in the mesh's local space so a parcel translation cannot flip a wall.
	vec3 eye = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	// The surface above the sloping gallery is visible from every side.
	// Only cut a sightline through the open mouth, projected onto its
	// inner jamb plane. Once below grade, the street is four metres up.
	if ((open_mine || MODEL_MATRIX[3].y > 3.9) && abs(at.x-14.0)<1.5
			&& at.z < -7.55 && at.z > -16.5) {
		if (MODEL_MATRIX[3].y > 3.9) discard;
		if (eye.z > -7.55) {
			float fraction = clamp((-6.22-at.z)/(eye.z-at.z),0.,1.);
			vec3 throat = mix(at,eye,fraction);
			if (abs(throat.x-14.)<1.37 && throat.y<3.05) discard;
		}
	}
	if (UV.y < -7.5 && eye.y > 2.71) discard;
	if (UV.y < -.5 && UV.y > -4.5 && at.y > .3) {
		int panel = int(-UV.y + .5);
		vec2 outward = panel == 1 ? vec2(0,-1) : panel == 2 ? vec2(1,0) : panel == 3 ? vec2(0,1) : vec2(-1,0);
		if (dot(eye.xz-at.xz,outward)>-.18) discard;
	}
	int kind = int(UV.x+0.5);
	vec2 p = at.xz;
	float pixel = length(fwidth(p));
	int mask = max(0,int(UV.y+0.5));
	vec3 tint = COLOR.rgb;
	vec3 noise = texture(fleck, (p + at.y*vec2(0.31,0.79))/5.0).rgb - vec3(0.5);
	vec3 dust = texture(fleck, p*0.087).rgb - vec3(0.5);
	vec3 shine = vec3(0.0);
	float rough = 0.90;
	float specular = 0.21;
	if (kind == 1 || kind == 2) {
		// Sun-bleached grass and a worn cobble trail that sinks into the verge.
		float mottling = noise.g*0.18 + noise.r*0.085 + dust.g*0.32;
		float worn = smoothstep(0.13,0.39,dust.g + noise.g*0.4 + noise.b*0.12);
		tint += vec3(0.33,0.30,0.13)*mottling;
		tint = mix(tint,tint*vec3(1.20,0.93,0.81),0.78*worn);
		// Broad cool hollows interrupt the grass beneath warm seed heads.
		float patch_light = texture(fleck,p*0.026+vec2(0.47,0.31)).g;
		float hollow_shade = 1.0-smoothstep(0.19,0.59,patch_light+dust.g*0.44);
		tint *= mix(vec3(1.046,1.03,0.992),vec3(0.75,0.84,0.93),hollow_shade);
		tint *= 1.0 + noise.b*0.054;
		float edge = edge_distance(p,mask);
		float stone_gap = 0.0;
		if (kind == 2) {
			float verge = edge+noise.g*0.24+dust.g*0.23+noise.b*0.044;
			float trail = smoothstep(0.006,0.21,verge);
			vec2 bed = p*vec2(1.87,2.79)+dust.gr*vec2(0.19,0.056)+noise.gr*vec2(0.14,0.044);
			vec4 block = paving(bed,pixel);
			float laid = smoothstep(0.09,0.29,verge+0.15*dust.g);
			stone_gap = block.x*laid;
			vec3 stone = mix(vec3(0.49,0.39,0.33),vec3(0.702,0.56,0.398),block.y);
			stone *= 1.0-0.27*block.x-0.14*hollow_shade;
			vec3 earth = mix(vec3(0.42,0.316,0.212),stone,laid);
			earth += 0.11*dust.g+0.064*noise.r+0.045*noise.g;
			tint = mix(tint,earth,trail);
			vec2 slope = (block.zw*0.36+noise.rb*0.072)*laid;
			NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.0,slope.y));
			rough -= 0.19*laid*(1.0-block.x);
		}
		if (rain > 0.0) {
			// Dark wet soil, specular cobbles, shallow pools in worn hollows.
			// Use the existing world-space grain. No screen read or reflection pass.
			float hollow = dust.g*0.62 + noise.g*0.42 + dust.r*0.1 + stone_gap*0.09;
			float catchment = rain>0.5 ? basin(p,noise) : 0.0;
			float pool = max(catchment,smoothstep(0.25,0.31,hollow+rain*0.13)*(kind==2 ? 0.95 : 0.63))*rain;
			float sod = smoothstep(0.026,0.16,hollow+noise.r*0.064+0.092*catchment);
			float clay = rain*sod*(kind==2 ? 0.21+0.57*stone_gap : 0.67)*(1.0-pool);
			tint = mix(tint, vec3(0.34,0.22,0.14)+noise.r*0.08+dust.g*0.09, clay);
			tint *= 1.0-rain*(0.16+0.085*stone_gap);
			tint = mix(tint,vec3(0.26,0.39,0.46)+noise.r*0.06,pool*0.68);
			tint += pool*smoothstep(0.19,0.34,noise.g)*vec3(0.11,0.14,0.16);
			// Smooth the paving shoulders below standing water. Its sky
			// reflection grows at glancing angles as the camera lowers.
			vec3 level_normal = mat3(VIEW_MATRIX)*vec3(0.0,1.0,0.0);
			NORMAL = normalize(mix(NORMAL,level_normal,pool));
			float reflected = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
			tint = mix(tint,vec3(0.59,0.72,0.79),pool*(0.12+0.63*reflected));
			rough = mix(rough,0.23,min(1.0,pool+0.35*rain));
			specular += pool*0.49;
		} else if (frost > 0.0) {
			// Snow catches on grassy verges and between cobbles. Keep routes open.
			float powder = 0.57+dust.g*0.59+noise.g*0.34+noise.b*0.06;
			if (kind==2) {
				powder += 0.27*(1.0-smoothstep(0.0,0.38,edge))+stone_gap*0.12-0.46;
			}
			float layer = smoothstep(0.24,0.46,powder)*frost;
			tint = mix(tint,vec3(0.80,0.88,0.92)+noise.r*0.052+dust.b*0.04,layer*0.84);
		}
	} else if (kind == 3 || kind == 9) {
		vec2 uv = kind == 9 ? vec2(at.x+at.z,at.y)*vec2(1.35,3.0) : p*vec2(1.45,1.91);
		vec3 block = masonry(uv,noise.rg*0.188);
		tint *= (0.72 + block.z*0.33 - block.x*0.36 + block.y*0.17
			+ noise.b*0.09 + noise.g*0.32 + dust.g*0.25);
		float ledge = kind == 3 ? edge_distance(p,mask) : at.y;
		float moss = smoothstep(0.21,0.35,noise.g*0.5 + dust.g + noise.r*0.23 + block.x*0.15 - ledge*0.17);
		tint = mix(tint,vec3(0.19,0.27,0.16)+noise.r*0.1,moss*0.67);
		tint *= 0.54 + 0.46*smoothstep(0.0,0.67,ledge);
	} else if (kind == 4) {
		// Pine boards of alternating lengths with dark joints, grain and pegged ends.
		vec2 q = p*vec2(0.42,3.55);
		q.x += floor(q.y)*0.386;
		float shade = fract(dot(floor(q),vec2(0.317,0.273)));
		vec2 d = min(fract(q),1.0-fract(q));
		float edge = smoothstep(0.0,0.064,min(d.x*6.0,d.y));
		float peg = smoothstep(0.055,0.1,length((d-vec2(0.036,0.2))*vec2(6.0,1.0)));
		float grain = texture(fleck,vec2(p.x*0.11,p.y*1.6+noise.g*0.11)).g;
		tint *= (0.78 + 0.22*shade + grain*0.23 + noise.b*0.055) * (0.58+edge*0.42) * (0.68+peg*0.32);
		tint *= 0.70 + 0.30*smoothstep(0.0,0.60,edge_distance(p,mask));
		// Light falls away beneath the rafters, leaving a pool at the hearth.
		tint *= 1.0 - 0.22 * smoothstep(0.57,1.16,length(p/vec2(7.2,5.6)));
	} else if (kind == 5) {
		// Woven central runner, continuous across floor cells and chunk boundaries.
		float width = abs(p.x);
		float zig = abs(fract(p.y*1.32) - 0.5);
		float trim = max(1.0-smoothstep(0.017,0.035,abs(width-0.82)),
			1.0-smoothstep(0.016,0.034,abs(width-0.61)));
		float leaf = 1.0-smoothstep(0.02,0.063,abs(width + zig - 0.32));
		float thread = 1.0-smoothstep(0.015,0.035,abs(width-0.72+0.19*(zig-0.25)));
		tint = mix(tint,vec3(0.92,0.65,0.32),0.82*max(max(trim,thread),leaf*0.54));
		tint *= 1.0 + noise.b*0.19;
	} else if (kind == 6) {
		// Two scales of current carry short reflected slivers downstream.
		// Keep the bed stationary, with no screen copy or transparent pass.
		float time = TIME*flow;
		float shore = water_edge(p,mask);
		float bank = shore+noise.g*0.14+noise.r*0.032;
		float shallows = 1.0-smoothstep(0.025,0.49,bank);
		float depth = COLOR.a<0.999 ? 1.0-COLOR.a : 0.72+0.15*dust.g;
		float deep = smoothstep(0.16,0.99,depth)*(1.0-0.93*shallows);
		vec2 stream = p-vec2(0.0,0.31)*time;
		float swell = texture(fleck,stream*vec2(0.129,0.054)).g-0.5;
		vec2 surf = vec2(p.x-p.y,p.x+p.y);
		vec2 drift = surf*vec2(0.066,0.276)+vec2(0.024,-0.095)*time;
		float ripple = texture(fleck,drift+vec2(0.0,swell*0.049)).g-0.5;
		float crosswave = texture(fleck,surf*vec2(0.157,0.358)+vec2(-0.029,-0.063)*time).g-0.5;
		float wave = ripple+crosswave*(0.41+0.22*rain);
		float sky = smoothstep(0.03,0.32,wave+0.33*swell);
		float glint = smoothstep(0.295,0.47,wave)*smoothstep(-0.07,0.27,swell+0.38*dust.g);
		vec3 bed = mix(vec3(0.22,0.633,0.541),vec3(0.035,0.192,0.309),deep);
		bed += vec3(0.089,0.148,0.097)*(dust.g+0.48*noise.g+0.36*noise.r*shallows);
		// Soft moving filaments of light on submerged gravel.
		float caustic = 1.0-smoothstep(0.014,0.117,abs(swell+noise.g*0.52+ripple*0.22));
		bed += vec3(0.112,0.144,0.081)*caustic*(1.0-deep)*(1.0-rain);
		bed *= 0.55+0.45*smoothstep(0.0,0.15,shore);
		tint = mix(bed,vec3(0.53,0.75,0.839),sky*(0.19+0.13*deep));
		float whitewater = 1.0-smoothstep(0.013,0.044+min(0.03,pixel*0.39),abs(bank-0.144+wave*0.11));
		whitewater *= smoothstep(-0.21,0.26,swell+noise.g+0.19*wave);
		float light = glint*(0.84-0.39*rain)+0.49*whitewater;
		tint = mix(tint,vec3(0.93,0.994,0.934),min(1.0,light));
		tint = mix(tint,vec3(0.56,0.74,0.83),frost*shallows*0.68);
		shine = vec3(0.164,0.23,0.236)*light;
		vec2 slope = vec2(wave+swell*0.45,wave-swell*0.39)*(0.36+0.10*rain);
		NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.0,slope.y));
		rough = 0.31+0.12*rain+0.12*shallows;
		specular = 0.54;
	} else if (kind == 7) {
		float time = TIME*flow;
		float shore = edge_distance(p,mask);
		vec2 surf = vec2(p.x-p.y,p.x+p.y);
		vec2 ripples = texture(fleck,surf*vec2(0.072,0.38)+vec2(-0.025,0.061)*time).rg;
		float curl = sin(surf.y*14.0 + ripples.x*12.0 + 2.1*time);
		float foam = smoothstep(0.91,0.99,curl)*(0.28+0.49*ripples.y);
		float rim = 1.0-smoothstep(0.10,0.55,shore+noise.g*0.12);
		tint *= 0.7+0.21*curl+rim*0.17;
		shine += COLOR.rgb*(0.36+abs(noise.g)*2.0+foam);
	} else if (kind == 8) {
		shine = COLOR.rgb*1.3;
	} else {
		tint *= 1.0+noise.r*0.14;
	}
	if (kind>=1 && kind<=3 && mask>=16) {
		// The opposite side of the same waterline, on soil and rock.
		float distance_to_water = edge_distance(p,mask >> 4);
		float wet = (1.0-smoothstep(0.038,0.29,distance_to_water+noise.g*0.19+dust.g*0.086))*(1.0-0.78*frost);
		tint = mix(tint,tint*vec3(0.56,0.68,0.78)+vec3(0.021,0.034,0.037),wet);
		rough = mix(rough,0.39,wet);
		specular = mix(specular,0.48,wet);
	}
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(max(tint,vec3(0.0)),vec3(2.2));
	ROUGHNESS = rough;
	SPECULAR = specular;
	EMISSION = OUTPUT_IS_SRGB ? shine : pow(max(shine,vec3(0.0)),vec3(2.2));
}
