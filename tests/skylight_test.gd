extends SceneTree
const Game=preload("res://core/session.gd")
const Lighting=preload("res://pilgrimage3d/skylight.gd")
var n:=0
var errors:=0
func check(value:bool,subject:String)->void:
	n+=1
	if not value:
		printerr("FAIL light ",subject)
		errors+=1
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var env:=Environment.new()
	var sun:=DirectionalLight3D.new()
	var rim:=DirectionalLight3D.new()
	root.add_child(sun)
	root.add_child(rim)
	var g:=Game.new()
	g.begin(1,1927,1)
	for area in ["","skyline","beast_market","home","starport","world_tree","dungeon0"]:
		g.s.place=area
		g.s.mode="field" if area=="" else ("dungeon" if area=="dungeon0" else "room")
		for weather in ["clear","fog","rain","snow"]:
			g.s.weather=weather
			for minute in [0,360,488,720,1080,1344]:
				g.s.minute=minute
				var stamp:=var_to_bytes(g.s.flags)
				Lighting.apply(g.s,env,sun,rim,false)
				check(sun.transform.is_finite() and sun.light_energy>0,"finite lighting")
				check(not rim.shadow_enabled and rim.visible==(area!="starport"),"single shadow")
				check(env.fog_enabled==(area not in ["starport","home"]),"depth gating")
				check(not env.fog_enabled or (env.fog_depth_begin>32 and env.fog_depth_end>env.fog_depth_begin),"camera clearance")
				check(stamp==var_to_bytes(g.s.flags),"side effect")
				Lighting.apply(g.s,env,sun,rim,true)
				check(not env.fog_enabled,"clear view")
	sun.free()
	rim.free()
	print("Sky light ",n," checks ",errors," failures")
	quit(1 if errors else 0)
