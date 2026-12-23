shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Positions are in map units, independent of the chunk or the camera.
uniform sampler2D fleck : filter_linear_mipmap, repeat_enable;
uniform float flow = 1.0;
uniform float rain = 0.0;
uniform float frost = 0.0;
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

void fragment() {
	int kind = int(UV.x+0.5);
	vec2 p = at.xz;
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
		tint *= 1.0 + noise.b*0.054;
		float edge = edge_distance(p,int(UV.y+0.5));
		float stone_gap = 0.0;
		if (kind == 2) {
			float trail = smoothstep(0.0,0.19,edge + noise.g*0.43 + noise.b*0.12 + dust.g*0.31);
			vec3 block = masonry(p*vec2(2.10,3.22),noise.rg*0.27);
			stone_gap = block.x;
			vec3 earth = vec3(0.586,0.455,0.337) + dust.g*0.10 + noise.r*0.095;
			earth *= 0.89+0.19*block.z-0.21*block.x+0.135*block.y;
			earth *= 0.88+0.12*smoothstep(0.1,0.49,edge);
			tint = mix(tint,earth,trail);
		}
		if (rain > 0.0) {
			// Dark wet soil, specular cobbles, shallow pools in worn hollows.
			// Use the existing world-space grain. No screen read or reflection pass.
			float hollow = dust.g*0.62 + noise.g*0.42 + dust.r*0.1 + stone_gap*0.09;
			float pool = smoothstep(0.25,0.31,hollow+rain*0.13)*(kind==2 ? 0.95 : 0.63)*rain;
			tint *= 1.0-rain*(0.16+0.085*stone_gap);
			tint = mix(tint,vec3(0.26,0.39,0.46)+noise.r*0.06,pool*0.68);
			tint += pool*smoothstep(0.19,0.34,noise.g)*vec3(0.11,0.14,0.16);
			rough = mix(rough,0.29,min(1.0,pool+0.35*rain));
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
		float ledge = kind == 3 ? edge_distance(p,int(UV.y+0.5)) : at.y;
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
		tint *= 0.70 + 0.30*smoothstep(0.0,0.60,edge_distance(p,int(UV.y+0.5)));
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
	} else if (kind == 6 || kind == 7) {
		float time = TIME*flow;
		float shore = edge_distance(p,int(UV.y+0.5));
		vec2 surf = vec2(p.x-p.y,p.x+p.y);
		vec2 ripples = texture(fleck,surf*vec2(0.072,0.38)+vec2(-0.025,0.061)*time).rg;
		float curl = sin(surf.y*14.0 + ripples.x*12.0 + 2.1*time);
		float foam = smoothstep(0.91,0.99,curl)*(0.28+0.49*ripples.y);
		float rim = 1.0-smoothstep(0.10,0.55,shore+noise.g*0.12);
		if (kind == 6) {
			// Vertex opacity stores bank depth for the river's opaque floor.
			float run = 1.0-COLOR.a;
			if (run>0.001) {
				tint = mix(vec3(0.22,0.66,0.57),vec3(0.036,0.14,0.285),smoothstep(0.17,0.99,run));
				float lace = texture(fleck,p*vec2(0.19,0.074)+vec2(0.0,-time*0.096)).g;
				shine += vec3(0.04,0.14,0.13)*smoothstep(0.67,0.92,lace)*(1.12-run*0.82);
			}
			tint = mix(tint,vec3(0.21,0.47,0.425),0.66*rim + noise.r*0.17 + dust.g*0.32);
			float crest = smoothstep(0.68,0.84,ripples.x)*foam;
			float line = 1.0-smoothstep(0.012,0.048,abs(shore-0.105-ripples.y*0.077+noise.g*0.11));
			float sun = 0.24*line + 0.49*crest + 0.08*foam;
			tint += vec3(0.9,1.0,0.87)*sun;
			shine += vec3(0.33,0.70,0.69)*(sun+0.047);
			tint = mix(tint,vec3(0.56,0.74,0.83),frost*rim*0.68);
			rough = 0.48-0.15*rain;
		} else {
			tint *= 0.7+0.21*curl+rim*0.17;
			shine += COLOR.rgb*(0.36+abs(noise.g)*2.0+foam);
		}
	} else if (kind == 8) {
		shine = COLOR.rgb*1.3;
	} else {
		tint *= 1.0+noise.r*0.14;
	}
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(max(tint,vec3(0.0)),vec3(2.2));
	ROUGHNESS = rough;
	SPECULAR = specular;
	EMISSION = OUTPUT_IS_SRGB ? shine : pow(max(shine,vec3(0.0)),vec3(2.2));
}
