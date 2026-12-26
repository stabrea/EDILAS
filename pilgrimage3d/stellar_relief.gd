extends RefCounted
## Shared sight lines and the orbital promenade. The ice is sampled separately
## in lys_surface.gd because its limits move with the expedition.
const Shore=preload("res://world/stellar_shore.gd")
const Kit=preload("res://pilgrimage3d/arena_grounds_batch.gd")
const Y:=Vector3.UP

static func shadowed(p:Vector3,hero:Vector2,camera:Camera3D) -> bool:
	var axis:=Vector2(.7071068,.7071068)
	var reach:=2.67
	if is_instance_valid(camera):
		var back:=camera.global_basis.z
		axis=Vector2(back.x,back.z).normalized()
		reach=clampf(1.95/maxf(.17,back.y),2.67,11.5)
	var delta:=Vector2(p.x,p.z)-hero
	var ahead:=axis.dot(delta)
	return ahead>.16 and ahead<reach and absf(delta.dot(axis.orthogonal()))<.75

## The brass rose is the hub of a hollow shipyard wheel. The landing
## platform, lower maintenance ring and distant docks leave space for sky.
static func port(k:Kit) -> void:
	const SECTORS:=64
	const NIGHT:=Color("162036")
	const IRON:=Color("4b637d")
	const BRONZE:=Color("895538")
	const GILT:=Color("edb55d")
	const CYAN:=Color("62ead7")
	const OUTER:=Color("243557")
	for i:int in SECTORS:
		var a:=i*TAU/SECTORS
		var b:=(i+1)*TAU/SECTORS
		var left:=Vector3(cos(a),0,sin(a))
		var right:=Vector3(cos(b),0,sin(b))
		var p:=left*(Shore.radius(a,false)+.18)
		var q:=right*(Shore.radius(b,false)+.18)
		var spoke:=i%8==0 or i%8==7
		var plating:=Color("273852").lerp(Color("466e7b"),.38+.16*cos(i*2.4))
		if spoke:plating=Color("544357")
		k.tri(Vector3.ZERO,right*2.05,left*2.05,NIGHT)
		var begin:=2.05
		for j:int in 5:
			var end:=begin+1.0
			var l:=left*begin
			var r:=right*begin
			var u:=p if j==4 else left*end
			var v:=q if j==4 else right*end
			var metal:=plating.lightened(.029*sin(i*9.72+j*1.63))
			k.quad(l,r,v,u,metal)
			k.quad(l+Y*.003,r+Y*.003,r+right*.027+Y*.003,l+left*.027+Y*.003,BRONZE if j==2 else NIGHT)
			begin=end
		var cross:=Y.cross(left)*.016
		k.quad(left*2.12+Y*.003-cross,left*2.12+Y*.003+cross,p+cross+Y*.003,p-cross+Y*.003,GILT if i%8==1 else NIGHT)
		# Cantilevered hull plates and open inspection grille below the walkway.
		k.quad(p-left*.29+Y*.016,q-right*.29+Y*.016,q+Y*.016,p+Y*.016,BRONZE)
		k.quad(p-left*.22+Y*.018,q-right*.22+Y*.018,q-right*.18+Y*.018,p-left*.18+Y*.018,GILT)
		k.quad(p,q,q-Y*.17,p-Y*.17,IRON)
		k.quad(p-Y*.17,q-Y*.17,q-Y*.77,p-Y*.77,NIGHT)
		k.quad(p-Y*.77,q-Y*.77,q*.91-Y*1.38,p*.91-Y*1.38,OUTER)
		k.quad(p*.91-Y*1.38,q*.91-Y*1.38,q*.91-Y*1.49,p*.91-Y*1.49,BRONZE)
		var line:=p+left*.011-Y*.345
		var line2:=q+right*.011-Y*.345
		k.lit.quad(line,line2,line2-Y*.057,line-Y*.057,CYAN if i%4 else GILT)
		if i%2==0 and i%16 not in [0,2,14]:
			k.beam(p+left*.045-Y*.79,p+left*.045+Y*.42,.044,BRONZE)
			k.glow(p+left*.045+Y*.44,Vector3(.087,.114,.087),CYAN if i%8 else GILT)
			k.beam(p+left*.045-Y*.73,p*.91-Y*1.43,.074,IRON)
		if i%16>=3 and i%16<13:
			k.quad(p+Y*.351,q+Y*.351,q+Y*.39,p+Y*.39,GILT)
		# A separate lower rail arcs through the corners of a wide screen.
		var foot:=p*1.24-Y*1.74
		var rim:=q*1.24-Y*1.74
		if i%16<12:
			k.quad(foot,rim,rim+right*.68,foot+left*.68,IRON if i%3 else OUTER)
			k.quad(foot,rim,rim-Y*.66,foot-Y*.66,NIGHT)
			k.quad(foot+left*.68,rim+right*.68,rim+right*.68-Y*.67,foot+left*.68-Y*.67,BRONZE)
			k.lit.quad(foot+left*.49,rim+right*.49,rim+right*.53,foot+left*.53,GILT)
			if i%4==0:
				k.beam(foot,p*.93-Y*.39,.13,IRON)
				k.beam(foot-Y*.65,p*.87-Y*1.26,.115,BRONZE)
		if i%16==10:
			# Buttresses carry twin rows of solar fins across the service gap.
			var radial:=foot+left*.56
			var axis:=Y.cross(left)
			k.beam(radial,radial+left*5.8-Y*.63,.102,GILT)
			for j:int in 6:
				var root:=radial+left*(.52+j*.84)-Y*(.033+j*.097)
				for side:int in [-1,1]:
					var broad:=axis*side*1.43+Y*side*.37
					var tip:=root+broad
					k.quad(root,root+left*.74,tip+left*.74,tip,Color("35426c") if j%2 else Color("465486"))
					k.lit.quad(tip,tip+left*.74,tip+left*.74-broad*.037,tip-broad*.037,CYAN)
					for v:int in range(1,4):
						var rib:=root+(broad*v)*.25
						k.quad(rib,rib+left*.74,rib+left*.74+broad*.02,rib+broad*.02,NIGHT)

	# Four causeways across the open service trench. Brass chevrons point
	# back to the hub. Cyan, amber, violet and white identify the docks.
	const COLORS:=[CYAN,GILT,Color("c39bff"),Color("e1efff")]
	for dock:int in 4:
		var axis:=Vector3.RIGHT.rotated(Y,-dock*PI*.5)
		var across:=axis.cross(Y)
		var root:=axis*(7.8 if dock%2==0 else 6.56)+Y*.009
		var lip:=axis*15.63+Y*.009
		var half:=across*1.7
		var tint:Color=COLORS[dock]
		k.quad(root-half,root+half,lip+half,lip-half,IRON)
		for j:int in 8:
			var center:=root.lerp(lip,(j+.5)/8.)+Y*.009
			k.quad(center-half,center+half,center+half+axis*.05,center-half+axis*.05,NIGHT)
			for side:int in [-1,1]:
				var arrow:=center+across*.32*side+axis*.27
				k.lit.quad(center,arrow,arrow+axis*.083,center+axis*.083,tint)
		for side:int in [-1,1]:
			var a:=root+half*side
			var b:=lip+half*side
			k.quad(a,b,b-Y*.62,a-Y*.62,NIGHT)
			k.quad(a,b,b-half*side*.1+Y*.017,a-half*side*.1+Y*.017,BRONZE)
			k.lit.quad(a+Y*.68,b+Y*.68,b+Y*.732,a+Y*.732,tint)
			for j:int in 6:
				var p:=a.lerp(b,float(j)/5.0)
				k.quad(p-Y*.44,p+Y*.74,p+Y*.74+axis*.09,p-Y*.44+axis*.09,BRONZE)

		# Braced docking gantry. One through four overhead running lights
		# distinguish the bridges even without color.
		var crown:=lip+Y*4.25
		var crossbar:=across*.93
		k.beam(crown-crossbar,crown+crossbar,.141,IRON)
		for side:int in [-1,1]:
			var shoulder:=lip+half*side+Y*3.31
			k.beam(lip+half*side-Y*.68,shoulder,.099,IRON)
			k.beam(shoulder,crown+crossbar*side,.108,BRONZE)
			k.beam(lip+half*side-axis*1.49-Y*.42,shoulder,.063,BRONZE)
			k.lit.tube([shoulder-Y*1.25,shoulder-Y*.21],[.108],tint,5)
		for tick:int in dock+1:
			var mark:=crown+across*(tick-dock*.5)*.37-Y*.18
			k.glow(mark,Vector3(.164,.164,.164),tint)

	# Two levels of hull plating and a recessed running light along the
	# open inner rim leave the planet visible through the central void.
	for i:int in SECTORS:
		var a:=Vector3.RIGHT.rotated(Y,-i*TAU/SECTORS)
		var b:=Vector3.RIGHT.rotated(Y,-(i+1)*TAU/SECTORS)
		var p:=a*15.4
		var q:=b*15.4
		var l:=a*21.2
		var r:=b*21.2
		var tint:Color=COLORS[((i+8)>>4)%4]
		var metal:=Color("425472") if i%2==0 else Color("3c4e69")
		k.quad(p,q,r,l,metal)
		k.quad(p,q,q-Y*1.23,p-Y*1.23,NIGHT)
		k.quad(l,r,r-Y*1.38,l-Y*1.38,IRON)
		k.quad(p-Y*1.23,q-Y*1.23,q*.108+q-Y*2.07,p*.108+p-Y*2.07,IRON)
		k.lit.quad(p-a*.01-Y*.46,q-b*.01-Y*.46,q-b*.01-Y*.56,p-a*.01-Y*.56,tint)
		k.quad(p,l,l+Y*.009+Y.cross(a)*.065,p+Y*.009+Y.cross(a)*.065,NIGHT)
		k.quad(a*18.07+Y*.008,b*18.07+Y*.008,b*18.24+Y*.008,a*18.24+Y*.008,BRONZE)
		k.lit.quad(a*18.11+Y*.012,b*18.11+Y*.012,b*18.18+Y*.012,a*18.18+Y*.012,tint)
		k.quad(l+Y*.79,r+Y*.79,r+Y*.86,l+Y*.86,GILT)
		if i%16>=2 and i%16<14:
			k.quad(p+Y*.68,q+Y*.68,q+Y*.74,p+Y*.74,GILT)
		if i%2==0:
			var edge:=a.cross(Y)*.11
			k.quad(l-Y*.53,l+Y*.88,l+Y*.88+edge,l-Y*.53+edge,IRON)
			if i%16!=0:
				k.quad(p-Y*.61,p+Y*.74,p+Y*.74+edge,p-Y*.61+edge,IRON)
			k.lit.quad(l+Y*.88,l+Y*.99,l+Y*.99+edge,l+Y*.88+edge,tint)
	# Solar wings flank the southern docking lane. The collector faces
	# rise clear of the lower maintenance ring behind them.
	for side:int in [-1,1]:
		var axis:=Vector3(.47*side,0,.883).normalized()
		var across:=axis.cross(Y)
		k.beam(axis*21-Y*.53,axis*27+Y*3.61,.16,IRON)
		for j:int in 10:
			var a:=axis*(22+j*.52)+Y*(.17+j*.36)
			var b:=a+axis*.48+Y*.33
			for wing:int in [-1,1]:
				var tip:=across*wing*4.36
				k.quad(a,b,b+tip,a+tip,Color("48447e") if j%2 else Color("354e92"))
				k.lit.quad(a+tip,b+tip,b+tip*.99,a+tip*.99,CYAN)
				for seam:int in [1,2,3]:
					var lead:=tip*(seam*.25)
					k.quad(a+lead,b+lead,b+lead+tip*.01,a+lead+tip*.01,IRON)
	# A pair of tracking dishes over the western edge. Their tilted metal
	# petals meet at the receiver's focus above the base pedestals.
	for sign_z:int in [-1,1]:
		var center:=Vector3(-23,2.65,sign_z*6.2)
		var normal:=Vector3(.31,.71,sign_z*.52).normalized()
		var u:=normal.cross(Y).normalized()
		var v:=u.cross(normal)
		k.tube(center-Y*4,center,.68,.41,IRON,8)
		k.tube(center-Y*3.4,center-Y*3.2,2.55,2.09,BRONZE,10)
		k.beam(center-Y*3.25,Vector3(-19,-.8,sign_z*6),.28,NIGHT)
		k.beam(center,center+normal*2.18,.075,BRONZE)
		k.lit.ell(center+normal*2.18,Vector3.ONE*.175,CYAN,Vector3.ZERO,6)
		for j:int in 24:
			var a:=u*cos(j*TAU/24)+v*sin(j*TAU/24)
			var b:=u*cos((j+1)*TAU/24)+v*sin((j+1)*TAU/24)
			var edge:=center+normal*.97
			var mid:=center+normal*.14
			k.tri(center,mid+a*1.53,mid+b*1.53,IRON)
			k.quad(mid+a*1.53,edge+a*3.36,edge+b*3.36,mid+b*1.53,Color("91acbc") if j%3 else BLUE_STEEL)
			k.lit.quad(edge+a*3.36,edge+b*3.36,edge+b*3.4,edge+a*3.4,GILT)
			if j%8==0:k.beam(edge+a*3.36,center+normal*2.18,.037,NIGHT)
	_shuttle_berth(k)

