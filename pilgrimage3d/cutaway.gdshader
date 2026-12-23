shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

// Keep the actual footprint and low masonry. The depth-tested floor and
// actors beyond it stay sharp, even on small screens without antialiasing.
varying float elevation;
varying vec3 room_position;
void vertex() {
	room_position = VERTEX;
	elevation = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	if (elevation > 0.49) discard;
	ALBEDO = mix(COLOR.rgb,vec3(0.06,0.10,0.14),0.15);
	// The roof is hidden for legibility. A plank floor and brass compass
	// keep the house identifiable instead of exposing a blank plinth.
	if (abs(room_position.y-0.38)<0.001 && abs(elevation-0.38)<0.001) {
		vec2 p = room_position.xz;
		vec2 board = p * vec2(0.86,5.6);
		board.x += 0.5*mod(floor(board.y),2.0);
		vec2 uv = fract(board);
		vec2 seam = min(uv,1.0-uv)/vec2(0.86,5.6);
		float crack = smoothstep(0.001,0.015,min(seam.x,seam.y));
		float shade = fract(sin(dot(floor(board),vec2(7.381,59.13)))*819.0);
		float grain = sin(uv.y*33.0+sin(p.x*7.0)+8.7*shade);
		vec3 floor_color = mix(vec3(0.155,0.082,0.085),vec3(0.45,0.255,0.171),0.45+0.4*shade+0.05*grain);
		floor_color *= mix(0.48,1.0,crack);
		float rug = max(abs(p.x),abs(p.y)*0.79);
		float border = 1.0-smoothstep(0.67,0.684,rug);
		vec3 weave = mix(vec3(0.065,0.19,0.193),vec3(0.15,0.285,0.26),0.55+0.38*grain);
		float needle = min(abs(rug-0.59),abs(length(p)-0.35));
		float diamond = abs(p.x)*2.7 + abs(p.y);
		needle=min(needle,abs(diamond-0.41)/2.7);
		weave=mix(weave,vec3(0.82,0.59,0.28),1.0-smoothstep(0.007,0.023,needle));
		ALBEDO=mix(floor_color,weave,border);
	}
	ROUGHNESS = 1.0;
}
