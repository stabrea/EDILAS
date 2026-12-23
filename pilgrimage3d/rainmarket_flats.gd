extends "res://pilgrimage3d/arena_grounds_batch.gd"
## The shop turns the corner beside the water. Detailed shelves on the close
## block, simpler backlit silhouettes beyond the bus lane.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const INK := Color("152332")
const SASH := Color("33434e")
const METAL := Color("88939d")
const SKY := Color("6bb9c5")
const LIME := Color("b8ede1")
const MELON := Color("ff7157")
const WHITE := Color("fff5d8")
const TEA := Color("ffbb70")
const TEAL := Color("126677")
const DRINKS := [Color("f7cb6c"),Color("fb7350"),Color("baecac"),Color("f1e4ce"),Color("59beca"),Color("5e8fb2")]
const ROOMS := [Color("edb578"),Color("34495c"),Color("90b4c0"),Color("4c6573"),Color("ffda9a"),Color("ad7353"),Color("263647")]

func build() -> void:
	# Deep reveals leave space for condenser units and balcony projections.
	box(Vector3(-9.86,7.27,-.28),Vector3(4.48,14.94,10.08),Color("967e72"))
	box(Vector3(-7.49,.007,-.28),Vector3(1.18,.122,10.08),Color("77777c"))
	box(Vector3(-9.58,.007,4.84),Vector3(5.33,.122,.22),Color("77777c"))
	var west := Vector3(-7.62,0,-.28)
	_store(west-Z*1.81,X,5.95,true)
	_store(Vector3(-9.81,0,4.76),Z,4.15,false)
	_lobby(west+Z*3.03)
	for floor_index in 4:
		var row := west+Y*(3.23+floor_index*2.82)
		_block_row(row,X,9.96,3,floor_index,true)
		_block_row(Vector3(-9.86,row.y,4.76),Z,4.39,1,floor_index+2,false)
		if floor_index<2:
			_condenser(row+Z*(1.03 if floor_index==0 else -2.64)+Y*1.86)
	_wire(west+Y*3.26,X,9.8,.30)
	_wire(west+Y*6.07,X,9.8,.48)
	for z:float in [-5.23,4.69]:
		var pipe:=Vector3(-7.47,0,z)
		tube(pipe,pipe+Y*14.9,.068,.068,METAL,7)
		for i in 6:
			var clamp_pos:=pipe+Y*(.43+2.7*i)
			tube(clamp_pos,clamp_pos+Y*.068,.083,.083,SASH,6)
	# Across the road the four buildings have distinct proportions and light.
	box(Vector3(1,-.04,-8.86),Vector3(22,.16,1.07),SASH)
	for i in 4:
		var front:=Vector3(-7.25+5.50*i,0,-9.25-.24*(i%2))
		var height:=11.52+(i%3)*2.7
		var tint:Color=[Color("4a626c"),Color("a18272"),Color("5e7882"),Color("92755d")][i]
		box(front+Y*(height*.5-.25)-Z*2.11,Vector3(5.45,height+.5,4.22),tint)
		_arcade(front,i)
		for j in 3+i%3:
			_block_row(front+Y*(3.17+j*2.7),Z,5.4,2,i*3+j,false)
		box(front+Y*height-Z*2.06,Vector3(5.49,.16,4.62),METAL)

# A thin face with a shared material, including the return at the corner.
func _face(p:Vector3,normal:Vector3,width:float,height:float,colour:Color,shine:=false) -> void:
	var u:=Y.cross(normal)*width*.5
	var v:=Y*height*.5
	var target:=lit if shine else timber
	target.quad(p-u-v,p+u-v,p+u+v,p-u+v,colour)

func _stripe(p:Vector3,u:Vector3,v:Vector3,tint:Color) -> void:
	lit.quad(p-u-v,p+u-v,p+u+v,p-u+v,tint)

