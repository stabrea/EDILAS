extends RefCounted
## Orthographic camera stays 32 metres from the point of interest. Keep
## breathable air at the far edge of the scene, with the actors in front.
const State=preload("res://core/state.gd")
const EXTERIORS:=["rainmarket","skyline","beast_market","world_tree"]
const DUSK:=Color("#ffaf68")
const MORNING:=Color("#ffce84")
const SKY:=Color("#e4efff")
const MOON:=Color("#95afed")

static func apply(s:State,env:Environment,sun:DirectionalLight3D,rim:DirectionalLight3D,still:bool)->void:
	var outdoor:bool=s.mode=="field" or (s.mode=="room" and (s.place in EXTERIORS or (s.place=="home" and s.flags.get("southbank",false))))
	var cave:=s.mode in ["dungeon","shadow_field"]
	var sky:float=(s.minute+s.clock-360.0)/720.0*PI
	var altitude:=sin(sky)
	var day:=smoothstep(-0.21,0.24,altitude)
	var low:=1.0-smoothstep(0.03,0.74,altitude)
	var wet:=s.weather in ["fog","rain","storm","drizzle"]
	var soft:=0.67 if wet else 0.84 if s.weather in ["snow","cloudy"] else 1.0
	var dusk:=DUSK if s.minute>=720 else MORNING
	var tint:=SKY.lerp(dusk,low)
	var light:=MOON.lerp(tint,day)
	if outdoor:
		var slope:=cos(sky)
		var direction:=Vector3(-slope,0.61+1.03*absf(altitude),0.34-0.84*slope)
		sun.look_at_from_position(direction*20,Vector3.ZERO)
		sun.light_color=light
		sun.light_energy=lerpf(0.26,0.90+0.14*low,day)*soft
		sun.shadow_opacity=lerpf(0.45,0.84,soft)
		env.ambient_light_color=Color("#758fc8").lerp(Color("#b6cdeb").lerp(Color("#98acd6"),low),day)
		env.ambient_light_energy=lerpf(0.43,0.54 if not wet else 0.61,day)
	else:
		sun.shadow_opacity=0.84
	rim.visible=s.place!="starport"
	rim.light_energy=(0.29 if cave else 0.235 if outdoor else 0.18)*soft
	rim.light_color=(Color("#85e7f5") if cave else Color("#93bafb").lerp(dusk,day*low))
	# Distance haze leaves the near floor, combat plane and menus untouched.
	# A farmhouse shares the street sun. Its short sightlines never need
	# the depth fog pass intended for long stretches of landscape.
	env.fog_enabled=not still and (outdoor or cave) and s.place!="home"
	if not env.fog_enabled:return
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_depth_begin=32.35
	env.fog_depth_end=46.5 if not wet or cave else 43.0
	env.fog_depth_curve=1.38
	env.fog_sky_affect=0.0
	env.fog_density=0.24 if cave else 0.53 if s.weather=="fog" else 0.36 if wet else 0.18+0.10*low
	env.fog_light_color=Color("#44516e") if cave else Color("#253655").lerp(SKY.lerp(dusk,0.69*low),day)
	env.fog_light_energy=0.74 if wet else 0.82
