extends SceneTree
const Gift=preload("res://pilgrimage3d/hearth_gift.gd")
const Story=preload("res://community/hearth_evenings.gd")
const State=preload("res://core/state.gd")
var failures:=0
var checks:=0

func check(value:bool,label:String)->void:
	checks+=1
	if not value:
		failures+=1
		printerr("FAIL gift ",label)

func _initialize()->void:
	var gift:=Gift.new()
	var s:=State.new()
	s.mode="room"
	s.place="home"
	s.chapter=3
	s.cycle=1
	gift.sync(s,false,0)
	check(not gift.visible and s.flags.is_empty(),"empty record")
	var piece:MeshInstance3D=gift.get_child(0)
	var forms:Dictionary={}
	for id:String in Story.STORIES:
		s.social={"married":true,"partner":id}
		var r:=Story.DEFAULTS.duplicate()
		r.partner=id
		r.first=1
		s.flags[Story.KEY]=r
		for stage:Array in [[1,"listen","",""],[1,"kiss","",""],[2,"kiss","",""],[2,"kiss","own",""],[2,"kiss","shared",""],[29,"kiss","shared","together"],[29,"kiss","shared","supper"]]:
			s.day=stage[0]
			r.choice=stage[1]
			r.kept=stage[2]
			r.ritual=stage[3]
			r.year=int(s.day==29)
			var before:=var_to_bytes(s.flags)
			gift.sync(s,false,.02)
			check(gift.visible and piece.mesh!=null,id+" visible")
			if not piece.mesh:continue
			var geo:=piece.mesh
			var bounds:=geo.get_aabb()
			bounds.position+=gift.position
			check(bounds.position.x>2.212 and bounds.end.x<2.53 and bounds.position.z>0 and bounds.end.z<.415 and is_equal_approx(bounds.position.y,.78),id+" tabletop "+str(bounds))
			var signature:=hash(geo.surface_get_arrays(0))
			check(not forms.has(signature),id+" distinct "+str(stage))
			forms[signature]=true
			s.mode="field"
			gift.sync(s,false,.05)
			check(not gift.visible,"hidden elsewhere")
			s.mode="room"
			gift.sync(s,true,.03)
			check(piece.mesh==geo and gift.get_child_count()==1 and before==var_to_bytes(s.flags),"static and read-only")
		r.partner="missing"
		gift.sync(s,false,0)
		check(not gift.visible,"stale")
	gift.free()
	print("Hearth gifts ",checks," checks, ",failures," failures")
	quit(int(failures>0))
