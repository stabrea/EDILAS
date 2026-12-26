shader_type spatial;
render_mode unshaded, cull_disabled;

// Vertex alpha selects the facade, rooftops, traffic lanes or solid details.
// Each city owns its clock. The two districts share a single shader.
uniform float evening = 1.0;
uniform float seconds = 0.0;
uniform bool harbor = false;
varying vec3 point;
varying vec3 axes;
uniform vec2 walker;

float hash21(vec2 xy) {
	vec3 p = fract(vec3(xy.xyx) * vec3(.1031,.1030,.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void vertex() {
	point = VERTEX;
	axes = abs(NORMAL);
}

void fragment() {
	// Use the actual pilgrim for both perspective and inspection cameras.
	// Only open a narrow sightline through intervening walls. Never move
	// the skyline, platforms or parapets as the player changes direction.
	vec2 delta = point.xz - walker;
	float fog = smoothstep(8.0,42.0,length(delta));
	vec2 boom = INV_VIEW_MATRIX[3].xz - walker;
	float fraction = dot(delta,boom)/max(.001,dot(boom,boom));
	if (point.y > .22 && fraction > .028 && fraction < 1.01 &&
		length(delta-boom*fraction) < mix(.79,.34,fraction)) {
		discard;
	}
	vec3 c = COLOR.rgb;
	float y = point.y;
	if(COLOR.a<.35) {
		float x = axes.x>axes.z ? point.z : point.x;
		float block = axes.x>axes.z ? point.x : point.z;
		float side = floor(block*8.);
		float seed = hash21(vec2(side,1.));
		vec2 grid = vec2((x+seed)*mix(.52,.72,seed), y*mix(.31,.37,seed));
		vec2 cell = floor(grid);
		vec2 uv = fract(grid);
		vec2 pixel = min(fwidth(grid),vec2(.45));
		float room = hash21(cell+side);
		float open_x = smoothstep(.08,.17+pixel.x,uv.x)*(1.-smoothstep(.87,.95,uv.x));
		float open_y = smoothstep(.23,.30+pixel.y,uv.y)*(1.-smoothstep(.69,.78,uv.y));
		float bay = open_x*open_y*(1.-smoothstep(.40,.92,length(pixel)));
		float glow = step(.78-.25*evening,room);
		float mullion = 1.0-smoothstep(.008,.022+pixel.x*.6,abs(uv.x-.5));
		bay *= 1.0-.62*mullion;
		c *= .74+.26*smoothstep(.022,.071+pixel.y,uv.y);
		vec3 lit = mix(vec3(.28,.71,.79),vec3(1.,.72,.39),step(.42,hash21(vec2(cell.y,side))));
		vec3 glass = mix(c*.43,c*1.42+vec3(.03,.11,.14),seed);
		glass = mix(glass,lit*(.72+.25*room),glow*(.43+.55*evening));
		c = mix(c,glass,bay);
		c *= .86+.14*axes.z+.07*uv.y;
	} else if(COLOR.a>.61 && COLOR.a<.75) {
		// Continuous strings of lights on the sunken expressway.
		float along = axes.y>.5 ? point.x : point.z;
		float lane = floor(point.z*2.);
		float direction = mod(lane,2.)>.5 ? -1. : 1.;
		float u = fract((along+seconds*direction*(2.3+.12*lane)+lane*2.4)*.24);
		float trail = smoothstep(.44,.93,u)*(1.-smoothstep(.91,.96,u));
		c += (direction<0. ? vec3(1.,.24,.12):vec3(.50,.9,1.)) * trail;
	}
	// The pedestrian promenade uses large stone flags, warm floor
	// lamps set into the joints and a dark rebate at each edge.
	if (COLOR.a>.78 && COLOR.a<.86 && axes.y>.9) {
		vec2 cell = floor(point.xz+0.5);
		vec2 f = abs(fract(point.xz+0.5)-.5);
		float edge = .5-max(f.x,f.y);
		float seam = smoothstep(.003,.019+fwidth(edge)*.3,edge);
		c *= (.95+.09*hash21(cell))*(.57+.43*seam);
		c *= 1.+.08*smoothstep(.44,.47,max(f.x,f.y));
	}
	float depth = smoothstep(-10.,1.,y);
	vec3 veil = mix(vec3(.48,.62,.72),vec3(.25,.28,.45),evening);
	if(harbor) veil = mix(vec3(.56,.69,.71),vec3(.19,.28,.35),evening);
	c *= mix(1.08,.82,evening);
	c = mix(c,veil,.76*fog + (1.-depth)*.14);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(2.2));
}
