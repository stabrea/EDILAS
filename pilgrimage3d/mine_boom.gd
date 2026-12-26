extends Node3D
## The gear and braces sit in the last walkable cell, in front of the
## tile collision wall. Keep their bounds while baking the two mine meshes.
var _fixtures:Array[AABB]=[]

func remember(vertices:PackedVector3Array, first:int) -> void:
	if first>=vertices.size():return
	var bounds:=AABB(vertices[first],Vector3.ZERO)
	for i in range(first+1,vertices.size()):
		bounds=bounds.expand(vertices[i])
	_fixtures.append(bounds)

func clear_pitch(s:RefCounted,axis:Vector2,arm:float,height:float,angle:float)->float:
	# Work in the rotating camera basis. Leave a soft margin either side
	# of the sightline, so sweeping the view also releases the lift.
	var reach:=arm*cos(angle)
	var side:=Vector2(-axis.y,axis.x)
	var along_abs:=axis.abs()
	var across_abs:=side.abs()
	var required:=angle
	for box in _fixtures:
		var center:=box.get_center()
		var delta:Vector2=Vector2(center.x,center.z)-s.pos
		var half:=Vector2(box.size.x,box.size.z)*.5
		var depth:=delta.dot(axis)-half.dot(along_abs)
		if depth>reach+.14:continue
		var gap:=absf(delta.dot(side))-half.dot(across_abs)
		if gap>.82 or delta.dot(axis)<=0.:continue
		# Raise the sightline over the top, or let the boom arc stop
		# short of the near face, whichever needs the smaller correction.
		var distance:=maxf(.01,depth-.14)
		var pad:=.13+maxf(0.,height-.60)*(1.-distance/arm)
		var above:=atan2(box.end.y+pad-height,distance)
		var short:=acos(clampf(distance/arm,0.,1.))
		var lift:=minf(1.09,minf(above,short))
		if lift<=angle:continue
		var weight:=(1.-smoothstep(.16,.82,gap))*smoothstep(0.,.40,delta.dot(axis))
		required=maxf(required,lerpf(angle,lift,weight))
	return required
