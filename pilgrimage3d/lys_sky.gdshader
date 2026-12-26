shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D fleck : filter_linear_mipmap, repeat_enable;
varying vec3 bearing;
void vertex(){
	bearing=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}
void fragment(){
	vec3 d=normalize(bearing);
	float horizon=smoothstep(-.045,.074,d.y);
	vec3 sky=mix(vec3(.155,.225,.41),vec3(.011,.021,.082),smoothstep(-.05,.19,d.y));
	vec2 stripe=vec2(atan(d.z,d.x)/6.2831853+.5,d.y*.5+.5);
	vec3 gas=texture(fleck,stripe*vec2(3.,1.)).rgb;
	float mist=exp(-9.*abs(d.y+.25*d.x-.27-.17*(gas.r-.5)));
	sky+=mist*vec3(.18,.19,.32)*gas.g;
	for(int j=0;j<2;j++){
		vec2 sq=stripe*(j==0?vec2(402.,132.):vec2(702.,237.));
		vec2 cell=floor(sq);
		float star=fract(52.982*fract(dot(cell,vec2(.06711056,.00583715))));
		vec2 pos=fract(sq)-vec2(.2+.6*star,.2+.6*fract(star*54.));
		sky+=step(.86,star)*horizon*(1.-smoothstep(.005,.098,length(pos)))*vec3(.68,.84,1.);
	}
	// A fixed planetary bearing. Turning away reveals other constellations.
	vec3 axis=normalize(vec3(-.42,.146,-1.));
	vec3 ray=(d-axis*dot(d,axis))/.105;
	float r=length(ray);
	if(dot(d,axis)>.92) {
		vec3 n=ray-axis*sqrt(max(0.,1.-r*r));
		vec2 uv=vec2(atan(n.z,n.x),asin(clamp(n.y,-1.,1.)))*.49;
		vec3 clouds=texture(fleck,uv*vec2(1.,2.)).rgb;
		vec3 coast=texture(fleck,uv*vec2(2.,4.)+clouds.gb*.071).rgb;
		float sun=smoothstep(-.18,.4,dot(n,normalize(vec3(.96,.35,.08))));
		vec3 sea=mix(vec3(.07,.29,.68),vec3(.32,.68,.48),smoothstep(.49,.56,clouds.r+.12*coast.r));
		sea=mix(sea,vec3(.89,.96,1.),smoothstep(.48,.68,coast.g+.05*sin(uv.y*71.)));
		sea=mix(vec3(.035,.056,.16),sea,sun);
		sky=mix(sea,sky,smoothstep(.991,1.,r));
		sky+=vec3(.22,.54,.88)*exp(-abs(r-.976)*21.)*(.34+.66*sun);
	}
	// Broken mountain silhouettes close the horizon beyond the streamed ice.
	float ridge=abs(gas.r-.5)*.14+.009*sin(86.*stripe.x)+.004*sin(476.*stripe.x)-.014;
	sky=mix(vec3(.21,.30,.50),sky,smoothstep(ridge-.002,ridge+.002,d.y));
	ALBEDO=sky;
}