func _block_row(base:Vector3,n:Vector3,width:float,count:int,seed_value:int,close:bool) -> void:
	var u:=Y.cross(n)
	var pitch:=width/count
	var along:=u.abs()
	box(base+n*.045,along*width+Y*.158+n*.20,Color("586674"))
	for i in count:
		var index:=i+seed_value*5
		var p:=base+u*((i+.5)*pitch-width*.5)+n*.045
		var balcony:=close and (index%3!=1)
		var w:=1.92 if balcony else (1.41 if index%2==0 else 1.8)
		var h:=2.11 if balcony else 1.53
		var c:=p+Y*(2.31-h*.5)
		_face(c,n,w+.20,h+.24,INK)
		var tint:Color=ROOMS[index%ROOMS.size()]
		for k:int in [-1,1]:
			var pane:=c+n*.023+u*(k*w*.25)
			_face(pane,n,w*.5-.046,h,tint.darkened(.24 if k<0 else .08),true)
			_face(pane+Y*(h*.39)+n*.009,n,w*.5-.045,h*.22,tint,true)
			# Curtains at varying widths over the sash.
			if (index+k)%3==0:
				_face(pane+u*(k*w*.15)+n*.017,n,w*.20,h,tint.darkened(.47),true)
		_face(c+Y*(h*.27)+n*.043,n,w,.044,SASH)
		if not balcony:
			box(c-Y*(h*.5+.094)+n*.023,along*(w+.27)+Y*.115+n*.215,METAL)
			continue
		var step_out:=p+n*.555
		box(p+n*.276+Y*.068,along*2.54+Y*.166+n*.69,METAL)
		box(step_out+Y*1.02,along*2.5+Y*.059+n*.062,SASH)
		for side:int in [-1,1]:
			box(step_out+Y*1.02+u*(side*1.21)-n*.272,n*.56+Y*.061+along*.059,SASH)
		for k in 15:
			_face(step_out+u*((k-7)*.173)+Y*.575,n,.034,.86,SASH)
		_face(step_out+Y*.33,n,2.43,.042,SASH)
		if index%2==0:
			# Folded laundry on the rail.
			for k in 2:
				var cloth:=step_out+u*(k*.64-.65)+Y*.74+n*.044
				var dye:=Color("6689a8") if k==0 else Color("e1c7ac")
				_face(cloth,n,.53,.59,dye)
				_face(cloth-Y*.225+n*.007,n,.53,.032,dye.darkened(.32))

func _condenser(p:Vector3) -> void:
	box(p+X*.223,Vector3(.396,.57,.85),METAL)
	var grille:=p+X*.431+Z*.114
	tube(grille,grille+X*.023,.243,.243,INK,16)
	for i in 9:
		var y:=(i-4)*.051
		_face(grille+Y*y+X*.027,X,2.0*sqrt(.243*.243-y*y),.017,METAL)
	for i in 5:
		_face(p+X*.426-Z*(.19+i*.042),X,.017,.365,SASH)
	timber.tube([p-Z*.4+X*.15,p-Z*.498+X*.15,p-Z*.532-Y*.183+X*.15,p-Z*.532-Y*.47],[.024,.024,.024,.024],SASH,5)

func _wire(p:Vector3,n:Vector3,span:float,sag:float) -> void:
	var u:=Y.cross(n)
	for side:int in [-1,1]:
		var bracket:=p+u*(side*span*.5)
		tube(bracket,bracket+n*.69,.031,.031,METAL,5)
		tube(bracket+n*.36,bracket-Y*.224,.018,.018,SASH,5)
	var last:=p+n*.689-u*span*.5
	for i in 14:
		var f:=(i+1)/14.0
		var point:=p+n*.689+u*(span*(f-.5))-Y*(4*f*(1-f)*sag)
		tube(last,point,.013,.013,INK,4)
		last=point

