extends SceneTree
## A hood seam or a hair ridge must never bridge an unrelated part of the face.
const Face = preload("res://pilgrimage3d/hero_face.gd")
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
const Appearance = preload("res://actors/appearance.gd")
var checks := 0
var failures := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures <= 6:printerr("FAIL portrait contour ",label)

func _initialize() -> void:
	for detail: bool in [false,true]:
		var hood := Geometry.new()
		Face._mantle(hood,0,detail)
		var longest := 0.0
		var eye_clear := true
		for i in range(0,hood._indices.size(),3):
			var a := hood._verts[hood._indices[i]]
			var b := hood._verts[hood._indices[i+1]]
			var c := hood._verts[hood._indices[i+2]]
			longest = maxf(longest,maxf(a.distance_to(b),maxf(a.distance_to(c),b.distance_to(c))))
			for side: float in [-1,1]:
				var eye := Vector3(.045*side,-.008,.115)
				if Geometry3D.segment_intersects_triangle(eye,eye+Vector3.BACK*.15,a,b,c) != null:
					eye_clear = false
		check(longest<.161,"no stretched seam "+str(longest))
		check(eye_clear,"neither eye hidden behind rim")
		for preset in Appearance.PRESETS.size():
			var g := Geometry.new()
			var ranges: Array = []
			Face.build(g,Appearance.preset(preset),detail,45,ranges)
			check(ranges.size()==14,"blink and smile ranges")
			for start in [0,6]:
				var aperture := AABB(g._verts[ranges[start]], Vector3.ZERO)
				for i in range(ranges[start],ranges[start+1]):
					aperture = aperture.expand(g._verts[i])
				check(aperture.size.x>=.043 and aperture.size.x<=.046,"eye width")
				check(aperture.size.y>=.011 and aperture.size.y<=.016,"eye height")
				check(absf(aperture.get_center().x)>.04,"interocular spacing")
			var lips := AABB(g._verts[ranges[12]], Vector3.ZERO)
			for i in range(ranges[12],ranges[13]):
				lips = lips.expand(g._verts[i])
			check(lips.grow(.006).has_point(Vector3(0,-.094,.124)),"meal contact inside lip bounds")
	print("Portrait contours ",checks," checks, ",failures," failures")
	quit(int(failures>0))
