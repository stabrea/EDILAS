extends RefCounted
## The authored landing shelf and the entire orbital pier. The lunar highlands
## outside this footprint are traversed on demand without allocating cells.
## The previous 13 × 9 floor is contained in both. Existing arrivals, exits
## and saves remain legal, even at the four old corners.

static func radius(angle:float, moon:bool) -> float:
	var d:=Vector2.from_angle(angle)
	if moon:
		var glacial:=1.0+.091*sin(angle*3.0+.8)+.058*cos(angle*5.0-.42)+.040*sin(angle*9.0-1.87)
		return glacial/(d/Vector2(12.4,10.2)).length()
	return (1.0+.041*cos(angle*6.0+.35))/(d/Vector2(9.13,7.36)).length()

static func walkable(cell:Vector2i, moon:bool) -> bool:
	var point:=Vector2(cell)
	if not moon and point.length()<=20.4:
		if mini(absi(cell.x),absi(cell.y))<=1 or point.length()>=16.1:
			return true
	return point.length()+.47 <= radius(point.angle(),moon)
