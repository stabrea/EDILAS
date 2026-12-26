extends RefCounted
## A shared street grid, raised promenades and waterfront for the two terminals.
const Streets=preload("res://pilgrimage3d/district_streets.gd")
const Surface = preload("res://pilgrimage3d/hero_mesh.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const NIGHT:=Color("18263e")
const IRON:=Color("465574")
const ICE:=Color("6bddec")
const PEACH:=Color("ffc589")
const ROSE:=Color("f47680")
const ASPHALT:=Color("28374c")
const QUAY:=Color("606778")
const COPPER:=Color("a76749")
var g: Surface
var paint:=ShaderMaterial.new()
var port:=false
var towers:=0
# District geometry is cached across visits. Keep the associated plans
# for the same lifetime, separately for Skyline and Rainmarket.
static var _skyline: Array[AABB] = []
static var _rainmarket: Array[AABB] = []
var plots: Array[AABB]:
	get: return _rainmarket if port else _skyline
var cuts:Array[ShaderMaterial]=[]

func _init(harbor:bool)->void:
	port=harbor
	paint.shader=preload("res://pilgrimage3d/district_horizon.gdshader")
	paint.set_shader_parameter("harbor",port)

func update(t:float,light:float,walker:Vector2)->void:
	paint.set_shader_parameter("walker",walker)
	for cut in cuts:cut.set_shader_parameter("walker",walker)
	paint.set_shader_parameter("seconds",t)
	paint.set_shader_parameter("evening",light)

func _tile(c:Vector3,u:Vector3,v:Vector3,col:Color)->void:
	g.quad(c-u-v,c+u-v,c+u+v,c-u+v,col)

func _road(a:Vector3,b:Vector3,width:float,tint:Color)->void:
	var axis:=b-a
	_tile((a+b)*.5,axis*.5,axis.cross(Y).normalized()*width*.5,tint)

func _sides(base:Vector3,wide:float,deep:float,h:float,tint:Color,top:=1.)->void:
	var roof:=base+Y*h
	var loop: Array[Vector3]=[X*wide+Z*deep,-X*wide+Z*deep,-X*wide-Z*deep,X*wide-Z*deep]
	for i in 4:
		var a:=loop[i]
		var b:=loop[(i+1)%4]
		g.quad(base+a,base+b,roof+b*top,roof+a*top,tint.darkened([.04,.23,.25,.11][i]))
	_tile(roof,X*wide*top,Z*deep*top,Color(tint.lightened(.09),maxf(.53,tint.a)))

func _block(x:float,z:float,w:float,d:float,height:float,tone:Color,style:int)->void:
	plots.append(AABB(Vector3(x-w,0,z-d),Vector3(2*w,height,2*d)))
	var foot:=Vector3(x,-1.04 if port else -8.55,z)
	var top:=Vector3(x,height,z)
	var cap:=Color(tone.lightened(.10),.5)
	var detail:=Color([ICE,PEACH,ROSE,Color("a896b7")][style%4],.5)
	var body:=Color(tone,.24)
	var narrow:=.84 if style%5==1 else 1.
	_sides(foot,w,d,height-foot.y,body,narrow)
	w*=narrow
	d*=narrow
	towers+=1
	# A stone coping, setback penthouses and clerestories distinguish the blocks.
	for axis: Vector3 in [X,-X,Z,-Z]:
		var edge:=top+axis*((d if axis.z else w)+.013)
		var across:=axis.cross(Y)*(w if axis.z else d)
		_tile(edge-Y*.109,across,Y*.078,cap)
		if style%3==0:
			_tile(edge-Y*.245,across*.94,Y*.037,detail)
	if port:
		var ridge:=top+Y*(.66+.16*(style%4))
		var slope:=Color(["6c4e54","455268","456467","955747"][style%4],.51)
		for s:float in [-1.,1.]:
			var run:=Z*d*s
			g.quad(top+run-X*w,top+run+X*w,ridge+X*w,ridge-X*w,slope.darkened(.13 if s<0 else .04))
			g.tri(top+X*w*s-Z*d,top+X*w*s+Z*d,ridge+X*w*s,cap)
		if style%2:
			_sides(top+X*w*.53,.147,.155,1.47,cap)
	elif style%4==0:
		_sides(top,w*.72,d*.72,1.25,body,.96)
		_sides(top+Y*1.25,w*.70,d*.7,.097,detail)
	elif style%4==1:
		_sides(top,w*.74,d*.74,.45,cap,.76)
		_sides(top+Y*.45,w*.50,d*.50,1.68,body,.15)
		_sides(top+Y*2.13,.042,.042,.92,detail)
	elif style%4==2:
		_sides(top-X*(w*.35),w*.43,d*.59,.63,Color(IRON,.5))
		_tile(top+X*(w*.52)+Y*.025,X*.22,Z*.56,detail)

func _riverwalk()->void:
	# The southern crossing reaches a broad stepped quay and a row of houses.
	_sides(Vector3(0,-1.15,23),41,6.39,1.11,Color("68757b"))
	_tile(Vector3(0,-.029,17.33),X*41,Z*.61,Color("9b8e80",.81))
	_road(Vector3(-41,-.021,18.5),Vector3(41,-.021,18.5),1.66,Color("505362",.81))
	for i in range(-15,16):
		var gate:=Vector3(i*2.5,0,16.36)
		_tile(gate+Z*2.14,X*.72,Z*.026,PEACH)
		if i and i%2==0:
			_sides(gate-Y*1.08,.075,.075,2.66,NIGHT)
			_sides(gate+Y*1.58,.128,.128,.25,PEACH)
	for side:float in [-1.,1.]:
		_edge(Vector3(1.04*side,0,16.47),Vector3(7.17*side,0,16.47),PEACH)
		_edge(Vector3(8.83*side,0,16.47),Vector3((13.17 if side>0 else 14.6)*side,0,16.47),PEACH)
	# Quay wraps around the open eastern channel. Boat houses keep the canal
	# distinct from the tram district when the lens turns below roof height.
	_sides(Vector3(27,-1.06,-1.3),12.51,7.1,.99,Color(QUAY,.81))
	_edge(Vector3(14.78,0,-4.59),Vector3(14.78,0,5.32),ICE)
	_edge(Vector3(13.32,0,-4.59),Vector3(14.78,0,-4.59),PEACH)
	for j in 4:
		var lamp:=Vector3(14.87,0,-4.44+3.12*j)
		_sides(lamp-Y*.108,.065,.065,2.172,NIGHT)
		_sides(lamp+Y*2.064,.128,.128,.344,PEACH,.82)
		_sides(lamp+Y*2.408,.155,.155,.142,IRON,.41)
		_sides(lamp+.134*X-Y*.095,.28,.78,.425,IRON)
		for bud in 9:
			var r:=lamp+X*.11+Z*(bud-4)*.152+Y*.33
			var tip:=r+X*(.17*sin(bud))+Y*(.18+.14*absf(cos(bud)))
			g.tri(r-Z*.093,r+Z*.093,tip,Color("38765e"))
			_tile(tip,Z*.066,Y*.059,ROSE if bud%2 else PEACH)
	for i in 5:
		var pos:=Vector3(14.83,-.034,-4.83+2.22*i)
		_tile(pos,X*.407,Z*1.08,Color("a79079"))
	for side:float in [-1.,1.]:
		_sides(Vector3(side*22.4,-1.19,-18.92),17.66,9.67,1.02,ASPHALT)
		# A landing runs north from the far quay. The posts visibly reach
		# the water and a flush brass joint joins the deck to the bank.
		var head:=Vector3(Streets.PIER*side,-.012,13.34)
		_sides(head-Y*.35,.88,3.38,.35,QUAY)
		for j in 19:
			_tile(head+Z*(j-9)*.35+Y*.011,X*.862,Z*.17,COPPER.darkened(.23+.06*sin(j*1.3)))
		for j in 5:
			for flank:float in [-1.,1.]:
				var pier:=head+X*flank*.84+Z*(j-2)*1.6
				_sides(pier-Y*.96,.096,.098,1.36,NIGHT)
				_sides(pier+Y*.4,.102,.104,.064,PEACH)
		_tile(head+Z*3.32+Y*.017,X*.68,Z*.16,COPPER)
		_edge(head-Z*3.12-X*.87,head-Z*3.12+X*.87,PEACH)
	# A level timber crossing completes the loop at the east end.
	var quay:=float(Streets.QUAY)
	_sides(Vector3(quay,-.34,10.97),.83,5.78,.31,IRON)
	for j in 37:
		_tile(Vector3(quay,-.012,5.45+j*.31),X*.83,Z*.15,COPPER.darkened(.08*(j%3)))
	for flank:float in [-1.,1.]:
		var start:=Vector3(quay+flank*.83,0,5.31)
		_edge(start,start+Z*11.3,PEACH)
		for i in 5:_sides(start+Z*(i*2.8)-Y*1.08,.071,.071,1.87,NIGHT)
	_tile(Vector3(quay,-.008,-.09),X*.74,Z*5.58,Color("857874",.81))
	for i in range(-2,3):
		_bay(Vector3(i*5.89,0,19.26),-Z,2.90,i+2)
	for side:float in [-1.,1.]:
		_edge(Vector3(14.58*side,0,16.91),Vector3(14.58*side,0,19.2),PEACH)
	# Lock gate across the side canal links the two parallel towpaths.
	var crossing:=Vector3(9.1,.014,1.)
	_sides(crossing-Y*.272,2.13,.83,.27,Color("80574a"))
	for i in 15:
		_tile(crossing+X*(i-7)*.28,X*.133,Z*.826,Color("976343").darkened(.06*(i%3)))
	for sign_z:float in [-1.,1.]:
		var edge:=crossing+Z*sign_z*.763
		for j in 5:
			_sides(edge+X*(j-2)*1.05,.035,.035,.53,NIGHT)
		_sides(edge+Y*.51,2.13,.041,.043,COPPER)
		_tile(edge+Y*.563,X*2.13,Z*.021,PEACH)
	for j in 5:
		var step:=Vector3(-19.25+j*8.43,-.81,10.8+1.72*sin(j*4.5))
		_tile(step,X*1.22,Z*.041,Color("619191"))

func _skyway()->void:
	# A lower city street loops underneath the transfer court.
	for i in range(-2,3):
		var z:=i*8.0+.43
		var a:=Vector3(-46,-4.41,z)
		_road(a,a+X*92,3.01,ASPHALT)
		for side:float in [-1.,1.]:
			var lip:=a+Z*side*1.49
			_road(lip,lip+X*92,.21,IRON)
			var lane:=a+Y*.041+Z*side*.65
			_road(lane,lane+X*92,.119,Color("24344d",.68))
	# A gentle bend crosses the transit spine with its own supporting piers.
	var last:=Vector3.ZERO
	for i in 41:
		var u:=float(i)/40.0
		var p:=Vector3(7.94+5.50*sin(u*PI),-2.42,-32+u*64)
		if i>0:
			_road(last,p,1.61,IRON)
			for s: float in [-1.,1.]:
				var off:=X*s*.734+Y*.02
				_road(last+off,p+off,.054,ICE)
		if i%4==0:
			_sides(p-Y*6.2,.251,.315,6.18,Color("263450"))
		last=p
	# Three approaches fold back into the same boulevard. No crossbar,
	# roof post or change of elevation at any of the five intersections.
	var end:=float(Streets.PARADE)
	var wing:=float(Streets.ARCADE)
	_walk(Vector3(0,0,4.52),Vector3(0,0,end-1.5),PEACH)
	_walk(Vector3(-wing-1.5,0,end),Vector3(wing+1.5,0,end),ICE,false)
	for side:float in [-1.,1.]:
		var elbow:=Vector3(side*wing,0,1)
		_walk(Vector3(side*6.5,0,1),elbow-X*side*1.5,PEACH)
		_walk(elbow-Z*1.5,Vector3(side*wing,0,end-1.5),ICE,false)
		_edge(elbow-X*side*1.5-Z*1.5,elbow+X*side*1.5-Z*1.5,PEACH)
		_edge(elbow+X*side*1.5-Z*1.5,Vector3(side*(wing+1.5),0,end+1.5),ICE)
		_edge(elbow-X*side*1.5+Z*1.5,Vector3(side*(wing-1.5),0,end-1.5),PEACH)
		_edge(Vector3(side*(wing-1.5),0,end-1.5),Vector3(side*1.5,0,end-1.5),ICE)
		# A pair of arcades at the turn. The vaulted roof opens onto the
		# lower expressway. Side bays hold coloured light and deep reveals.
		for i in 4:
			var pillar:=elbow+Z*(1.98+i*4.71)
			_vault(pillar,side,ICE if side>0. else PEACH)
	# Short returns guard the two ends. Keep the shop entrances unobstructed.
	for side:float in [-1.,1.]:
		_edge(Vector3(side*14.28,0,end+1.5),Vector3(side*(wing+1.5),0,end+1.5),PEACH)
	for i in range(-2,3):
		_bay(Vector3(i*5.74,0,end+1.92),-Z,2.77,i+2)
	# Pairs of green lamps bracket the repeating viaduct trusses.
	for i in range(-7,8):
		if not i:continue
		var p:=Vector3(i*4,1.245,-5.86)
		for s:float in [-1.,1.]:
			_sides(p+Z*s*.772,.054,.054,.20,NIGHT)
			_sides(p+Z*s*.772+Y*.201,.055,.055,.096,ICE)

func _walk(a:Vector3,b:Vector3,hue:Color,rails:=true)->void:
	var forward:=a.direction_to(b)
	var side:=forward.cross(Y)
	_road(a-Y*.015,b-Y*.015,3.,Color("737f92",.81))
	var spans:=ceili(a.distance_to(b)/4.1)
	for i in spans:
		var pier:=a.lerp(b,(i+.5)/spans)
		_sides(pier-Y*8.55,.28,.28,8.48,NIGHT)
		_tile(pier-Y*.22,side*1.48,Y*.19,IRON)
		_tile(pier+Y*.003,forward*.21,side*.052,hue)
	for sign_side:float in [-1.,1.]:
		var edge:=side*1.5*sign_side
		_road(a+edge*.79,b+edge*.79,.068,IRON)
		_road(a+edge*.79+Y*.006,b+edge*.79+Y*.006,.021,hue)
		if rails:_edge(a+edge,b+edge,hue)

func _edge(a:Vector3,b:Vector3,hue:Color)->void:
	var half:=(b-a)*.5
	var center:=a+half
	_tile(center-Y*.147,half,Y*.208,IRON)
	_tile(center+Y*.72,half,Y*.045,NIGHT)
	_tile(center+Y*.796,half,Y*.025,hue)
	_tile(center+Y*.36,half,Y*.021,COPPER)
	_road(a+Y*.823,b+Y*.823,.082,hue)
	var posts:=ceili(a.distance_to(b)/1.89)
	for i in posts:
		var foot:=a.lerp(b,(i+.5)/posts)
		_tile(foot+Y*.38,half.normalized()*.058,Y*.41,NIGHT)
		_tile(foot+Y*.38,half.normalized().cross(Y)*.046,Y*.41,IRON)

func _vault(center:Vector3,side:float,hue:Color)->void:
	for sign_x:float in [-1.,1.]:
		var start:=center+X*sign_x*1.63
		_sides(start-Y*.23,.114,.15,2.92,NIGHT)
		_tile(start-X*sign_x*.119+Y*1.77,Z*.039,Y*.76,hue)
		# Folded roof, cornice and diagonal braces.
		var eave:=center+X*sign_x*1.94+Y*2.67
		var ridge:=center+Y*3.44
		var half:=(ridge-eave)*.5
		_tile(eave+half,half,Z*1.81,Color("435575") if sign_x==side else IRON)
		_tile(eave, Z*1.81,Y*.074,COPPER)
		for end:float in [-1.,1.]:
			_tile(eave+half+Z*end*1.815,half,Y*.092,NIGHT)
			_tile(eave+half+Z*end*1.821,half,Y*.019,hue)
	_tile(center+Y*3.18,X*.55,Z*1.36,PEACH)
	_tile(center+Y*3.31,Z*1.36,Y*.13,NIGHT)

func _bay(base:Vector3,n:Vector3,width:float,index:int)->void:
	# Street frontage with an inset door, a pair of display bays, a
	# sloping awning and light spilling from behind the window mullions.
	var along:=Y.cross(n)
	var hue:Color=[PEACH,ICE,ROSE,Color("ffddac")][index%4]
	var wall:Color=[Color("435570"),Color("83596a"),Color("356266")][index%3]
	_sides(base-n*1.55-Y*(1.1 if port else 8.55),width,1.54,4.32 if port else 11.77,wall)
	_tile(base+Y*1.28,along*(width-.19),Y*1.24,NIGHT)
	for side:float in [-1.,1.]:
		var reveal:=base+along*side*(width*.5+.18)
		var span:=width*.5-.54
		_tile(reveal+Y*1.49+n*.012,along*span,Y*.74,hue.darkened(.29))
		_tile(reveal+Y*1.97+n*.022,along*span,Y*.24,hue)
		# Shadowed shelves behind the frame. Offset the stock from the glass
		# so the display has parallax when walking past a window.
		for shelf in 2:
			var plank:=reveal+n*.043+Y*(.887+shelf*.512)
			_tile(plank,along*span,Y*.033,IRON)
			for j in 5:
				var h:=.064+.092*absf(sin(j*6.71+side+index*7.16+shelf))
				var item:=plank+along*((j-2)*span*.37)+n*.005+Y*(h+.03)
				var tint:Color=[NIGHT,COPPER,IRON,wall][(shelf+index+j)%4]
				_tile(item,along*.107,Y*h,tint)
				_tile(item+Y*h*.34+n*.01,along*.076,Y*.029,hue)
		_tile(reveal+Y*1.49+n*.077,along*.046,Y*.76,IRON)
		_tile(reveal+Y*.69+n*.085,along*(span+.039),n*.12,COPPER)
		_tile(reveal+Y*.58+n*.205,along*(span+.039),Y*.11,IRON)
		_tile(base+along*side*.54+Y*1.18,along*.04,Y*1.17,hue)
	_tile(base+Y*1.17+n*.014,along*.46,Y*1.13,wall)
	_tile(base+Y*1.43+n*.021,along*.365,Y*.65,Color("1e354b"))
	_tile(base+Y*1.09+n*.034+along*.30,along*.021,Y*.19,PEACH)
	var lintel:=base+Y*2.83
	_tile(lintel+n*.48,along*width,n*.49-Y*.19,wall.lightened(.18))
	_tile(lintel+n*.968-Y*.29,along*width,Y*.105,NIGHT)
	_tile(lintel+n*.976-Y*.30,along*(width-.04),Y*.035,hue)
	_tile(lintel+n*.60-Y*.263,along*(width-.35),n*.073,hue)
	_tile(base+n*.34-Y*.003,along*width,n*.419,Color("6e6878",.81))
	var signboard:=lintel+n*.995-Y*.29
	_tile(signboard,along*.68,Y*.193,wall)
	_tile(signboard+n*.013,along*.65,Y*.168,NIGHT)
	for j in 3:
		var logo:=signboard+n*.023+along*(j-1)*.257
		_tile(logo,(along+Y)*.071,(along-Y)*.071,hue)
	if port:
		# Striped valances mark the lower quay. Tile seams continue to the
		# banks and down to the boarding gate.
		for j in 8:
			var pleat:=lintel+n*.49+along*(j-3.5)*width*.25+Y*.011
			_tile(pleat,along*width*.123,n*.49-Y*.19,PEACH if j%2 else wall)
		_tile(base+n*.38+Y*.014,along*.705,n*.246,IRON)

func _terraces()->void:
	# A row of scalloped galleries folds around the old straight transfer
	# court. The courier lanes pass over the gardens and under the walkways.
	for side:float in [-1.,1.]:
		var center:=Vector3(side*4.15,-2.32,4.32)
		for j in 14:
			var a:=PI*float(j)/14.
			var b:=PI*float(j+1)/14.
			var u:=Vector3(cos(a),0,sin(a))
			var v:=Vector3(cos(b),0,sin(b))
			var span:=3.08
			var cap:=center+Y*(.021 if j%2 else .0)
			var edge_a:=center+u*span
			var edge_b:=center+v*span
			var stone:=Color("73697b") if j%3==0 else Color("5d6579")
			g.tri(cap,edge_a,edge_b,stone)
			g.quad(edge_a,edge_b,edge_b-Y*.273,edge_a-Y*.273,NIGHT)
			g.quad(edge_a-Y*.273,edge_b-Y*.273,edge_b-Y*.344,edge_a-Y*.344,COPPER)
			g.quad(edge_a-Y*.344,edge_b-Y*.344,edge_b-Y*6.3,edge_a-Y*6.3,ASPHALT)
			for deck in 3:
				var window:=edge_a.lerp(edge_b,.5)-Y*(.84+deck*1.14)
				var tangent:=(v-u).normalized()
				var radial:=(u+v).normalized()
				_tile(window+radial*.012,tangent*.179,Y*.307,Color("536488"))
				if (j+deck*3)%5<3:
					_tile(window+radial*.026,tangent*.132,Y*.234,Color("bda074") if (j+deck)%2 else Color("55aec7"))
			_road(edge_a+Y*.025,edge_b+Y*.025,.093,PEACH)
			if j%4==1:
				_sides(edge_a,.045,.045,.69,IRON)
				_sides(edge_a+Y*.691,.084,.068,.07,PEACH)
		# Hanging orchid lamps over the lower gallery; the outer rim of
		# each light well is set flush with the bronze band.
		for i in 5:
			var p:=center+Vector3((i-2)*.66,.04,1.25)
			_sides(p,.30,.258,.226,NIGHT)
			_sides(p+Y*.226,.298,.256,.02,COPPER)
			for j in 7:
				var theta:=float(j)*TAU/7.0
				var leaf:=Vector3(cos(theta),0,sin(theta))
				var crosswise:=leaf.cross(Y)*.097
				var root:=p+Y*.246
				var end:=root+leaf*.39+Y*(.44+.14*cos(theta*2.))
				var fold:=root.lerp(end,.53)+Y*.101
				g.tri(root,fold-crosswise,end,Color("508e7b"))
				g.tri(root,fold+crosswise,end,Color("317877"))
			_tile(p+Y*.72,X*.094,Y*.042,ROSE)
		# A banking guideway takes traffic into an upper tunnel. Each
		# portal has clearance for the tram and a white approach signal.
		var portal:=Vector3(22.3*side,1.26,-5.86)
		for z:float in [-1.,1.]:
			var abut:=portal+Z*z*1.26
			_sides(abut-Y*9.84,1.46,.34,12.95,Color("293c55",.48))
			_tile(abut-X*side*1.47+Y*.87,Z*.106,Y*.514,Color(PEACH,.49))
		_sides(portal+Y*3.10,1.61,1.64,.46,Color("5d647c",.51))
		_tile(portal+Y*3.30-X*side*1.63,Z*1.35,Y*.053,Color(ICE,.51))

func sightline(structure:Node3D)->void:
	for segment in structure.get_children():
		if segment is not MeshInstance3D or segment.name not in ["Structure","Lights"]:continue
		var cut:=ShaderMaterial.new()
		cut.shader=preload("res://pilgrimage3d/district_screen.gdshader")
		cut.set_shader_parameter("luminous",segment.name=="Lights")
		segment.material_override=cut
		cuts.append(cut)

func build(surface:Surface)->void:
	plots.clear()
	g=surface
	_tile(Y*(-1.05 if port else -8.56),X*76,Z*76,Color("1c3949" if port else "1f2946"))
	var rng:=RandomNumberGenerator.new()
	rng.seed=5083 if port else 4823
	if port:_riverwalk()
	else:
		_skyway()
		_terraces()
	# Streets align with the transfer routes. All buildings have four sides,
	# including those behind the original isometric viewing direction.
	for row in range(-7,8):
		for col in range(-7,8):
			var x:=col*5.12+rng.randf_range(-.35,.35)
			var z:=row*5.12+rng.randf_range(-.35,.35)
			var distance:=Vector2(x,z).length()
			if distance>38.5:continue
			if port:
				if z>-13.5 and z<19.2 and x>-14.8 and x<17.6:continue
				if z>5.5 and z<24. and absf(x)<17.7:continue
				if z>5.5 and z<19.2:continue
				if z<0 and z>-10.:continue
			else:
				if absf(z+5.86)<2.8 or absf(x)<10.8 and absf(z)<8.0:continue
				if absf(x)<3.4 and z>0 and z<24.0:continue
				if absf(z)<3.2 and absf(x)<18:continue
				if absf(absf(x)-Streets.ARCADE)<4.0 and z>0. and z<23.0:continue
				if z>16. and z<26.6 and absf(x)<19.0:continue
			var w:=rng.randf_range(1.35,2.18)
			var d:=rng.randf_range(1.27,2.14)
			var h:=rng.randf_range(3.5,7.64)+smoothstep(14.,32.,distance)*rng.randf_range(2.,13.)
			if port:h*=.65
			var stone:Color=[Color("83585e"),Color("486170"),Color("997462"),Color("496b74")][rng.randi_range(0,3)] if port else [Color("2a3958"),Color("364664"),Color("364462"),Color("464065")][rng.randi_range(0,3)]
			_block(x,z,w,d,h,stone,rng.randi_range(0,11))
	# Outer towers enclose the horizon beyond the last occupied block.
	for i in 52:
		var dir:=X.rotated(Y,TAU*i/52.)
		var p:=dir*rng.randf_range(39.2,42.)
		var y:=rng.randf_range(9.,22.)
		_sides(Vector3(p.x,-9,p.z),3.12,3.23,9+y,Color("495077",.28))
	g=null
