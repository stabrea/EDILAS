extends SceneTree
const Academy = preload("res://pilgrimage3d/academy.gd")
const State = preload("res://core/state.gd")
const School = preload("res://community/school.gd")
var checks := 0
var failures := 0
var hall := Academy.new()
var s := State.new()

func expect(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL Academy ",label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	s.place="academy"
	s.mode="room"
	root.add_child(hall)
	hall.sync(s,false)
	expect(hall.get_node("TargeBase").position==Vector3(-4,0,-2),"dummy")
	expect(hall.get_node("Slate").position==Vector3(4,0,-2),"practice sign")
	expect(hall.get_node("TaviDesk").position==Vector3(0,0,-3),"desk")
	expect(hall._students.size()>=3,"classmates")
	s.pos=Vector2(3,-3)
	hall.sync(s,false)
	expect(hall._slate.scale.y<.3 and not hall._rune.visible,"clear view behind slate")
	s.pos=Vector2(4,-1)
	hall.sync(s,false)
	expect(hall._slate.scale.y==1.0 and hall._rune.visible,"full board from front")
	var triangles := 0
	var surfaces := 0
	var visible := 0
	for m: MeshInstance3D in hall.find_children("*","MeshInstance3D",true,false):
		for i in m.mesh.get_surface_count():
			if m.is_visible_in_tree(): visible+=1
			var a := m.mesh.surface_get_arrays(i)
			var ids:PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var verts:PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			surfaces += 1
			triangles+=ids.size()/3
			var bad := 0
			for j in range(0,ids.size(),3):
				var v := verts[ids[j]]
				var n := (verts[ids[j+1]]-v).cross(verts[ids[j+2]]-v)
				if n.length_squared()<1e-20 or not n.is_finite(): bad+=1
			expect(bad==0,"triangles "+str(m.get_path())+" "+str(bad))
	print("Academy visible surfaces ",visible," of ",surfaces," triangles ",triangles)
	expect(visible<=60 and triangles<42000,"entry scene complexity")
	var probe := hall._pens[0].position
	var start := hall._rune.transform
	var body := hall._dummy.transform
	s.elapsed=1.7
	s.set_meta(&"drill_strike",1.643)
	hall.sync(s,false)
	expect(hall._pens[0].position!=probe and hall._rune.transform!=start,"writing and practice")
	expect(hall._burst.visible and hall._dummy.transform!=body,"responsive dummy")
	s.elapsed=3.2
	hall.sync(s,false)
	expect(not hall._burst.visible and hall._dummy.transform==body,"settle")
	for i in 6:
		var signed := {}
		for j in i: signed[School.TEACHERS[j]]="share"
		s.day=i+1
		s.flags.haven_school={"credits":signed,"last":i,"gift":""}
		var previous := var_to_bytes(s.flags)
		hall.sync(s,false)
		expect(previous==var_to_bytes(s.flags),"pure render")
		for j in 6: expect(hall._works[j].visible==(j<=i),"credit "+str(i))
	s.set_meta(&"drill_strike",s.elapsed)
	hall.sync(s,false)
	var peak := 0
	for m: MeshInstance3D in hall.find_children("*","MeshInstance3D",true,false):
		if m.is_visible_in_tree(): peak+=m.mesh.get_surface_count()
	print("Academy peak visible surfaces ",peak)
	expect(peak<=70,"finished cart and active impact budget")
	hall.sync(s,true)
	var still := hall._pens[0].transform
	var slate := hall._rune.transform
	for i in 60:
		s.elapsed+=.045
		hall.sync(s,true)
		expect(still==hall._pens[0].transform and slate==hall._rune.transform,"reduced motion")
	var t := Time.get_ticks_usec()
	for i in 180:
		s.elapsed+=.031
		hall.sync(s,false)
		for n in hall._students.size():
			var pupil := hall._students[n]
			var grip := pupil._joints.wrist_r.global_transform * pupil.GRIP
			var tip := hall._pens[n].global_transform * Vector3(.025,.082,-.036)
			expect(grip.distance_to(tip)<.04,"quill contact")
	print("Academy 180 ticks ",Time.get_ticks_usec()-t," µs")
	var next := Academy.new()
	expect(hall.get_node("Hall/Structure").mesh==next.get_node("Hall/Structure").mesh,"shared gallery")
	next.free()
	hall.free()
	print("Academy checks ",checks," failures ",failures)
	quit(1 if failures else 0)