func _store(p:Vector3,n:Vector3,width:float,main:bool) -> void:
	var u:=Y.cross(n)
	var along:=u.abs()
	var windows:=6 if main else 4
	var pitch:=width/windows
	var depth:=.585 if main else .115
	var shelf:=.265 if main else .058
	box(p+n*(depth*.5)+Y*2.707,along*(width+.15)+Y*.693+n*depth,TEAL)
	var sign_pos:=p+n*(depth+.004)+Y*2.718
	_face(sign_pos,n,width,.518,Color("158b8b"),true)
	_face(sign_pos+Y*.262+n*.005,n,width,.055,LIME,true)
	_face(sign_pos-Y*.22+n*.005,n,width,.078,MELON,true)
	_face(sign_pos-Y*.374+n*.005,n,width,.033,WHITE,true)
	_logo(sign_pos+n*.018+Y*.034,n)
	for i in windows:
		var bay:=p+u*((i+.5)*pitch-width*.5)+Y*1.207
		var door:=main and i in [2,3]
		_face(bay+n*.01,n,pitch-.018,2.29,Color("406772"),true)
		_face(bay+n*.018+Y*.798,n,pitch-.026,.521,Color("e7e8bf") if i%2 else Color("bedbd7"),true)
		_face(bay+n*.025+Y*.913,n,pitch*.71,.051,WHITE,true)
		box(bay-u*(pitch*.5)+n*(depth*.51),along*.055+Y*2.29+n*depth,SASH)
		if not door:
			for j in 4:
				var tray:=bay+n*shelf+Y*(j*.303-.719)
				_face(tray,n,pitch-.041,.055,WHITE,true)
				for k in 6:
					var tint:Color=DRINKS[(k+2*i+3*j)%DRINKS.size()]
					var h:=.147+.027*((k+j)%3)
					var item:=tray+u*((k-2.5)*pitch*.141)+Y*(.032+h*.5)
					_face(item,n,pitch*.122,h,tint.darkened(.13),true)
					if main:
						_face(item+n*.008,n,pitch*.11,h*.235,WHITE,true)
		var glass:=bay+n*(depth+.005)
		_face(glass-Y*.834,n,pitch-.013,.461,TEAL if not door else SASH)
		_face(glass+Y*.157,n,pitch-.025,.069,LIME,true)
		_face(glass+Y*.093,n,pitch-.025,.038,MELON,true)
		_stripe(glass+Y*.628-u*.13,u*.056,(Y+u*.53)*.352,Color("d6e8db"))
		_stripe(glass+Y*.628+u*.022,u*.018,(Y+u*.53)*.352,Color("d6e8db"))
		if door:
			var handle:=glass+u*(.339 if i==2 else -.339)+n*.043
			tube(handle-Y*.338,handle+Y*.145,.026,.026,METAL,6)
	_face(p+n*(depth+.01)+Y*.178,n,width,.176,SASH)

# Rising sun, two wave bands and a 24-hour mark.
func _logo(p:Vector3,n:Vector3) -> void:
	var u:=Y.cross(n)
	var sun:=p-u*.324-Y*.039
	for i in 12:
		var a:=i*PI/12
		var b:=(i+1)*PI/12
		lit.tri(sun,sun+(u*cos(a)+Y*sin(a))*.226,sun+(u*cos(b)+Y*sin(b))*.226,TEA)
	for i in 2:
		_face(sun-Y*(.044+i*.061),n,.46-i*.086,.036,WHITE,true)
	for digit in 2:
		var center:=p+u*(.082+digit*.255)
		for j in 7:
			if j not in ([0,1,2,4,5] if digit==0 else [1,3,5,6]): continue
			if j<3:
				_face(center+Y*((j-1)*.158),n,.209,.046,WHITE,true)
			else:
				_face(center+u*(-.081 if j in [3,4] else .081)+Y*(.079 if j%2 else -.079),n,.047,.165,WHITE,true)