const BLUE_STEEL:=Color("52839d")

static func _shuttle_berth(k:Kit)->void:
	const HULL:=Color("d3cfba")
	const OXIDE:=Color("a94d32")
	const STEEL:=Color("445774")
	const WINDOW:=Color("96edfa")
	const X:=Vector3.RIGHT
	const Z:=Vector3.BACK
	var center:=Vector3(25.85,1.1,0)
	for side:int in [-1,1]:
		var marker:=Vector3(20.45,0,side*.95)
		k.tube(marker,marker+Y*1.17,.115,.081,STEEL,6)
		k.lit.tube([marker+Y*.81,marker+Y*1.15],[.097],WINDOW,6)
		for i:int in 4:
			var line:=Vector3(18.75+i*.4,.045,0)
			var tail:=line-X*.23+Z*side*.46
			k.lit.quad(line,tail,tail-X*.086,line-X*.086,WINDOW)
	# A full-size shuttle cradled off the cyan arm. Its gangway ends at
	# the wheel's outer rail and the nose points toward the northern dock.
	k.box(Vector3(23.39,-.56,0),Vector3(5.6,.91,3.3),STEEL)
	k.tube(center-Z*3.2,center+Z*3.06,1.19,1.48,HULL,10)
	k.tube(center-Z*5.31,center-Z*3.2,.28,1.19,BLUE_STEEL,10)
	k.tube(center-Z*5.47,center-Z*5.31,.16,.3,OXIDE,10)
	k.tube(center+Z*3.06,center+Z*3.46,1.51,1.31,STEEL,10)
	for side:int in [-1,1]:
		var engine:=center+X*side*1.38
		k.tube(engine+Z*.15,engine+Z*3.44,.39,.66,OXIDE,8)
		k.tube(engine+Z*3.44,engine+Z*3.84,.41,.53,STEEL,8)
		k.lit.tube([engine+Z*3.85,engine+Z*3.88],[.39],WINDOW,8)
		var tip:=center+X*side*3.8+Z*3.32
		k.tri(center-Z*2.8,tip,center+Z*2.96,HULL)
		k.tri(engine+Z*1.31,tip-Y*.01,engine+Z*3.47,OXIDE)
		k.tri(engine+Z*.5,engine+Z*3.5,engine+Z*3.77+Y*2.9,STEEL)
		k.tri(engine+Z*2.74+Y*1.94,engine+Z*3.64+Y*1.91,engine+Z*3.77+Y*2.9,OXIDE)
		for row:int in 6:
			var p:=center+Z*(row*.73-2.63)+X*side*(1.14+row*.034)+Y*.43
			k.lit.quad(p,p+Z*.42,p+Z*.42+Y*.24-X*side*.09,p+Y*.24-X*side*.09,WINDOW)
