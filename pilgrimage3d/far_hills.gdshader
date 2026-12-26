shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

uniform sampler2D fleck : filter_linear_mipmap, repeat_enable;
uniform vec4 haze:source_color;
uniform float sun;
uniform float wet;
uniform float phase;
varying vec3 position_in_sky;
void vertex() {
	position_in_sky=VERTEX;
	POSITION=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*VERTEX,1.);
}
void fragment(){
	vec3 p=normalize(position_in_sky);
	float y=p.y;
	vec3 air=mix(vec3(.006,.014,.046),vec3(.075,.32,.7),sun);
	vec3 mist=OUTPUT_IS_SRGB ? pow(haze.rgb,vec3(2.2)) : haze.rgb;
	vec3 c=mix(mist,mix(air,mist,wet*.57),smoothstep(-.045,.43,y));
	vec3 light_ray=normalize(vec3(-cos(phase*6.283-1.57),sin(phase*6.283-1.57),.41));
	float disc=max(0.,dot(p,light_ray));
	c+=vec3(1.,.72,.36)*(.49*pow(disc,65.)+.69*smoothstep(.998,.9996,disc))*(1.-wet)*sun;
	// Project a high cloud layer onto the sky. The grain texture is shared
	// with the local and distant ground, without another noise generator.
	vec2 uv=p.xz*.089/max(y+.09,.11);
	vec3 wisps=texture(fleck,uv*1.9).rgb;
	float cloud=texture(fleck,uv).g+.21*wisps.g+.095*wisps.r;
	c=mix(c,mist*1.27,smoothstep(.63,.93,cloud)*smoothstep(.03,.22,y)*.65);
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(c,vec3(.0)),vec3(.455)) : c;
}
