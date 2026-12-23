extends "res://pilgrimage3d/hero_mesh.gd"
## The villagers and fauna share the pilgrim's lit, vertex-painted material.
## All geometry attached to a given joint is baked into a single indexed surface.

func oval(center: Vector3, radii: Vector3, color: String, sides: int = 8, rings: int = 5, rot: Vector3 = Vector3.ZERO) -> void:
	var frame := Basis.from_euler(rot)
	var c: Array[Vector3] = []
	var u: Array[Vector3] = []
	var v: Array[Vector3] = []
	for row: int in rings+1:
		var angle := PI*(float(row)/rings-0.5)
		var size := maxf(cos(angle),0.001)
		c.append(center+frame.y*radii.y*sin(angle))
		u.append(frame.x*radii.x*size)
		v.append(frame.z*radii.z*size)
	_sweep(c,u,v,Color(color),sides,false)

func rod(a: Vector3, b: Vector3, base_radius: float, tip_radius: float, color: String, sides: int = 7) -> void:
	tube([a,b],[base_radius,tip_radius],Color(color),sides)

func box(center: Vector3, size: Vector3, color: String, rot: Vector3 = Vector3.ZERO) -> void:
	var frame := Basis.from_euler(rot)
	for i: int in 3:
		var j := (i+1)%3
		var k := (i+2)%3
		var u := frame[j] * size[j] * 0.5
		var v := frame[k] * size[k] * 0.5
		for sign_f: float in [-1.0,1.0]:
			var p := center + frame[i] * size[i] * 0.5 * sign_f
			var h := v * sign_f
			quad(p-u-h,p+u-h,p+u+h,p-u+h,Color(color))

func ring(center: Vector3, radius: Vector2, thickness: float, color: String, rot: Vector3 = Vector3.ZERO) -> void:
	var frame := Basis.from_euler(rot)
	var points: Array[Vector3] = []
	for i: int in 13:
		var delta := Vector2.from_angle(TAU*i/12.0)*radius
		points.append(center + frame.x*delta.x + frame.y*delta.y)
	tube(points,[thickness],Color(color),5)
