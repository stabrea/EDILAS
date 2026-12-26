extends RefCounted
## Keep the combat catalog's identity all the way to the hand socket.
## Positions are in spine space; aimed weapons point down the actor's
## forward axis at the same .55 fraction used by the combat wind-up.
const Hands = preload("res://pilgrimage3d/hero_hands.gd")
const Ranged = preload("res://pilgrimage3d/ranged_kit.gd")
const Pole = preload("res://pilgrimage3d/polearm_kit.gd")
const Close = preload("res://pilgrimage3d/close_kit.gd")
const PALM := Hands.GRIP
const VERTICAL := Basis(Vector3.RIGHT,-PI*.5)
const PAIRED := ["dual","claws","fists"]

static func make(g:RefCounted,id:String,detail:bool)->void:
	match id:
		"gun","crossbow","throwing","wand","totem": Ranged.make(g,id,detail)
		"hammer","spear","scythe","shield","whip": Pole.make(g,id,detail)
		"dagger","dual","claws","fists": Close.make(g,id,detail)
		"sword": Hands.sword(g,detail)
		"axe": Hands.axe(g,detail)
		"bow": Hands.bow(g,detail)
		"staff": Hands.staff(g,detail)

static func _arm(actor:Node,i:int)->Transform3D:
	return actor._shoulders[i].transform*actor._elbows[i].transform*actor._hands[i].transform

static func _left_grip(actor:Node,amount:float)->void:
	var hand:MeshInstance3D=actor._hands[1]
	if hand.get_blend_shape_count()>0:
		hand.set_blend_shape_value(0,amount)

static func _pose(actor:Node,i:int,p:Vector3,axis:Basis,vertical:=false)->void:
	var grip:=axis*VERTICAL if vertical else axis
	actor._reach_food(i,p,grip,1.)
	if vertical and i==0:
		var adjust:=VERTICAL.transposed()
		actor._weapon.transform=Transform3D(adjust,PALM-adjust*PALM)
	if i==1:_left_grip(actor,1.)

static func _support(actor:Node,offset:Vector3,vertical:=false)->void:
	# Use the actual solved wrist so the second grip never drifts when
	# shoulder width or a capped reach changes the leading hand.
	var root:Transform3D=_arm(actor,0)*actor._weapon.transform
	var axis:=root.basis
	var contact:=root*PALM
	var wrist:=axis*VERTICAL if vertical else axis
	# The shaft is rigid. If the leading grip would pull the support
	# hand past its reach, bring the whole implement closer instead.
	var a:Vector3=actor._shoulders[0].position+wrist*PALM
	var b:Vector3=actor._shoulders[1].position+wrist*PALM-axis*offset
	if contact.distance_squared_to(b)>.564*.564:
		for _iteration in 4:
			contact=b+(contact-b).limit_length(.564)
			contact=a+(contact-a).limit_length(.564)
		_pose(actor,0,contact,axis,vertical)
	_pose(actor,1,contact+axis*offset,axis,vertical)

static func pair(actor:Node,stored:bool)->void:
	var other:MeshInstance3D=actor._offhand
	if not is_instance_valid(other) or not other.visible:return
	if stored:
		other.transform=Transform3D(Basis.IDENTITY,Vector3(.14,0,.055))
	else:
		other.transform=(_arm(actor,0)*actor._weapon.transform).affine_inverse()*_arm(actor,1)

