shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float phase = 0.0;
uniform vec3 gleam : source_color = vec3(0.24,0.94,0.84);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y,p.x+0.00001);
	float turn = a - phase*0.43;
	float curl = turn + 4.0*r + 0.14*sin(6.0*a + phase);
	float wave = 0.5+0.5*sin(curl*3.0+8.0*r-phase*1.6);
	float inner = (1.0-smoothstep(0.32,0.70,r))*(0.12+0.61*pow(wave,4.0));
	float hot = 1.0-smoothstep(0.0,0.032,abs(r-0.61+0.02*cos(a*5.0-phase*1.3)));
	float rim = 0.60*(1.0-smoothstep(0.003,0.018,abs(r-0.79)));
	float ticks = smoothstep(0.65,0.92,cos(16.0*turn))*(1.0-smoothstep(0.02,0.055,abs(r-0.715)));
	float halo = 0.35*(1.0-smoothstep(0.02,0.29,abs(r-0.64)));
	ALBEDO = mix(gleam,vec3(1.0,0.96,0.64),clamp(ticks+hot*0.63,0.0,1.0));
	ALPHA = clamp(inner+rim+hot+ticks+halo,0.0,1.0);
}
