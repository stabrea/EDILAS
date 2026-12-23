extends RefCounted
## The stand and the board use the same physical dimensions. Project the
## board separately from its merchant so the aim follows zoom and pitch.
const Crossings = preload("res://world/crossings.gd")
const BOWL := Vector3(.236,2.452,-.277)
const RADIUS := .332
const BOARD := Vector3(0,1.471,.654)
const SIZE := Vector3(1.45,.692,.135)
const BOOTH_Z := -5.37
const MARGIN := 10.0

static func pick(place: String, point: Vector2, project: Callable) -> String:
	if place=="skyline":
		var center := Vector2(Crossings.TARGETS[2])+Vector2(BOWL.x,BOWL.z)
		var screen: Vector2 = project.call(center,BOWL.y)
		var rim: Vector2 = project.call(center+Vector2(1,-1).normalized()*RADIUS,BOWL.y)
		if screen.distance_to(point)<=screen.distance_to(rim)+MARGIN:
			return "diner"
	elif place=="beast_market":
		for index: int in [0,2]:
			var anchor := Vector2(Crossings.TARGETS[index].x,BOOTH_Z+BOARD.z+SIZE.z*.5)
			var corners := PackedVector2Array()
			for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
				corners.append(project.call(anchor+Vector2.RIGHT*corner.x*SIZE.x*.5,BOARD.y+corner.y*SIZE.y*.5))
			var inside := Geometry2D.is_point_in_polygon(point,corners)
			for i in 4:
				var edge := Geometry2D.get_closest_point_to_segment(point,corners[i-1],corners[i])
				if inside or point.distance_to(edge)<=MARGIN:
					return Crossings.STOPS[place][index][0]
	return ""