static func apply(actor:Node,id:String,action:String,t:float,guard:float)->void:
	if id in ["sword","axe"] or action not in ["idle","walk","attack","guard"]:return
	var firing:=action=="attack"
	var load:=smoothstep(0.,.31,t)-smoothstep(.31,.55,t) if firing else 0.
	var stroke:=smoothstep(.29,.55,t)-smoothstep(.56,.94,t) if firing else 0.
	var drive:=smoothstep(.08,.45,t)-smoothstep(.63,.98,t) if firing else 0.
	var after:=smoothstep(.55,.7,t)-smoothstep(.7,1.,t) if firing else 0.
	var counter:Basis=actor._body.basis.transposed()
	var right:=Vector3(-.25,.13,.30)
	var axis:=Basis.IDENTITY
	match id:
		"gun","crossbow":
			# The barrel is aligned at release. The recoil impulse follows it.
			var kick:=smoothstep(.55,.606,t)-smoothstep(.606,.91,t) if firing else 0.
			var pistol:=id=="gun"
			var aim:=clampf(.48*guard+.32*load+stroke,0.,1.)
			right=Vector3(-.128,.22+.195*aim,.218+(.218 if pistol else .018)*aim-.051*kick)
			axis=Basis.from_euler(Vector3(.64*(1.-aim)-(.33 if pistol else .061)*kick,0.,0.))
			_pose(actor,0,right,counter*axis,true)
			if not pistol:_support(actor,Ranged.SUPPORT,true)
		"bow":
			var draw:=clampf(load+stroke*.87,0.,1.)
			right=Vector3(-.074,.249+draw*.194,.26+.222*draw)
			axis=counter*Basis(Vector3.RIGHT,PI*.5)
			_pose(actor,0,right,axis)
			var string:Vector3=_arm(actor,0)*(PALM+Vector3(0,-.134,0))
			_pose(actor,1,string+Vector3(.045+.12*after,0,-.137*after),axis)
			_left_grip(actor,1.-after)
		"staff","wand","totem":
			var staff:=id=="staff"
			var wand:=id=="wand"
			var roll:float=.13 if staff else -.22 if wand else .47
			right=Vector3(-.23+.074*stroke,.19+.187*load+.16*stroke,.24+.19*stroke)
			var pitch:float=-1.43 if staff else -.57 if wand else -1.04
			axis=Basis.from_euler(Vector3(lerpf(pitch,-.035,stroke)-.38*load,-.17*(1.-stroke),roll))
			_pose(actor,0,right,counter*axis)
		"spear":
			# Right hand anchors the butt. Left hand guides the forward shaft.
			right=Vector3(-.107,.225+.03*load,.144-.102*load+.133*stroke)
			axis=counter*Basis.from_euler(Vector3(-.79*(1.-stroke),.205*(1.-stroke),0.))
			_pose(actor,0,right,axis)
			_support(actor,Vector3.BACK*.195)
		"hammer","scythe":
			var overhead:=id=="hammer"
			right=Vector3(-.114+.130*after,.174+.307*load+.058*stroke,.36+.082*stroke)
			var pitch:float=-.79-1.18*load+1.02*stroke+.75*after if overhead else -.62-.35*load+.53*stroke
			var yaw:float=-.27*load+.16*after if overhead else -1.52*load+1.40*after
			axis=Basis.from_euler(Vector3(pitch,yaw,.09 if overhead else 1.14))
			_pose(actor,0,right,counter*axis)
			_support(actor,Vector3.FORWARD*.163)
		"shield":
			right=Vector3(-.113+.112*guard,.288+.027*guard,.264-.068*load+.197*stroke)
			_pose(actor,0,right,counter*Basis(Vector3.UP,-.42*(1.-maxf(guard,stroke))),true)
		"fists","claws":
			var rake:=id=="claws"
			var slash:float=(-.225*load+.197*after) if rake else 0.
			right=Vector3(-.169+slash,.35+.036*load+.061*guard,.233-.106*load+.30*stroke)
			axis=counter*Basis.from_euler(Vector3(-PI*.5-.63*(1.-stroke),slash*2.1,0.))
			actor._reach_food(0,right,axis,1.)
			actor._reach_food(1,Vector3(.159,.395+.024*stroke,.256+.036*guard),Basis(Vector3.RIGHT,-2.27),1.)
			_left_grip(actor,1.)
		"dagger","dual","whip","throwing":
			var thrown:=id=="throwing"
			var lash:=id=="whip"
			right=Vector3(-.241+.123*after,.125+.28*load+.201*stroke+.163*guard,.298+.167*stroke-.163*load)
			var yaw:float=-.26*(1.-drive)-load*1.07+after*(.33 if thrown else 1.04)
			var pitch:float=-.36-1.15*load+.36*stroke+.4*after
			if lash:pitch=-.46-1.3*load+.41*stroke-.22*after
			axis=counter*Basis.from_euler(Vector3(pitch,yaw,.82*(1.-load)))
			_pose(actor,0,right,axis)
			if id=="dual":
				_pose(actor,1,Vector3(.20,.148+.138*after,.291+.16*after-.11*stroke),
					counter*Basis.from_euler(Vector3(-.42+.39*after,.38+.8*load-.91*after,-.86)))
			elif thrown and firing and t>.55 and t<.89:
				actor._weapon.hide()
				var hand:MeshInstance3D=actor._hands[0]
				if hand.get_blend_shape_count():hand.set_blend_shape_value(0,1.)
	pair(actor,false)