func _lobby(p:Vector3) -> void:
	# Small recessed entrance between the chilled drinks cabinet and parcel lockers.
	box(p+Y*2.73+X*.33,Vector3(.653,.62,3.87),SASH)
	_face(p+X*.659+Y*2.531,X,3.72,.057,TEA,true)
	_face(p+X*.024+Y*1.238,X,3.75,2.31,INK)
	_face(p+X*.031+Y*1.219,X,1.295,2.27,Color("886350"),true)
	for i in 10:
		var slat:=p+X*.086+Z*((i-4.5)*.129)
		box(slat+Y*1.25,Vector3(.076,2.362,.054),Color("714342"))
	box(p+X*.18+Y*1.13-Z*.446,Vector3(.086,.549,.044),METAL)
	for side:int in [-1,1]:
		box(p+X*.21+Y*1.278+Z*(side*.71),Vector3(.41,2.45,.085),SASH)
	for i in 3:
		for j in 5:
			var locker:=p+X*.228+Z*(.968+i*.31)+Y*(.29+j*.293)
			box(locker,Vector3(.38,.282,.301),METAL)
			_face(locker+X*.192+Y*.024-Z*.086,X,.048,.091,INK)
			_face(locker+X*.197+Y*.033+Z*.038,X,.088,.032,WHITE,true)
	var machine:=p+X*.365-Z*1.344+Y*1.043
	box(machine,Vector3(.66,1.944,1.05),Color("c94032"))
	var front:=machine+X*.34
	_face(front+Y*.361,X,.946,1.069,INK)
	_face(front+Y*.361+X*.007,X,.877,.991,Color("d5f8f3"),true)
	for row in 3:
		var tray:=front+X*.013+Y*(row*.331-.023)
		_face(tray,X,.864,.082,SASH)
		for i in 6:
			var can:=tray+Z*((i-2.5)*.142)
			var tint:Color=DRINKS[(i+2*row)%6]
			_face(can+Y*.16,X,.114,.188,tint,true)
			_face(can+Y*.16+X*.005,X,.114,.048,WHITE,true)
			_face(can+Y*.266,X,.064,.027,SASH)
			_face(can+X*.008,X,.06,.027,LIME,true)
	_face(front-Y*.64,X,.77,.232,INK)
	_face(front-Y*.59+X*.005,X,.76,.093,SASH)
	_face(front-Y*.326-Z*.294,X,.272,.235,SASH)
	_face(front-Y*.283-Z*.294+X*.007,X,.167,.049,LIME,true)

func _arcade(p:Vector3,index:int) -> void:
	var dye:Color=[Color("254b61"),Color("8b3c37"),Color("306654"),Color("3b405b")][index]
	var light:Color=[LIME,TEA,WHITE,SKY][index]
	var glass:Color=light.darkened(.34)
	_face(p+Y*1.278+Z*.02,Z,5.34,2.477,INK)
	for i in 5:
		var bay:=p+X*((i-2)*1.037)+Y*1.28+Z*.069
		_face(bay,Z,.951,2.214,glass.darkened(.19*(i%2)),true)
		_face(bay+Y*.81+Z*.017,Z,.948,.59,light,true)
		_face(bay+Y*.568+Z*.022,Z,.959,.06,SASH)
		if i==2:
			_face(bay+Z*.022,Z,.037,2.232,SASH)
			_face(bay+Z*.028-Y*.229,Z,.45,.051,WHITE,true)
		else:
			_face(bay+Z*.022-Y*.764,Z,.951,.692,dye)
			for j in 5:
				var h:=.29+.04*((i+j*3)%5)
				_face(bay+X*((j-2)*.172)+Z*.029+Y*(h*.5-.42),Z,.128,h,SASH)
	for side:int in [-1,1]:
		box(p+X*(side*2.649)+Y*1.38+Z*.272,Vector3(.147,2.79,.576),SASH)
	box(p+Z*.441+Y*2.635,Vector3(5.411,.341,.874),dye)
	_face(p+Z*.883+Y*2.492,Z,5.34,.048,light,true)
	for i in 21:
		_face(p+X*((i-10)*.249)+Y*2.681+Z*.885,Z,.048,.228,dye.lightened(.19))
	for i in 3:
		var pendant:=p+X*((i-1)*1.623)+Y*2.085+Z*.681
		tube(pendant+Y*.159,pendant+Y*.41,.017,.017,SASH,5)
		lit.ell(pendant,Vector3(.128,.215,.128),light,Vector3.ZERO,7)
