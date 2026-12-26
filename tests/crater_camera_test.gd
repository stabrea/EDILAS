extends SceneTree
const Moon=preload("res://pilgrimage3d/moon_walk.gd")
const State=preload("res://core/state.gd")

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	var floor_model:=Moon.new()
	var s:=State.new()
	var fail:=0
	var lifted:=0
	var total:=0
	for world in [1927,42,-154]:
		s.seed_value=world
		for i in 60:
			s.pos=Vector2(-9,-17-i*.2)
			for j in 8:
				var axis:=Vector2.DOWN.rotated(j*TAU/8.)
				var angle:=floor_model.clear_pitch(s,axis,4.68,1.18,.276)
				if angle>.27601:lifted+=1
				var base:=floor_model.sheet.ground(s.pos)
				for k in range(1,37):
					var d:=4.68*k/36.
					var y:=base+1.18+sin(angle)*d
					var clearance:=y-floor_model.sheet.ground(s.pos+axis*(cos(angle)*d))
					total+=1
					if clearance<.12:fail+=1
	if lifted==0:fail+=1
	print("Ice camera ",total," sightline probes, ",lifted," lifts, ",fail," failures")
	floor_model.free()
	quit(int(fail>0))
